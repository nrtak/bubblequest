import XCTest
import UIKit
import SpriteKit
@testable import BubbleQuest

final class GameContentTests: XCTestCase {
    func testBuiltAppIncludesPrivacyManifestAndLocalTimingDeclarations() throws {
        let url = try XCTUnwrap(Bundle.main.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"))
        let contents = try PropertyListSerialization.propertyList(from: Data(contentsOf: url), format: nil)
        let manifest = try XCTUnwrap(contents as? [String: Any])
        XCTAssertEqual(manifest["NSPrivacyTracking"] as? Bool, false)
        XCTAssertEqual((manifest["NSPrivacyCollectedDataTypes"] as? [Any])?.count, 0)
        let uses = try XCTUnwrap(manifest["NSPrivacyAccessedAPITypes"] as? [[String: Any]])
        for (category, reason) in [("UserDefaults", "CA92.1"), ("SystemBootTime", "35F9.1")] {
            let entry = try XCTUnwrap(uses.first { $0["NSPrivacyAccessedAPIType"] as? String == "NSPrivacyAccessedAPICategory" + category })
            let reasons = try XCTUnwrap(entry["NSPrivacyAccessedAPITypeReasons"] as? [String])
            XCTAssertTrue(reasons.contains(reason))
        }
    }

    func testScoreOnlyLegacyFinalesUnlockNextPageOnce() throws {
        for index in [49, 199] {
            let suite = "LegacyFinale-\(UUID().uuidString)"
            let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
            defer { defaults.removePersistentDomain(forName: suite) }
            defaults.set(index, forKey: "unlockedLevel")
            defaults.set(100, forKey: "bestScore-\(index)")
            XCTAssertEqual(GameProgress(defaults: defaults).unlockedLevel, index + 1)
            XCTAssertEqual(GameProgress(defaults: defaults).unlockedLevel, index + 1)
        }
    }

    func testOpeningAProfileDoesNotChangeItsSaveTimeOrDuplicateSpins() throws {
        let suite = "Reconcile-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let progress = AdventureProgress(defaults: defaults)
        progress.synchronize(completedLevels: 5)
        let previous = Date(timeIntervalSince1970: 100)
        defaults.set(previous, forKey: "lastSaved")
        let reopened = AdventureProgress(defaults: defaults)
        reopened.synchronize(completedLevels: 5)
        reopened.synchronize(completedLevels: 4)
        XCTAssertEqual(reopened.availableSpins, 1)
        XCTAssertEqual(defaults.object(forKey: "lastSaved") as? Date, previous)
    }

    @MainActor
    func testLevelPagesContainEveryLevel() {
        let suite = "CourtyardPages-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(suite)
        defer { defaults.removePersistentDomain(forName: suite); try? FileManager.default.removeItem(at: directory) }
        let profiles = GameProfiles(registry: defaults, directory: directory, namespace: suite)
        profiles.makeProgress().recordVictory(index: LevelCatalog.levelCount - 1, score: 100, stars: 1)
        let scene = FestivalScene(size: CGSize(width: 390, height: 844), profiles: profiles)
        scene.didMove(to: SKView(frame: CGRect(x: 0, y: 0, width: 390, height: 844)))
        scene.handleMenu(["start-adventure"])
        var markers = Set<String>()
        for area in LevelCatalog.areas.indices {
            scene.showLevelPage(area: area)
            let grid = scene.childNode(withName: "//level-grid")!
            markers.formUnion(grid.children.compactMap(\.name).filter { $0.hasPrefix("level-") })
        }
        XCTAssertEqual(markers.count, LevelCatalog.levelCount)
    }

    func testAdditionalLevelsUseDistinctStartingBoards() {
        func signature(_ level: GameLevel) -> String {
            level.initialBubbles.map { "\($0.key.row):\($0.key.column):\($0.value)" }.sorted().joined(separator: ",")
        }
        let original = Set(LevelCatalog.levels.prefix(50).map(signature))
        let added = Set(LevelCatalog.levels.dropFirst(50).map(signature))
        XCTAssertEqual(added.count, LevelCatalog.levelCount - 50)
        XCTAssertTrue(original.isDisjoint(with: added))
    }

    func testExpandedCampaignMigratesOldFinaleAndPersistsLateProgress() throws {
        XCTAssertEqual(LevelCatalog.areas.count, 11)
        XCTAssertEqual(LevelCatalog.levels.last?.number, 220)
        XCTAssertEqual(LevelCatalog.maximumStars, 1100)
        let suite = "BubbleQuestCampaign-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(49, forKey: "unlockedLevel")
        defaults.set(3, forKey: "stars-49")
        defaults.set(750, forKey: "bestScore-49")
        let progress = GameProgress(defaults: defaults)
        XCTAssertEqual(progress.unlockedLevel, 50)
        XCTAssertEqual(progress.stars(49), 5)
        XCTAssertEqual(progress.bestScore(49), 750)
        progress.recordVictory(index: LevelCatalog.levelCount - 2, score: 500, stars: 2)
        progress.recordChallenge(9)
        let last = LevelCatalog.level(LevelCatalog.levelCount - 1)
        progress.save(GameCheckpoint(level: last.index, board: last.board, shots: last.shots,
                                     score: 0, current: 0, next: 1, bag: [], rainbow: 1, bomb: 1, play: QuestPlay()))
        let reopened = GameProgress(defaults: defaults)
        XCTAssertEqual(reopened.unlockedLevel, last.index)
        XCTAssertEqual(reopened.currentLevel, last.index)
        XCTAssertNotNil(reopened.checkpoint?.board)
        XCTAssertTrue(reopened.challengeWon(9))
        XCTAssertEqual(LevelCatalog.level(999).index, last.index)
    }

    func testNewCourtyardUnlockPreservesFormerFinaleSaves() throws {
        let suite = "FanFairMigration-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(1, forKey: "courtyardProgressVersion")
        defaults.set(199, forKey: "unlockedLevel")
        let rin = try XCTUnwrap(FestivalNeighbor.all.first { $0.id == "rin" })
        let unfinished = GameProgress(defaults: defaults)
        XCTAssertFalse(unfinished.neighborIsAvailable(rin))
        let finale = LevelCatalog.level(199)
        unfinished.save(GameCheckpoint(level: 199, board: finale.board, shots: finale.shots,
                                        score: 0, current: 0, next: 1, bag: [], rainbow: 1, bomb: 1, play: QuestPlay()))
        XCTAssertEqual(GameProgress(defaults: defaults).unlockedLevel, 199)
        defaults.set(2, forKey: "stars-199")
        let completed = GameProgress(defaults: defaults)
        XCTAssertEqual(completed.unlockedLevel, 200)
        XCTAssertTrue(completed.neighborIsAvailable(rin))
        XCTAssertEqual(completed.currentLevel, 199, "An unfinished replay must still resume")
        XCTAssertEqual(completed.stars(199), 2)
        XCTAssertFalse(completed.hasSouvenir(area: 10))
        defaults.removeObject(forKey: "stars-199")
        defaults.set(199, forKey: "unlockedLevel")
        defaults.set(500, forKey: "bestScore-199")
        XCTAssertEqual(GameProgress(defaults: defaults).unlockedLevel, 200)
    }

    func testEleventhCourtyardHasTwentyValidLevelsAndNoLegacySouvenir() throws {
        let suite = "FanFairContent-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(3, forKey: "stars-109")
        let progress = GameProgress(defaults: defaults)
        XCTAssertFalse(progress.hasSouvenir(area: 10))
        XCTAssertEqual(FestivalNeighbor.all.filter { $0.area == 10 }.map(\.id), ["rin"])
        let levels = LevelCatalog.levels.filter { $0.area == 10 }
        XCTAssertEqual(levels.map(\.number), Array(201...220))
        XCTAssertTrue(levels.last!.isMilestone)
        for base in levels {
            for seed in 1...4 {
                let level = base.randomized(seed: UInt64(seed))
                XCTAssertFalse(level.board.bubbles.isEmpty)
                XCTAssertTrue(level.goal.isValid(on: level.board))
                XCTAssertGreaterThan(level.shots, 0)
            }
        }
        for level in 200..<220 { progress.recordVictory(index: level, score: 100, stars: 1) }
        XCTAssertTrue(progress.hasSouvenir(area: 10))
        XCTAssertEqual(GameProgress(defaults: defaults).unlockedLevel, 219)
    }

    func testBuddyPickerConsumesTouchesAboveUnderlyingMapActivities() {
        XCTAssertEqual(FestivalMenuTargets.buddies(["friend-shiba", "open-wheel", "continue-stop", "meet-host"]), ["friend-shiba"])
        XCTAssertEqual(FestivalMenuTargets.buddies(["team-helpers", "continue-stop"]), ["team-helpers"])
        XCTAssertEqual(FestivalMenuTargets.buddies(["accessories", "level-0"]), ["accessories"])
        XCTAssertTrue(FestivalMenuTargets.buddies(["level-0"]).isEmpty)
    }

    func testLaterLevelsHaveTighterShotAllowanceAndFasterPressure() {
        let early = LevelCatalog.level(4)
        let late = LevelCatalog.level(49)
        XCTAssertLessThan(late.ceilingInterval, early.ceilingInterval)
        XCTAssertGreaterThan(late.ceilingStep, early.ceilingStep)
        let firstArea = LevelCatalog.levels.prefix(10).map { Double($0.shots) / Double($0.initialBubbles.count) }.reduce(0, +) / 10
        let finalArea = LevelCatalog.levels.suffix(10).map { Double($0.shots) / Double($0.initialBubbles.count) }.reduce(0, +) / 10
        XCTAssertLessThan(finalArea, firstArea * 0.8)
    }

    func testChallengeContinuesBeyondTheFirstFiftyLevels() {
        func averageAllowance(_ range: Range<Int>) -> Double {
            range.map { Double(LevelCatalog.level($0).shots) / Double(LevelCatalog.level($0).initialBubbles.count) }
                .reduce(0, +) / Double(range.count)
        }
        func averageGroupSize(_ range: Range<Int>) -> Double {
            var sizes: [Int] = []
            for index in range {
                let board = LevelCatalog.level(index).board
                var visited = Set<Cell>()
                for cell in board.bubbles.keys where !visited.contains(cell) {
                    let group = board.connected(from: cell, matchingColor: true)
                    visited.formUnion(group)
                    sizes.append(group.count)
                }
            }
            return Double(sizes.reduce(0, +)) / Double(sizes.count)
        }
        // Prevent a return to recolored copies with the same late-game allowances.
        XCTAssertLessThan(averageAllowance(50..<100), averageAllowance(10..<30))
        XCTAssertLessThan(averageAllowance(150..<200), averageAllowance(50..<100))
        XCTAssertLessThan(averageGroupSize(50..<100), averageGroupSize(0..<10))
        XCTAssertTrue(LevelCatalog.levels[50..<100].filter { !$0.isMilestone }.allSatisfy { Set($0.initialBubbles.values).count == 5 })
        XCTAssertTrue(LevelCatalog.levels[150..<LevelCatalog.levelCount].filter { !$0.isPrecision && !$0.isMilestone }.allSatisfy { $0.initialBubbles.keys.map(\.row).max() == 6 })
        // The same depth can have different routes, not just a new color permutation.
        let shapes = Set(LevelCatalog.levels[50..<100].map { Set($0.initialBubbles.keys) })
        XCTAssertGreaterThan(shapes.count, 5)
        XCTAssertGreaterThan(LevelCatalog.level(199).ceilingOffset(after: 8, seed: 42),
                             LevelCatalog.level(59).ceilingOffset(after: 8, seed: 42))
    }

    func testAreaMechanicsBuildFromSingleTypesToCombinations() {
        XCTAssertTrue(LevelCatalog.level(8).initialSpecials.isEmpty)
        XCTAssertEqual(Set(LevelCatalog.level(42).initialSpecials.values), [.lantern])
        XCTAssertTrue(Set(LevelCatalog.level(66).initialSpecials.values).isSuperset(of: [.lantern, .riverPearl]))
        XCTAssertEqual(Set(LevelCatalog.level(88).initialSpecials.values), [.lantern, .riverPearl, .blossomSpark])
    }

    func testEveryRuntimeImageAndAudioCueIsBundled() {
        let images = Set(LevelCatalog.levels.map(\.background) + LevelCatalog.levels.map(\.gameplayBackground) + FestivalArtwork.mapNames + FestivalArtwork.journeyNames).union([
            "festival-title-cast", "festival-title-group-logo", "festival-hosts", "festival-companion-atlas",
            "festival-companion-motion", "festival-companion-glance", "festival-new-human-motion", "festival-special-bubbles",
            "festival-neighbors", "festival-neighbors-extra", "festival-operator-rig",
            "festival-logo", "festival-bubbles", "festival-map", "festival-map-day",
            "festival-summer-map-atlas", "festival-hill-map", "festival-summer-neighbors", "festival-summer-buddy-motion"
        ])
        for name in images { XCTAssertNotNil(UIImage(named: name), "Missing image \(name)") }
        XCTAssertTrue(LevelCatalog.levels.allSatisfy(\.hasCalmGameplayArtwork), "Every campaign playfield needs its quiet painting.")
        XCTAssertEqual(FestivalArtwork.mapNames.count, LevelCatalog.areas.count)
        for name in FestivalArtwork.mapNames {
            if let image = UIImage(named: name) {
                XCTAssertEqual(image.size.width / image.size.height, 390 / 704.0, accuracy: 0.002, "Keep the painted road aligned: \(name)")
            }
        }
        for name in ["pop", "launch", "load", "bomb", "victory", "music-day", "music-evening", "armor-crack", "rescue", "big-drop", "milestone", "stick", "music-menu", "music-map", "music-water", "music-countryside", "music-challenge", "music-story", "map-chime", "map-water", "buddy-hello"] {
            XCTAssertNotNil(Bundle.main.url(forResource: name, withExtension: "wav"), "Missing audio \(name)")
        }
    }

    func testAllLevelsHaveLegalAnchoredBoardsAndSafeStartingHeight() {
        XCTAssertEqual(LevelCatalog.levels.count, 220)
        XCTAssertEqual(Set(LevelCatalog.levels.map(\.area)), Set(LevelCatalog.areas.indices))
        for level in LevelCatalog.levels {
            let board = level.board
            XCTAssertFalse(board.bubbles.isEmpty, "Level \(level.number)")
            var anchored = Set<Cell>()
            for cell in board.bubbles.keys where cell.row == 0 {
                anchored.formUnion(board.connected(from: cell, matchingColor: false))
            }
            XCTAssertEqual(anchored, Set(board.bubbles.keys), "Level \(level.number)")
            for (cell, color) in board.bubbles {
                XCTAssertTrue(BubbleBoard.valid(cell))
                XCTAssertTrue((0..<5).contains(color))
                XCTAssertGreaterThan(BubbleGeometry.point(cell).y, BubbleGeometry.lossLine)
            }
            XCTAssertGreaterThanOrEqual(level.shots, 12, "Every puzzle needs a usable allowance; route tests verify the tighter budgets.")
        }
    }

    func testAimPathReflectsInsideWallsAndLandsInFreeCell() {
        for level in LevelCatalog.levels {
            for angle in stride(from: -1.2, through: 1.2, by: 0.15) {
                let flight = BubbleGeometry.flight(angle: angle, board: level.board)
                XCTAssertTrue(flight.points.allSatisfy { $0.x >= BubbleGeometry.flightLeft && $0.x <= BubbleGeometry.flightRight })
                guard let cell = flight.landing else { XCTFail("No landing in level \(level.number)"); continue }
                XCTAssertTrue(BubbleBoard.valid(cell))
                XCTAssertNil(level.initialBubbles[cell])
                XCTAssertEqual(flight.points.last, BubbleGeometry.point(cell))
            }
        }
    }

    func testRainbowChoosesLargestAdjacentColorGroup() {
        var board = BubbleBoard(bubbles: [Cell(row: 0, column: 0): 0,
                                         Cell(row: 0, column: 1): 1,
                                         Cell(row: 0, column: 2): 1])
        let result = board.place(.rainbow, at: Cell(row: 1, column: 0))
        XCTAssertEqual(result.matched.count, 3)
        XCTAssertEqual(board.bubbles, [Cell(row: 0, column: 0): 0])
    }

    func testBombClearsNearbyBubblesAndDropsDisconnectedTail() {
        var board = BubbleBoard(bubbles: [Cell(row: 0, column: 0): 0,
                                         Cell(row: 1, column: 0): 1,
                                         Cell(row: 2, column: 0): 2,
                                         Cell(row: 3, column: 0): 3,
                                         Cell(row: 4, column: 0): 4])
        let result = board.place(.bomb, at: Cell(row: 0, column: 1))
        XCTAssertFalse(result.matched.isEmpty)
        XCTAssertFalse(result.dropped.isEmpty)
        XCTAssertTrue(board.bubbles.isEmpty)
    }

    func testProgressKeepsBestResultsAndUnlocksFriendsAndHosts() {
        let suite = "BubbleQuestTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let progress = GameProgress(defaults: defaults)
        XCTAssertEqual(progress.unlockedLevel, 0)
        XCTAssertFalse(progress.hostIsAvailable(FestivalHost.all[1]))
        for index in 0..<20 { progress.recordVictory(index: index, score: 200, stars: 5) }
        progress.recordVictory(index: 0, score: 100, stars: 1)
        XCTAssertEqual(progress.totalStars, 100)
        XCTAssertEqual(progress.bestScore(0), 200)
        XCTAssertEqual(progress.unlockedLevel, 20)
        XCTAssertTrue(progress.unlocked(Companion.all[1]))
        XCTAssertTrue(progress.hostIsAvailable(FestivalHost.all[1]))
        progress.markMet(FestivalHost.all[1])
        XCTAssertTrue(GameProgress(defaults: defaults).hasMet(FestivalHost.all[1]))
        progress.select(Companion.all[1])
        XCTAssertEqual(progress.selected(.animal).id, "white-shiba")
        progress.select(Companion.all[3])
        XCTAssertEqual(progress.selected(.animal).id, "white-shiba")
        progress.recordVictory(index: 49, score: 100, stars: 2)
        XCTAssertEqual(progress.unlockedLevel, 50)
    }

    func testMusicFollowsMenusSceneryAndChallengeMode() {
        for menu in ["profile-management", "delete-confirm"] {
            XCTAssertEqual(FestivalAudio.track(menu: menu, area: 0, challenge: true), "music-menu")
        }
        XCTAssertEqual(FestivalAudio.track(menu: "accessories", area: 0, challenge: true), "music-map")
        XCTAssertEqual(FestivalAudio.track(menu: "title", area: 7, challenge: false), "music-menu")
        XCTAssertEqual(FestivalAudio.track(menu: "levels", area: 7, challenge: false), "music-map")
        XCTAssertEqual(FestivalAudio.track(menu: "host", area: 0, challenge: false), "music-story")
        XCTAssertEqual(FestivalAudio.track(menu: "game", area: 0, challenge: true), "music-challenge")
        XCTAssertEqual(FestivalAudio.track(menu: "game", area: 0, challenge: false), "music-day")
        XCTAssertEqual(FestivalAudio.track(menu: "game", area: 3, challenge: false), "music-evening")
        XCTAssertEqual(FestivalAudio.track(menu: "game", area: 7, challenge: false), "music-water")
        XCTAssertEqual(FestivalAudio.track(menu: "game", area: 6, challenge: false), "music-countryside")
    }

    func testSettingsMigrationAndPersistence() {
        let suite = "BubbleQuestSettings-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(true, forKey: "muted")
        let progress = GameProgress(defaults: defaults)
        XCTAssertFalse(progress.enabled(.music))
        XCTAssertFalse(progress.enabled(.effects))
        XCTAssertTrue(progress.enabled(.guide))
        progress.toggle(.music)
        XCTAssertTrue(GameProgress(defaults: defaults).enabled(.music))
    }

    func testStarThresholdsAndInvalidShots() {
        let level = LevelCatalog.level(0)
        XCTAssertEqual(level.stars(shotsRemaining: level.shots), 5)
        XCTAssertEqual(level.stars(shotsRemaining: level.shots / 4), 3)
        XCTAssertEqual(level.stars(shotsRemaining: 0), 1)
        var board = level.board
        let original = board.bubbles
        _ = board.place(.color(7), at: Cell(row: 9, column: 0))
        _ = board.place(.bomb, at: Cell(row: -1, column: 0))
        XCTAssertEqual(board.bubbles, original)
    }
}
