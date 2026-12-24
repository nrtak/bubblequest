import XCTest
import SpriteKit
@testable import BubbleQuest

final class FeedbackPresentationTests: XCTestCase {
    @MainActor
    func testReplayWinReturnsToGoalsWithoutAdvancingTheFestival() throws {
        try withTargetPuzzle(targets: [Cell(row: 0, column: 3)], level: 0, cleared: 6, start: false) { scene, profiles in
            scene.handleMenu(["briefing-back"])
            scene.showLevelPage(area: 0)
            for name in ["replay-open", "level-0", "briefing-play"] {
                let control = try XCTUnwrap(scene.childNode(withName: "//" + name))
                scene.handleMenu(scene.interactionNames(at: control.convert(.zero, to: scene)))
            }
            scene.launchShot(angle: 0)
            scene.setActive(false)
            let next = try XCTUnwrap(scene.childNode(withName: "//result-next"))
            XCTAssertTrue(next.children.contains { ($0 as? SKLabelNode)?.text == "Back to replay goals" })
            scene.handleMenu(["result-next"])
            XCTAssertNotNil(scene.childNode(withName: "//album-filter-Stars"))
            XCTAssertEqual(profiles.makeProgress().festivalProject(area: 0)?.cleared, 6)
        }
    }

    @MainActor
    func testFestivalResumesChallengeWithoutResettingShotsOrEnablingBoosters() throws {
        try withTargetPuzzle(targets: [Cell(row: 0, column: 3)], level: 0, cleared: 20, challenge: true, shots: 7, started: true) { scene, profiles in
            let original = profiles.makeProgress()
            for _ in 0..<5 { XCTAssertTrue(original.takeTry(for: 0, challenge: true)) }
            scene.showGameMenu()
            for action in ["game-map", "replay-open", "open-challenge"] {
                XCTAssertNotNil(scene.childNode(withName: "//\(action)"))
                scene.handleMenu([action])
            }
            let play = try XCTUnwrap(scene.childNode(withName: "//challenge-play"))
            XCTAssertTrue(play.children.contains { ($0 as? SKLabelNode)?.text == "Resume challenge" })
            scene.handleMenu(["challenge-play"])
            XCTAssertNil(scene.childNode(withName: "//replace-warning"))
            let summary = try XCTUnwrap(scene.childNode(withName: "//briefing-shot-budget") as? SKLabelNode)
            XCTAssertTrue(summary.text?.contains("7 shots") == true)
            XCTAssertTrue(summary.text?.contains("No boosters") == true)
            scene.handleMenu(["briefing-play"])
            for name in ["rainbow", "bomb", "booster-tray"] {
                let control = try XCTUnwrap(scene.childNode(withName: "//\(name)"))
                XCTAssertTrue(control.isHidden)
            }
            scene.showGameMenu()
            let progress = profiles.makeProgress()
            XCTAssertEqual(progress.checkpoint?.shots, 7)
            XCTAssertEqual(progress.checkpoint?.challenge, true)
            XCTAssertEqual(progress.checkpoint?.shotsFired, 1)
            XCTAssertEqual(progress.lives(for: 0, challenge: true).available, 0)
        }
    }

    @MainActor
    private func withTargetPuzzle(targets: Set<Cell>, goalKind: PuzzleObjective = .ceiling, level: Int = 17, cleared: Int = 17, challenge: Bool = false, shots: Int = 20, color: Int = 0, start: Bool = true, bottomRow: Int = 0, rackOffset: Double = 0, started: Bool = false, fired: Int? = nil, check: (FestivalScene, GameProfiles) throws -> Void) throws {
        let suite = "Feedback-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(suite)
        defer { defaults.removePersistentDomain(forName: suite); try? FileManager.default.removeItem(at: directory) }
        let profiles = GameProfiles(registry: defaults, directory: directory, namespace: suite)
        let progress = profiles.makeProgress()
        progress.tutorialSeen = true; progress.practiceDone = true
        for index in 0..<cleared { progress.recordVictory(index: index, score: 100, stars: 1) }
        var board = BubbleBoard(bubbles: [Cell(row: 0, column: 3): 0, Cell(row: 0, column: 4): 0])
        for row in 0...bottomRow { board.bubbles[Cell(row: row, column: 7)] = 1 }
        progress.save(GameCheckpoint(level: level, board: board, shots: shots, score: 0, current: color, next: 1,
                                     bag: [1], rainbow: 1, bomb: 1, play: QuestPlay(), challenge: challenge, ceilingOffset: rackOffset,
                                     shotsFired: fired ?? ((started || rackOffset > 0) ? 1 : 0), goal: PuzzleGoal(kind: goalKind, targets: targets)))
        let scene = FestivalScene(size: CGSize(width: 390, height: 844), profiles: profiles)
        let view = SKView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        view.presentScene(scene); defer { view.presentScene(nil) }
        scene.openCurrentPuzzleFromWelcome()
        if start && scene.childNode(withName: "//briefing-play") != nil { scene.handleMenu(["briefing-play"]) }
        try check(scene, profiles)
    }

