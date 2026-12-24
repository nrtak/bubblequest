import XCTest
import SpriteKit
@testable import BubbleQuest

final class FestivalClarityTests: XCTestCase {
    @MainActor
    private func withScene(_ body: (FestivalScene, GameProgress) throws -> Void) rethrows {
        let suite = "FestivalClarity-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(suite)
        defer { defaults.removePersistentDomain(forName: suite); try? FileManager.default.removeItem(at: directory) }
        let profiles = GameProfiles(registry: defaults, directory: directory, namespace: suite)
        let scene = FestivalScene(size: CGSize(width: 390, height: 844), profiles: profiles)
        let view = SKView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        view.presentScene(scene); defer { view.presentScene(nil) }
        try body(scene, profiles.makeProgress())
    }

    @MainActor
    func testAboutOpensOnlyFromSettingsAndPreservesPausedPuzzle() throws {
        try withScene { scene, progress in
            var presentations = 0
            scene.requestAbout = { presentations += 1 }
            scene.handleMenu(["about"])
            XCTAssertEqual(presentations, 0)

            func openAbout(paused: Bool) throws {
                scene.handleMenu(["settings"])
                let about = try XCTUnwrap(scene.childNode(withName: "//about"))
                let help = try XCTUnwrap(scene.childNode(withName: "//tutorial"))
                XCTAssertLessThan(about.frame.maxY, help.frame.minY)
                if paused {
                    let restart = try XCTUnwrap(scene.childNode(withName: "//game-restart"))
                    XCTAssertLessThan(about.frame.maxX, restart.frame.minX)
                } else {
                    XCTAssertNil(scene.childNode(withName: "//game-restart"))
                }
                let hits = scene.interactionNames(at: about.convert(.zero, to: scene))
                XCTAssertTrue(hits.contains("about"))
                XCTAssertTrue(scene.isMenuControl(hits))
                scene.handleMenu(hits)
                XCTAssertTrue(scene.childNode(withName: "//about") === about)
            }

            try openAbout(paused: false)
            XCTAssertEqual(presentations, 1)
            scene.handleMenu(["home"])
            scene.handleMenu(["start-continue"])
            let saved = try XCTUnwrap(progress.checkpoint)
            scene.showGameMenu()
            try openAbout(paused: true)
            XCTAssertEqual(presentations, 2)
            scene.handleMenu(["back"])
            XCTAssertNotNil(scene.childNode(withName: "//game-resume"))
            scene.handleMenu(["game-resume"])
            XCTAssertEqual(progress.checkpoint?.shots, saved.shots)
            XCTAssertTrue(scene.consumeReadyTap())
        }
    }

    @MainActor
    func testUnlockPreviewShowsProgressAndReturnsWithoutAcceptingQuest() throws {
        try withScene { scene, progress in
            let mei = try XCTUnwrap(Companion.all.first { $0.id == "mei" })
            for index in 0..<25 { progress.recordVictory(index: index, score: 100, stars: 1) }
            XCTAssertEqual(progress.unlockLevelProgress(mei), "25/40 levels")
            XCTAssertEqual(progress.unlockQuestProgress(mei), "Hana's delivery 0/3")
            scene.handleMenu(["start-adventure"])
            XCTAssertNil(scene.childNode(withName: "//courtyard-welcome-explore"))
            scene.handleMenu(["home"])
            scene.handleMenu(["nav-collection"])
            scene.handleMenu(["friends"])
            scene.handleMenu(["friend-mei"])
            XCTAssertNotNil(scene.childNode(withName: "//companion-preview-portrait"))
            XCTAssertFalse(progress.unlocked(mei))
            scene.handleMenu(["preview-back"])
            XCTAssertNotNil(scene.childNode(withName: "//map-buddies-close"))
            XCTAssertFalse(progress.hasWelcomedCourtyard(1))
            XCTAssertTrue(FestivalQuest.all.allSatisfy { !progress.adventure.accepted($0) })
        }
    }

