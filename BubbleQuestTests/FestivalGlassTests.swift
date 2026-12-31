import XCTest
import SpriteKit
import UIKit
@testable import BubbleQuest

final class FestivalGlassTests: XCTestCase {
    func testGlassIsLimitedToNavigationAndHonorsAccessibilityAndPreference() {
        for menu in ["title", "levels", "settings"] {
            XCTAssertTrue(FestivalGlassPolicy.enabled(menu: menu, preference: true, reduceTransparency: false, highContrast: false))
            XCTAssertFalse(FestivalGlassPolicy.enabled(menu: menu, preference: false, reduceTransparency: false, highContrast: false))
            XCTAssertFalse(FestivalGlassPolicy.enabled(menu: menu, preference: true, reduceTransparency: true, highContrast: false))
            XCTAssertFalse(FestivalGlassPolicy.enabled(menu: menu, preference: true, reduceTransparency: false, highContrast: true))
        }
        for menu in ["game", "level-briefing", "quest", "ending", "map-buddies"] {
            XCTAssertFalse(FestivalGlassPolicy.enabled(menu: menu, preference: true, reduceTransparency: false, highContrast: false))
        }
    }

    @MainActor
    private func withHost(_ check: (FestivalScene, FestivalGlassHost, GameProfiles) throws -> Void) throws {
        try XCTSkipIf(UIAccessibility.isReduceTransparencyEnabled || UIAccessibility.isDarkerSystemColorsEnabled,
                      "System accessibility preferences intentionally use the classic presentation")
        let suite = "FestivalGlass-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(suite)
        defer { defaults.removePersistentDomain(forName: suite); try? FileManager.default.removeItem(at: directory) }
        let profiles = GameProfiles(registry: defaults, directory: directory, namespace: suite)
        let scene = FestivalScene(size: CGSize(width: 390, height: 844), profiles: profiles)
        let host = FestivalGlassHost(scene: scene)
        host.frame = CGRect(x: 0, y: 0, width: 390, height: 844); host.layoutIfNeeded()
        scene.refreshGlassPresentation()
        defer { host.detach() }
        try check(scene, host, profiles)
    }

    @MainActor
    func testNativeGlassDoesNotReplaceSharpTextOrExistingTouchTargets() throws {
        try withHost { scene, host, _ in
            XCTAssertTrue(host.isPresentingGlass)
            XCTAssertEqual(host.surfaceCount, 4, "Profile, Settings, progress card and Play")
            XCTAssertEqual(host.artworkCount, 1)
            let panel = try XCTUnwrap(scene.childNode(withName: "//start-continue") as? SKShapeNode)
            XCTAssertEqual(panel.fillColor.cgColor.alpha, 0)
            XCTAssertNil(panel.fillTexture, "Native glass draws the button surface")
            XCTAssertNotNil(scene.childNode(withName: "//welcome-player") as? SKLabelNode)
            XCTAssertNotNil(scene.childNode(withName: "//title-illustration") as? SKSpriteNode)
            XCTAssertTrue(scene.interactionNames(at: CGPoint(x: 109, y: 748)).contains("profile-picker"))
            XCTAssertTrue(scene.interactionNames(at: CGPoint(x: 343, y: 748)).contains("settings"))
            XCTAssertTrue(scene.interactionNames(at: CGPoint(x: 195, y: 270)).contains("start-continue"))
            XCTAssertTrue(host.subviews.last === host.spriteView)
            let hit = host.hitTest(CGPoint(x: 195, y: 434), with: nil)
            XCTAssertTrue(hit === host.spriteView || hit?.isDescendant(of: host.spriteView) == true)
            let native = host.subviews.flatMap(\.subviews).compactMap { $0 as? UIVisualEffectView }
            XCTAssertEqual(native.count, 4)
            if #available(iOS 26.0, *) { XCTAssertTrue(native.allSatisfy { $0.effect is UIGlassEffect }) }
            else { XCTAssertTrue(native.allSatisfy { $0.effect is UIBlurEffect }) }
            scene.refreshGlassPresentation()
            let refreshed = host.subviews.flatMap(\.subviews).compactMap { $0 as? UIVisualEffectView }
            XCTAssertEqual(native.map(ObjectIdentifier.init), refreshed.map(ObjectIdentifier.init), "Do not rebuild glass every frame")
        }
    }

    @MainActor
    func testStartupAndMenuTransitionsKeepNativeArtworkUncovered() throws {
        try withHost { scene, host, _ in
            // didMove(to:) runs during host startup, after its initial setup.
            // Counting loaded images alone misses an opaque scene covering them.
            for action in [nil, "start-adventure", "settings", "home"] as [String?] {
                if let action { scene.handleMenu([action]) }
                scene.refreshGlassPresentation()
                XCTAssertEqual(scene.backgroundColor.cgColor.alpha, 0,
                               "The scene must not paint over native menu artwork")
                XCTAssertTrue(host.spriteView.allowsTransparency)
                XCTAssertFalse(host.spriteView.isOpaque)
                XCTAssertGreaterThan(host.artworkCount, 0)
                let artwork = try XCTUnwrap(host.subviews.first)
                let visibleImages = artwork.subviews.compactMap { $0 as? UIImageView }
                    .filter { !$0.isHidden && $0.image != nil && !$0.frame.isEmpty }
                XCTAssertFalse(visibleImages.isEmpty)
            }
        }
    }

