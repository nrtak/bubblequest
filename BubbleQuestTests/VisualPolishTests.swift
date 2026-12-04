import XCTest
import SpriteKit
import UIKit
@testable import BubbleQuest

final class VisualPolishTests: XCTestCase {
    @MainActor
    func testEveryQuietGameplayPaintingFillsTheScreenWithoutStretching() throws {
        try withScene { scene, _, profiles in
            let progress = profiles.makeProgress()
            progress.recordVictory(index: LevelCatalog.levelCount - 1, score: 100, stars: 1)
            for kind in [SpecialBubble.lantern, .riverPearl, .blossomSpark] { progress.markLearned(kind) }
            var seen = Set<String>()
            for level in LevelCatalog.levels where seen.insert(level.gameplayBackground).inserted {
                if seen.count == 1 {
                    scene.handleMenu(["start-continue"])
                } else {
                    scene.showGameMenu()
                    scene.handleMenu(["game-map"])
                }
                scene.showLevelPage(area: level.index / LevelCatalog.levelsPerArea)
                XCTAssertNotNil(scene.childNode(withName: "//level-\(level.index)"))
                scene.handleMenu(["level-\(level.index)"])
                XCTAssertNotNil(scene.childNode(withName: "//level-briefing-card"))
                scene.handleMenu(["briefing-play"])
                let backdrop = try XCTUnwrap(scene.childNode(withName: "//gameplay-background") as? SKSpriteNode)
                let texture = try XCTUnwrap(backdrop.texture)
                let image = try XCTUnwrap(UIImage(named: level.gameplayBackground))
                XCTAssertEqual(texture.size().width / texture.size().height, image.size.width / image.size.height, accuracy: 0.001)
                XCTAssertEqual(backdrop.size.width / backdrop.size.height, image.size.width / image.size.height, accuracy: 0.001)
                XCTAssertTrue(backdrop.frame.insetBy(dx: -0.01, dy: -0.01).contains(CGRect(origin: .zero, size: scene.size)), "No empty borders for \(level.gameplayBackground)")
            }
            XCTAssertEqual(seen.count, 9)
        }
    }