    @MainActor
    func testLimitAndRackAgreeWithRestoredBoardHeight() throws {
        for (row, offset, caption) in [(7, 0.0, "Level ends below"), (7, 36.0, "Clear low bubbles!")] {
            try withTargetPuzzle(targets: [Cell(row: 0, column: 7)], bottomRow: row, rackOffset: offset) { scene, _ in
                let limit = try XCTUnwrap(scene.childNode(withName: "//festival-danger-line"))
                XCTAssertEqual(limit.position.y + CGFloat(BubbleGeometry.radius), CGFloat(BubbleGeometry.lossLine))
                let sign = try XCTUnwrap(limit.childNode(withName: "//danger-line-caption") as? SKLabelNode)
                XCTAssertEqual(sign.text, caption)
                XCTAssertLessThan(limit.zPosition, 0)
                let rack = try XCTUnwrap(scene.childNode(withName: "//ceiling-rail"))
                XCTAssertEqual(rack.position.y, -CGFloat(offset))
                let press = try XCTUnwrap(scene.childNode(withName: "//festival-press"))
                let counter = try XCTUnwrap(scene.childNode(withName: "//quest-objective"))
                let bounds = press.calculateAccumulatedFrame()
                for support in press.children {
                    let local = support.calculateAccumulatedFrame()
                    let frame = local.offsetBy(dx: press.position.x, dy: press.position.y)
                    XCTAssertFalse(frame.intersects(counter.calculateAccumulatedFrame()))
                }
                XCTAssertEqual(bounds.minY, 717 + rack.position.y + 6 - 3.5, accuracy: 1)
            }
        }
    }

    @MainActor
    func testGuideWarnsAtDangerLineAndClearsWarningForSafeAim() throws {
        let target = Cell(row: 0, column: 3)
        try withTargetPuzzle(targets: [target], bottomRow: 8, rackOffset: 36) { scene, profiles in
            let before = try XCTUnwrap(profiles.makeProgress().checkpoint)
            let low = CGPoint(x: 342, y: 361)
            scene.updateAim(low)
            let words = try XCTUnwrap(scene.childNode(withName: "//aim-outcome")?.children.first as? SKLabelNode)
            XCTAssertEqual(words.text, "Crosses danger line")
            scene.updateAim(CGPoint(x: 195, y: 500))
            XCTAssertNotEqual(words.text, "Crosses danger line")
            XCTAssertEqual(profiles.makeProgress().checkpoint?.shots, before.shots)
            scene.updateAim(low)
            scene.releaseAim(at: low)
            scene.setActive(false)
            XCTAssertEqual((scene.childNode(withName: "//danger-line-caption") as? SKLabelNode)?.text, "Limit crossed")
            XCTAssertNotNil(scene.childNode(withName: "//result"))
        }
    }

    @MainActor
    func testGuideAccountsForNextPressDropUnlessShotWins() throws {
        let level = LevelCatalog.level(17)
        let firstDrop = try XCTUnwrap((1...20).first { level.ceilingOffset(after: $0) > 0 })
        let target = Cell(row: 0, column: 3)
        try withTargetPuzzle(targets: [target], bottomRow: 9, fired: firstDrop - 1) { scene, profiles in
            // The lowest bubble is just above the line. An empty ceiling slot
            // is safe until the press moves, but rescuing the target wins first.
            scene.updateAim(CGPoint(x: 135, y: 500))
            let words = try XCTUnwrap(scene.childNode(withName: "//aim-outcome")?.children.first as? SKLabelNode)
            XCTAssertEqual(words.text, "Crosses danger line")
            let winningShot = CGPoint(x: 195, y: 500)
            scene.updateAim(winningShot)
            XCTAssertNotEqual(words.text, "Crosses danger line")
            scene.releaseAim(at: winningShot)
            scene.setActive(false)
            XCTAssertEqual(profiles.makeProgress().levelResults(17).wins, 1)
        }
    }

    @MainActor
    func testFullyLoweredRackStopsCountingTimedDrops() throws {
        for offset in [BubbleGeometry.maximumCeilingOffset - 1, BubbleGeometry.maximumCeilingOffset] {
            try withTargetPuzzle(targets: [Cell(row: 0, column: 7)], rackOffset: offset) { scene, profiles in
                for name in ["level-arrival", "control-tip", "puzzle-coach"] {
                    scene.childNode(withName: "//\(name)")?.removeFromParent()
                }
                for second in 0...60 { scene.update(Double(second)) }
                scene.setActive(false)
                let saved = try XCTUnwrap(profiles.makeProgress().checkpoint)
                XCTAssertEqual(saved.ceilingOffset, BubbleGeometry.maximumCeilingOffset)
                XCTAssertEqual(saved.timedCeilingDrops, offset < BubbleGeometry.maximumCeilingOffset ? 1 : 0)
            }
        }
    }

