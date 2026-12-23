import Foundation

/// Visual motion only. Shot geometry and prize selection use their original inputs.
enum FestivalMotion {
    static let queuePosition = CGPoint(x: 113, y: 151)
    static let queueScale: CGFloat = 0.85
    static let tossDuration: TimeInterval = 0.56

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
