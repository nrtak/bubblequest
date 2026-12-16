import XCTest
import SpriteKit
@testable import BubbleQuest

final class FestivalEventTests: XCTestCase {
    @MainActor
    func testLaterFinalesUseTheirLocalTargetsEvenAfterResuming() throws {
        let destinations = [119: "boat", 139: "teacup", 159: "kite", 179: "lantern", 199: "banner", 219: "fan"]
        for (index, noun) in destinations {
            let event = try XCTUnwrap(FestivalEvent.forLevel(index))
            let mission = FestivalMission(event: event, level: index)
            XCTAssertEqual(mission.targetNoun(count: 1), noun)
            XCTAssertEqual(mission.objective, event.objective)
            XCTAssertTrue(mission.instruction.contains(noun + "s"))
            try withSavedEvent(index: index) { scene, progress in
                let saved = try XCTUnwrap(progress.checkpoint)
                XCTAssertEqual((scene.childNode(withName: "//goal-title") as? SKLabelNode)?.text, mission.hudTitle)
                scene.showGameMenu()
                scene.handleMenu(["pause-objective"])
                let help = try XCTUnwrap(scene.childNode(withName: "//objective-instructions") as? SKLabelNode)
                XCTAssertTrue(help.text?.contains("4 of 4 " + noun + "s") == true)
                XCTAssertEqual(progress.checkpoint?.goal, saved.goal)
                XCTAssertEqual(progress.checkpoint?.shots, saved.shots)
            }
        }
    }

    @MainActor
    func testPauseGoalOpensMatchingEventHelpWithoutUsingShotsOrTries() throws {
        for index in [19, 39, 59, 79, 99] {
            try withSavedEvent(index: index) { scene, progress in
                let event = try XCTUnwrap(FestivalEvent.forLevel(index))
                let before = try XCTUnwrap(progress.checkpoint)
                scene.showGameMenu()
                let row = try XCTUnwrap(scene.childNode(withName: "//pause-objective"))
                let resume = try XCTUnwrap(scene.childNode(withName: "//game-resume"))
                XCTAssertFalse(row.calculateAccumulatedFrame().intersects(resume.calculateAccumulatedFrame()))
                let text = try XCTUnwrap(row.childNode(withName: "pause-objective-text") as? SKLabelNode)
                XCTAssertTrue(text.text?.contains(event.mission) == true)
                XCTAssertTrue(scene.interactionNames(at: row.convert(.zero, to: scene)).contains("pause-objective"))
                scene.handleMenu(["pause-objective"])
                XCTAssertEqual((scene.childNode(withName: "//objective-title") as? SKLabelNode)?.text, event.mission)
                let help = try XCTUnwrap(scene.childNode(withName: "//objective-instructions") as? SKLabelNode)
                XCTAssertTrue(help.text?.contains(event.instruction) == true)
                XCTAssertTrue(help.text?.contains("over time and every few shots") == true)
                XCTAssertTrue(help.text?.contains("Opening a menu pauses the press") == true)
                if event.objective != .clear {
                    XCTAssertTrue(help.text?.contains("4 of 4 " + event.targetNoun(count: 4)) == true)
                }
                XCTAssertEqual(progress.checkpoint?.shots, before.shots)
                XCTAssertEqual(progress.checkpoint?.goal, before.goal)
                XCTAssertEqual(progress.lives(for: index).available, 5)
                scene.handleMenu(["objective-back"])
                XCTAssertNotNil(scene.childNode(withName: "//game-resume"))
                scene.handleMenu(["game-resume"])
                XCTAssertNil(scene.childNode(withName: "//objective-instructions"))
                XCTAssertNil(scene.childNode(withName: "//flying-bubble"))
            }
        }
    }