    @MainActor
    func testEveryFestivalGreetingFramesTheResidentWithTheLocalProject() throws {
        try withScene { scene, _, profiles in
            let progress = profiles.makeProgress()
            progress.recordVictory(index: LevelCatalog.levelCount - 1, score: 100, stars: 1)

            func checkGreeting(id: String, area: Int, button: String) throws {
                let resident = try XCTUnwrap(scene.childNode(withName: "//visit-portrait-" + id) as? SKSpriteNode)
                let crop = try XCTUnwrap(resident.parent as? SKCropNode)
                let mask = try XCTUnwrap(crop.maskNode)
                let status = try XCTUnwrap(progress.festivalProject(area: area))
                let building = try XCTUnwrap(crop.childNode(withName: "project-construction-stage-\(status.stage)"))
                XCTAssertNotNil(building.childNode(withName: "//project-feature-\(status.project.displayStyle)"))
                XCTAssertGreaterThan(resident.size.height, 300)
                XCTAssertLessThan(resident.frame.maxY, mask.frame.maxY)
                XCTAssertLessThanOrEqual(resident.frame.minY, mask.frame.minY)
                let control = try XCTUnwrap(scene.childNode(withName: "//" + button))
                XCTAssertLessThan(control.frame.maxY, mask.frame.minY)
                let speech = try XCTUnwrap(scene.childNode(withName: "//resident-speech"))
                let words = try XCTUnwrap(speech.childNode(withName: "resident-speech-text") as? SKLabelNode)
                let scenery = try XCTUnwrap(scene.childNode(withName: "//visit-scenery") as? SKSpriteNode)
                XCTAssertTrue(scenery.frame.insetBy(dx: -0.01, dy: -0.01).contains(CGRect(origin: .zero, size: scene.size)))
                XCTAssertEqual(resident.frame.midX, speech.position.x, accuracy: 0.01)
                XCTAssertGreaterThan(resident.frame.minX, 0)
                XCTAssertLessThan(resident.frame.maxX, scene.size.width)
                let sibling = button == "dialogue-next" ? "dialogue-back" : "neighbors"
                if let other = scene.childNode(withName: "//" + sibling) {
                    XCTAssertEqual(other.position.y, control.position.y)
                    XCTAssertFalse(other.frame.intersects(control.frame))
                } else {
                    XCTAssertEqual(control.position.x, speech.position.x)
                    XCTAssertEqual((control.children.first as? SKLabelNode)?.text, "Done")
                }
                for device in [CGSize(width: 375, height: 667), CGSize(width: 768, height: 1024)] {
                    let scale = min(device.width / scene.size.width, device.height / scene.size.height)
                    XCTAssertGreaterThanOrEqual(control.frame.height * scale, 44)
                }
                XCTAssertNotNil(scenery.texture)
                XCTAssertGreaterThan(speech.frame.maxY, mask.frame.minY)
                XCTAssertLessThan(speech.calculateAccumulatedFrame().maxY, mask.frame.minY + 24)
                XCTAssertGreaterThan(speech.zPosition, resident.zPosition)
                XCTAssertGreaterThan(speech.frame.minY, control.frame.maxY)
                XCTAssertGreaterThanOrEqual(words.fontSize, 16)
                XCTAssertGreaterThan(words.frame.minY, -70)
                XCTAssertLessThan(words.frame.maxY, 25)
                XCTAssertLessThan(words.frame.maxX, 161)
            }

            for host in FestivalHost.all {
                let status = try XCTUnwrap(progress.festivalProject(area: host.area))
                for stage in 0...4 {
                    let display = scene.projectDisplay(status.project, stage: stage, includeGuests: false)
                    XCTAssertEqual(display.childNode(withName: "//canopy-emblem") != nil, stage > 0 && host.area < 3)
                }
                scene.showHost(host)
                XCTAssertEqual((scene.childNode(withName: "//dialogue-back")?.children.first as? SKLabelNode)?.text, "Close")
                try checkGreeting(id: host.id, area: host.area, button: "dialogue-next")
                scene.handleMenu(["dialogue-next"])
                XCTAssertEqual((scene.childNode(withName: "//dialogue-back")?.children.first as? SKLabelNode)?.text, "Back")
                try checkGreeting(id: host.id, area: host.area, button: "dialogue-next")
                scene.handleMenu(["dialogue-next"])
                scene.showHost(host)
                XCTAssertNil(scene.childNode(withName: "//dialogue-back"))
                XCTAssertEqual((scene.childNode(withName: "//resident-speech-text") as? SKLabelNode)?.text, host.greeting)
                try checkGreeting(id: host.id, area: host.area, button: "dialogue-next")
                scene.handleMenu(["dialogue-next"])
            }
            for neighbor in FestivalNeighbor.all {
                scene.showNeighbor(neighbor)
                try checkGreeting(id: neighbor.id, area: neighbor.area, button: "neighbor-back")
                scene.showNeighbor(neighbor)
                XCTAssertEqual((scene.childNode(withName: "//resident-speech-text") as? SKLabelNode)?.text, neighbor.greeting)
                try checkGreeting(id: neighbor.id, area: neighbor.area, button: "neighbor-back")
            }
        }
    }

    @MainActor
    func testNeighborListStaysInTheAreaOfTheCharacterJustMet() throws {
        try withScene { scene, _, profiles in
            let progress = profiles.makeProgress()
            progress.recordVictory(index: 139, score: 100, stars: 1)
            let shota = try XCTUnwrap(FestivalNeighbor.all.first { $0.name == "Shota" })
            scene.showNeighbor(shota)
            scene.handleMenu(["neighbors"])
            XCTAssertNotNil(scene.childNode(withName: "//neighbor-souta"))
            XCTAssertNil(scene.childNode(withName: "//neighbor-miki"))
        }
    }

