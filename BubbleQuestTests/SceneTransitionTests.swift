import XCTest
import SpriteKit
import UIKit
@testable import BubbleQuest

final class SceneTransitionTests: XCTestCase {
    @MainActor
    private func withScene(configure: (GameProgress) -> Void = { _ in }, _ check: (FestivalScene, GameProfiles) throws -> Void) throws {
        let suite = "SceneTransitions-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(suite)
        let profiles = GameProfiles(registry: defaults, directory: directory, namespace: suite)
        profiles.makeProgress().tutorialSeen = true
        configure(profiles.makeProgress())
        defer {
            for player in profiles.players where player.id != "original" {
                profiles.defaults(for: player).removePersistentDomain(forName: "\(suite).\(player.id)")
            }
            defaults.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: directory)
        }
        let scene = FestivalScene(size: CGSize(width: 390, height: 844), profiles: profiles)
        let view = SKView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        view.presentScene(scene)
        defer { view.presentScene(nil) }
        scene.openCurrentPuzzleFromWelcome(); scene.handleMenu(["briefing-play"])
        try check(scene, profiles)
    }

    @MainActor
    func testHoldExplainsWithoutArmingAndSlideOffCancels() throws {
        try withScene { scene, profiles in
            let bomb = try XCTUnwrap(scene.childNode(withName: "//bomb"))
            let rainbow = try XCTUnwrap(scene.childNode(withName: "//rainbow"))
            let before = try XCTUnwrap(profiles.makeProgress().checkpoint)
            scene.endBoosterPress("bomb", duration: 0.09, inside: false)
            XCTAssertFalse(bomb.accessibilityTraits.contains(.selected))
            scene.endBoosterPress("bomb", duration: FestivalMotion.helpDelay, inside: true)
            let tip = try XCTUnwrap(scene.childNode(withName: "//control-tip"))
            XCTAssertTrue(tip.accessibilityLabel?.contains("Bomb") == true)
            XCTAssertFalse(bomb.accessibilityTraits.contains(.selected))
            scene.endBoosterPress("bomb", duration: 0.11, inside: true)
            XCTAssertNil(tip.parent)
            XCTAssertTrue(bomb.accessibilityTraits.contains(.selected))
            scene.endBoosterPress("rainbow", duration: 1, inside: true)
            XCTAssertFalse(rainbow.accessibilityTraits.contains(.selected))
            XCTAssertTrue(bomb.accessibilityTraits.contains(.selected))
            scene.showGameMenu()
            let after = try XCTUnwrap(profiles.makeProgress().checkpoint)
            XCTAssertEqual(after.shots, before.shots)
            XCTAssertEqual(after.bomb, before.bomb)
            XCTAssertEqual(after.rainbow, before.rainbow)
        }
    }

    @MainActor
    func testQuietModeSeatsSwapAndPausingPreservesBothColors() throws {
        try withScene { scene, profiles in
            let before = try XCTUnwrap(profiles.makeProgress().checkpoint)
            scene.updateMotionPreference(quiet: false)
            scene.selectShotControl("swap-bubble")
            let queued = try XCTUnwrap(scene.childNode(withName: "//swap-bubble"))
            let game = try XCTUnwrap(queued.parent)
            scene.updateMotionPreference(quiet: true)
            XCTAssertTrue(try XCTUnwrap(game.childNode(withName: "ambient")).isHidden)
            XCTAssertFalse(game.children.contains { $0.action(forKey: "bubble-swap") != nil })
            XCTAssertEqual(queued.position, FestivalMotion.queuePosition)
            XCTAssertTrue(queued.isAccessibilityElement)
            XCTAssertFalse(try XCTUnwrap(queued.childNode(withName: "swap-icon")).isHidden)
            scene.showGameMenu()
            let after = try XCTUnwrap(profiles.makeProgress().checkpoint)
            XCTAssertEqual(after.currentColor, before.nextColor)
            XCTAssertEqual(after.nextColor, before.currentColor)
            XCTAssertEqual(after.shots, before.shots)
            XCTAssertEqual(after.board?.bubbles, before.board?.bubbles)
        }
    }

    @MainActor
    func testLowBoardMarksOnlyTheBottomRowAndShowsLastShotOnRestore() throws {
        try withScene(configure: { progress in
            var board = BubbleBoard()
            for row in 0...8 { board.bubbles[Cell(row: row, column: 3)] = row % 2 }
            progress.save(GameCheckpoint(level: 0, board: board, shots: 1, score: 0, current: 0, next: 1,
                                         bag: [], rainbow: 1, bomb: 1, play: QuestPlay(), shotsFired: 5))
        }) { scene, _ in
            let caption = try XCTUnwrap(scene.childNode(withName: "//shots-caption") as? SKLabelNode)
            XCTAssertEqual(caption.text, "LAST SHOT")
            var marked: [CGPoint] = []
            scene.enumerateChildNodes(withName: "//danger-glow") { node, _ in
                if let parent = node.parent { marked.append(parent.position) }
            }
            XCTAssertEqual(marked.count, 1)
            let point = BubbleGeometry.point(Cell(row: 8, column: 3))
            XCTAssertEqual(try XCTUnwrap(marked.first).y, point.y, accuracy: 0.01)
        }
    }

    @MainActor
    func testOpeningMenuCommitsFlightOnceAndResumeKeepsIt() throws {
        try withScene { scene, profiles in
            let before = try XCTUnwrap(profiles.makeProgress().checkpoint)
            scene.launchShot(angle: 0)
            XCTAssertNotNil(scene.childNode(withName: "//flying-bubble"))
            scene.showGameMenu()
            let saved = try XCTUnwrap(profiles.makeProgress().checkpoint)
            XCTAssertEqual(saved.shots, before.shots - 1)
            XCTAssertEqual(saved.shotsFired, 1)
            XCTAssertNil(scene.childNode(withName: "//flying-bubble"))
            scene.handleMenu(["home"])
            scene.openCurrentPuzzleFromWelcome(); scene.handleMenu(["briefing-play"])
            let resumed = try XCTUnwrap(profiles.makeProgress().checkpoint)
            XCTAssertEqual(resumed.shots, saved.shots)
            XCTAssertEqual(resumed.shotsFired, saved.shotsFired)
            XCTAssertEqual(resumed.board?.bubbles, saved.board?.bubbles)
        }
    }

    @MainActor
    func testBackgroundingCommitsFlightWithoutChargingTwice() throws {
        try withScene { scene, profiles in
            let before = try XCTUnwrap(profiles.makeProgress().checkpoint)
            scene.launchShot(angle: 0)
            scene.setActive(false)
            scene.setActive(true)
            scene.setActive(false)
            scene.setActive(true)
            let saved = try XCTUnwrap(profiles.makeProgress().checkpoint)
            XCTAssertEqual(saved.shots, before.shots - 1)
            XCTAssertEqual(saved.shotsFired, 1)
            XCTAssertNil(scene.childNode(withName: "//flying-bubble"))
        }
    }

    @MainActor
    func testHomeConstructionTimeWithoutPreparingPuzzle() {
        let suite = "HomeTiming-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(suite)
        defer { defaults.removePersistentDomain(forName: suite); try? FileManager.default.removeItem(at: directory) }
        let profiles = GameProfiles(registry: defaults, directory: directory, namespace: suite)
        let view = SKView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        measure {
            autoreleasepool {
                let scene = FestivalScene(size: view.bounds.size, profiles: profiles)
                scene.didMove(to: view)
                XCTAssertNotNil(scene.childNode(withName: "//start-continue"))
                XCTAssertNil(scene.childNode(withName: "//swap-bubble"))
            }
        }
    }

    @MainActor
    private func assertFreshPlayerNavigation(_ scene: FestivalScene, profiles: GameProfiles) throws {
        XCTAssertFalse(profiles.makeProgress().tutorialSeen)
        XCTAssertNotNil(scene.childNode(withName: "//start-continue"))
        XCTAssertNotNil(scene.childNode(withName: "//settings"))
        XCTAssertNil(scene.childNode(withName: "//map-route"))
        XCTAssertNil(scene.childNode(withName: "//players"))
        scene.handleMenu(["all-levels"])
        let grid = try XCTUnwrap(scene.childNode(withName: "//level-grid"))
        XCTAssertNotNil(grid.childNode(withName: "level-0"))
        XCTAssertEqual(grid.children.filter { $0.name == "locked" }.count, 19)
        XCTAssertNil(scene.childNode(withName: "//map-route"))
        scene.handleMenu(["home"])
        scene.handleMenu(["all-levels"]); scene.handleMenu(["nav-festival"])
        XCTAssertNotNil(scene.childNode(withName: "//festival-hub"))
        XCTAssertEqual(scene.childNode(withName: "//daily-open")?.position, CGPoint(x: 195, y: 271))
        XCTAssertNil(scene.childNode(withName: "//map-extras"))
        scene.handleMenu(["nav-play"])
        XCTAssertNil(scene.childNode(withName: "//title-levels"))
        XCTAssertNil(scene.childNode(withName: "//title-visit"))
        XCTAssertNotNil(scene.childNode(withName: "//start-continue"))
        XCTAssertNil(profiles.makeProgress().checkpoint)
        XCTAssertFalse(profiles.makeProgress().tutorialSeen)
    }

    @MainActor
    func testProfileErasureRequiresConfirmationAndCannotRestoreOldBoard() throws {
        try withScene(configure: { $0.recordVictory(index: 0, score: 200, stars: 1) }) { scene, profiles in
            scene.showGameMenu()
            scene.handleMenu(["home"])
            scene.handleMenu(["profile-picker"])
            scene.handleMenu(["manage-profile"])
            scene.handleMenu(["delete-profile"])
            scene.handleMenu(["erase-back"])
            XCTAssertNotNil(profiles.makeProgress().checkpoint)
            XCTAssertNil(scene.childNode(withName: "//reset-progress"))
            scene.handleMenu(["delete-profile"])
            var lines = [String]()
            scene.enumerateChildNodes(withName: "//*") { node, _ in
                if let text = (node as? SKLabelNode)?.text { lines.append(text) }
            }
            XCTAssertTrue(lines.contains(profiles.active.name))
            XCTAssertTrue(lines.contains("1 level cleared · 1 star"))
            scene.handleMenu(["confirm-erase-wrong-profile"])
            XCTAssertNotNil(profiles.makeProgress().checkpoint)
            scene.handleMenu(["confirm-erase-original"])
            XCTAssertNotEqual(profiles.active.id, "original")
            try assertFreshPlayerNavigation(scene, profiles: profiles)
        }
    }

    @MainActor
    func testCreatingAnotherPlayerKeepsTheOutgoingPuzzleInItsOwnSave() throws {
        try withScene { scene, profiles in
            scene.launchShot(angle: 0)
            scene.showGameMenu()
            let original = try XCTUnwrap(profiles.makeProgress().checkpoint)
            scene.handleMenu(["home"])
            scene.handleMenu(["profile-picker"])
            scene.requestPlayerName = { _, completion in completion("Guest") }
            scene.handleMenu(["player-create"])
            XCTAssertEqual(profiles.active.name, "Guest")
            try assertFreshPlayerNavigation(scene, profiles: profiles)
            XCTAssertNotNil(scene.childNode(withName: "//start-continue"))
            XCTAssertNil(scene.childNode(withName: "//map-route"))
            scene.openCurrentPuzzleFromWelcome()
            scene.handleMenu(["briefing-back"])
            XCTAssertNotNil(scene.childNode(withName: "//level-grid"))
            scene.openCurrentPuzzleFromWelcome()
            XCTAssertNotNil(scene.childNode(withName: "//level-briefing-card"))
            XCTAssertNil(profiles.makeProgress().checkpoint, "Creating a name does not start an attempt before Play")
            scene.handleMenu(["briefing-play"])
            XCTAssertEqual(profiles.makeProgress().checkpoint?.shotsFired, 0)
            XCTAssertNil(scene.childNode(withName: "//board-veil"))
            scene.handleMenu(["home"])
            scene.handleMenu(["profile-picker"])
            scene.handleMenu(["player-original"])
            XCTAssertNotNil(scene.childNode(withName: "//start-continue"))
            scene.openCurrentPuzzleFromWelcome(); scene.handleMenu(["briefing-play"])
            XCTAssertEqual(profiles.active.id, "original")
            XCTAssertEqual(profiles.makeProgress().checkpoint?.shotsFired, 1)
            XCTAssertEqual(profiles.makeProgress().checkpoint?.board?.bubbles, original.board?.bubbles)
        }
    }

    @MainActor
    func testProfileChipShortensLongNamesAndPlayerCardsShowSavedPuzzle() throws {
        try withScene { scene, profiles in
            XCTAssertTrue(profiles.renameActive(String(repeating: "W", count: 24)))
            profiles.makeProgress().recordVictory(index: 49, score: 100, stars: 1)
            scene.handleMenu(["home"])
            let welcome = try XCTUnwrap(scene.childNode(withName: "//welcome-player") as? SKLabelNode)
            XCTAssertTrue(welcome.text?.hasSuffix("…") == true)
            let profile = try XCTUnwrap(welcome.parent as? SKShapeNode)
            let chevron = try XCTUnwrap(profile.children.compactMap { $0 as? SKSpriteNode }.last)
            XCTAssertLessThan(welcome.frame.maxX, chevron.frame.minX)
            XCTAssertTrue(try XCTUnwrap(profile.path).boundingBox.contains(welcome.frame))
            XCTAssertTrue(profile.accessibilityLabel?.contains(profiles.active.name) == true)
            let shortcut = scene.interactionNames(at: welcome.convert(.zero, to: scene))
            XCTAssertTrue(shortcut.contains("profile-picker"))
            XCTAssertFalse(shortcut.contains("start-continue"))
            scene.handleMenu(shortcut)
            let overlay = try XCTUnwrap(scene.children.last)
            let labels = overlay.children.compactMap { ($0 as? SKLabelNode)?.text }
            XCTAssertTrue(labels.contains("Level 1 • Saved on this device"))
            let card = try XCTUnwrap(overlay.childNode(withName: "player-original"))
            let title = try XCTUnwrap(card.children.first as? SKLabelNode)
            let font = UIFont(name: title.fontName!, size: title.fontSize)!
            XCTAssertLessThanOrEqual((title.text! as NSString).size(withAttributes: [.font: font]).width, 272.01)
        }
    }

    @MainActor
    func testAreasWithoutNeighborsDoNotOfferEmptyScreens() throws {
        try withScene { scene, _ in
            scene.handleMenu(["start-adventure"])
            for _ in 0..<20 { scene.handleMenu(["area-prev"]) }
            for area in LevelCatalog.areas.indices {
                let overlay = try XCTUnwrap(scene.children.last)
                XCTAssertNil(overlay.childNode(withName: "neighbors"))
                scene.handleMenu(["area-next"])
            }
        }
    }
    @MainActor
    func testChallengeVictoryDoesNotChangeCampaignOrSideQuestProgress() throws {
        try withScene { scene, profiles in
            let progress = profiles.makeProgress()
            for index in 0..<20 { progress.recordVictory(index: index, score: 100, stars: 1) }
            let quest = FestivalQuest.all[0]
            progress.adventure.accept(quest, unlockedLevel: progress.unlockedLevel)
            let board = BubbleBoard(bubbles: [Cell(row: 0, column: 3): 0, Cell(row: 0, column: 4): 0])
            // Go through the same restore route as reopening an unfinished challenge.
            scene.handleMenu(["home"])
            progress.save(GameCheckpoint(level: 0, board: board, shots: 20, score: 0, current: 0, next: 0,
                                         bag: [0], rainbow: 0, bomb: 0, play: QuestPlay(collected: [quest.id]), challenge: true))
            scene.openCurrentPuzzleFromWelcome(); scene.handleMenu(["briefing-play"])
            scene.launchShot(angle: 0)
            scene.setActive(false); scene.setActive(true)
            let restored = profiles.makeProgress()
            XCTAssertTrue(restored.challengeWon(0))
            XCTAssertEqual((scene.childNode(withName: "//result-detail") as? SKLabelNode)?.text, "Challenge ribbon earned!")
            XCTAssertEqual(restored.stars(0), 1)
            XCTAssertEqual(restored.bestScore(0), 100)
            XCTAssertEqual(restored.adventure.count(quest), 0)
            XCTAssertEqual(restored.completedCount, 20)
        }
    }

    @MainActor
    func testNestedMapControlsKeepCompactTouchTargets() throws {
        try withScene { scene, profiles in
            for index in 0..<6 { profiles.makeProgress().recordVictory(index: index, score: 100, stars: 1) }
            scene.handleMenu(["start-adventure"])
            // A 320pt display scales the 844pt scene to about 67 percent.
            let compact = try XCTUnwrap(scene.view)
            compact.frame = CGRect(x: 0, y: 0, width: 320, height: 568)
            for name in ["nav-play", "all-levels", "nav-festival", "nav-collection"] {
                let control = try XCTUnwrap(scene.childNode(withName: "//" + name))
                let edge = control.convert(CGPoint(x: 0, y: 27), to: scene)
                XCTAssertTrue(scene.interactionNames(at: edge).contains(name), "Expanded nested target: \(name)")
            }
            scene.handleMenu(["nav-festival"])
            scene.handleMenu(["nav-collection"])
            for name in ["friends", "album-open"] {
                let control = try XCTUnwrap(scene.childNode(withName: "//" + name))
                let edge = control.convert(CGPoint(x: 0, y: -27), to: scene)
                XCTAssertTrue(scene.interactionNames(at: edge).contains(name))
            }
            scene.handleMenu(["friends"])
            XCTAssertNil(scene.childNode(withName: "//level-6"))
        }
    }

    @MainActor
    func testReplayPagesKeepTheirPlaceAcrossAreasAndWhenBackingOut() throws {
        try withScene { scene, profiles in
            for level in 0..<22 { profiles.makeProgress().recordVictory(index: level, score: 100, stars: 1) }
            scene.showLevelPage(area: 0)
            func tap(_ name: String) throws {
                let button = try XCTUnwrap(scene.childNode(withName: "//" + name))
                let names = scene.interactionNames(at: button.convert(.zero, to: scene))
                XCTAssertTrue(names.contains(name))
                scene.handleMenu(names)
            }
            try tap("replay-open")
            XCTAssertNotNil(scene.childNode(withName: "//open-challenge"))
            try tap("open-challenge")
            try tap("challenge-back")
            XCTAssertNil(scene.childNode(withName: "//album-prev"))
            XCTAssertNotNil(scene.childNode(withName: "//level-9"))
            XCTAssertNil(scene.childNode(withName: "//level-10"))
            try tap("album-next")
            try tap("level-10")
            try tap("briefing-back")
            XCTAssertNotNil(scene.childNode(withName: "//level-19"))
            try tap("album-next")
            XCTAssertNotNil(scene.childNode(withName: "//level-20"))
            XCTAssertNil(scene.childNode(withName: "//level-22"))
            XCTAssertNil(scene.childNode(withName: "//open-challenge"))
            XCTAssertNil(scene.childNode(withName: "//album-next"))
            try tap("album-prev")
            XCTAssertNotNil(scene.childNode(withName: "//level-10"))
        }
    }

    @MainActor
    func testPausedHandoffStaysLockedUntilTheOriginalBubbleLands() throws {
        try withScene { scene, profiles in
            scene.launchShot(angle: 0)
            scene.showGameMenu() // Commits the in-flight shot and pauses the handoff.
            let queued = try XCTUnwrap(scene.childNode(withName: "//swap-bubble"))
            let game = try XCTUnwrap(queued.parent)
            let handoff = try XCTUnwrap(game.children.first { $0.action(forKey: "buddy-toss") != nil })
            XCTAssertTrue(game.isPaused)
            XCTAssertFalse(queued.isAccessibilityElement)
            if !FestivalStyle.quiet {
                XCTAssertEqual(handoff.position, FestivalMotion.queuePosition)
                XCTAssertEqual(handoff.xScale, FestivalMotion.queueScale, accuracy: 0.001)
                XCTAssertEqual(queued.alpha, 0)
            }
            scene.handleMenu(["game-resume"])
            XCTAssertFalse(game.isPaused)
            scene.selectShotControl("swap-bubble")
            scene.launchShot(angle: 0)
            XCTAssertTrue(queued === game.childNode(withName: "swap-bubble"))
            XCTAssertNotNil(handoff.action(forKey: "buddy-toss"))
            XCTAssertNil(game.childNode(withName: "flying-bubble"))
            XCTAssertEqual(profiles.makeProgress().checkpoint?.shotsFired, 1)
        }
    }

    @MainActor
    func testQuietModeCompletesPausedTossWithoutChangingTheSavedShot() throws {
        try withScene { scene, profiles in
            scene.launchShot(angle: 0)
            scene.showGameMenu()
            let saved = try XCTUnwrap(profiles.makeProgress().checkpoint)
            let queued = try XCTUnwrap(scene.childNode(withName: "//swap-bubble"))
            let game = try XCTUnwrap(queued.parent)
            let bubble = try XCTUnwrap(game.children.first { $0.action(forKey: "buddy-toss") != nil })
            let cannon = try XCTUnwrap(game.childNode(withName: "cannon"))
            scene.updateMotionPreference(quiet: false)
            scene.updateMotionPreference(quiet: true)
            XCTAssertTrue(game.isPaused)
            XCTAssertNil(bubble.action(forKey: "buddy-toss"))
            XCTAssertNil(cannon.action(forKey: "cannon-recoil"))
            XCTAssertEqual(bubble.position, CGPoint(x: 195, y: 176))
            XCTAssertEqual(cannon.position, bubble.position)
            XCTAssertEqual(bubble.xScale, 1)
            XCTAssertEqual(queued.alpha, 1)
            XCTAssertTrue(queued.isAccessibilityElement)
            scene.handleMenu(["game-resume"])
            scene.showGameMenu()
            let after = try XCTUnwrap(profiles.makeProgress().checkpoint)
            XCTAssertEqual(after.currentColor, saved.currentColor)
            XCTAssertEqual(after.nextColor, saved.nextColor)
            XCTAssertEqual(after.shots, saved.shots)
            XCTAssertEqual(after.shotsFired, 1)
            scene.handleMenu(["game-resume"])
            scene.launchShot(angle: 0)
            XCTAssertTrue(scene.childNode(withName: "//flying-bubble") === bubble)
        }
    }

    @MainActor
    func testRefreshingIdleMotionRestoresHelperAfterInterruptedGlance() throws {
        try withScene { scene, _ in
            let helper = try XCTUnwrap(scene.childNode(withName: "//companion-0") as? SKSpriteNode)
            let original = try XCTUnwrap(helper.texture)
            helper.texture = SKTexture(imageNamed: "festival-bubbles")
            scene.updateCompanionMotion(quiet: false)
            XCTAssertTrue(helper.texture === original)
            XCTAssertNotNil(helper.action(forKey: "idle-expression"))
        }
    }

    @MainActor
    func testHandwheelCanTrailTheBarrelAndFreezeDuringPause() throws {
        try withScene { scene, _ in
            let wheel = try XCTUnwrap(scene.childNode(withName: "//handwheel"))
            let barrel = try XCTUnwrap(scene.childNode(withName: "//cannon"))
            scene.update(1)
            scene.updateAim(CGPoint(x: 335, y: 380))
            let target = barrel.zRotation * 2.5
            XCTAssertLessThan(target, 0)
            scene.update(1 + 1.0 / 60)
            let partial = wheel.zRotation
            XCTAssertLessThan(partial, 0)
            if !FestivalStyle.quiet { XCTAssertGreaterThan(partial, target) }
            scene.showGameMenu()
            scene.update(2)
            XCTAssertEqual(wheel.zRotation, partial)
            scene.handleMenu(["game-resume"])
            for tick in 1...60 { scene.update(2 + Double(tick) / 60) }
            XCTAssertEqual(wheel.zRotation, target, accuracy: 0.001)
            XCTAssertEqual(barrel.zRotation * 2.5, target, accuracy: 0.001)
        }
    }

    @MainActor
    func testRepeatedSpinTapsSpendOnlyOneCredit() throws {
        try withScene(configure: { $0.adventure.synchronize(completedLevels: 10) }) { scene, profiles in
            scene.showGameMenu(); scene.handleMenu(["game-map"]); scene.handleMenu(["nav-festival"])
            scene.handleMenu(["open-wheel"])
            let wheel = try XCTUnwrap(scene.childNode(withName: "//prize-wheel"))
            scene.handleMenu(["wheel-spin"])
            scene.handleMenu(["wheel-spin"])
            XCTAssertTrue(wheel.hasActions())
            XCTAssertEqual(profiles.makeProgress().adventure.availableSpins, 1)
            if !FestivalStyle.quiet { XCTAssertEqual(scene.view?.preferredFramesPerSecond, 60) }
        }
    }

    @MainActor
    func testQuietModeShowsAlreadyDrawnPrizeOnlyOnce() throws {
        try withScene(configure: { $0.adventure.synchronize(completedLevels: 10) }) { scene, profiles in
            scene.showGameMenu(); scene.handleMenu(["game-map"]); scene.handleMenu(["nav-festival"])
            scene.handleMenu(["open-wheel"])
            let wheel = try XCTUnwrap(scene.childNode(withName: "//prize-wheel"))
            scene.updateMotionPreference(quiet: false)
            scene.handleMenu(["wheel-spin"])
            let awarded = try XCTUnwrap(profiles.makeProgress().adventure.lastPrize)
            XCTAssertNotNil(wheel.action(forKey: "prize-spin"))
            scene.updateMotionPreference(quiet: true)
            XCTAssertNil(wheel.action(forKey: "prize-spin"))
            let receipt = try XCTUnwrap(scene.childNode(withName: "//wheel-reward-quantity") as? SKLabelNode)
            XCTAssertEqual(receipt.text, awarded.title + " ×1")
            scene.updateMotionPreference(quiet: true)
            XCTAssertTrue(scene.childNode(withName: "//wheel-reward-quantity") === receipt)
            XCTAssertEqual(profiles.makeProgress().adventure.availableSpins, 1)
            scene.handleMenu(["wheel-return"])
            XCTAssertNotNil(scene.childNode(withName: "//wheel-spin"))
        }
    }

    @MainActor
    func testPrizeWheelEarningInstructionsDoNotOverlapSpinButton() throws {
        try withScene(configure: { $0.adventure.synchronize(completedLevels: 5) }) { scene, _ in
            scene.showGameMenu(); scene.handleMenu(["game-map"]); scene.handleMenu(["nav-festival"])
            scene.handleMenu(["open-wheel"])
            let spin = try XCTUnwrap(scene.childNode(withName: "//wheel-spin"))
            let overlay = try XCTUnwrap(spin.parent)
            let info = try XCTUnwrap(overlay.childNode(withName: "wheel-information"))
            let instructions = try XCTUnwrap(overlay.children.compactMap { $0 as? SKLabelNode }.first {
                $0.text == "1 spin per 5 new levels or 1 side quest"
            })
            XCTAssertTrue(info.frame.contains(instructions.frame))
            XCTAssertGreaterThan(instructions.frame.minY - spin.calculateAccumulatedFrame().maxY, 8)
        }
    }

    @MainActor
    func testForegroundingRefreshesMotionAfterSettingsChange() throws {
        try withScene { scene, _ in
            let human = try XCTUnwrap(scene.childNode(withName: "//companion-1"))
            scene.setActive(false)
            scene.updateCompanionMotion(quiet: true)
            XCTAssertNil(human.action(forKey: "expression"))
            scene.setActive(true)
            if UIAccessibility.isReduceMotionEnabled || ProcessInfo.processInfo.isLowPowerModeEnabled {
                XCTAssertNil(human.action(forKey: "expression"))
            } else {
                XCTAssertNotNil(human.action(forKey: "expression"))
            }
        }
    }

    @MainActor
    func testResumingAnInterruptedTutorialKeepsThePuzzleAndShowsInstructions() throws {
        let suite = "InterruptedTutorial-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(suite)
        defer { defaults.removePersistentDomain(forName: suite); try? FileManager.default.removeItem(at: directory) }
        let profiles = GameProfiles(registry: defaults, directory: directory, namespace: suite)
        let first = FestivalScene(size: CGSize(width: 390, height: 844), profiles: profiles)
        first.didMove(to: SKView(frame: CGRect(x: 0, y: 0, width: 390, height: 844)))
        XCTAssertNil(first.childNode(withName: "//swap-bubble"), "Home should not load a puzzle")
        try assertFreshPlayerNavigation(first, profiles: profiles)
        first.openCurrentPuzzleFromWelcome(); first.handleMenu(["briefing-play"])
        XCTAssertNotNil(first.childNode(withName: "//puzzle-coach"))
        first.setActive(false)
        let saved = try XCTUnwrap(profiles.makeProgress().checkpoint)
        let reopened = FestivalScene(size: CGSize(width: 390, height: 844), profiles: profiles)
        reopened.didMove(to: SKView(frame: CGRect(x: 0, y: 0, width: 390, height: 844)))
        XCTAssertNil(reopened.childNode(withName: "//swap-bubble"))
        XCTAssertEqual(profiles.makeProgress().checkpoint?.shots, saved.shots)
        XCTAssertNotNil(reopened.childNode(withName: "//start-continue"))
        XCTAssertNil(reopened.childNode(withName: "//map-route"))
        reopened.openCurrentPuzzleFromWelcome(); reopened.handleMenu(["briefing-play"])
        XCTAssertNotNil(reopened.childNode(withName: "//puzzle-coach"))
        XCTAssertFalse(profiles.makeProgress().tutorialSeen)
        XCTAssertEqual(profiles.makeProgress().checkpoint?.layoutSeed, saved.layoutSeed)
        XCTAssertEqual(profiles.makeProgress().checkpoint?.board?.bubbles, saved.board?.bubbles)
        XCTAssertEqual(profiles.makeProgress().checkpoint?.shots, saved.shots)
    }

    @MainActor
    func testResumeExplainsAnUnlearnedSpecialAlongsideKnownBubbles() throws {
        let suite = "ResumeSpecial-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(suite)
        defer { defaults.removePersistentDomain(forName: suite); try? FileManager.default.removeItem(at: directory) }
        let profiles = GameProfiles(registry: defaults, directory: directory, namespace: suite)
        let progress = profiles.makeProgress()
        progress.tutorialSeen = true; progress.markLearned(.lantern)
        progress.recordVictory(index: 66, score: 100, stars: 1)
        progress.markCourtyardWelcomed(66 / LevelCatalog.levelsPerArea)
        progress.save(GameCheckpoint(level: 66, board: LevelCatalog.level(66).board, shots: 20, score: 100,
                                     current: 0, next: 1, bag: [0, 1], rainbow: 1, bomb: 1, play: QuestPlay()))
        let scene = FestivalScene(size: CGSize(width: 390, height: 844), profiles: profiles)
        scene.didMove(to: SKView(frame: CGRect(x: 0, y: 0, width: 390, height: 844)))
        scene.openCurrentPuzzleFromWelcome()
        let summary = try XCTUnwrap(scene.childNode(withName: "//briefing-objective-summary") as? SKLabelNode)
        XCTAssertTrue(summary.text?.contains(SpecialBubble.riverPearl.previewHint) == true)
        XCTAssertFalse(profiles.makeProgress().hasLearned(.riverPearl), "Opening the preview alone does not acknowledge a lesson")
        scene.handleMenu(["briefing-play"])
        XCTAssertNil(scene.childNode(withName: "//special-ready"), "No second instruction sheet after Play")
        XCTAssertNil(scene.childNode(withName: "//flying-bubble"))
        XCTAssertTrue(profiles.makeProgress().hasLearned(.riverPearl))
    }

    @MainActor
    func testBothMarketRewardsCanBeOpenedInEitherOrderBeforeCelebrating() throws {
        let quests = FestivalQuest.all.filter { $0.area == 0 }
        XCTAssertEqual(quests.count, 2)
        for first in quests {
            let second = try XCTUnwrap(quests.first { $0.id != first.id })
            try withScene(configure: { progress in
                for i in 0..<19 { progress.recordVictory(index: i, score: 100, stars: 1) }
                for quest in quests { progress.adventure.accept(quest, unlockedLevel: 19) }
                let play = QuestPlay(collected: Set(quests.map(\.id)))
                for i in 0..<2 { progress.adventure.recordWin(level: i, play: play, completedLevels: 19) }
                let board = BubbleBoard(bubbles: [Cell(row: 0, column: 3): 0, Cell(row: 0, column: 4): 0])
                progress.save(GameCheckpoint(level: 19, board: board, shots: 8, score: 0, current: 0, next: 0,
                                             bag: [0], rainbow: 1, bomb: 1, play: play, goal: PuzzleGoal()))
            }) { scene, profiles in
                scene.launchShot(angle: 0)
                scene.setActive(false); scene.setActive(true)
                let detail = try XCTUnwrap(scene.childNode(withName: "//result-detail") as? SKLabelNode)
                for quest in quests { XCTAssertTrue(detail.text?.contains(quest.rewardItem) == true) }
                XCTAssertTrue(scene.childNode(withName: "//result-score")?.accessibilityLabel?.contains("+3 spins") == true)
                scene.handleMenu(["result-next"])
                for quest in quests {
                    XCTAssertTrue(scene.childNode(withName: "//quest-" + quest.id)?.accessibilityValue?.contains("New reward") == true)
                }
                scene.handleMenu(["quest-" + first.id])
                XCTAssertFalse(profiles.makeProgress().adventure.hasPendingReward(first))
                XCTAssertTrue(profiles.makeProgress().adventure.hasPendingReward(second))
                scene.handleMenu(["quest-garden"])
                XCTAssertEqual(scene.childNode(withName: "//activity-back")?.accessibilityLabel, "Back to quests")
                scene.handleMenu(["activity-back"])
                scene.handleMenu(["quest-" + second.id])
                XCTAssertFalse(profiles.makeProgress().adventure.hasPendingReward(second))
                scene.handleMenu(["quest-dialogue-back"])
                XCTAssertEqual(scene.childNode(withName: "//quest-back")?.accessibilityLabel, "See the celebration")
                scene.handleMenu(["quest-back"])
                XCTAssertNotNil(scene.childNode(withName: "//project-continue"))
                XCTAssertEqual(profiles.makeProgress().adventure.availableSpins, 6)
            }
        }
    }

    @MainActor
    func testQuestRewardTakesPriorityOverASimultaneousCharacterUnlock() throws {
        let suite = "QuestAndBuddy-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(suite)
        defer { defaults.removePersistentDomain(forName: suite); try? FileManager.default.removeItem(at: directory) }
        let profiles = GameProfiles(registry: defaults, directory: directory, namespace: suite)
        let progress = profiles.makeProgress()
        progress.tutorialSeen = true
        for level in 0..<19 { progress.recordVictory(index: level, score: 100, stars: 1) }
        let quest = FestivalQuest.all[0]
        progress.adventure.accept(quest, unlockedLevel: 19)
        for level in 0..<2 { progress.adventure.recordWin(level: level, play: QuestPlay(collected: [quest.id]), completedLevels: 19) }
        let board = BubbleBoard(bubbles: [Cell(row: 0, column: 3): 0, Cell(row: 0, column: 4): 0])
        progress.save(GameCheckpoint(level: 19, board: board, shots: 20, score: 0, current: 0, next: 0,
                                     bag: [0], rainbow: 1, bomb: 1, play: QuestPlay(collected: [quest.id])))
        let scene = FestivalScene(size: CGSize(width: 390, height: 844), profiles: profiles)
        scene.didMove(to: SKView(frame: CGRect(x: 0, y: 0, width: 390, height: 844)))
        scene.openCurrentPuzzleFromWelcome(); scene.handleMenu(["briefing-play"])
        scene.launchShot(angle: 0)
        scene.setActive(false); scene.setActive(true)
        XCTAssertTrue(profiles.makeProgress().adventure.completed(quest))
        XCTAssertNotNil(profiles.makeProgress().pendingBuddy)
        let earned = try XCTUnwrap(scene.childNode(withName: "//result-detail") as? SKLabelNode)
        XCTAssertTrue(earned.text?.contains(quest.rewardItem) == true)
        XCTAssertFalse(earned.text?.contains("spin") == true)
        XCTAssertNotNil(scene.childNode(withName: "//result-earned/result-reward-art"))
        let score = try XCTUnwrap(scene.childNode(withName: "//result-score") as? SKLabelNode)
        XCTAssertTrue(score.text?.contains("+2 spins") == true)
        scene.handleMenu(["result-next"]); scene.handleMenu(["briefing-play"])
        XCTAssertNotNil(scene.childNode(withName: "//quest-style-0"))
        XCTAssertNil(scene.childNode(withName: "//buddy-choose"))
        scene.handleMenu(["new-buddy"])
        XCTAssertNotNil(scene.childNode(withName: "//buddy-choose"))
        scene.handleMenu(["buddy-later"]); scene.handleMenu(["briefing-play"])
        XCTAssertNotNil(scene.childNode(withName: "//quest-style-0"))
        XCTAssertEqual(profiles.makeProgress().completedCount, 20)
        scene.handleMenu(["quest-garden"])
        let gardenExit = try XCTUnwrap(scene.childNode(withName: "//activity-back"))
        XCTAssertTrue(gardenExit.children.contains { ($0 as? SKLabelNode)?.text == "See the celebration" })
        scene.handleMenu(["activity-back"])
        XCTAssertNotNil(scene.childNode(withName: "//project-continue"))
        scene.handleMenu(["project-continue"])
        XCTAssertNil(scene.childNode(withName: "//quest-style-0"))
        XCTAssertNil(scene.childNode(withName: "//buddy-choose"))
        XCTAssertNotNil(scene.childNode(withName: "//briefing-play"))
    }

    @MainActor
    func testPuzzleMenuCanVisitMapAndResumeTheSameAttempt() throws {
        try withScene { scene, profiles in
            scene.launchShot(angle: 0)
            scene.showGameMenu()
            let saved = try XCTUnwrap(profiles.makeProgress().checkpoint)
            let mapButton = try XCTUnwrap(scene.childNode(withName: "//game-map"))
            let controls = try XCTUnwrap(mapButton.parent).children.filter { ["game-resume", "quick-sound", "game-map", "game-restart", "settings", "home"].contains($0.name ?? "") }
            XCTAssertEqual(Set(controls.compactMap(\.name)), Set(["game-resume", "quick-sound", "settings", "game-map"]))
            for (index, control) in controls.enumerated() {
                for other in controls.dropFirst(index + 1) {
                    XCTAssertFalse(control.calculateAccumulatedFrame().intersects(other.calculateAccumulatedFrame()))
                }
            }
            scene.handleMenu(["game-map"])
            XCTAssertNotNil(scene.childNode(withName: "//level-0"))
            XCTAssertNil(scene.childNode(withName: "//game-resume"))
            scene.handleMenu(["level-0"]); scene.handleMenu(["briefing-play"])
            let resumed = try XCTUnwrap(profiles.makeProgress().checkpoint)
            XCTAssertEqual(resumed.layoutSeed, saved.layoutSeed)
            XCTAssertEqual(resumed.board?.bubbles, saved.board?.bubbles)
            XCTAssertEqual(resumed.shots, saved.shots)
            XCTAssertEqual(resumed.shotsFired, saved.shotsFired)
            XCTAssertEqual(resumed.pressureSeed, saved.pressureSeed)
        }
    }

    @MainActor
    func testLockedTeamChoicesExplainRequirementsWithoutChangingSelection() throws {
        try withScene { scene, profiles in
            let selected = profiles.makeProgress().selected(.human).id
            scene.handleMenu(["start-adventure"]); scene.handleMenu(["friends"])
            scene.handleMenu(["team-guides"])
            for id in ["haru", "mei"] {
                XCTAssertNotNil(scene.childNode(withName: "//friend-" + id))
                scene.handleMenu(["friend-" + id])
                XCTAssertNotNil(scene.childNode(withName: "//companion-preview-portrait"))
                XCTAssertEqual(profiles.makeProgress().selected(.human).id, selected)
                XCTAssertNotNil(scene.childNode(withName: "//preview-back"))
                scene.handleMenu(["friend-guide"])
                XCTAssertNotNil(scene.childNode(withName: "//preview-back"), "Background team taps must not dismiss a preview")
                scene.handleMenu(["preview-back"])
                XCTAssertNotNil(scene.childNode(withName: "//map-buddies-close"))
            }
        }
    }

    @MainActor
    func testChoosingUnlockedTeamMembersAcknowledgesTheirWelcome() throws {
        try withScene { scene, profiles in
            for level in 0..<20 { profiles.makeProgress().recordVictory(index: level, score: 100, stars: 1) }
            scene.handleMenu(["start-adventure"]); scene.handleMenu(["friends"])
            scene.handleMenu(["team-helpers"])
            scene.handleMenu(["friend-white-shiba"])
            XCTAssertEqual(profiles.makeProgress().selected(.animal).id, "white-shiba")
            XCTAssertNotEqual(profiles.makeProgress().pendingBuddy?.id, "white-shiba")
            scene.handleMenu(["team-guides"])
            scene.handleMenu(["friend-haru"])
            XCTAssertEqual(profiles.makeProgress().selected(.animal).id, "white-shiba")
            XCTAssertEqual(profiles.makeProgress().selected(.human).id, "haru")
            XCTAssertNil(profiles.makeProgress().pendingBuddy)
        }
    }

    @MainActor
    func testCancellingBoosterHoldOrBackgroundingClearsDelayedHelp() throws {
        try withScene { scene, _ in
            let game = try XCTUnwrap(scene.childNode(withName: "//handwheel")?.parent)
            game.run(.wait(forDuration: 100), withKey: "control-help")
            scene.touchesCancelled([], with: nil)
            XCTAssertNil(game.action(forKey: "control-help"))
            game.run(.wait(forDuration: 100), withKey: "control-help")
            scene.setActive(false)
            XCTAssertNil(game.action(forKey: "control-help"))
            scene.setActive(true)
        }
    }

    @MainActor
    func testAnimalWelcomeUsesDescriptionInsteadOfHumanDialogue() throws {
        try withScene { scene, profiles in
            for level in 0..<20 { profiles.makeProgress().recordVictory(index: level, score: 100, stars: 1) }
            scene.handleMenu(["new-buddy"])
            let choose = try XCTUnwrap(scene.childNode(withName: "//buddy-choose"))
            let overlay = try XCTUnwrap(choose.parent)
            let words = overlay.children.compactMap { ($0 as? SKLabelNode)?.text }
            XCTAssertTrue(words.contains { $0.contains("animal helper loads bubbles") })
            XCTAssertFalse(words.contains { $0.hasPrefix("Hi!") })
        }
    }

    @MainActor
    func testQuickMuteSilencesEverythingAndRestoresTheMixAcrossMenus() throws {
        try withScene { scene, profiles in
            let progress = profiles.makeProgress()
            let before = try XCTUnwrap(progress.checkpoint)
            let music = progress.musicVolume, effects = progress.effectsVolume
            scene.showGameMenu()
            func tapMute(_ title: String) throws {
                let button = try XCTUnwrap(scene.childNode(withName: "//quick-sound"))
                XCTAssertEqual(button.accessibilityLabel, title)
                scene.handleMenu(scene.interactionNames(at: button.convert(.zero, to: scene)))
            }
            try tapMute("Mute all")
            XCTAssertFalse(progress.enabled(.music))
            XCTAssertFalse(progress.enabled(.effects))
            XCTAssertTrue(profiles.makeProgress().soundMuted)
            XCTAssertEqual(progress.checkpoint?.board?.bubbles, before.board?.bubbles)
            scene.handleMenu(["settings"])
            try tapMute("Unmute")
            XCTAssertTrue(progress.enabled(.music))
            XCTAssertTrue(progress.enabled(.effects))
            XCTAssertEqual(progress.musicVolume, music)
            XCTAssertEqual(progress.effectsVolume, effects)
            scene.handleMenu(["volume-music-0"])
            try tapMute("Mute all")
            XCTAssertTrue(progress.soundMuted)
            scene.handleMenu(["back"])
            try tapMute("Unmute")
            XCTAssertFalse(progress.enabled(.music))
            XCTAssertTrue(progress.enabled(.effects))
            try tapMute("Mute all")
            scene.handleMenu(["settings"])
            scene.handleMenu(["volume-music-4"])
            XCTAssertTrue(progress.enabled(.music))
            XCTAssertFalse(progress.enabled(.effects))
            XCTAssertEqual(progress.volumeStep(music: true), 4)
        }
    }

    func testUnmuteRestoresAudibleDefaultsForTwoZeroVolumes() throws {
        let suite = "SilentProfile-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let progress = GameProgress(defaults: defaults)
        progress.changeVolume(music: true, by: -5)
        progress.changeVolume(music: false, by: -5)
        XCTAssertTrue(progress.soundMuted)
        progress.toggleSound()
        XCTAssertGreaterThan(progress.musicVolume, 0)
        XCTAssertGreaterThan(progress.effectsVolume, 0)
        XCTAssertFalse(progress.soundMuted)
    }

}

// Exercise the same two taps a player uses to enter a saved or newly unlocked puzzle.
@MainActor
extension FestivalScene {
    func openCurrentPuzzleFromWelcome(file: StaticString = #filePath, line: UInt = #line) {
        if childNode(withName: "//start-continue") != nil { handleMenu(["all-levels"]) }
        if let challenge = childNode(withName: "//resume-challenge") {
            handleMenu(interactionNames(at: challenge.convert(.zero, to: self)))
            return
        }
        let tiles = childNode(withName: "//level-grid")?.children.compactMap { $0 as? SKShapeNode }
        guard let tile = tiles?.first(where: { $0.name?.hasPrefix("level-") == true && ($0.userData?["isCurrentLevel"] as? Bool) == true }) else {
            XCTFail("Expected a current level in the active profile's level picker", file: file, line: line)
            return
        }
        handleMenu(interactionNames(at: tile.convert(.zero, to: self)))
    }
}