    @MainActor
    func testLegacyFinalePauseKeepsItsSavedClearBoardInstructions() throws {
        try withSavedEvent(index: 79, legacy: true) { scene, progress in
            scene.showGameMenu(); scene.handleMenu(["pause-objective"])
            XCTAssertEqual((scene.childNode(withName: "//objective-title") as? SKLabelNode)?.text, PuzzleObjective.clear.title)
            let help = try XCTUnwrap(scene.childNode(withName: "//objective-instructions") as? SKLabelNode)
            XCTAssertFalse(help.text?.contains("baskets") == true)
            XCTAssertEqual(progress.checkpoint?.balanceVersion, 6)
            XCTAssertEqual(progress.checkpoint?.goal, PuzzleGoal())
        }
    }

    func testAllElevenFinalesHaveValidDistinctEventBoards() throws {
        for index in stride(from: 19, to: LevelCatalog.levelCount, by: 20) {
            let event = try XCTUnwrap(FestivalEvent.forLevel(index))
            let base = LevelCatalog.level(index)
            XCTAssertEqual(Set(base.initialBubbles.keys), Set(event.bubbles.keys))
            XCTAssertEqual(Set(base.initialBubbles.values).count, Set(event.bubbles.values).count)
            for color in Set(event.bubbles.values) {
                let groupColors = Set(base.initialBubbles.filter { event.bubbles[$0.key] == color }.values)
                XCTAssertEqual(groupColors.count, 1, "Keep authored color groups intact when varying a later finale.")
            }
            XCTAssertEqual(base.goal, event.goal)
            XCTAssertTrue(base.goal.isValid(on: base.board))
            XCTAssertTrue(base.initialArmor.isDisjoint(with: base.goal.remaining))
            XCTAssertTrue(base.initialBlockers.isDisjoint(with: base.goal.remaining))
            for seed in 1...6 {
                let level = base.randomized(seed: UInt64(seed))
                let anchored = level.initialBubbles.keys.filter { $0.row == 0 }.reduce(into: Set<Cell>()) {
                    $0.formUnion(level.board.connected(from: $1, matchingColor: false))
                }
                XCTAssertEqual(anchored, Set(level.initialBubbles.keys))
                XCTAssertEqual(Set(level.initialBubbles.keys), Set(event.bubbles.keys))
                XCTAssertEqual(level.initialSpecials, event.specials)
                let checkpoint = GameCheckpoint(level: index, board: level.board, shots: level.shots, score: 0,
                                                current: 0, next: 1, bag: [], rainbow: 1, bomb: 1,
                                                play: QuestPlay(), layoutSeed: UInt64(seed), goal: level.goal)
                XCTAssertNotNil(checkpoint.board)
            }
        }
        XCTAssertEqual(Set(FestivalEvent.allCases.map { Set($0.bubbles.keys) }).count, 5)
    }

    func testSignatureBoardsKeepTheirSilhouettesTargetsAndSupportsOnReplay() throws {
        var shapes = Set<Set<Cell>>()
        for index in stride(from: 14, to: LevelCatalog.levelCount, by: 20) {
            let puzzle = try XCTUnwrap(SignaturePuzzle.forLevel(index))
            let base = LevelCatalog.level(index)
            XCTAssertTrue(shapes.insert(Set(base.initialBubbles.keys)).inserted)
            for seed in 1...4 {
                let level = base.randomized(seed: UInt64(seed))
                XCTAssertEqual(Set(level.initialBubbles.keys), Set(puzzle.bubbles.keys))
                XCTAssertEqual(level.goal, puzzle.goal)
                XCTAssertTrue(level.goal.isValid(on: level.board))
                XCTAssertTrue(level.initialArmor.isDisjoint(with: level.goal.remaining))
            }
        }
        XCTAssertEqual(shapes.count, LevelCatalog.areas.count)
    }

