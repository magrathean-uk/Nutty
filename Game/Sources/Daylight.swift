import simd

/// The light of one moment of the day, as the shaders take it. In the wood the sun and the moon share one
/// direction, because the shadows are baked for it. The sky knows better, and Sky.h draws it for the true
/// height of the sun.
struct Daylight: Equatable, Sendable {
    /// Direct light, with the strength of the sun or moon disc and glow in w.
    let sun: SIMD4<Float>
    /// Light from above, with the share of the open sky drawn as night in w.
    let skylight: SIMD4<Float>
    /// Light from below, with the exposure in w.
    let ground: SIMD4<Float>

    /// The light the wood was made in. The practice oak keeps it for ever.
    static let noon = Daylight(sun:[3.75,3.13,2.30,1],skylight:[0.75,0.86,1.04,0],ground:[0.24,0.26,0.17,1])

    /// How many degrees the sun stands above the horizon, and how thick the mist lies near the floor. The sky
    /// is drawn for this height. The shade in the wood keeps the one it was baked for.
    let high, mist: Float

    init(sun: SIMD4<Float>, skylight: SIMD4<Float>, ground: SIMD4<Float>, high: Float = Air.highest, mist: Float = 0) {
        (self.sun,self.skylight,self.ground) = (sun,skylight,ground)
        (self.high,self.mist) = (high,mist)
    }

    /// One moment of the day: what an eye makes of its brightness. The colours come from the air.
    private struct Key {
        let hour, high: Float
        /// How bright the direct light is, and its disc and glow. How bright the light from above is, and the
        /// share of the sky drawn as night.
        let sun, disc, sky, night: Float
        let ground: SIMD4<Float>
        let mist: Float
    }
    /// From one night round to the next, so that any hour lies between two of these. The disc is dark for the
    /// moment in which the sun has gone and the moon takes over its part.
    private static let keys: [Key] = [
        Key(hour:4,high:-13,sun:0.50,disc:0.30,sky:0.115,night:1,ground:[0.035,0.046,0.072,1.35],mist:0.45),
        Key(hour:4.55,high:-6,sun:0.50,disc:0,sky:0.17,night:0.86,ground:[0.066,0.066,0.069,1.32],mist:0.75),
        Key(hour:4.9,high:-3,sun:0.62,disc:0.40,sky:0.25,night:0.68,ground:[0.085,0.077,0.066,1.28],mist:0.95),
        Key(hour:5.5,high:4,sun:1.75,disc:0.90,sky:0.43,night:0.27,ground:[0.17,0.132,0.092,1.17],mist:1),
        Key(hour:7.2,high:20,sun:2.80,disc:1.05,sky:0.70,night:0,ground:[0.20,0.21,0.145,1.04],mist:0.85),
        Key(hour:9.5,high:47,sun:3.25,disc:0.85,sky:0.87,night:0,ground:[0.21,0.27,0.19,1],mist:0.42),
        Key(hour:12,high:Air.highest,sun:Air.light(noon.sun),disc:1,sky:Air.light(noon.skylight),night:0,ground:noon.ground,mist:0),
        Key(hour:15,high:42,sun:3.11,disc:1.05,sky:0.80,night:0,ground:[0.26,0.25,0.155,1],mist:0),
        Key(hour:18,high:9.5,sun:2.93,disc:1.30,sky:0.57,night:0,ground:[0.29,0.21,0.11,1.04],mist:0.10),
        Key(hour:20,high:1,sun:1.45,disc:0.95,sky:0.285,night:0.40,ground:[0.134,0.102,0.069,1.30],mist:0.35),
        Key(hour:20.8,high:-3.5,sun:0.66,disc:0.45,sky:0.185,night:0.72,ground:[0.077,0.067,0.058,1.33],mist:0.45),
        Key(hour:21.15,high:-6,sun:0.52,disc:0,sky:0.145,night:0.88,ground:[0.052,0.054,0.064,1.34],mist:0.45),
        Key(hour:21.8,high:-12,sun:0.50,disc:0.30,sky:0.115,night:1,ground:[0.035,0.046,0.072,1.35],mist:0.40),
        Key(hour:28,high:-13,sun:0.50,disc:0.30,sky:0.115,night:1,ground:[0.035,0.046,0.072,1.35],mist:0.45)
    ]

    /// `hour` is a clock time; any value is taken round the day.
    init(hour: Float) {
        var h = hour.truncatingRemainder(dividingBy: 24)
        if h < 4 {h += 24}
        if h >= 28 {h -= 24}
        let next = max(1,Self.keys.firstIndex {$0.hour > h} ?? Self.keys.count-1)
        let a = Self.keys[next-1], b = Self.keys[next], x = max(0,min(1,(h-a.hour)/(b.hour-a.hour))), t = x*x*(3-2*x)
        // The sun goes at an even pace, or its disc would stop and start.
        func even(_ of: (Key) -> Float) -> Float {of(a)+(of(b)-of(a))*x}
        func eased(_ of: (Key) -> Float) -> Float {of(a)+(of(b)-of(a))*t}
        let high = even(\.high), night = eased(\.night)
        self.init(sun:SIMD4(Air.sun(high)*eased(\.sun),eased(\.disc)),
                  skylight:SIMD4(Air.above(high)*eased(\.sky),night),
                  ground:a.ground+(b.ground-a.ground)*t,high:high,mist:eased(\.mist))
    }

