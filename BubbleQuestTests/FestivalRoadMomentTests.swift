import XCTest
import SpriteKit
import UIKit
@testable import BubbleQuest

final class FestivalRoadMomentTests: XCTestCase {
    func testMomentsAreSpacedAcrossTheJourneyAndRequireActualMilestoneClears() {
        let moments = FestivalRoadMoment.all
        XCTAssertEqual(moments.count, 44)
        XCTAssertEqual(Set(moments.map(\.level)).count, 44)
        XCTAssertEqual(Set(moments.map(\.activity)).count, FestivalRoadMoment.Activity.allCases.count)
        XCTAssertEqual(Set(moments.map(\.landmark)).count, FestivalRoadMoment.Landmark.allCases.count)
        for (index, moment) in moments.enumerated() {
            if index > 0 { XCTAssertEqual(moment.level - moments[index - 1].level, 5) }
            let threshold = FestivalProject.thresholds[moment.step]
            XCTAssertFalse(moment.isReady(cleared: threshold - 1))
            XCTAssertTrue(moment.isReady(cleared: threshold))
            XCTAssertEqual(moment.constructionStage(cleared: threshold - 1), 0)
            XCTAssertEqual(moment.constructionStage(cleared: threshold), moment.step + 1)
            XCTAssertEqual(moment.constructionStage(cleared: 20), 4, "Earlier stops finish decorating too")
            let road = FestivalMapLayout.roadX(at: moment.position.y)
            XCTAssertGreaterThan(abs(moment.position.x - road), 130, "Gatherings stay beside the road")
            XCTAssertTrue((60...330).contains(moment.position.x))
            XCTAssertFalse(moment.caption(cleared: threshold).contains("Tap to visit"))
            if moment.step != 3 { XCTAssertEqual(moment.caption(cleared: threshold), "Festival progress") }
            if moment.step == 3 {
                XCTAssertNotNil(FestivalEvent.forLevel(moment.level))
                XCTAssertTrue(moment.caption(cleared: 0).contains("\(moment.level + 1)"))
                XCTAssertEqual(moment.caption(cleared: 20), "Festival built!")
            }
        }
    }

    @MainActor
    func testEveryCompletedNeighborhoodHasAnOptionalVisit() throws {
        let suite = "RoadMoments-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(suite)
        defer { defaults.removePersistentDomain(forName: suite); try? FileManager.default.removeItem(at: directory) }
        let profiles = GameProfiles(registry: defaults, directory: directory, namespace: suite)
        let progress = profiles.makeProgress()
        for level in 0..<LevelCatalog.levelCount { progress.recordVictory(index: level, score: 100, stars: 1) }
        let scene = FestivalScene(size: CGSize(width: 390, height: 844), profiles: profiles)
        let view = SKView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        view.presentScene(scene); defer { view.presentScene(nil) }
        scene.handleMenu(["start-adventure"])
        for area in LevelCatalog.areas.indices {
            scene.showLevelPage(area: area)
            scene.handleMenu(["area-festival"])
            XCTAssertNotNil(scene.childNode(withName: "//project-construction-stage-4"))
            XCTAssertNil(scene.childNode(withName: "//map-route"))
            XCTAssertNil(scene.childNode(withName: "//continue-stop"))
            scene.handleMenu(["home"])
            XCTAssertNotNil(scene.childNode(withName: "//start-continue"))
        }
    }
}