    @MainActor
    func testLeftHandControlsMoveBoostersTogetherAndRestoreDefault() throws {
        try withScene { scene, _, profiles in
            scene.closeMenu()
            let rainbow = try XCTUnwrap(scene.childNode(withName: "//rainbow"))
            let bomb = try XCTUnwrap(scene.childNode(withName: "//bomb"))
            let start = [rainbow.position, bomb.position]
            scene.handleMenu(["settings"])
            scene.handleMenu(["control-settings"])
            scene.handleMenu(["setting-leftHandedEnabled"])
            scene.closeMenu()
            let pause = try XCTUnwrap(scene.childNode(withName: "//game-menu"))
            XCTAssertGreaterThan(pause.position.x, 260)
            XCTAssertTrue(scene.interactionNames(at: pause.position).contains("game-menu"))
            XCTAssertLessThan(rainbow.position.x, 150)
            XCTAssertLessThan(bomb.position.x, 150)
            XCTAssertEqual(abs(rainbow.position.x - bomb.position.x), 67)
            XCTAssertTrue(scene.interactionNames(at: rainbow.position).contains("rainbow"))
            XCTAssertTrue(scene.interactionNames(at: bomb.position).contains("bomb"))
            scene.handleMenu(["settings"])
            scene.handleMenu(["control-settings"])
            scene.handleMenu(["setting-leftHandedEnabled"])
            scene.closeMenu()
            XCTAssertEqual([rainbow.position, bomb.position], start)
            XCTAssertEqual(pause.position, GameplayHUDLayout.settingsCenter)
        }
    }

    @MainActor
    func testSelectingNormalMapLevelDoesNotResumeSavedChallenge() throws {
        try withScene { scene, _, profiles in
            let progress = profiles.makeProgress()
            let level = LevelCatalog.level(0)
            progress.save(GameCheckpoint(level: 0, board: level.board, shots: 12, score: 0,
                                         current: 0, next: 1, bag: [], rainbow: 0, bomb: 0,
                                         play: QuestPlay(), challenge: true, freeRainbow: false,
                                         freeBomb: false, shotBudget: 12))
            scene.handleMenu(["start-adventure"])
            scene.handleMenu(["level-0"]); scene.handleMenu(["briefing-play"])
            let normal = try XCTUnwrap(profiles.makeProgress().checkpoint)
            XCTAssertEqual(normal.challenge, false)
            XCTAssertEqual(normal.shotBudget, level.shots)
            XCTAssertEqual(normal.freeRainbow, true)
            XCTAssertEqual(progress.lives(for: 0).available, 5)
        }
    }

    @MainActor
    private func withScene(size: CGSize = CGSize(width: 390, height: 844), configure: (GameProgress) throws -> Void = { _ in }, check: (FestivalScene, SKView, GameProfiles) throws -> Void) throws {
        let suite = "VisualPolish-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(suite)
        defer { defaults.removePersistentDomain(forName: suite); try? FileManager.default.removeItem(at: directory) }
        let profiles = GameProfiles(registry: defaults, directory: directory, namespace: suite)
        let progress = profiles.makeProgress(); progress.tutorialSeen = true; progress.practiceDone = true
        try configure(progress)
        let scene = FestivalScene(size: CGSize(width: 390, height: 844), profiles: profiles)
        scene.scaleMode = .aspectFit
        let view = SKView(frame: CGRect(origin: .zero, size: size))
        view.presentScene(scene); defer { view.presentScene(nil) }
        try check(scene, view, profiles)
    }

    @MainActor
    private func sceneFrame(_ node: SKNode, in scene: SKScene) -> CGRect {
        guard let parent = node.parent else { return .zero }
        let box = node.calculateAccumulatedFrame()
        let a = parent.convert(CGPoint(x: box.minX, y: box.minY), to: scene)
        let b = parent.convert(CGPoint(x: box.maxX, y: box.maxY), to: scene)
        return CGRect(x: a.x, y: a.y, width: b.x - a.x, height: b.y - a.y)
    }