    /// Metres climbed in a run against the hour, over one whole day. Hours past 24 are the next
    /// day. Nothing is climbed in a leap, so the light stands still through it.
    private static let day: Float = 240
    private static let round: [(metres: Float, hour: Float)] = [
        (0,9.5), (40,12), (96,18), (134,20), (164,21.8), (214,28), (228,29.5), (240,33.5)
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

/// The colours that the air gives to the light, for every height of the sun. The table comes from
/// Tools/air.py --swift, out of the same working as the sky in Assets/Air.bin, so that wood and sky agree.
enum Air {
    typealias V = SIMD3<Float>
    /// Where the sun stands for the shade in the wood. Common.h has it too.
    static let highest: Float = 68.75
    /// The sun on the floor of the wood, and the sky overhead. Each is of brightness one.
    private static let table: [(high: Float, sun: V, sky: V)] = [
        (-9, [2.377,0.689,0.025], [0.408,1.014,2.607]),
        (-6, [2.377,0.689,0.025], [0.557,0.997,2.338]),
        (-4, [2.377,0.689,0.025], [0.606,1.010,2.057]),
        (-2, [2.377,0.689,0.025], [0.629,1.033,1.771]),
        (0, [2.377,0.689,0.025], [0.640,1.043,1.628]),
        (1, [2.183,0.745,0.042], [0.629,1.045,1.642]),
        (2, [1.849,0.838,0.100], [0.584,1.052,1.708]),
        (3.5, [1.574,0.909,0.209], [0.537,1.054,1.825]),
        (5, [1.425,0.943,0.312], [0.508,1.051,1.939]),
        (8, [1.275,0.972,0.469], [0.480,1.041,2.129]),
        (12, [1.186,0.985,0.599], [0.466,1.027,2.306]),
        (18, [1.126,0.992,0.708], [0.450,1.022,2.403]),
        (26, [1.088,0.996,0.784], [0.439,1.021,2.442]),
        (38, [1.063,0.997,0.841], [0.434,1.023,2.443]),
        (52, [1.049,0.998,0.874], [0.434,1.024,2.426]),
        (68.75, [1.041,0.999,0.892], [0.435,1.026,2.408])
    ]
    static func light(_ c: V) -> Float {simd_dot(c,V(0.2126,0.7152,0.0722))}
    static func light(_ c: SIMD4<Float>) -> Float {light(V(c.x,c.y,c.z))}
    private static func ease(_ from: Float, _ to: Float, _ x: Float) -> Float {
        let t = min(1,max(0,(x-from)/(to-from)))
        return t*t*(3-2*t)
    }
    private static func at(_ high: Float) -> (sun: V, sky: V) {
        let next = max(1,table.firstIndex {$0.high > high} ?? table.count-1), a = table[next-1], b = table[next]
        let t = V(repeating:min(1,max(0,(high-a.high)/(b.high-a.high))))
        return (simd_mix(a.sun,b.sun,t),simd_mix(a.sky,b.sky,t))
    }
    private static let noonSun = V(3.75,3.13,2.30), noonSky = V(0.75,0.86,1.04), moon = V(0.34,0.50,0.90)

    /// Direct light. At its highest it is the light in which every colour of the wood was made.
    static func sun(_ high: Float) -> V {
        let now = at(high).sun, top = table.last!.sun
        // Even the last sun is never one single red: the haze round it is lit as well.
        var c = noonSun*(now/top)
        c = c/light(c)*0.88+V(1.02,1,0.94)*0.12
        // Then only the bright sky in the west is left, and after it the moon.
        c = simd_mix(V(1.18,0.97,0.78),c,V(repeating:ease(-3.5,1.5,high)))
        c = simd_mix(moon/light(moon),c,V(repeating:ease(-9.5,-4,high)))
        let noon = noonSun/light(noonSun)
        c = simd_mix(c,noon,V(repeating:ease(50,highest,high)))
        return c/light(c)
    }
    /// Light from above. The leaves and the clouds take part in it, so it is far paler than the sky itself.
    static func above(_ high: Float) -> V {
        let now = at(high).sky
        var c = simd_mix(V(1,1,1),now,V(repeating:0.30+0.12*(1-ease(-8,2,high))))
        c = simd_mix(c,noonSky/light(noonSky),V(repeating:0.6+0.4*ease(20,highest,high))*ease(0,20,high))
        return c/light(c)
    }
}