    @MainActor
    func testBrowsingAndDecliningReplacementPreservesPuzzle() throws {
        try withTargetPuzzle(targets: [Cell(row: 0, column: 7)]) { scene, profiles in
            scene.showGameMenu()
            let original = try XCTUnwrap(profiles.makeProgress().checkpoint)
            scene.handleMenu(["home"])
            scene.handleMenu(["all-levels"]); scene.handleMenu(["nav-festival"])
            scene.handleMenu(["nav-play"]); scene.handleMenu(["all-levels"])
            scene.handleMenu(["level-1"])
            let warning = try XCTUnwrap(scene.childNode(withName: "//replace-warning") as? SKLabelNode)
            XCTAssertTrue(warning.text?.contains("level 18") == true)
            let play = try XCTUnwrap(scene.childNode(withName: "//briefing-play"))
            XCTAssertTrue(play.children.contains { ($0 as? SKLabelNode)?.text == "Replace & play" })
            XCTAssertGreaterThan(warning.frame.minY, play.frame.maxY)
            scene.handleMenu(["briefing-back"])
            let kept = try XCTUnwrap(profiles.makeProgress().checkpoint)
            XCTAssertEqual(kept.board?.bubbles, original.board?.bubbles)
            XCTAssertEqual(kept.shots, original.shots)
            XCTAssertEqual(kept.level, original.level)
            scene.handleMenu(["level-1"])
            scene.handleMenu(["briefing-play"])
            XCTAssertEqual(profiles.makeProgress().checkpoint?.level, 1)
        }
    }

    func testCountdownOnlyAppearsNearAMilestone() throws {
        let ren = try XCTUnwrap(FestivalProject.forArea(1))
        func hint(_ wins: Int) -> String? {
            FestivalProjectStatus(project: ren, cleared: wins, medals: 0, rewardCollected: false).nearbyMilestone
        }
        XCTAssertNil(hint(12))
        XCTAssertEqual(hint(13), "2 more levels to light Ren's lanterns")
        XCTAssertNil(hint(20))
    }

    @MainActor
    func testShotMessagesUseClearHUDSpaceAndDoNotStackOrSurviveOpeningTheMenu() throws {
        try withTargetPuzzle(targets: [Cell(row: 0, column: 7)]) { scene, _ in
            scene.characterReaction("Let's find a fresh angle!", quiet: true)
            let reaction = try XCTUnwrap(scene.childNode(withName: "//character-reaction"))
            XCTAssertGreaterThan(reaction.calculateAccumulatedFrame().minY, 725)
            XCTAssertLessThan(reaction.calculateAccumulatedFrame().maxX, 344)
            scene.showTargetFeedback()
            XCTAssertNil(scene.childNode(withName: "//character-reaction"))
            let banner = try XCTUnwrap(scene.childNode(withName: "//target-feedback"))
            let frame = banner.calculateAccumulatedFrame()
            XCTAssertGreaterThan(frame.minY, 725, "Keep messages above the ceiling rail and every playable bubble.")
            XCTAssertLessThan(frame.maxY, 780, "Keep clear of the phone status area.")
            XCTAssertGreaterThan(frame.minX, GameplayHUDLayout.rescueDestination.x + 18)
            XCTAssertLessThan(frame.maxX, 344, "Keep clear of the right ceiling hanger.")
            banner.setScale(GameplayHUDLayout.rescuePulseScale)
            let peak = banner.calculateAccumulatedFrame()
            XCTAssertGreaterThan(peak.minX, GameplayHUDLayout.rescueDestination.x + 18)
            XCTAssertLessThan(peak.maxX, GameplayHUDLayout.goalCenter.x + 104 - 47.0 / 2)
            banner.setScale(1)
            let gear = try XCTUnwrap(scene.childNode(withName: "//game-menu"))
            XCTAssertFalse(frame.intersects(gear.calculateAccumulatedFrame()))
            scene.showGameMenu()
            XCTAssertNil(scene.childNode(withName: "//target-feedback"))
            XCTAssertNil(scene.childNode(withName: "//character-reaction"))
        }
    }

    @MainActor
    func testRescueFeedbackAndSavedCounterAgreeWithoutWinningEarly() throws {
        try withTargetPuzzle(targets: [Cell(row: 0, column: 3), Cell(row: 0, column: 7)]) { scene, profiles in
            scene.launchShot(angle: 0)
            scene.setActive(false)
            let saved = try XCTUnwrap(profiles.makeProgress().checkpoint)
            XCTAssertEqual(saved.goal?.remaining, [Cell(row: 0, column: 7)])
            XCTAssertEqual(saved.shots, 19)
            XCTAssertNil(scene.childNode(withName: "//result"))
            let banner = try XCTUnwrap(scene.childNode(withName: "//target-feedback"))
            XCTAssertTrue(banner.children.contains { ($0 as? SKLabelNode)?.text == "Target reached!" })
            scene.didFinishUpdate()
            XCTAssertTrue(try XCTUnwrap(scene.childNode(withName: "//goal-title")).isHidden)
            let counter = try XCTUnwrap(scene.childNode(withName: "//goal-count") as? SKLabelNode)
            XCTAssertEqual(counter.text, "1/2")
            XCTAssertGreaterThan(counter.convert(.zero, to: scene).x - counter.frame.width / 2, banner.frame.maxX)
            scene.setActive(true)
            scene.showGameMenu()
            XCTAssertNil(scene.childNode(withName: "//target-feedback"))
        }
    }

