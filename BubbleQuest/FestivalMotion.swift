import Foundation

/// Visual motion only. Shot geometry and prize selection use their original inputs.
enum FestivalMotion {
    static let queuePosition = CGPoint(x: 113, y: 151)
    static let queueScale: CGFloat = 0.85
    static let tossDuration: TimeInterval = 0.56

    // The model settles immediately. Keep even the longest wave and fall
    // within the next toss so the player never has to wait for the effects.
    static func popDelay(from impact: Cell, to match: Cell, quiet: Bool) -> TimeInterval {
        guard !quiet else { return 0 }
        let distance = BubbleGeometry.distance(BubbleGeometry.point(impact), BubbleGeometry.point(match))
        return min(0.075, distance / (BubbleGeometry.radius * 2) * 0.022)
    }

    static let fallDuration: TimeInterval = 0.42

    static func fallDelay(index: Int, quiet: Bool) -> TimeInterval {
        quiet ? 0 : 0.08 + Double(min(6, max(0, index))) * 0.008
    }

    struct TossPose {
        let position: CGPoint
        let scale: CGFloat
        let queueAlpha: CGFloat
    }

    private static func smooth(_ fraction: CGFloat) -> CGFloat {
        let t = min(1, max(0, fraction))
        return t * t * (3 - 2 * t)
    }

    static func toss(at elapsed: CGFloat, into socket: CGPoint) -> TossPose {
        let start = queuePosition
        let windup = smooth(elapsed / 0.12)
        let release = CGPoint(x: start.x - 3 * windup, y: start.y - 4 * windup)
        // Round the ends of the flight, keeping the middle of the arc nearly ballistic.
        let t = min(1, max(0, (elapsed - 0.12) / 0.36))
        let edge = min(t, 1 - t)
        let ramp: CGFloat = 0.14
        let travel = edge < ramp ? edge * edge / (2 * ramp) : edge - ramp / 2
        let u = t < 0.5 ? travel / (1 - ramp) : 1 - travel / (1 - ramp)
        let arc = 4 * u * (1 - u)
        let x = release.x + (socket.x - release.x) * u
        let y = release.y + (socket.y - release.y) * u + 39 * arc
        let seat = smooth((elapsed - 0.48) / 0.08)
        let scale = queueScale + (1 - queueScale) * smooth(u) - 0.035 * 4 * seat * (1 - seat)
        return TossPose(position: CGPoint(x: x, y: y), scale: scale,
                        queueAlpha: smooth((elapsed - 0.40) / 0.16))
    }

    enum ShotWarning { case normal, low, critical }

    static func warning(for shots: Int) -> ShotWarning {
        shots <= 2 ? .critical : shots <= 5 ? .low : .normal
    }

    static let swapDuration: TimeInterval = 0.25
    static let helpDelay: TimeInterval = 0.55

    struct SwapPose {
        let incoming: CGPoint
        let outgoing: CGPoint
        let incomingScale: CGFloat
        let outgoingScale: CGFloat
    }

    static func swapPose(at fraction: CGFloat, socket: CGPoint) -> SwapPose {
        let u = smooth(fraction)
        let dx = (socket.x - queuePosition.x) * u
        let dy = (socket.y - queuePosition.y) * u
        // Lift both paths clear of the upper corner of the shots counter.
        let arc = 4 * u * (1 - u)
        return SwapPose(incoming: CGPoint(x: queuePosition.x + dx, y: queuePosition.y + dy + 60 * arc),
                        outgoing: CGPoint(x: socket.x - dx, y: socket.y - dy + 14 * arc),
                        incomingScale: queueScale + (1 - queueScale) * u,
                        outgoingScale: 1 - (1 - queueScale) * u)
    }

    // Resample by distance along the actual path. An extra wall vertex must not
    // shift the spacing or leave a dot under the bounce marker.
    static func guideDots(_ flight: BubbleFlight) -> [CGPoint] {
        guard let first = flight.points.first, let last = flight.points.last else { return [] }
        var previous = first
        var remaining = 40.0
        var dots: [CGPoint] = []
        for point in flight.points.dropFirst() {
            let length = BubbleGeometry.distance(previous, point)
            guard length > 0 else { continue }
            while remaining <= length {
                let u = remaining / length
                let p = BubblePoint(x: previous.x + (point.x - previous.x) * u,
                                    y: previous.y + (point.y - previous.y) * u)
                if BubbleGeometry.distance(p, last) > 26 &&
                    !flight.bounces.contains(where: { BubbleGeometry.distance(p, $0) < 12 }) {
                    dots.append(CGPoint(x: p.x, y: p.y))
                }
                remaining += 17
            }
            remaining -= length
            previous = point
        }
        return dots
    }

    static func handwheel(from current: CGFloat, toward target: CGFloat, delta: TimeInterval) -> CGFloat {
        let dt = CGFloat(min(1.0 / 30, max(0, delta)))
        let distance = target - current
        if abs(distance) < 0.001 { return target }
        // Keep the six spokes readable even when a drag jumps across the screen.
        let step = min(14 * dt, abs(distance) * (1 - exp(-32 * dt)))
        return current + (distance < 0 ? -step : step)
    }

    static func spinAngle(from rotation: CGFloat, sectorCenter: CGFloat, quiet: Bool) -> CGFloat {
        let delta = CGFloat.pi / 2 - sectorCenter - rotation
        if quiet { return atan2(sin(delta), cos(delta)) }
        let turn = CGFloat.pi * 2
        let remainder = delta.truncatingRemainder(dividingBy: turn)
        return 4 * turn + (remainder < 0 ? turn + remainder : remainder)
    }

    static func spinProgress(_ fraction: CGFloat) -> CGFloat {
        let t = min(1, max(0, fraction))
        let remaining = 1 - t
        // Start from rest, peak at one-quarter of the spin, then glide to the pointer.
        return 1 - remaining * remaining * remaining * remaining * (1 + 4 * t)
    }
}