    @MainActor
    func testGlassSwitchPersistsAndRestoresClassicArtworkAndPanels() throws {
        try withHost { scene, host, profiles in
            XCTAssertTrue(profiles.makeProgress().enabled(.glass))
            scene.handleMenu(["settings"])
            scene.refreshGlassPresentation()
            XCTAssertNotNil(scene.childNode(withName: "//setting-glassMenusEnabled"))
            scene.handleMenu(["setting-glassMenusEnabled"]); scene.refreshGlassPresentation()
            XCTAssertFalse(profiles.makeProgress().enabled(.glass))
            XCTAssertFalse(host.isPresentingGlass); XCTAssertEqual(host.surfaceCount, 0); XCTAssertEqual(host.artworkCount, 0)
            scene.handleMenu(["home"]); scene.refreshGlassPresentation()
            let panel = try XCTUnwrap(scene.childNode(withName: "//start-continue") as? SKShapeNode)
            XCTAssertNotNil(panel.fillTexture, "Classic buttons restore their shaded finish")
            var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
            XCTAssertTrue(panel.fillColor.getRed(&red, green: &green, blue: &blue, alpha: &alpha))
            var expectedR: CGFloat = 0, expectedG: CGFloat = 0, expectedB: CGFloat = 0, expectedA: CGFloat = 0
            XCTAssertTrue(FestivalStyle.vermilion.getRed(&expectedR, green: &expectedG, blue: &expectedB, alpha: &expectedA))
            for (actual, expected) in zip([red, green, blue, alpha], [expectedR, expectedG, expectedB, expectedA]) {
                XCTAssertEqual(actual, expected, accuracy: 0.001)
            }
            XCTAssertEqual((panel.children.first as? SKLabelNode)?.fontName, FestivalStyle.controlFont)
            XCTAssertFalse(try XCTUnwrap(scene.childNode(withName: "//title-illustration")).isHidden)
            scene.handleMenu(["settings"])
            scene.handleMenu(["setting-glassMenusEnabled"]); scene.refreshGlassPresentation()
            XCTAssertTrue(host.isPresentingGlass)
            scene.handleMenu(["setting-highContrastEnabled"]); scene.refreshGlassPresentation()
            XCTAssertFalse(host.isPresentingGlass)
            XCTAssertTrue(profiles.makeProgress().enabled(.glass))
            let note = scene.childNode(withName: "//glass-override-note") as? SKLabelNode
            XCTAssertEqual(note?.text, "Paused by High contrast")
            let mute = try XCTUnwrap(scene.childNode(withName: "//quick-sound") as? SKShapeNode)
            XCTAssertNil(mute.fillTexture, "High contrast removes the normal shading")
            XCTAssertEqual(mute.fillColor.cgColor.alpha, 1)
            scene.handleMenu(["setting-highContrastEnabled"]); scene.refreshGlassPresentation()
            XCTAssertTrue(host.isPresentingGlass)
            XCTAssertNil(scene.childNode(withName: "//glass-override-note"))
        }
    }

    @MainActor
    func testLevelPageHasOneNativeBackdrop() throws {
        try withHost { scene, host, _ in
            scene.handleMenu(["start-adventure"]); scene.refreshGlassPresentation()
            XCTAssertNotNil(scene.childNode(withName: "//level-grid"))
            XCTAssertNil(scene.childNode(withName: "//map-route"))
            XCTAssertEqual(host.artworkCount, 1)
            XCTAssertLessThanOrEqual(host.surfaceCount, 5)
            scene.closeMenu(); scene.refreshGlassPresentation()
            XCTAssertFalse(host.isPresentingGlass); XCTAssertEqual(host.artworkCount, 0); XCTAssertEqual(host.surfaceCount, 0)
            XCTAssertNotNil(scene.childNode(withName: "//rainbow"))
        }
    }

    @MainActor
    func testLeavingGlassLevelsShowsThePuzzleScenery() throws {
        try withHost { scene, host, _ in
            scene.handleMenu(["start-adventure"]); scene.refreshGlassPresentation()
            XCTAssertGreaterThan(host.artworkCount, 0)
            scene.handleMenu(["level-0"]); scene.refreshGlassPresentation()
            XCTAssertEqual(host.artworkCount, 0)
            let card = try XCTUnwrap(scene.childNode(withName: "//level-briefing-card"))
            let background = try XCTUnwrap(card.parent?.children.first as? SKSpriteNode)
            let image = try XCTUnwrap(background.texture).cgImage()
            let sample = try XCTUnwrap(image.cropping(to: CGRect(x: CGFloat(image.width) * 0.9,
                                                                 y: CGFloat(image.height) * 0.5, width: 1, height: 1)))
            var pixel = [UInt8](repeating: 0, count: 4)
            pixel.withUnsafeMutableBytes { bytes in
                let context = CGContext(data: bytes.baseAddress, width: 1, height: 1, bitsPerComponent: 8,
                                        bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(),
                                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
                context?.draw(sample, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            }
            XCTAssertGreaterThan(pixel[3], 200, "The walking street must remain behind the briefing")
        }
    }

    func testGlassPreferenceDefaultsOnAndIsIncludedInPlayerBackup() throws {
        let suite = "GlassPreference-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(suite)
        defer { defaults.removePersistentDomain(forName: suite); try? FileManager.default.removeItem(at: directory) }
        let profiles = GameProfiles(registry: defaults, directory: directory, namespace: suite)
        let progress = profiles.makeProgress()
        XCTAssertTrue(progress.enabled(.glass)); progress.toggle(.glass)
        XCTAssertFalse(GameProgress(defaults: defaults).enabled(.glass))
        XCTAssertTrue(profiles.persistActive())
        let data = try Data(contentsOf: directory.appendingPathComponent(profiles.active.fileName))
        let saved = try XCTUnwrap(try PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any])
        XCTAssertEqual(saved[GameSetting.glass.rawValue] as? Bool, false)
    }
}
