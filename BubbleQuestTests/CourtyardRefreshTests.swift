import XCTest
import SpriteKit
@testable import BubbleQuest

final class CourtyardRefreshTests: XCTestCase {
    func testAnimalsAreNotPresentedAsQuestGivers() {
        for quest in FestivalQuest.all {
            let words = [quest.title, quest.invitation, quest.thanks, quest.objectiveSummary] + quest.steps +
                (0..<quest.steps.count).map { quest.conversation(step: $0) }
            XCTAssertTrue(words.allSatisfy { !$0.lowercased().contains("shiba") })
        }
        XCTAssertTrue(FestivalNeighbor.all.allSatisfy { !$0.introduction.lowercased().contains("shiba") })
    }

    func testGeneratedAttemptsAreSeededAnchoredAndStayWithinDifficultyBand() {
        for base in LevelCatalog.levels {
            for seed in 1...8 {
                let generated = base.randomized(seed: UInt64(seed))
                XCTAssertEqual(generated.initialBubbles, base.randomized(seed: UInt64(seed)).initialBubbles)
                XCTAssertEqual(generated.shots, base.shots)
                XCTAssertEqual(generated.ceilingInterval, base.ceilingInterval)
                XCTAssertEqual(generated.initialBubbles.count, base.initialBubbles.count)
                XCTAssertEqual(Set(generated.initialBubbles.values), Set(base.initialBubbles.values))
                let board = generated.board
                let anchored = board.bubbles.keys.filter { $0.row == 0 }.reduce(into: Set<Cell>()) { $0.formUnion(board.connected(from: $1, matchingColor: false)) }
                XCTAssertEqual(anchored, Set(board.bubbles.keys), "Floating bubble in level \(base.number), seed \(seed)")
                XCTAssertTrue(generated.goal.isValid(on: board))
                if FestivalEvent.forLevel(base.index) == nil {
                    XCTAssertTrue(generated.goal.remaining.isDisjoint(with: generated.initialSpecials.keys), "Hidden special in level \(base.number), seed \(seed)")
                }
            }
        }
    }

    func testRenReplaysTrimOldPaletteHistoryAndRestoreTheSameBoard() {
        let suite = "PinwheelHistory-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let progress = GameProgress(defaults: defaults)
        let key = "layoutHistory-34"
        defaults.set(Array(repeating: "old", count: 500), forKey: key)
        var seen = Set<String>()
        for _ in 0..<40 {
            let attempt = progress.freshLayout(for: 34)
            let history = defaults.stringArray(forKey: key) ?? []
            XCTAssertLessThanOrEqual(history.count, 12)
            if let mark = history.last { seen.insert(mark) }
            XCTAssertEqual(attempt.level.initialBubbles, LevelCatalog.level(34).randomized(seed: attempt.seed).initialBubbles)
        }
        XCTAssertGreaterThan(seen.count, 12)
    }

    func testFreshAttemptsDoNotRepeatRecentBoardsAndOldUnlocksSurvive() throws {
        let suite = "FreshCourtyard-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        for level in 0..<35 { defaults.set(1, forKey: "stars-\(level)") }
        let progress = GameProgress(defaults: defaults)
        let emi = try XCTUnwrap(Companion.all.first { $0.id == "emi" })
        XCTAssertTrue(progress.unlocked(emi), "Previously earned characters stay unlocked")
        var recent: [[Cell: Int]] = []
        for _ in 0..<20 {
            let fresh = progress.freshLayout(for: 0)
            XCTAssertFalse(recent.contains { $0 == fresh.level.initialBubbles })
            recent.append(fresh.level.initialBubbles)
        }
        let freshDefaults = UserDefaults(suiteName: suite + "-new")!
        defer { freshDefaults.removePersistentDomain(forName: suite + "-new") }
        let newPlayer = GameProgress(defaults: freshDefaults)
        for level in 0..<19 { newPlayer.recordVictory(index: level, score: 100, stars: 1) }
        XCTAssertTrue(Companion.all.filter { $0.unlockAfter > 0 }.allSatisfy { !newPlayer.unlocked($0) })
        newPlayer.recordVictory(index: 19, score: 100, stars: 1)
        XCTAssertTrue(newPlayer.unlocked(Companion.all.first { $0.id == "haru" }!))
    }

