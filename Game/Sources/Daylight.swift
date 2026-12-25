import simd

/// The light of one moment of the day, as the shaders take it: how bright and of what colour, and from where.
struct Daylight: Equatable, Sendable {
    /// Direct light, with the strength of the sun or moon disc and glow in w.
    let sun: SIMD4<Float>
    /// Light from above, with the share of the open sky drawn as night in w.
    let skylight: SIMD4<Float>
    /// Light from below, with the exposure in w.
    let ground: SIMD4<Float>

    /// The light the wood was made in. The practice oak keeps it for ever.
    static let noon = Daylight(sun:[3.75,3.13,2.30,1],skylight:[0.75,0.86,1.04,0],ground:[0.24,0.26,0.17,1])

    /// How many degrees the sun stands above the horizon, and how thick the mist lies near the floor.
    let high, mist: Float
    /// Which way round the sun stands, in radians from the front of the trunk where a run begins, to the right.
    /// It never jumps: through the night it goes on round to where the sun comes up again.
    let turn: Float

    init(sun: SIMD4<Float>, skylight: SIMD4<Float>, ground: SIMD4<Float>, high: Float = Air.highest, mist: Float = 0,
         turn: Float = SunPath.noon) {
        (self.sun,self.skylight,self.ground) = (sun,skylight,ground)
        (self.high,self.mist,self.turn) = (high,mist,turn)
    }
    /// Towards the light that throws the shadows: the sun, and by night the moon.
    var way: SIMD3<Float> {SunPath.light(high:high,turn:turn)}

    /// One moment of the day: what an eye makes of its brightness. The colours come from the air.
    private struct Key {
        let hour, high: Float
        /// Which way round it stands, in degrees.
        let round: Float
        /// How bright the direct light is, and its disc and glow. How bright the light from above is, and the
        /// share of the sky drawn as night.
        let sun, disc, sky, night: Float
        let ground: SIMD4<Float>
        let mist: Float
    }
    /// From one night round to the next, so that any hour lies between two of these. The disc is dark for the
    /// moment in which the sun has gone and the moon takes over its part.
    private static let keys: [Key] = [
        Key(hour:4,high:-13,round:-98,sun:0.50,disc:0.30,sky:0.115,night:1,ground:[0.035,0.046,0.072,1.35],mist:0.45),
        Key(hour:4.55,high:-6,round:-93,sun:0.50,disc:0,sky:0.17,night:0.86,ground:[0.066,0.066,0.069,1.32],mist:0.75),
        Key(hour:4.9,high:-3,round:-89,sun:0.62,disc:0.40,sky:0.25,night:0.68,ground:[0.085,0.077,0.066,1.28],mist:0.95),
        Key(hour:5.5,high:4,round:-85,sun:1.75,disc:0.90,sky:0.43,night:0.27,ground:[0.17,0.132,0.092,1.17],mist:1),
        Key(hour:7.2,high:17,round:-62,sun:2.80,disc:1.05,sky:0.70,night:0,ground:[0.20,0.21,0.145,1.04],mist:0.85),
        Key(hour:9.5,high:30,round:-44,sun:3.25,disc:0.85,sky:0.87,night:0,ground:[0.21,0.27,0.19,1],mist:0.42),
        Key(hour:12,high:Air.highest,round:-34,sun:Air.light(noon.sun),disc:1,sky:Air.light(noon.skylight),night:0,ground:noon.ground,mist:0),
        Key(hour:15,high:34,round:38,sun:3.11,disc:1.05,sky:0.80,night:0,ground:[0.26,0.25,0.155,1],mist:0),
        Key(hour:18,high:10,round:64,sun:2.93,disc:1.30,sky:0.57,night:0,ground:[0.29,0.21,0.11,1.04],mist:0.10),
        Key(hour:20,high:1,round:80,sun:1.45,disc:0.95,sky:0.285,night:0.40,ground:[0.134,0.102,0.069,1.30],mist:0.35),
        Key(hour:20.8,high:-3.5,round:84,sun:0.66,disc:0.45,sky:0.185,night:0.72,ground:[0.077,0.067,0.058,1.33],mist:0.45),
        Key(hour:21.15,high:-6,round:86,sun:0.52,disc:0,sky:0.145,night:0.88,ground:[0.052,0.054,0.064,1.34],mist:0.45),
        Key(hour:21.8,high:-12,round:92,sun:0.50,disc:0.30,sky:0.115,night:1,ground:[0.035,0.046,0.072,1.35],mist:0.40),
        Key(hour:28,high:-13,round:262,sun:0.50,disc:0.30,sky:0.115,night:1,ground:[0.035,0.046,0.072,1.35],mist:0.45)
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
        // The moon takes over from the sun, and the light then comes from another side. In that moment there is
        // no direct light at all. What is missing comes evenly from the sky, as it does at dusk.
        let direct = 1-SunPath.handover(high), sun = Air.sun(high)*eased(\.sun)
        self.init(sun:SIMD4(sun*direct,eased(\.disc)),
                  skylight:SIMD4(Air.above(high)*eased(\.sky)+sun*(0.16*(1-direct)),night),
                  ground:a.ground+(b.ground-a.ground)*t,high:high,mist:eased(\.mist),turn:even(\.round) * .pi/180)
    }