    @MainActor
    func testCampaignCanContinueAcrossBothEarlyFinalesWithoutLosingRewards() throws {
        for index in Array(19...24) + Array(39...44) {
            try withTargetPuzzle(targets: [Cell(row: 0, column: 3)], level: index, cleared: index) { scene, profiles in
                scene.launchShot(angle: 0)
                scene.setActive(false); scene.setActive(true)
                let progress = profiles.makeProgress()
                let shortcut = scene.childNode(withName: "//result-play")
                if (index + 1).isMultiple(of: 20) {
                    XCTAssertNotNil(shortcut)
                    XCTAssertTrue(progress.festivalProject(area: index / 20)?.rewardCollected == true)
                }
                scene.handleMenu([shortcut == nil ? "result-next" : "result-play"])
                XCTAssertNotNil(scene.childNode(withName: "//level-briefing-card"))
                XCTAssertNil(scene.childNode(withName: "//result"))
                scene.continueAfterResult() // A second callback must not skip the briefing.
                scene.handleMenu(["briefing-play"])
                XCTAssertEqual(progress.checkpoint?.level, index + 1)
                XCTAssertEqual(progress.levelResults(index).wins, 1)
            }
        }
    }

    @MainActor
    func testCelebrationCreditsVictoryOnceAndClearlyAdvancesToTheNextLevel() throws {
        try withTargetPuzzle(targets: [Cell(row: 0, column: 3)]) { scene, profiles in
            scene.launchShot(angle: 0)
            scene.setActive(false)
            let progress = profiles.makeProgress()
            XCTAssertEqual(progress.levelResults(17).wins, 1)
            XCTAssertNil(progress.checkpoint)
            XCTAssertNil(scene.childNode(withName: "//result-earned"))
            XCTAssertNil(scene.childNode(withName: "//quest-objective"))
            let next = try XCTUnwrap(scene.childNode(withName: "//result-next"))
            XCTAssertTrue(next.children.contains { ($0 as? SKLabelNode)?.text == "Next level" })
            for index in 0..<5 { XCTAssertNotNil(scene.childNode(withName: "//result-star-\(index)")) }
            let rating = try XCTUnwrap(scene.childNode(withName: "//result-star-rating") as? SKLabelNode)
            XCTAssertEqual(rating.text, "5 out of 5 stars")
            let objective = try XCTUnwrap(scene.childNode(withName: "//result-objective-summary") as? SKLabelNode)
            XCTAssertTrue(objective.text?.contains("other bubble didn't need clearing") == true)
            scene.setActive(true)
            scene.handleMenu(["result-next"]); scene.handleMenu(["briefing-play"])
            scene.handleMenu(["result-next"]); scene.handleMenu(["briefing-play"])
            XCTAssertEqual(profiles.makeProgress().levelResults(17).wins, 1)
            XCTAssertEqual(profiles.makeProgress().checkpoint?.level, 18)
            XCTAssertNil(scene.childNode(withName: "//result"))
        }
    }
    @MainActor
    func testLossShowsTheOneLanternStillOnTheBoard() throws {
        try withTargetPuzzle(targets: [Cell(row: 0, column: 3), Cell(row: 0, column: 7)], goalKind: .lanterns, shots: 1) { scene, _ in
            scene.launchShot(angle: 0); scene.setActive(false)
            XCTAssertEqual((scene.childNode(withName: "//result-objective-summary") as? SKLabelNode)?.text, "1 lantern left")
            XCTAssertNotNil(scene.childNode(withName: "//result-detail"))
            XCTAssertNil(scene.childNode(withName: "//result-star-0"))
            XCTAssertNil(scene.childNode(withName: "//result-earned"))
        }
    }

    @MainActor
    func testFinalTryShowsRefillTimerAndReturnsToLevels() throws {
        try withTargetPuzzle(targets: [Cell(row: 0, column: 3), Cell(row: 0, column: 7)], shots: 1) { scene, profiles in
            let progress = profiles.makeProgress()
            for _ in 0..<4 { XCTAssertTrue(progress.takeTry(for: 17)) }
            scene.launchShot(angle: 0); scene.setActive(false); scene.setActive(true)
            XCTAssertEqual(progress.lives(for: 17).available, 0)
            let timer = try XCTUnwrap(scene.childNode(withName: "//result-tries") as? SKLabelNode)
            XCTAssertTrue(timer.text?.contains("+1 in") == true)
            let button = try XCTUnwrap(scene.childNode(withName: "//result-next"))
            XCTAssertTrue(button.children.contains { ($0 as? SKLabelNode)?.text == "Back to levels" })
            // A refill between drawing the button and tapping it must honor its visible action.
            profiles.defaults(for: profiles.active).removeObject(forKey: "levelLives-17")
            scene.handleMenu(["result-next"])
            XCTAssertNotNil(scene.childNode(withName: "//level-grid"))
            XCTAssertNil(scene.childNode(withName: "//level-briefing-card"))
        }
    }