    @MainActor
    func testLockedPageCannotBeOpenedWithoutStartingPuzzle() throws {
        try withScene { scene, progress in
            progress.tutorialSeen = true
            scene.handleMenu(["start-adventure"])
            XCTAssertNil(scene.childNode(withName: "//area-next"))
            scene.handleMenu(["area-next"])
            XCTAssertNil(scene.childNode(withName: "//level-20"))
            XCTAssertFalse(try XCTUnwrap(scene.childNode(withName: "//level-0")).isHidden)
            XCTAssertNil(progress.checkpoint)
        }
    }

    @MainActor
    func testCelebrationSkipDoesNotChooseOrAdvanceAndDisplayedUnlockIsChosen() throws {
        try withScene { scene, progress in
            for index in 0..<20 { progress.recordVictory(index: index, score: 100, stars: 1) }
            let haru = try XCTUnwrap(Companion.all.first { $0.id == "haru" })
            let previousAnimal = progress.selected(.animal).id
            let firstBuddy = try XCTUnwrap(Companion.all.first { $0.id == "white-shiba" })
            progress.welcome(firstBuddy)
            XCTAssertEqual(progress.pendingBuddy?.id, haru.id)
            scene.handleMenu(["new-buddy"])
            scene.handleMenu([])
            XCTAssertNotNil(scene.childNode(withName: "//buddy-choose"))
            XCTAssertEqual(progress.selected(.animal).id, previousAnimal)
            XCTAssertNil(progress.checkpoint)
            scene.handleMenu(["buddy-choose"]); scene.handleMenu(["briefing-play"])
            XCTAssertEqual(progress.selected(.human).id, "haru")
            XCTAssertEqual(progress.selected(.animal).id, previousAnimal)
            XCTAssertNotEqual(progress.pendingBuddy?.id, "haru")
        }
    }

    @MainActor
    func testQuestFallbackWarnsBeforeReplacingASaveAndBackKeepsThePuzzle() throws {
        try withScene { scene, progress in
            for level in 0..<3 { progress.recordVictory(index: level, score: 300, stars: 3) }
            let cell = Cell(row: 0, column: 4)
            let board = BubbleBoard(bubbles: [cell: 2], specials: [cell: .lantern])
            progress.save(GameCheckpoint(level: 3, board: board, shots: 7, score: 70,
                                         current: 2, next: 2, bag: [], rainbow: 1, bomb: 1,
                                         play: QuestPlay(), shotsFired: 2))
            scene.handleMenu(["nav-festival"])
            scene.handleMenu(["festival-quests"])
            let accept = try XCTUnwrap(scene.childNode(withName: "//quest-accept"))
            XCTAssertTrue(accept.children.contains { ($0 as? SKLabelNode)?.text == "Accept & play level 1" })
            scene.handleMenu(["quest-accept"])
            let warning = try XCTUnwrap(scene.childNode(withName: "//replace-warning") as? SKLabelNode)
            XCTAssertTrue(warning.text?.contains("Replaces level 4 in progress") == true)
            scene.handleMenu(["briefing-back"])
            XCTAssertNotNil(scene.childNode(withName: "//quest-play"))
            let saved = try XCTUnwrap(progress.checkpoint)
            XCTAssertEqual(saved.level, 3)
            XCTAssertEqual(saved.shots, 7)
            XCTAssertEqual(saved.board?.specials, board.specials)
            XCTAssertEqual(progress.lives(for: 0).available, 5)
        }
    }