    @MainActor
    func testTitleAndGameplayClearStatusAreasAcrossIPhoneSizes() throws {
        let phones: [(CGSize, CGFloat)] = [
            (CGSize(width: 375, height: 667), 20),
            (CGSize(width: 390, height: 844), 59),
            (CGSize(width: 393, height: 852), 59),
            (CGSize(width: 402, height: 874), 62),
            (CGSize(width: 430, height: 932), 62)
        ]
        for (size, topInset) in phones {
            try withScene(size: size) { scene, _, _ in
                let mark = try XCTUnwrap(scene.childNode(withName: "//title-illustration"))
                XCTAssertNil(scene.childNode(withName: "//title-cast"), "Keep one main portrait instead of duplicating it inside the menu.")
                XCTAssertNil(scene.childNode(withName: "//start-menu-heading"))
                let resume = try XCTUnwrap(scene.childNode(withName: "//start-continue"))
                let profile = try XCTUnwrap(scene.childNode(withName: "//profile-picker"))
                let settings = try XCTUnwrap(scene.childNode(withName: "//settings"))
                XCTAssertGreaterThan(sceneFrame(mark, in: scene).minY, sceneFrame(profile, in: scene).maxY + 20)
                XCTAssertGreaterThan(sceneFrame(profile, in: scene).minY, sceneFrame(resume, in: scene).maxY + 20)
                XCTAssertGreaterThan(sceneFrame(resume, in: scene).minY, sceneFrame(settings, in: scene).maxY + 20)
                let top = scene.convertPoint(toView: CGPoint(x: 195, y: sceneFrame(mark, in: scene).maxY)).y
                XCTAssertGreaterThanOrEqual(top + 0.01, topInset + 6, "Allow subpixel conversion rounding")
                scene.closeMenu()
                XCTAssertNil(scene.childNode(withName: "//quest-objective"))
                let gear = try XCTUnwrap(scene.childNode(withName: "//game-menu"))
                XCTAssertTrue(scene.interactionNames(at: gear.position).contains("game-menu"))
                let widthScale = min(size.width / 390, size.height / 844)
                let touch = CGPoint(x: gear.position.x, y: gear.position.y - min(24, 21 / widthScale))
                XCTAssertTrue(scene.interactionNames(at: touch).contains("game-menu"))
            }
        }
    }

    @MainActor
    func testWoodAndHousingShareCachedFinishesWithoutObscuringGlass() throws {
        try withScene { scene, _, _ in
            scene.openCurrentPuzzleFromWelcome()
            scene.handleMenu(["briefing-play"])
            let deck = try XCTUnwrap(scene.childNode(withName: "//light-wood-platform") as? SKShapeNode)
            let base = try XCTUnwrap(scene.childNode(withName: "//character-platform") as? SKShapeNode)
            XCTAssertNotNil(deck.fillTexture)
            XCTAssertTrue(deck.fillTexture === base.fillTexture)
            let housing = try XCTUnwrap(scene.childNode(withName: "//shots-counter") as? SKShapeNode)
            XCTAssertNotNil(housing.fillTexture)
            let glass = try XCTUnwrap(scene.childNode(withName: "//cannon-glass") as? SKShapeNode)
            XCTAssertNil(glass.fillTexture)
            XCTAssertLessThan(glass.fillColor.cgColor.alpha, 0.2)
        }
    }

    @MainActor
    func testQuietMotionCancelsPresentationFadeAndKeepsWholeCharacterPoses() throws {
        let node = SKNode(); FestivalStyle.reveal(node, quiet: false)
        XCTAssertNotNil(node.action(forKey: "interface-reveal"))
        FestivalStyle.reveal(node, quiet: true)
        XCTAssertNil(node.action(forKey: "interface-reveal")); XCTAssertEqual(node.alpha, 1)
        try withScene { scene, _, _ in
            scene.updateCompanionMotion(quiet: true)
            for index in 0..<2 {
                let buddy = try XCTUnwrap(scene.childNode(withName: "//companion-\(index)"))
                XCTAssertNil(buddy.action(forKey: "breathing"))
                XCTAssertNil(buddy.action(forKey: "idle-expression"))
                XCTAssertEqual(buddy.yScale, 1)
            }
        }
    }

    @MainActor
    func testRewardPresentationAndSkippingNeverGrantThePrizeTwice() throws {
        try withScene(configure: { progress in
            progress.adventure.synchronize(completedLevels: 100)
            var random = LayoutRandom(state: 42)
            _ = try XCTUnwrap(progress.adventure.draw(using: &random))
        }) { scene, _, profiles in
            let adventure = profiles.makeProgress().adventure
            let prize = try XCTUnwrap(adventure.lastPrize)
            let spins = adventure.availableSpins, rainbows = adventure.rainbowGifts, bombs = adventure.bombGifts
            scene.showWheelReward(prize)
            let label = try XCTUnwrap(scene.childNode(withName: "//wheel-reward-quantity") as? SKLabelNode)
            XCTAssertEqual(label.text, prize.title + " ×1")
            scene.dismissCelebrationEffects()
            XCTAssertNil(scene.childNode(withName: "//reward-delivery"))
            let exit = try XCTUnwrap(scene.childNode(withName: "//wheel-return"))
            XCTAssertTrue(scene.interactionNames(at: exit.convert(.zero, to: scene)).contains("wheel-return"))
            scene.handleMenu(["wheel-return"])
            let after = profiles.makeProgress().adventure
            XCTAssertEqual(after.availableSpins, spins)
            XCTAssertEqual(after.rainbowGifts, rainbows); XCTAssertEqual(after.bombGifts, bombs)
        }
    }