    @MainActor
    func testPinwheelGuidePredictsTheSettledShotThroughTheGapAndOffEitherWall() throws {
        let index = 34
        let level = LevelCatalog.level(index)
        for (angle, landing, color, expectedFreed) in [
            (0.0, Cell(row: 0, column: 3), 3, 0),
            (-0.41, Cell(row: 3, column: -1), 0, 2),
            (0.41, Cell(row: 3, column: 7), 1, 2)
        ] {
            try withSavedEvent(index: index, current: color) { scene, progress in
                let aim = CGPoint(x: 195 + tan(angle) * 210, y: 386)
                scene.updateAim(aim)
                let hint = try XCTUnwrap(scene.childNode(withName: "//aim-landing"))
                let point = BubbleGeometry.point(landing)
                XCTAssertEqual(hint.position.x, point.x, accuracy: 0.01)
                XCTAssertEqual(hint.position.y, point.y, accuracy: 0.01)
                var expected = level.board
                let placed = expected.place(.color(color), at: landing)
                let removed = placed.matched.union(placed.dropped)
                XCTAssertEqual(level.goal.remaining.intersection(removed).count, expectedFreed)
                scene.releaseAim(at: CGPoint(x: aim.x + 6, y: aim.y - 3))
                XCTAssertNotNil(scene.childNode(withName: "//flying-bubble"))
                scene.setActive(false) // Commits the real in-flight shot.
                let saved = try XCTUnwrap(progress.checkpoint)
                XCTAssertEqual(saved.board?.bubbles, expected.bubbles)
                XCTAssertEqual(saved.goal?.remaining, level.goal.remaining.subtracting(removed))
                XCTAssertEqual(saved.shotsFired, 1)
                XCTAssertEqual(saved.bankMatches, angle == 0 ? 0 : 1)
            }
        }
    }

    @MainActor
    func testLastPinwheelBankLightsThePavilionAndCommitsVictory() throws {
        let level = LevelCatalog.level(34)
        var board = level.board
        var goal = level.goal
        let first = board.place(.color(0), at: Cell(row: 3, column: -1))
        goal.collect(first.matched.union(first.dropped))
        XCTAssertEqual(goal.remaining.count, 2)
        try withSavedEvent(index: 34, current: 1, board: board, goal: goal) { scene, progress in
            scene.launchShot(angle: 0.41)
            scene.setActive(false)
            let window = try XCTUnwrap(scene.childNode(withName: "//rescue-window"))
            scene.dismissCelebrationEffects()
            XCTAssertEqual(window.alpha, 1)
            XCTAssertNil(scene.childNode(withName: "//last-lantern-flight"))
            XCTAssertNotNil(scene.childNode(withName: "//result-next"))
            XCTAssertGreaterThan(progress.stars(34), 0)
            XCTAssertNil(progress.checkpoint)
        }
    }

    func testLanternMatchLightsAChainAndDropsItsLowerBranches() {
        let event = FestivalEvent.lanternWalk
        var board = BubbleBoard(bubbles: event.bubbles, specials: event.specials, armor: event.armor)
        let result = board.place(.color(0), at: Cell(row: 3, column: 2))
        XCTAssertGreaterThanOrEqual(result.matched.intersection(Set(event.specials.keys)).count, 2)
        XCTAssertFalse(result.dropped.isEmpty)
    }

    func testFireworksMatchDetonatesAtLeastThreeConnectedSparks() {
        let event = FestivalEvent.fireworks
        var board = BubbleBoard(bubbles: event.bubbles, specials: event.specials, armor: event.armor)
        let result = board.place(.color(1), at: Cell(row: 7, column: 1))
        XCTAssertGreaterThanOrEqual(result.matched.intersection(Set(event.specials.keys)).count, 3)
    }