    @MainActor
    func testPracticeRingsFollowSwapBoosterCancelAndGuideSetting() throws {
        try withScene { scene, progress in
            let board = BubbleBoard(bubbles: [
                Cell(row: 0, column: 1): 0, Cell(row: 0, column: 2): 0,
                Cell(row: 0, column: 5): 1, Cell(row: 0, column: 6): 1
            ])
            progress.save(GameCheckpoint(level: 0, board: board, shots: 10, score: 0,
                                         current: 0, next: 1, bag: [], rainbow: 1, bomb: 1, play: QuestPlay()))
            func rings() -> [CGFloat] {
                var positions: [CGFloat] = []
                scene.enumerateChildNodes(withName: "//practice-match") { node, _ in
                    positions.append(node.position.x)
                }
                return positions.sorted()
            }
            scene.handleMenu(["start-continue"])
            scene.selectShotControl("swap-bubble")
            XCTAssertTrue(scene.consumeReadyTap())
            let initial = rings()
            XCTAssertEqual(initial.count, 2)
            XCTAssertTrue(initial.allSatisfy { $0 < 195 })
            scene.selectShotControl("swap-bubble")
            let swapped = rings()
            XCTAssertEqual(swapped.count, 2)
            XCTAssertTrue(swapped.allSatisfy { $0 > 195 })
            for control in ["rainbow", "bomb"] {
                scene.selectShotControl(control)
                XCTAssertTrue(rings().isEmpty)
                scene.selectShotControl(control)
                XCTAssertEqual(rings(), swapped)
            }
            scene.updateAim(CGPoint(x: 295, y: 400))
            XCTAssertTrue(rings().isEmpty)
            scene.releaseAim(at: CGPoint(x: 195, y: 150))
            XCTAssertEqual(rings(), swapped)
            XCTAssertEqual(progress.lives(for: 0).available, 5)
            XCTAssertEqual(progress.checkpoint?.shots, 10)
            progress.toggle(.guide)
            scene.selectShotControl("swap-bubble")
            XCTAssertTrue(rings().isEmpty)
        }
    }

    @MainActor
    func testPlayUsesAReadyTapAndResumesWithoutSpendingATry() throws {
        try withScene { scene, progress in
            let play = try XCTUnwrap(scene.childNode(withName: "//start-continue"))
            XCTAssertEqual(play.accessibilityLabel, "Play level 1")
            scene.handleMenu(scene.interactionNames(at: play.convert(.zero, to: scene)))
            XCTAssertNil(scene.childNode(withName: "//nav-play"))
            XCTAssertNil(scene.childNode(withName: "//level-grid"))
            XCTAssertNil(scene.childNode(withName: "//tutorial-next"))
            let initial = try XCTUnwrap(progress.checkpoint)
            XCTAssertEqual(initial.level, 0)
            let title = try XCTUnwrap(scene.childNode(withName: "//goal-title") as? SKLabelNode)
            let coach = try XCTUnwrap(scene.childNode(withName: "//puzzle-coach"))
            let goal = try XCTUnwrap(title.text)
            XCTAssertEqual(coach.accessibilityLabel, "Level 1 · " + goal + ". Tap to start")
            scene.showObjectives()
            XCTAssertFalse(scene.consumeReadyTap())
            scene.handleMenu(["objective-close"])
            scene.launchShot(angle: 0)
            XCTAssertNil(scene.childNode(withName: "//flying-bubble"))
            scene.showGameMenu()
            XCTAssertFalse(scene.consumeReadyTap())
            scene.handleMenu(["game-resume"])
            XCTAssertFalse(try XCTUnwrap(scene.childNode(withName: "//puzzle-coach")).isHidden)
            scene.launchShot(angle: 0)
            XCTAssertNil(scene.childNode(withName: "//flying-bubble"))
            XCTAssertTrue(scene.consumeReadyTap())
            XCTAssertEqual(scene.childNode(withName: "//puzzle-coach")?.accessibilityLabel,
                           "Match 3 bubbles of the same color. Drag to aim · Release to shoot")
            XCTAssertFalse(scene.consumeReadyTap())
            XCTAssertEqual(progress.lives(for: 0).available, 5)
            XCTAssertEqual(progress.checkpoint?.shots, initial.shots)
            scene.showGameMenu()
            scene.handleMenu(["game-map"])
            scene.handleMenu(["home"])
            XCTAssertEqual(scene.childNode(withName: "//start-continue")?.accessibilityLabel, "Resume level 1")
            scene.handleMenu(["start-continue"])
            let resumed = try XCTUnwrap(progress.checkpoint)
            XCTAssertEqual(resumed.layoutSeed, initial.layoutSeed)
            XCTAssertEqual(resumed.board?.bubbles, initial.board?.bubbles)
            XCTAssertEqual(resumed.shots, initial.shots)
            XCTAssertFalse(resumed.hasStartedTry)
        }
    }

