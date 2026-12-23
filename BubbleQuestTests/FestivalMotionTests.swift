import XCTest
import SpriteKit
@testable import BubbleQuest

final class FestivalMotionTests: XCTestCase {
    func testTossBeginsAtQueueAndSeatsAtFullSize() {
        let socket = CGPoint(x: 195, y: 176)
        let start = FestivalMotion.toss(at: 0, into: socket)
        XCTAssertEqual(start.position, FestivalMotion.queuePosition)
        XCTAssertEqual(start.scale, FestivalMotion.queueScale)
        XCTAssertEqual(start.queueAlpha, 0)
        XCTAssertLessThan(FestivalMotion.toss(at: 0.12, into: socket).position.y, start.position.y)
        XCTAssertGreaterThan(FestivalMotion.toss(at: 0.30, into: socket).position.y, socket.y + 20)
        let end = FestivalMotion.toss(at: CGFloat(FestivalMotion.tossDuration), into: socket)
        XCTAssertEqual(end.position, socket)
        XCTAssertEqual(end.scale, 1, accuracy: 0.0001)
        XCTAssertEqual(end.queueAlpha, 1, accuracy: 0.0001)
    }

    func testTossMovesForwardAfterReleaseAndOnlyRefillsNearLanding() {
        let socket = CGPoint(x: 195, y: 176)
        var previous = FestivalMotion.toss(at: 0.12, into: socket)
        for tick in 121...560 {
            let pose = FestivalMotion.toss(at: CGFloat(tick) / 1000, into: socket)
            XCTAssertGreaterThanOrEqual(pose.position.x, previous.position.x)
            XCTAssertLessThanOrEqual(pose.position.x, socket.x)
            XCTAssertLessThan(abs(pose.position.y - previous.position.y), 0.65)
            XCTAssertGreaterThanOrEqual(pose.queueAlpha, previous.queueAlpha)
            if tick <= 400 { XCTAssertEqual(pose.queueAlpha, 0) }
            previous = pose
        }
    }

    func testHandwheelRetargetsWithoutOvershootOrAnInstantJump() {
        for fps in [30, 60, 120] {
            let dt = 1.0 / Double(fps)
            var angle = FestivalMotion.handwheel(from: 0, toward: 3, delta: dt)
            XCTAssertGreaterThan(angle, 0)
            XCTAssertLessThan(angle, 0.5)
            for _ in 0..<fps {
                let next = FestivalMotion.handwheel(from: angle, toward: -3, delta: dt)
                XCTAssertLessThanOrEqual(next, angle)
                XCTAssertGreaterThanOrEqual(next, -3)
                angle = next
            }
            XCTAssertEqual(angle, -3, accuracy: 0.001)
        }
    }

    func testPrizeSpinStartsAndStopsGentlyAndHitsThePointer() {
        let samples = (0...168).map { FestivalMotion.spinProgress(CGFloat($0) / 168) }
        XCTAssertEqual(samples.first, 0)
        XCTAssertEqual(samples.last, 1)
        for i in 1..<samples.count { XCTAssertGreaterThanOrEqual(samples[i], samples[i - 1]) }
        XCTAssertLessThan(samples[1], 0.001)
        XCTAssertLessThan(1 - samples[167], 0.001)
        for quiet in [true, false] {
            for step in 0..<100 {
                let center = CGFloat(step) * .pi / 50
                let start: CGFloat = -0.3
                let angle = FestivalMotion.spinAngle(from: start, sectorCenter: center, quiet: quiet)
                if quiet { XCTAssertLessThanOrEqual(abs(angle), .pi) }
                else { XCTAssertGreaterThanOrEqual(angle, 8 * .pi) }
                XCTAssertEqual(sin(start + angle + center), 1, accuracy: 0.000001)
                XCTAssertEqual(cos(start + angle + center), 0, accuracy: 0.000001)
            }
        }
    }

    @MainActor
    func testSummerHelpersNeverDisplayASecondBubbleWhileWaitingOrLoading() {
        let scene = FestivalScene(size: CGSize(width: 390, height: 844))
        for helper in Companion.all where helper.kind == .animal && helper.atlasIndex >= 12 {
            XCTAssertEqual(BuddyPersonality.loadingFrames(id: helper.id), [0])
            XCTAssertEqual(scene.idleExpressionTexture(helper).textureRect().origin.x, 0, accuracy: 0.001)
        }
    }
}