    func testPicnicSupportMatchDropsABasketBranchAndOneBombCannotWin() {
        let event = FestivalEvent.picnic
        let original = BubbleBoard(bubbles: event.bubbles, armor: event.armor)
        var board = original
        let result = board.place(.color(0), at: Cell(row: 1, column: 2))
        XCTAssertGreaterThanOrEqual(result.dropped.count, 4)
        XCTAssertFalse(result.dropped.isDisjoint(with: event.goal.remaining))
        for cell in (0..<BubbleBoard.rows).flatMap({ row in (-1..<8).map { Cell(row: row, column: $0) } })
            where BubbleBoard.valid(cell) && original.bubbles[cell] == nil {
            var candidate = original
            var goal = event.goal
            let bomb = candidate.place(.bomb, at: cell)
            goal.collect(bomb.matched.union(bomb.dropped))
            XCTAssertFalse(goal.completed(on: candidate), "One bomb should not finish the entire picnic at \(cell)")
        }
    }

    func testParadeLeavesBankRoutesAroundItsWoodenGates() {
        let level = LevelCatalog.level(39)
        XCTAssertFalse(level.initialBlockers.isEmpty)
        let bankRoutes = stride(from: -1.2, through: 1.2, by: 0.05).map { BubbleGeometry.flight(angle: $0, board: level.board) }
            .filter { !$0.bounces.isEmpty && $0.landing != nil }
        XCTAssertFalse(bankRoutes.isEmpty)
        XCTAssertEqual(level.goal.remaining.count, 4)
    }

    func testLegacyAttemptKeepsItsSavedBoardGoalBudgetAndVersion() throws {
        let oldBoard = BubbleBoard(bubbles: [Cell(row: 0, column: 0): 0, Cell(row: 0, column: 7): 1])
        let oldGoal = PuzzleGoal(kind: .ceiling, targets: Set(oldBoard.bubbles.keys))
        let saved = GameCheckpoint(level: 59, board: oldBoard, shots: 13, score: 100,
                                   current: 0, next: 1, bag: [], rainbow: 1, bomb: 1, play: QuestPlay(),
                                   shotsFired: 2, goal: oldGoal, balanceVersion: 6, shotBudget: 21)
        let restored = try JSONDecoder().decode(GameCheckpoint.self, from: JSONEncoder().encode(saved))
        XCTAssertEqual(restored.board?.bubbles, oldBoard.bubbles)
        XCTAssertEqual(restored.goal, oldGoal)
        XCTAssertEqual(restored.shotBudget, 21)
        XCTAssertEqual(restored.balanceVersion, 6)
        XCTAssertNotEqual(restored.goal, LevelCatalog.level(59).goal)
    }

    @MainActor
    private func withSavedEvent(index: Int, legacy: Bool = false, current: Int = 0,
                                board: BubbleBoard? = nil, goal: PuzzleGoal? = nil,
                                check: (FestivalScene, GameProgress) throws -> Void) throws {
        let suite = "EventHelp-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(suite)
        defer { defaults.removePersistentDomain(forName: suite); try? FileManager.default.removeItem(at: directory) }
        let profiles = GameProfiles(registry: defaults, directory: directory, namespace: suite)
        let progress = profiles.makeProgress()
        progress.tutorialSeen = true; progress.practiceDone = true
        progress.recordVictory(index: index - 1, score: 100, stars: 1)
        progress.markCourtyardWelcomed(index / LevelCatalog.levelsPerArea)
        for special in [SpecialBubble.lantern, .riverPearl, .blossomSpark] { progress.markLearned(special) }
        progress.learnObstacle("armor"); progress.learnObstacle("wood-removal")
        let level = LevelCatalog.level(index)
        progress.save(GameCheckpoint(level: index, board: board ?? level.board, shots: level.shots, score: 0,
                                     current: current, next: 1, bag: [], rainbow: 1, bomb: 1, play: QuestPlay(),
                                     goal: legacy ? PuzzleGoal() : (goal ?? level.goal), balanceVersion: legacy ? 6 : GameLevel.balanceVersion))
        let scene = FestivalScene(size: CGSize(width: 390, height: 844), profiles: profiles)
        let view = SKView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        view.presentScene(scene); defer { view.presentScene(nil) }
        scene.openCurrentPuzzleFromWelcome(); scene.handleMenu(["briefing-play"])
        try check(scene, progress)
    }
}