    /// Metres climbed in a run against the hour, over one whole day. Hours past 24 are the next
    /// day. Nothing is climbed in a leap, so the light stands still through it.
    static let day: Float = 240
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

/// Where the sun and the moon stand. A run goes through a day in a few minutes, so the sun is no more true to
/// the clock than the hour is. It comes from the left in the morning and from the right in the evening, mostly
/// 20 to 45 degrees high, so that it rakes over the bark. Behind the climber it only passes at midday.
enum SunPath {
    typealias V = SIMD3<Float>
    /// Round the trunk at midday, and always on the practice oak.
    static let noon: Float = -40 * .pi/180
    /// The moon stands still through the short night. `moonWay` in Common.h is the same.
    static let moon = way(high:36,turn:-1.02)
    static func way(high: Float, turn: Float) -> V {
        let h = high * .pi/180
        return V(sin(turn)*cos(h),sin(h),cos(turn)*cos(h))
    }
    /// 1 when the moon takes over, at six degrees below the horizon, and nothing a little before and after.
    static func handover(_ high: Float) -> Float {
        let x = max(0,1-abs(high+6)/3.5)
        return x*x*(3-2*x)
    }
    /// What throws the shadows. The last sun is only the bright sky in the west, which is never quite level.
    static func light(high: Float, turn: Float) -> V {high < -6 ? moon : way(high:max(4,high),turn:turn)}

    /// How much one metre up the trunk is on the plane across the light.
    static func rise(metres: Float) -> Float {
        let l = Daylight(hour:Daylight.hour(metres:metres)).way.y
        return (1-l*l).squareRoot()
    }
    /// The shade of the wood round about is a picture on the plane across the light. As the sun moves that
    /// plane turns, and it must turn about the height of the climber: about any other the shade would race over
    /// the bark. This is the sum of all it has turned so far, for every quarter of a metre of one day.
    private static let turned: [Double] = {
        var list = [0.0], last = Double(rise(metres:0))
        for i in 1...Int(Daylight.day*4) {
            // The day ends a hair before the next begins.
            let now = Double(rise(metres:min(Daylight.day-0.001,Float(i)*0.25)))
            list.append(list.last!+3*(Double(i)*0.25-0.125)*(now-last))
            last = now
        }
        return list
    }()
    /// How far up that picture the foot of a tree lies, whose climb began at `began`, while the squirrel is at `metres`.
    static func shift(metres: Float, began: Float, rise: Float, period: Double) -> Float {
        let m = Double(max(0,metres)), day = Double(Daylight.day), whole = (m/day).rounded(.down), rest = (m-whole*day)*4
        let i = min(turned.count-2,Int(rest)), part = turned[i]+(turned[i+1]-turned[i])*(rest-Double(i))
        let sum = whole*turned.last!+part+3*day*whole*Double(rise-Self.rise(metres:0))
        let at = 3*Double(began)*Double(rise)-sum
        return Float(at-(at/period).rounded(.down)*period)
    }
}

/// The colours that the air gives to the light, for every height of the sun. The table comes from
/// Tools/air.py --swift, out of the same working as the sky in Assets/Air.bin, so that wood and sky agree.
enum Air {
    typealias V = SIMD3<Float>
    /// The sun of midday. It rakes over the bark even then, as it does in spring and autumn.
    static let highest: Float = 47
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
        let now = at(high).sun, top = at(highest).sun
        // Even the last sun is never one single red: the haze round it is lit as well.
        var c = noonSun*(now/top)
        c = c/light(c)*0.88+V(1.02,1,0.94)*0.12
        // Then only the bright sky in the west is left, and after it the moon.
        c = simd_mix(V(1.18,0.97,0.78),c,V(repeating:ease(-3.5,1.5,high)))
        c = simd_mix(moon/light(moon),c,V(repeating:ease(-9.5,-4,high)))
        let noon = noonSun/light(noonSun)
        c = simd_mix(c,noon,V(repeating:ease(34,highest,high)))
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