    @MainActor
    func testTabsAndDetailsReturnToTheRightDestinationWithoutStartingAPuzzle() throws {
        try withScene { scene, progress in
            func tap(_ name: String) throws {
                let target = try XCTUnwrap(scene.childNode(withName: "//" + name))
                let hits = scene.interactionNames(at: target.convert(.zero, to: scene))
                XCTAssertTrue(hits.contains(name), name)
                scene.handleMenu(hits)
            }
            try tap("nav-festival")
            XCTAssertNotNil(scene.childNode(withName: "//neighbors"))
            XCTAssertNil(scene.childNode(withName: "//festival-quests"))
            try tap("daily-open")
            XCTAssertNil(scene.childNode(withName: "//nav-collection"))
            XCTAssertNotNil(scene.childNode(withName: "//level-briefing-card"))
            try tap("briefing-back")
            try tap("open-wheel")
            try tap("quest-back")
            XCTAssertNotNil(scene.childNode(withName: "//festival-hub"))
            try tap("nav-collection")
            for (action, back) in [("friends", "map-buddies-close"), ("album-open", "album-back"), ("garden-open", "activity-back")] {
                try tap(action)
                XCTAssertNil(scene.childNode(withName: "//nav-collection"))
                try tap(back)
                XCTAssertNotNil(scene.childNode(withName: "//collection-buddy"))
            }
            try tap("nav-play")
            XCTAssertNotNil(scene.childNode(withName: "//start-continue"))
            XCTAssertNil(progress.checkpoint)
        }
    }

    @MainActor
    func testCollectionKeepsNaturalCharacterProportionsAboveTheActions() throws {
        try withScene { scene, _ in
            scene.handleMenu(["nav-collection"])
            let row = try XCTUnwrap(scene.childNode(withName: "//friends"))
            let buddy = try XCTUnwrap(scene.childNode(withName: "//collection-buddy") as? SKSpriteNode)
            let friend = try XCTUnwrap(scene.childNode(withName: "//collection-friend") as? SKSpriteNode)
            for pose in [buddy, friend] {
                let source = try XCTUnwrap(pose.texture).size()
                XCTAssertEqual(pose.frame.width / pose.frame.height, source.width / source.height, accuracy: 0.001)
                XCTAssertGreaterThan(pose.frame.minY, row.frame.maxY)
                XCTAssertLessThan(pose.frame.maxY, 648)
                XCTAssertTrue(CGRect(origin: .zero, size: scene.size).contains(pose.frame))
            }
            XCTAssertLessThan(buddy.frame.height, friend.frame.height)
            XCTAssertEqual(buddy.frame.minY, friend.frame.minY, accuracy: 0.01)
        }
    }

    @MainActor
    func testNewPlayerCanFindLevelsAndOnBoardInstructionsWithoutSideQuest() throws {
        try withScene { scene, progress in
            XCTAssertNotNil(scene.childNode(withName: "//start-continue"))
            scene.handleMenu(["all-levels"])
            XCTAssertNotNil(scene.childNode(withName: "//level-0"))
            XCTAssertTrue(FestivalQuest.all.allSatisfy { !progress.adventure.available($0, unlockedLevel: 0) })
            scene.handleMenu(["level-0"]); scene.handleMenu(["briefing-play"])
            XCTAssertNil(scene.childNode(withName: "//tutorial-next"))
            XCTAssertNotNil(scene.childNode(withName: "//puzzle-coach"))
            XCTAssertNotNil(scene.childNode(withName: "//game-menu"))
            XCTAssertNotNil(scene.childNode(withName: "//shots-counter"))
            XCTAssertNotNil(scene.childNode(withName: "//quest-objective"))
            XCTAssertFalse(progress.tutorialSeen)
        }
    }
}