    @MainActor
    func testAnOwnedChallengeRibbonIsNotAnnouncedAgain() throws {
        try withTargetPuzzle(targets: [Cell(row: 0, column: 3)], level: 0, cleared: 20, challenge: true) { scene, profiles in
            profiles.makeProgress().recordChallenge(0)
            scene.launchShot(angle: 0); scene.setActive(false)
            XCTAssertNotNil(scene.childNode(withName: "//result-star-rating"))
            XCTAssertNil(scene.childNode(withName: "//result-earned"))
            XCTAssertTrue(profiles.makeProgress().challengeWon(0))
        }
    }

    @MainActor
    func testResumeOlderPuzzleThenFindNextLevelAndSeeItsStarsOnce() throws {
        try withTargetPuzzle(targets: [Cell(row: 0, column: 3)], level: 11, cleared: 16, start: false) { scene, profiles in
            scene.handleMenu(["briefing-back"])
            let saved = try XCTUnwrap(scene.childNode(withName: "//level-11") as? SKShapeNode)
            let next = try XCTUnwrap(scene.childNode(withName: "//level-16") as? SKShapeNode)
            XCTAssertTrue(saved.children.contains { ($0 as? SKLabelNode)?.text == "Resume" })
            XCTAssertTrue(next.children.contains { ($0 as? SKLabelNode)?.text == "Next level" })
            XCTAssertGreaterThan(saved.lineWidth, next.lineWidth)
            scene.handleMenu(scene.interactionNames(at: saved.convert(.zero, to: scene)))
            scene.handleMenu(["briefing-play"])
            scene.launchShot(angle: 0)
            scene.setActive(false); scene.setActive(true)
            XCTAssertNil(profiles.makeProgress().checkpoint)
            scene.showLevelPage(area: 0)
            let won = try XCTUnwrap(scene.childNode(withName: "//level-11"))
            let rating = try XCTUnwrap(won.children.compactMap { $0 as? SKLabelNode }.first { $0.text?.hasSuffix("★") == true })
            XCTAssertEqual(rating.text, "\(profiles.makeProgress().stars(11))/5 ★")
            XCTAssertEqual(rating.action(forKey: "reveal-earned-stars") != nil, !FestivalStyle.quiet)
            let destination = try XCTUnwrap(scene.childNode(withName: "//level-16"))
            scene.handleMenu(scene.interactionNames(at: destination.convert(.zero, to: scene)))
            XCTAssertNotNil(scene.childNode(withName: "//level-briefing-card"))
            scene.handleMenu(["briefing-back"])
            let revisited = try XCTUnwrap(scene.childNode(withName: "//level-11"))
            XCTAssertFalse(revisited.children.contains { $0.action(forKey: "reveal-earned-stars") != nil })
        }
    }

    @MainActor
    func testSavedChallengeHasItsOwnResumeActionInLevels() throws {
        try withTargetPuzzle(targets: [Cell(row: 0, column: 3)], level: 0, cleared: 20, challenge: true) { scene, profiles in
            scene.showGameMenu()
            let title = try XCTUnwrap(scene.childNode(withName: "//pause-puzzle-title") as? SKLabelNode)
            XCTAssertEqual(title.text, "Challenge • Level 1")
            scene.handleMenu(["home"])
            let play = try XCTUnwrap(scene.childNode(withName: "//start-continue"))
            XCTAssertTrue(play.children.contains { ($0 as? SKLabelNode)?.text == "Resume challenge" })
            scene.handleMenu(["all-levels"])
            let resume = try XCTUnwrap(scene.childNode(withName: "//level-0"))
            XCTAssertFalse(resume.children.contains { ($0 as? SKLabelNode)?.text == "Resume" })
            scene.handleMenu(scene.interactionNames(at: resume.convert(.zero, to: scene)))
            let warning = try XCTUnwrap(scene.childNode(withName: "//replace-warning") as? SKLabelNode)
            XCTAssertTrue(warning.text?.contains("challenge 1") == true)
            scene.handleMenu(["briefing-back"])
            scene.handleMenu(["home"])
            let before = try XCTUnwrap(profiles.makeProgress().checkpoint)
            scene.handleMenu(["start-continue"])
            XCTAssertNil(scene.childNode(withName: "//replace-warning"))
            XCTAssertNil(scene.childNode(withName: "//nav-play"))
            XCTAssertTrue(try XCTUnwrap(scene.childNode(withName: "//rainbow")).isHidden)
            XCTAssertTrue(profiles.makeProgress().checkpoint?.challenge == true)
            XCTAssertEqual(profiles.makeProgress().checkpoint?.shots, before.shots)
        }
    }

