import Foundation

/// Generate matching synthetic observations for all variants of one case.
/// Hold the random stream fixed when changing the angle or the last release.
struct MotionCase {
    private struct Sequence {
        var state: UInt64

        mutating func unit() -> Double {
            state &+= 0x9e3779b97f4a7c15
            var x = state
            x = (x ^ (x >> 30)) &* 0xbf58476d1ce4e5b9
            x = (x ^ (x >> 27)) &* 0x94d049bb133111eb
            return Double((x ^ (x >> 31)) >> 11) / 9007199254740992.0
        }

        mutating func signed(_ range: Double) -> Double {
            (2 * unit() - 1) * range
        }
    }

    let hz: Int
    let wide: Bool
    private let roll, scale, slew, lag, phase, angle: Double
    private let offsets: [Double]

    init(_ id: Int) {
        precondition((0..<32768).contains(id))
        var rng = Sequence(state: 0x4e55545459050000 + UInt64(id))
        hz = [30, 60, 100, 120][id % 4]
        wide = id % 8 >= 4
        roll = rng.signed(19)
        scale = 0.35 + rng.unit() * 0.65
        slew = 90 + rng.unit() * 150
        lag = 0.002 + rng.unit() * 0.027
        phase = rng.unit() * Double.pi * 2
        angle = rng.signed(wide ? 1.50 : 0.70)
        let bound = wide ? 0.130 : 0.060
        offsets = (0..<3).map { _ in rng.signed(bound) }
    }

    static let draws = [
        [1], [1, 1, 2], [1, 2], [2], [3], [4],
        [2, 1, 2, 2, 4, 2, 5, 1, 2], [4, 3, 1, 2, 1, 2, 1, 1, 2, 1]
    ]

    func observations(mask: Int, target: Int = 2, deltaMS: Int = 0) -> [TiltRouteChecks.Gravity] {
        precondition((0...3).contains(mask) && offsets.indices.contains(target))
        var release = mask & 2 != 0 ? offsets : [0, 0, 0]
        release[target] += Double(deltaMS) / 1000
        return TiltRouteChecks.stream(hz: hz, roll: roll, scale: scale, slew: slew, lag: lag,
                                      error: mask & 1 != 0 ? angle : 0, release: release, phase: phase)
    }
}
