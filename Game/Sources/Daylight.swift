import simd

/// The light of one moment of the day, as the shaders take it. The sun and the moon share one
/// direction, because the shadows are baked for it, so the hour is told by colour, contrast,
/// haze, glow and sky alone.
struct Daylight: Equatable, Sendable {
    /// Direct light, with the strength of the sun or moon disc and glow in w.
    let sun: SIMD4<Float>
    /// Light from above, with the share of the open sky drawn as night in w.
    let skylight: SIMD4<Float>
    /// Light from below, with the exposure in w.
    let ground: SIMD4<Float>

    /// The light the wood was made in. The practice oak keeps it for ever.
    static let noon = Daylight(hour: 12)

    init(sun: SIMD4<Float>, skylight: SIMD4<Float>, ground: SIMD4<Float>) {
        self.sun = sun
        self.skylight = skylight
        self.ground = ground
    }
    private init(_ sun: SIMD4<Float>, _ skylight: SIMD4<Float>, _ ground: SIMD4<Float>) {
        self.init(sun:sun,skylight:skylight,ground:ground)
    }

    private static let night = Daylight([0.34,0.50,0.90,0.30], [0.070,0.115,0.25,1], [0.035,0.046,0.072,1.35])
    /// From one night round to the next, so that any hour lies between two of these.
    private static let keys: [(hour: Float, light: Daylight)] = [
        (4, night),
        (5.5, Daylight([2.80,1.42,1.02,0.70], [0.41,0.43,0.55,0.27], [0.17,0.125,0.11,1.17])),
        (9.5, Daylight([3.60,3.22,2.62,0.85], [0.70,0.90,1.16,0], [0.21,0.27,0.19,1])),
        (12, Daylight([3.75,3.13,2.30,1], [0.75,0.86,1.04,0], [0.24,0.26,0.17,1])),
        (15, Daylight([3.95,2.98,1.90,1.05], [0.72,0.80,1.00,0], [0.26,0.25,0.155,1])),
        (18, Daylight([4.70,2.60,1.05,1.30], [0.50,0.55,0.88,0], [0.30,0.20,0.11,1.04])),
        (20, Daylight([2.70,1.24,0.46,1.00], [0.225,0.285,0.41,0.42], [0.135,0.100,0.070,1.30])),
        (21.5, night),
        (28, night)
    ]

    /// `hour` is a clock time; any value is taken round the day.
    init(hour: Float) {
        var h = hour.truncatingRemainder(dividingBy: 24)
        if h < 4 {h += 24}
        if h >= 28 {h -= 24}
        let next = Self.keys.firstIndex {$0.hour > h} ?? Self.keys.count-1
        let (from, a) = Self.keys[max(0,next-1)], (to, b) = Self.keys[next]
        let x = max(0,min(1,(h-from)/(to-from))), t = x*x*(3-2*x)
        self.init(a.sun+(b.sun-a.sun)*t, a.skylight+(b.skylight-a.skylight)*t, a.ground+(b.ground-a.ground)*t)
    }

    /// Metres climbed in a run against the hour, over one whole day. Hours past 24 are the next
    /// day. Nothing is climbed in a leap, so the light stands still through it.
    private static let day: Float = 240
    private static let round: [(metres: Float, hour: Float)] = [
        (0,9.5), (40,12), (100,18), (140,20), (160,21.5), (220,28), (230,29.5), (240,33.5)
    ]

    /// The clock in the endless wood.
    static func hour(metres: Float) -> Float {
        let at = max(0,metres).truncatingRemainder(dividingBy:day)
        let next = round.firstIndex {$0.metres > at} ?? round.count-1
        let a = round[next-1], b = round[next]
        let hour = a.hour+(b.hour-a.hour)*(at-a.metres)/(b.metres-a.metres)
        return hour.truncatingRemainder(dividingBy: 24)
    }
}