    @MainActor
    func testChallengeReturnsToLevelsAndPreservesPendingHelperForRegularPlay() throws {
        try withTargetPuzzle(targets: [Cell(row: 0, column: 3)], level: 0, cleared: 20, challenge: true) { scene, profiles in
            let buddy = try XCTUnwrap(profiles.makeProgress().pendingBuddy)
            scene.launchShot(angle: 0); scene.setActive(false); scene.setActive(true)
            let button = try XCTUnwrap(scene.childNode(withName: "//result-next"))
            XCTAssertTrue(button.children.contains { ($0 as? SKLabelNode)?.text == "Levels" })
            scene.continueAfterResult()
            XCTAssertNil(scene.childNode(withName: "//buddy-later"))
            XCTAssertNil(scene.childNode(withName: "//buddy-choose"))
            XCTAssertNotNil(scene.childNode(withName: "//level-grid"))
            XCTAssertEqual(profiles.makeProgress().pendingBuddy?.id, buddy.id)
        }
    }

    @MainActor
    func testFailureRetriesWithoutInterruptingForAnOlderBuddyUnlock() throws {
        try withTargetPuzzle(targets: [Cell(row: 0, column: 3)], level: 0, cleared: 20, shots: 1, color: 1) { scene, profiles in
            let pending = profiles.makeProgress().pendingBuddy?.id
            scene.launchShot(angle: 0); scene.setActive(false); scene.setActive(true)
            scene.continueAfterResult(); scene.handleMenu(["briefing-play"])
            XCTAssertNil(scene.childNode(withName: "//buddy-choose"))
            XCTAssertEqual(profiles.makeProgress().checkpoint?.level, 0)
            XCTAssertEqual(profiles.makeProgress().pendingBuddy?.id, pending)
        }
    }

    @MainActor
    func testOnlyTheFirstBubbleOfAnAttemptUsesATry() throws {
        try withTargetPuzzle(targets: [Cell(row: 0, column: 7)]) { scene, profiles in
            XCTAssertEqual(profiles.makeProgress().lives(for: 17).available, 5)
            scene.launchShot(angle: 0); scene.setActive(false)
            XCTAssertEqual(profiles.makeProgress().lives(for: 17).available, 4)
            XCTAssertEqual(profiles.makeProgress().attempts(17), 1)
            scene.setActive(true)
            scene.showGameMenu(); scene.handleMenu(["game-map"])
            scene.openCurrentPuzzleFromWelcome()
            scene.launchShot(angle: 0); scene.setActive(false)
            XCTAssertEqual(profiles.makeProgress().checkpoint?.shotsFired, 2)
            XCTAssertEqual(profiles.makeProgress().lives(for: 17).available, 4)
            XCTAssertEqual(profiles.makeProgress().attempts(17), 1)
        }
    }

    @MainActor
    func testLevelBriefingNeedsASeparatePlayTapAndDoesNotUseAShotOrTry() throws {
        try withTargetPuzzle(targets: [Cell(row: 0, column: 7)]) { scene, profiles in
            scene.handleMenu(["home"])
            scene.openCurrentPuzzleFromWelcome()
            XCTAssertNotNil(scene.childNode(withName: "//level-briefing-card"))
            let before = try XCTUnwrap(profiles.makeProgress().checkpoint)
            scene.handleMenu(["level-17"])
            scene.handleMenu(["result-next"])
            XCTAssertNotNil(scene.childNode(withName: "//level-briefing-card"), "Stale map/result taps cannot start a level")
            XCTAssertNil(scene.childNode(withName: "//flying-bubble"))
            XCTAssertEqual(profiles.makeProgress().checkpoint?.shots, before.shots)
            XCTAssertEqual(profiles.makeProgress().lives(for: 17).available, 5)
            scene.handleMenu(["briefing-play"])
            XCTAssertNil(scene.childNode(withName: "//level-briefing-card"))
            XCTAssertNotNil(scene.childNode(withName: "//quest-objective"))
            XCTAssertNil(scene.childNode(withName: "//flying-bubble"))
            XCTAssertEqual(profiles.makeProgress().checkpoint?.shotsFired, 0)
            scene.launchShot(angle: 0); scene.setActive(false)
            XCTAssertEqual(profiles.makeProgress().checkpoint?.shotsFired, 1)
            XCTAssertEqual(profiles.makeProgress().lives(for: 17).available, 4)
        }
    }