    @MainActor
    func testPlayHistoryOpensAtTheProfilesAreaAndStopsAtItsUnlock() throws {
        try withScene { scene, _, profiles in
            scene.handleMenu(["settings"])
            scene.handleMenu(["play-results"])
            XCTAssertNil(scene.childNode(withName: "//results-next"))
            XCTAssertNil(scene.childNode(withName: "//results-prev"))
            scene.handleMenu(["results-back"])
            profiles.makeProgress().recordVictory(index: 19, score: 100, stars: 1)
            scene.handleMenu(["play-results"])
            XCTAssertNotNil(scene.childNode(withName: "//results-prev"))
            XCTAssertNil(scene.childNode(withName: "//results-next"))
            scene.handleMenu(["results-prev"])
            XCTAssertNotNil(scene.childNode(withName: "//results-next"))
        }
    }

    @MainActor
    func testGroupedSettingsKeepPreferencesAndReturnToPausedPuzzle() throws {
        try withScene { scene, _, profiles in
            scene.closeMenu(); scene.showGameMenu(); scene.handleMenu(["settings"])
            XCTAssertNil(scene.childNode(withName: "//players"))
            let categories = ["sound-levels", "control-settings", "tutorial", "play-results"]
            for name in categories { XCTAssertNotNil(scene.childNode(withName: "//" + name)) }
            XCTAssertNil(scene.childNode(withName: "//setting-musicEnabled"))
            scene.handleMenu(["sound-levels"])
            let saved = profiles.makeProgress()
            let effects = saved.volumeStep(music: false)
            saved.changeVolume(music: true, by: -5)
            scene.handleMenu(["setting-musicEnabled"])
            XCTAssertTrue(saved.enabled(.music)); XCTAssertGreaterThan(saved.volumeStep(music: true), 0)
            XCTAssertEqual(saved.volumeStep(music: false), effects)
            XCTAssertNotNil(scene.childNode(withName: "//sound-back"))
            scene.handleMenu(["sound-back"]); scene.handleMenu(["control-settings"])
            let contrast = saved.enabled(.contrast)
            scene.handleMenu(["setting-highContrastEnabled"])
            XCTAssertEqual(saved.enabled(.contrast), !contrast)
            XCTAssertNotNil(scene.childNode(withName: "//setting-leftHandedEnabled"))
            scene.handleMenu(["sound-back"]); scene.handleMenu(["back"])
            XCTAssertNotNil(scene.childNode(withName: "//game-resume"))
            scene.handleMenu(["game-resume"])
            XCTAssertNil(scene.childNode(withName: "//game-resume"))
        }
    }

    @MainActor
    func testNativeLaunchUsesOnlyTheMenuBackgroundAndFitsCompactPhones() throws {
        let background = try XCTUnwrap(UIImage(named: "festival-day"))
        let controller = try XCTUnwrap(UIStoryboard(name: "LaunchScreen", bundle: .main).instantiateInitialViewController())
        for size in [CGSize(width: 375, height: 667), CGSize(width: 430, height: 932)] {
            controller.view.frame = CGRect(origin: .zero, size: size); controller.view.layoutIfNeeded()
            let image = try XCTUnwrap(controller.view.subviews.compactMap { $0 as? UIImageView }.first)
            XCTAssertNotNil(image.image)
            XCTAssertEqual(image.image?.pngData(), background.pngData())
            XCTAssertEqual(image.contentMode, .scaleAspectFill)
            XCTAssertEqual(image.frame, controller.view.bounds)
            XCTAssertEqual(controller.view.subviews.count, 1, "No separate logo or welcome screen before the menu")
        }
    }
}
