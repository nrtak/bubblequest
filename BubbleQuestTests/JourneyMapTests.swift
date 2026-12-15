import XCTest
import SpriteKit
import UIKit
@testable import BubbleQuest

final class JourneyMapTests: XCTestCase {
    func testCompiledWorldWindowsCoverEveryScrollableLevel() throws {
        for level in 0..<LevelCatalog.levelCount {
            let offset = FestivalMapLayout.focusedOffset(local: level)
            for segment in FestivalMapLayout.visibleSegments(offset: offset) {
                let name = try XCTUnwrap(FestivalArtwork.journeyName(for: segment))
                let image = try XCTUnwrap(UIImage(named: name))
                let pixels = try XCTUnwrap(image.cgImage)
                XCTAssertEqual(pixels.width, 780)
                XCTAssertEqual(pixels.height, segment == 0 ? 1792 : 1408)
            }
        }
    }

    func testRoadHasNoKinksOrJumpsAtPaintingBoundaries() {
        for height in stride(from: CGFloat(-256), through: 22528, by: 1) {
            let a = FestivalMapLayout.roadX(at: height - 1)
            let b = FestivalMapLayout.roadX(at: height)
            let c = FestivalMapLayout.roadX(at: height + 1)
            XCTAssertLessThan(abs(c - b), 0.27)
            XCTAssertLessThan(abs(c - 2 * b + a), 0.0015)
        }
    }

    func testBriefingKeepsFestivalMusicUntilPlayBegins() {
        XCTAssertEqual(FestivalAudio.track(menu: "festival-hub", area: 1, challenge: false), "music-map")
        XCTAssertEqual(FestivalAudio.track(menu: "level-briefing", area: 0, challenge: false), "music-map")
        XCTAssertEqual(FestivalAudio.track(menu: "level-briefing", area: 10, challenge: true), "music-map")
    }

    func testMarkersFollowPaintedStreetsInsteadOfAnIndependentRoute() {
        for level in 0..<LevelCatalog.levelCount {
            let marker = FestivalMapLayout.position(level)
            XCTAssertEqual(marker.x, FestivalMapLayout.roadX(at: marker.y), accuracy: 0.001)
        }
        XCTAssertNil(FestivalMapLayout.mapScenery(area: 0))
        XCTAssertEqual(FestivalMapLayout.mapScenery(area: 3), .river)
    }

    func testEveryLevelCanBeCenteredWithoutBreakingTheRouteAtSceneryBoundaries() {
        for level in 0..<LevelCatalog.levelCount {
            let point = FestivalMapLayout.position(level)
            let offset = FestivalMapLayout.focusedOffset(local: level)
            XCTAssertEqual(point.y + offset, 428, accuracy: 0.001)
            XCTAssertTrue((116...322).contains(point.x))
            XCTAssertLessThanOrEqual(FestivalMapLayout.visibleSegments(offset: offset).count, 5)
            if level > 0 {
                let previous = FestivalMapLayout.position(level - 1)
                XCTAssertEqual(point.y - previous.y, 96, accuracy: 0.001)
                XCTAssertLessThan(hypot(point.x - previous.x, point.y - previous.y), 125)
            }
        }
    }

    func testVisitorsKeepTheirFootingBetweenLevelsAndDoNotOverlapLevelBubbles() throws {
        var seen = Set<String>()
        for segment in 0..<39 {
            for slot in 0..<3 {
                guard let foot = FestivalMapLayout.visitorFoot(segment: segment, slot: slot) else { continue }
                XCTAssertEqual(foot, FestivalMapLayout.visitorFoot(segment: segment, slot: slot))
                let key = "\(foot.x):\(foot.y)"
                XCTAssertTrue(seen.insert(key).inserted)
                let below = FestivalMapLayout.level(at: foot.y - 48)
                for level in below...min(LevelCatalog.levelCount - 1, below + 1) {
                    let marker = FestivalMapLayout.position(level)
                    XCTAssertGreaterThan(hypot(foot.x - marker.x, foot.y + 24 - marker.y), 49.99)
                }
            }
        }
        XCTAssertGreaterThan(seen.count, 70)
    }

    @MainActor
    func testLevelPagesHaveDistinctTapTargets() throws {
        let suite = "JourneyClearance-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(suite)
        defer { defaults.removePersistentDomain(forName: suite); try? FileManager.default.removeItem(at: directory) }
        let profiles = GameProfiles(registry: defaults, directory: directory, namespace: suite)
        let progress = profiles.makeProgress()
        progress.recordVictory(index: LevelCatalog.levelCount - 1, score: 100, stars: 1)
        let scene = FestivalScene(size: CGSize(width: 390, height: 844), profiles: profiles)
        let view = SKView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        view.presentScene(scene); defer { view.presentScene(nil) }
        scene.handleMenu(["start-adventure"])
        for area in LevelCatalog.areas.indices {
            scene.showLevelPage(area: area)
            let grid = try XCTUnwrap(scene.childNode(withName: "//level-grid"))
            XCTAssertNil(scene.childNode(withName: "//map-route"))
            let tiles = grid.children.filter { $0.name?.hasPrefix("level-") == true }
            XCTAssertEqual(tiles.count, 20)
            for tile in tiles {
                XCTAssertTrue(scene.interactionNames(at: tile.convert(.zero, to: scene)).contains(tile.name!))
                for other in tiles where other !== tile { XCTAssertFalse(tile.frame.intersects(other.frame)) }
            }
        }
    }

    @MainActor
    func testBrowsingSideQuestsReturnsHomeWithoutStartingPlay() throws {
        let suite = "JourneyInteraction-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(suite)
        defer { defaults.removePersistentDomain(forName: suite); try? FileManager.default.removeItem(at: directory) }
        let profiles = GameProfiles(registry: defaults, directory: directory, namespace: suite)
        let progress = profiles.makeProgress()
        for index in 0..<6 { progress.recordVictory(index: index, score: 100, stars: 1) }
        let scene = FestivalScene(size: CGSize(width: 390, height: 844), profiles: profiles)
        let view = SKView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        view.presentScene(scene); defer { view.presentScene(nil) }
        func tap(_ name: String) throws {
            let button = try XCTUnwrap(scene.childNode(withName: "//" + name))
            scene.handleMenu(scene.interactionNames(at: button.convert(.zero, to: scene)))
        }
        try tap("all-levels")
        try tap("area-festival")
        XCTAssertNil(scene.childNode(withName: "//map-extras"))
        try tap("nav-play")
        try tap("all-levels")
        try tap("level-6")
        try tap("briefing-back")
        XCTAssertNotNil(scene.childNode(withName: "//level-grid"))
        XCTAssertNil(scene.childNode(withName: "//quest-parcels"))
        scene.handleMenu(["area-festival"])
        scene.handleMenu(["festival-quests"])
        scene.handleMenu(["quest-parcels"])
        scene.handleMenu(["quest-dialogue-back"])
        scene.handleMenu(["quest-back"])
        scene.handleMenu(["home"])
        XCTAssertNotNil(scene.childNode(withName: "//start-continue"))
        XCTAssertFalse(progress.adventure.accepted(FestivalQuest.all[0]))
        XCTAssertNil(progress.checkpoint)
    }
}