    @MainActor
    func testLeavingTheBriefingDoesNotStartAnAttemptAndResumingAnUnstartedPuzzleShowsItAgain() throws {
        try withTargetPuzzle(targets: [Cell(row: 0, column: 7)]) { scene, profiles in
            let before = try XCTUnwrap(profiles.makeProgress().checkpoint)
            scene.handleMenu(["home"]); scene.openCurrentPuzzleFromWelcome()
            XCTAssertNotNil(scene.childNode(withName: "//level-briefing-card"))
            scene.handleMenu(["briefing-back"])
            XCTAssertNotNil(scene.childNode(withName: "//level-grid"))
            XCTAssertEqual(profiles.makeProgress().checkpoint?.shots, before.shots)
            scene.handleMenu(["level-17"])
            XCTAssertNotNil(scene.childNode(withName: "//level-briefing-card"))
            XCTAssertEqual(profiles.makeProgress().lives(for: 17).available, 5)
            scene.handleMenu(["briefing-play"])
            scene.launchShot(angle: 0); scene.setActive(false)
            XCTAssertEqual(profiles.makeProgress().checkpoint?.shots, before.shots - 1)
        }
    }

    @MainActor
    func testMapPreviewsOnlyUnlockedObjectiveLevels() throws {
        try withTargetPuzzle(targets: [Cell(row: 0, column: 7)]) { scene, _ in
            scene.handleMenu(["start-adventure"])
            XCTAssertNotNil(scene.childNode(withName: "//map-objective-6"))
            XCTAssertNil(scene.childNode(withName: "//map-objective-0"))
            XCTAssertNil(scene.childNode(withName: "//map-objective-19"))
        }
    }

    @MainActor
    func testCourtyardVictoryHighlightsNewKeepsakeAndAreaWithoutReawardingReplays() throws {
        for cleared in [19, 20] {
            try withTargetPuzzle(targets: [Cell(row: 0, column: 3)], level: 19, cleared: cleared) { scene, profiles in
                scene.launchShot(angle: 0); scene.setActive(false)
                XCTAssertTrue(profiles.makeProgress().hasSouvenir(area: 0))
                var words: [String] = []
                scene.enumerateChildNodes(withName: "//*") { node, _ in
                    if let text = (node as? SKLabelNode)?.text { words.append(text) }
                }
                let score = try XCTUnwrap(scene.childNode(withName: "//result-score") as? SKLabelNode)
                XCTAssertEqual(score.text?.contains("Blossom charm saved in Album"), cleared == 19)
                let rating = try XCTUnwrap(scene.childNode(withName: "//result-star-rating") as? SKLabelNode)
                XCTAssertEqual(rating.text?.contains("+1 Festival spin"), cleared == 19)
                XCTAssertLessThanOrEqual(rating.frame.width, 305)
                XCTAssertEqual(profiles.makeProgress().adventure.availableSpins, 4)
                XCTAssertFalse(words.contains { $0.contains("Discovered:") })
            }
        }
    }

    @MainActor
    func testReadingTheLevelBriefingDoesNotPrematurelyLearnAnObstacle() throws {
        try withTargetPuzzle(targets: [Cell(row: 0, column: 7)], level: 15, start: false) { scene, profiles in
            let progress = profiles.makeProgress()
            let summary = try XCTUnwrap(scene.childNode(withName: "//briefing-objective-summary") as? SKLabelNode)
            XCTAssertTrue(summary.text?.contains("Fewer shots: plan each match.") == true)
            XCTAssertFalse(progress.hasLearnedObstacle("precision"), "Reading alone does not acknowledge a lesson")
            scene.handleMenu(["briefing-back"])
            XCTAssertFalse(progress.hasLearnedObstacle("precision"), "Backing out leaves the lesson unacknowledged")
            scene.handleMenu(["level-15"])
            XCTAssertFalse(progress.hasLearnedObstacle("precision"))
            scene.handleMenu(["briefing-play"])
            XCTAssertTrue(progress.hasLearnedObstacle("precision"), "Play explicitly acknowledges the preview")
            XCTAssertNil(scene.childNode(withName: "//puzzle-coach"))
            XCTAssertEqual(progress.checkpoint?.shotsFired, 0)
            scene.launchShot(angle: 0); scene.setActive(false)
            XCTAssertTrue(progress.hasLearnedObstacle("precision"))
        }
    }