    @MainActor
    func testStartMenuOpensLevelGridAndPreservesAnAttempt() throws {
        let suite = "JourneyMenus-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(suite)
        defer { defaults.removePersistentDomain(forName: suite); try? FileManager.default.removeItem(at: directory) }
        let profiles = GameProfiles(registry: defaults, directory: directory, namespace: suite)
        profiles.makeProgress().tutorialSeen = true
        let scene = FestivalScene(size: CGSize(width: 390, height: 844), profiles: profiles)
        scene.didMove(to: SKView(frame: CGRect(x: 0, y: 0, width: 390, height: 844)))
        XCTAssertNotNil(scene.childNode(withName: "//start-continue"))
        scene.handleMenu(["all-levels"])
        XCTAssertNotNil(scene.childNode(withName: "//level-grid"))
        XCTAssertNil(scene.childNode(withName: "//area-next"))
        XCTAssertNil(scene.childNode(withName: "//courtyard-resident"))
        scene.handleMenu(["level-0"]); scene.handleMenu(["briefing-play"])
        let before = try XCTUnwrap(profiles.makeProgress().checkpoint)
        scene.handleMenu(["home"]); scene.openCurrentPuzzleFromWelcome(); scene.handleMenu(["briefing-play"])
        let after = try XCTUnwrap(profiles.makeProgress().checkpoint)
        XCTAssertEqual(after.layoutSeed, before.layoutSeed)
        XCTAssertEqual(after.board?.bubbles, before.board?.bubbles)
        XCTAssertEqual(after.shots, before.shots)
    }
    @MainActor
    func testGridKeepsFooterClearOfLevels() throws {
        let suite = "JourneySpacing-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(suite)
        defer { defaults.removePersistentDomain(forName: suite); try? FileManager.default.removeItem(at: directory) }
        let profiles = GameProfiles(registry: defaults, directory: directory, namespace: suite)
        profiles.makeProgress().recordVictory(index: 19, score: 100, stars: 1)
        let scene = FestivalScene(size: CGSize(width: 390, height: 844), profiles: profiles)
        let view = SKView(frame: CGRect(x: 0, y: 0, width: 320, height: 568))
        view.presentScene(scene); defer { view.presentScene(nil) }
        func tap(_ name: String) throws {
            let button = try XCTUnwrap(scene.childNode(withName: "//" + name))
            let hits = scene.interactionNames(at: button.convert(.zero, to: scene))
            XCTAssertTrue(hits.contains(name))
            scene.handleMenu(hits)
        }
        try tap("all-levels")
        try tap("area-prev")
        try tap("nav-festival")
        XCTAssertNotNil(scene.childNode(withName: "//festival-hub"))
        try tap("nav-collection")
        try tap("all-levels")
        let grid = try XCTUnwrap(scene.childNode(withName: "//level-grid"))
        XCTAssertNotNil(grid.childNode(withName: "level-0"), "Keep the browsed area across tabs")
        XCTAssertNil(grid.childNode(withName: "area-festival"))
        let replay = try XCTUnwrap(grid.childNode(withName: "replay-open"))
        let panel = try XCTUnwrap((grid as? SKShapeNode)?.path)
        XCTAssertTrue(panel.boundingBox.contains(replay.frame))
        let tiles = grid.children.filter { $0.name == "locked" || $0.name?.hasPrefix("level-") == true }
        XCTAssertEqual(tiles.count, 20)
        for tile in tiles { XCTAssertLessThan(replay.frame.maxY, tile.frame.minY) }
        let tabs = try ["nav-play", "all-levels", "nav-festival", "nav-collection"].map {
            try XCTUnwrap(scene.childNode(withName: "//" + $0))
        }
        for tab in tabs { XCTAssertLessThan(tab.frame.maxY, grid.frame.minY) }
        for (left, right) in zip(tabs, tabs.dropFirst()) { XCTAssertLessThan(left.frame.maxX, right.frame.minX) }
        try tap("all-levels")
        XCTAssertTrue(scene.childNode(withName: "//level-grid") === grid)
        try tap("nav-play")
        XCTAssertNotNil(scene.childNode(withName: "//start-continue"))
    }

}
