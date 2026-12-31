import XCTest
import SpriteKit
@testable import BubbleQuest

final class FestivalMotionTests: XCTestCase {
    func testRippleStartsAtImpactAndFallsFinishBeforeTheNextToss() {
        let start = Cell(row: 0, column: 0)
        let near = Cell(row: 0, column: 1)
        let far = Cell(row: 8, column: 7)
        let first = FestivalMotion.popDelay(from: start, to: start, quiet: false)
        let second = FestivalMotion.popDelay(from: start, to: near, quiet: false)
        let last = FestivalMotion.popDelay(from: start, to: far, quiet: false)
        XCTAssertEqual(first, 0)
        XCTAssertGreaterThan(second, first)
        XCTAssertGreaterThan(last, second)
        XCTAssertLessThan(last, FestivalMotion.fallDelay(index: 0, quiet: false))
        XCTAssertLessThan(FestivalMotion.fallDelay(index: 99, quiet: false) + FestivalMotion.fallDuration,
                          FestivalMotion.tossDuration)
        XCTAssertEqual(FestivalMotion.popDelay(from: start, to: far, quiet: true), 0)
        XCTAssertEqual(FestivalMotion.fallDelay(index: 12, quiet: true), 0)
    }

    func testSwapClearsTheOtherBubbleAndEndsAtBothSockets() {
        let queue = FestivalMotion.queuePosition
        let socket = CGPoint(x: BubbleGeometry.origin.x, y: BubbleGeometry.origin.y)
        let start = FestivalMotion.swapPose(at: 0, socket: socket)
        XCTAssertEqual(start.incoming, queue)
        XCTAssertEqual(start.outgoing, socket)
        for step in 0...100 {
            let pose = FestivalMotion.swapPose(at: CGFloat(step) / 100, socket: socket)
            let distance = hypot(pose.incoming.x - pose.outgoing.x, pose.incoming.y - pose.outgoing.y)
            XCTAssertGreaterThan(distance, CGFloat(BubbleGeometry.radius) * (pose.incomingScale + pose.outgoingScale))
            // The housing has a one-point border around x 143...247 and y 106...146.
            for (center, scale) in [(pose.outgoing, pose.outgoingScale), (pose.incoming, pose.incomingScale)] {
                let gap = hypot(max(0, 142 - center.x), max(0, center.y - 147))
                XCTAssertGreaterThan(gap, 22 * scale)
            }
        }
        let end = FestivalMotion.swapPose(at: 1, socket: socket)
        XCTAssertEqual(end.incoming, socket)
        XCTAssertEqual(end.incomingScale, 1)
        XCTAssertEqual(end.outgoing, queue)
        XCTAssertEqual(end.outgoingScale, FestivalMotion.queueScale, accuracy: 0.001)
    }

    func testGuideSpacingIsIndependentOfFlightSamplesAndLeavesMarkersClear() {
        let start = BubblePoint(x: 120, y: 176)
        let bounce = BubblePoint(x: BubbleGeometry.flightLeft, y: 176)
        let end = BubblePoint(x: bounce.x, y: 304)
        let sparse = BubbleFlight(points: [start, bounce, end], landing: nil, bounces: [bounce])
        let dense = BubbleFlight(points: [start, start, BubblePoint(x: 80, y: 176), bounce,
                                           BubblePoint(x: bounce.x, y: 201), end], landing: nil, bounces: [bounce])
        let dots = FestivalMotion.guideDots(sparse)
        let subdivided = FestivalMotion.guideDots(dense)
        XCTAssertEqual(dots.count, subdivided.count)
        for (a, b) in zip(dots, subdivided) {
            XCTAssertEqual(a.x, b.x, accuracy: 0.001)
            XCTAssertEqual(a.y, b.y, accuracy: 0.001)
        }
        XCTAssertEqual(dots.first, CGPoint(x: 80, y: 176))
        XCTAssertTrue(dots.contains { $0.y > bounce.y })
        for dot in dots {
            XCTAssertGreaterThanOrEqual(hypot(Double(dot.x) - bounce.x, Double(dot.y) - bounce.y), 12)
            XCTAssertGreaterThan(hypot(Double(dot.x) - end.x, Double(dot.y) - end.y), 26)
        }
    }

    func testCounterWarningsIncludeBothBoundariesAndReverseAfterRefunds() {
        XCTAssertEqual(FestivalMotion.warning(for: 6), .normal)
        XCTAssertEqual(FestivalMotion.warning(for: 5), .low)
        XCTAssertEqual(FestivalMotion.warning(for: 2), .critical)
        XCTAssertEqual(FestivalMotion.warning(for: 0), .critical)
        XCTAssertEqual(FestivalMotion.warning(for: 3), .low)
    }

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