    @MainActor
    func testShotsAreIntegratedIntoFixedCannonHousing() throws {
        try withTargetPuzzle(targets: [Cell(row: 0, column: 7)]) { scene, _ in
            let objective = try XCTUnwrap(scene.childNode(withName: "//quest-objective"))
            XCTAssertTrue(scene.interactionNames(at: objective.convert(.zero, to: scene)).contains("quest-objective"))
            XCTAssertEqual((objective.childNode(withName: "goal-count") as? SKLabelNode)?.text, "0/1")
            scene.showObjectives()
            XCTAssertTrue(objective.parent?.isPaused == true)
            scene.handleMenu(["objective-close"])
            XCTAssertTrue(objective.parent?.isPaused == false)
            let counter = try XCTUnwrap(scene.childNode(withName: "//shots-counter"))
            XCTAssertEqual(counter.position, CGPoint(x: 195, y: 126))
            XCTAssertEqual(counter.zRotation, 0)
            XCTAssertEqual(counter.position.x, CGFloat(BubbleGeometry.origin.x))
            XCTAssertNotNil(scene.childNode(withName: "//cannon-housing-neck"))
            let settings = try XCTUnwrap(scene.childNode(withName: "//game-menu") as? SKShapeNode)
            XCTAssertEqual(settings.position, GameplayHUDLayout.settingsCenter)
            XCTAssertGreaterThanOrEqual(try XCTUnwrap(settings.path).boundingBox.width, 48)
            XCTAssertTrue(scene.interactionNames(at: GameplayHUDLayout.settingsCenter).contains("game-menu"))
            XCTAssertLessThan(counter.position.y + 18, CGFloat(BubbleGeometry.lossLine), "Utilities stay below the board")
            XCTAssertEqual((counter.childNode(withName: "shots-caption") as? SKLabelNode)?.text, "SHOTS LEFT")
            XCTAssertGreaterThan(counter.position.y - 19, 105, "Housing clears the booster artwork")
            XCTAssertNotNil(scene.childNode(withName: "//control-dock"))
            let platform = try XCTUnwrap(scene.childNode(withName: "//character-platform") as? SKShapeNode)
            XCTAssertEqual(platform.position, CGPoint(x: 195, y: 50))
            let lightWood = try XCTUnwrap(scene.childNode(withName: "//light-wood-platform") as? SKShapeNode)
            XCTAssertEqual(lightWood.position, CGPoint(x: 195, y: 101))
            XCTAssertNil(scene.childNode(withName: "//booster-heading"))
            let tray = try XCTUnwrap(scene.childNode(withName: "//booster-tray"))
            let rainbow = try XCTUnwrap(scene.childNode(withName: "//rainbow"))
            let bomb = try XCTUnwrap(scene.childNode(withName: "//bomb"))
            XCTAssertEqual(tray.position, CGPoint(x: 296.5, y: 76))
            XCTAssertGreaterThan(rainbow.position.x - 25, tray.position.x - 65)
            XCTAssertLessThan(bomb.position.x + 27, tray.position.x + 65)
            XCTAssertNil(rainbow.childNode(withName: "booster-name"))
            XCTAssertNil(bomb.childNode(withName: "booster-name"))
            XCTAssertEqual(rainbow.position.x, 263)
            XCTAssertEqual(bomb.position.x, 330)
            XCTAssertEqual((bomb.position.x + rainbow.position.x) / 2, tray.position.x)
            XCTAssertGreaterThan(bomb.position.x - rainbow.position.x, 60)
            XCTAssertLessThan(bomb.position.y + 21, counter.position.y - 19, "Booster artwork clears the enlarged cannon housing")
        }
    }

    @MainActor
    func testRescueBadgesKeepMatchingSymbolVisibleAndStayInsideTheirOwnBubble() throws {
        for kind in [PuzzleObjective.lanterns, .charms, .ceiling] {
            try withTargetPuzzle(targets: [Cell(row: 0, column: 3)], goalKind: kind) { scene, _ in
                let badge = try XCTUnwrap(scene.childNode(withName: "//puzzle-target") as? SKShapeNode)
                XCTAssertNotNil((badge.parent as? SKSpriteNode)?.texture)
                XCTAssertNotNil(badge.childNode(withName: "rescue-object"))
                let distance = hypot(badge.position.x, badge.position.y)
                let radius = (try XCTUnwrap(badge.path).boundingBox.width + badge.lineWidth) / 2
                XCTAssertGreaterThan(distance - radius, 6)
                XCTAssertLessThanOrEqual(distance + radius, CGFloat(BubbleGeometry.radius))
                scene.launchShot(angle: 0); scene.setActive(false)
                XCTAssertNotNil(scene.childNode(withName: "//result-objective-icon"))
                if kind == .lanterns {
                    XCTAssertNotNil(scene.childNode(withName: "//rescue-window"))
                } else {
                    let flight = try XCTUnwrap(scene.childNode(withName: "//rescue-flight"))
                    let result = try XCTUnwrap(scene.childNode(withName: "//result"))
                    XCTAssertTrue(flight.parent === result.parent)
                    XCTAssertLessThan(flight.zPosition, result.zPosition)
                }
            }
        }
    }

    @MainActor
    func testResidentCheersAtFirstMilestoneButNotOnReplay() throws {
        try withTargetPuzzle(targets: [Cell(row: 0, column: 3)], level: 4, cleared: 4) { scene, _ in
            scene.launchShot(angle: 0); scene.setActive(false)
            XCTAssertNotNil(scene.childNode(withName: "//milestone-resident"))
            let words = try XCTUnwrap(scene.childNode(withName: "//result-detail") as? SKLabelNode)
            XCTAssertTrue(words.text?.contains("Hana: 5 levels cleared!") == true)
        }
        try withTargetPuzzle(targets: [Cell(row: 0, column: 3)], level: 4, cleared: 5) { scene, _ in
            scene.launchShot(angle: 0); scene.setActive(false)
            XCTAssertNil(scene.childNode(withName: "//milestone-resident"))
        }
    }

}
