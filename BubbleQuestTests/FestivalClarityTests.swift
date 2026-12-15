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
    func testUnlockPreviewShowsProgressAndReturnsWithoutAcceptingQuest() throws {
        try withScene { scene, progress in
            let mei = try XCTUnwrap(Companion.all.first { $0.id == "mei" })
            for index in 0..<25 { progress.recordVictory(index: index, score: 100, stars: 1) }
            XCTAssertEqual(progress.unlockLevelProgress(mei), "5/20 area levels")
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
            XCTAssertNotNil(scene.childNode(withName: "//goal-title"))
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
            try tap("activity-back")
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
