import Foundation

/// The year and the weather at one place of a run. All of it follows from the seed of the wood and the
/// metres climbed, so a run can be replayed, and nothing changes in a leap or a slip, where no metres are
/// made. `metres` are those of the score. (`ViewPose.climbed` is a third of them.)
///
/// The look, the leaves, the sound and the rules all read this one struct. Unless it says otherwise a
/// number runs from 0 to 1 and never jumps.
struct Season: Equatable, Sendable {
    /// Where the year is: spring begins at 0, summer at 1, autumn at 2 and winter at 3. Always below 4.
    var year: Float = 1.7

    // The trees. `leaf`, `buds` and `colour` are those of a middling tree. See `dress` for one tree.
    /// How much of the crown is in leaf.
    var leaf: Float = 1
    var buds: Float = 0
    /// Green to full autumn. It goes back to 0 in the dead of winter, while no leaf hangs.
    var colour: Float = 0
    /// How thickly leaves come down through the air.
    var falling: Float = 0
    /// Fallen leaves that lie about and stick to the bark.
    var litter: Float = 0

    // The air.
    var rain: Float = 0
    var snowing: Float = 0
    /// At 1 it is as thick as fairness allows. See `veil`.
    var fog: Float = 0
    /// The side from which the wind blows, as an angle round the trunk. It is the same in the whole wood
    /// and wanders slowly. Air moves along minus `Course.radial(windFrom)`.
    var windFrom: Float = 0
    /// The steady breeze.
    var wind: Float = 0.2
    /// The gust where the squirrel is. Only this one pushes.
    var gust: Float = 0
    /// The same gust in the crowns ahead. It comes `Season.herald` metres before the squirrel feels it.
    var crown: Float = 0

    // The bark.
    /// Water on open bark. See `wet(at:)` for one side of the trunk.
    var wet: Float = 0
    /// Snow that lies on limbs and floor and clings to the weather side.
    var snow: Float = 0
    /// Ice where water ran, rime on the edges.
    var frost: Float = 0
    /// Melting: drips, and slush instead of snow.
    var thaw: Float = 0

    /// Late summer, dry and nearly still. The practice oak stays in it for ever.
    static let still = Season()

    // MARK: - Lengths, in metres climbed

    static let length: Float = 450
    /// How far ahead a gust can be seen and heard: 1.8 s at full pace, 1.4 s in a boost.
    static let herald: Float = 9
    /// How far bark must have looked wet, icy or white before it counts as slippery: the way over which a
    /// row of limbs is in view at full pace.
    static let notice: Float = 8.2
    private static let spell: Float = 300, puff: Float = 45

    // MARK: - Draws and curves

    private static func draw(_ number: Int, _ salt: UInt32, _ seed: UInt32) -> Float {
        var x = seed &+ UInt32(truncatingIfNeeded:number) &* 0x9e3779b9 &+ salt &* 0x85ebca6b
        x = (x ^ (x >> 16)) &* 0x7feb352d
        x = (x ^ (x >> 15)) &* 0x846ca68b
        return Float((x ^ (x >> 16)) >> 8) / 16777216
    }
    static func ease(_ low: Float, _ high: Float, _ x: Float) -> Float {
        let t = min(1,max(0,(x-low)/(high-low)))
        return t*t*(3-2*t)
    }
    /// Up over the first two places of the year and down over the last two. `at` may run past 4.
    private static func hill(_ year: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
        let y = year < a ? year+4 : year
        return ease(a,b,y)*(1-ease(c,d,y))
    }

    // MARK: - The year

    /// Where in the year the run of this seed begins: well inside one of the four seasons.
    static func start(_ seed: UInt32) -> Float {
        min(3,(draw(0,21,seed)*4).rounded(.down))+0.15+0.6*draw(0,22,seed)
    }
    /// Late summer, dry for a good while and with all its leaves: for the first run ever.
    static func gentle(_ seed: UInt32) -> Bool {(1.45...1.75).contains(start(seed))}
    /// The first seed from here on that begins gently.
    static func gentle(from seed: UInt32) -> UInt32 {
        var seed = max(1,seed)
        while !gentle(seed) {seed = max(1,seed &+ 1)}
        return seed
    }

    init() {}
    init(metres: Float, seed: UInt32) {
        let metres = max(0,metres)
        year = (Self.start(seed)+metres/Self.length).truncatingRemainder(dividingBy:4)
        (leaf,buds,colour) = Self.dress(year)
        falling = Self.hill(year,2.15,2.5,2.65,3.0)
        litter = Self.hill(year,2.35,2.75,3.1,3.5)
        // No two winters are alike. They are counted from autumn to autumn, when no snow lies.
        let winter = Int((Self.start(seed)+metres/Self.length+2)/4)
        snow = Self.hill(year,2.95,3.35,3.55,3.95)*(0.6+0.4*Self.draw(winter,23,seed))
        frost = Self.hill(year,2.8,3.15,3.55,3.8)
        thaw = Self.hill(year,3.5,3.75,3.95,4.3)

        // One spell of weather to a stretch of the way, dried off before the next begins. The first
        // comes late, so that a run starts on dry bark or on old snow.
        let number = Int(metres/Self.spell), here = metres-Float(number)*Self.spell
        if let (from,long) = Self.shower(number,seed) {
            let hard = 0.65+0.35*Self.draw(number,4,seed), end = from+long
            let falls = hard*Self.ease(from,from+0.35*long,here)*(1-Self.ease(end-0.4*long,end,here))
            // It turns to snow and back by way of sleet.
            let cold = Self.hill(year,2.8,3.05,3.55,3.75)
            rain = falls*(1-cold)
            snowing = falls*cold
            wet = Self.ease(from,from+0.35*long,here)*(1-Self.ease(end-10,end+72,here))*(1-cold)
        }
        // Melting snow runs down the bark, rain or no rain.
        wet = max(wet,0.85*thaw)

        // Mist lies between two spells. Half a spell further on it is gone.
        let shifted = metres+Self.spell/2, bank = Int(shifted/Self.spell), along = shifted-Float(bank)*Self.spell
        if bank > 0 && Self.draw(bank,5,seed) < 0.5 {
            let thick = Self.hill(year,1.9,2.25,3.9,4.5)*(0.5+0.5*Self.draw(bank,6,seed))
            fog = thick*Self.ease(60,140,along)*(1-Self.ease(170,260,along))
        }

        windFrom = Climb.wrap(Self.side(seed)+0.35*sinf(metres/410+6.28*Self.draw(0,8,seed)))
        let season: Float = 0.22+0.38*Self.hill(year,1.9,2.4,3.0,3.6)
        wind = min(1,season+0.25*max(rain,snowing))
        gust = Self.gust(metres,seed)
        crown = Self.gust(metres+Self.herald,seed)
    }

    /// Where rain or snow begins in one spell and how long it lasts, if it falls there at all.
    private static func shower(_ number: Int, _ seed: UInt32) -> (from: Float, long: Float)? {
        let from = number == 0 ? 115+20*draw(0,1,seed) : 30+60*draw(number,1,seed)
        let long = number == 0 ? 60+25*draw(0,2,seed) : 70+60*draw(number,2,seed)
        let middle = (start(seed)+(Float(number)*spell+from+long/2)/length).truncatingRemainder(dividingBy:4)
        // Showers in spring and autumn, snow in winter, a dry summer with a shower now and then.
        let likely: Float = [0.95,0.4,0.85,0.9][Int(middle)]
        return draw(number,3,seed) < likely ? (from,long) : nil
    }
    /// How far grey cloud has covered the sky. It comes up well before the first drop or flake and goes slowly
    /// after the last, for a sky does not change in the time of a few steps.
    static func overcast(metres: Float, seed: UInt32) -> Float {
        let metres = max(0,metres), number = Int(metres/spell)
        return (max(0,number-1)...number+1).map { n in
            guard let (from,long) = shower(n,seed) else {return 0}
            let here = metres-Float(n)*spell, end = from+long
            return ease(from-75,from+0.25*long,here)*(1-ease(end-0.35*long,end+80,here))
        }.max()!
    }

    /// The side from which the weather of this wood comes. The wind stays within 0.35 rad of it.
    static func side(_ seed: UInt32) -> Float {2 * .pi*draw(0,7,seed) - .pi}

    /// Leaf, buds and colour of one tree. `own`, 0...1, makes it early or late by up to 55 m.
    static func dress(_ year: Float, own: Float = 0.5) -> (leaf: Float, buds: Float, colour: Float) {
        let y = year-0.24*(own-0.5), at = y < 0 ? y+4 : y >= 4 ? y-4 : y
        return (hill(at,0.3,0.95,2.3,3.0),hill(at,0.02,0.3,0.45,0.9),hill(at,1.85,2.5,3.15,3.85))
    }

    /// The gusts, one at most to a stretch of 45 m. Each swells for 4 m, blows for 4 to 7 and dies away.
    private static func gust(_ metres: Float, _ seed: UInt32) -> Float {
        let number = Int(metres/puff), here = metres-Float(number)*puff
        // None before the player has settled in.
        guard number >= 2 else {return 0}
        let year = (start(seed)+Float(number)*puff/length).truncatingRemainder(dividingBy:4)
        let likely: Float = [0.3,0.6,0.75,0.45][Int(year)]
        guard draw(number,9,seed) < likely else {return 0}
        let from = 10+10*draw(number,10,seed), end = from+8+3*draw(number,11,seed)
        return (0.55+0.45*draw(number,12,seed))*ease(from,from+4,here)*(1-ease(end,end+8,here))
    }

    // MARK: - For those who draw and play

    /// Water on the bark on the side `angle` of a trunk. The lee stays much drier.
    func wet(at angle: Float) -> Float {wet*Self.weathered(angle,from:windFrom,lee:0.25+0.5*thaw)}
    /// 1 on the side the weather comes from and `lee` behind the trunk.
    static func weathered(_ angle: Float, from side: Float, lee: Float) -> Float {
        lee+(1-lee)*ease(-0.6,0.5,cosf(angle-side))
    }
    /// The part of the light from a branch that must still come through mist, rain and snow over `metres`.
    /// Whatever is drawn may hide no more than this says. A row in view is 8.1 m away at most and keeps
    /// at least 0.6 of its contrast.
    func veil(_ metres: Float) -> Float {expf(-0.061*min(1,fog+0.35*snowing+0.2*rain)*metres)}

    /// What the shaders need, four numbers at a time.
    var trees: SIMD4<Float> {[leaf,buds,colour,falling]}
    var air: SIMD4<Float> {[rain,snowing,fog,litter]}
    var bark: SIMD4<Float> {[wet,snow,frost,thaw]}
    /// Where the air goes, x and z, then the gust here and the one in the crowns. The breeze is `wind`.
    var blowing: SIMD4<Float> {[-sinf(windFrom),-cosf(windFrom),gust,crown]}
}

/// A place on the bark that gives way in some weather. It is there from the first sight of the tree and
/// never moves. Only how wet, icy or white it is changes with the season.
struct Patch: Equatable, Sendable {
    enum Kind: Int, CaseIterable, Sendable {
        /// A cushion on the side that the sun never reaches. Slippery when wet.
        case moss
        /// Where water runs down the bark: a sheen in the rain, clear ice in frost.
        case seep
        /// Snow blown on to the weather side.
        case drift
        /// Wet leaves stuck to the bark.
        case leaves
    }
    /// Counted from the foot of the tree.
    let id: Int
    let kind: Kind
    let height, angle: Float
    /// Radians and metres, to the outermost edge.
    let halfWidth, halfLength: Float

    /// 1 inside and 0 from the edge on. The picture must follow this shape: whatever it adds to break the
    /// outline stays within a tenth of the size.
    func cover(_ height: Float, _ angle: Float) -> Float {
        let x = Climb.wrap(angle-self.angle)/halfWidth, y = (height-self.height)/halfLength
        let square = x*x+y*y
        return square >= 1 ? 0 : 1-Season.ease(0.72,1,square.squareRoot())
    }
    /// How much of it there is to see: a sheen on moss, water or ice, snow or leaves.
    func shown(_ season: Season) -> Float {
        switch kind {
        case .moss: max(season.wet,season.frost)
        case .seep: max(season.wet,season.frost)
        case .drift: season.snow
        case .leaves: min(1,1.4*season.litter)*max(season.wet,0.5*season.frost)
        }
    }
    /// How far it lets the claws slide when it is all there. Ice is the worst.
    func slick(_ season: Season) -> Float {
        switch kind {
        case .moss: 0.70*max(season.wet,0.8*season.frost)
        case .seep: max(0.65*season.wet,season.frost)
        case .drift: 0.75*season.snow
        case .leaves: 0.80*shown(season)
        }
    }

    /// The patches of one tree. They follow from the tree and the wood alone. None lies close under a row,
    /// in the bark after a landing or above the last row, and no height is slippery all the way round.
    static func all(on course: Course, seed: UInt32) -> [Patch] {
        guard course.top == .broken, let last = course.limbs.last else {return []}
        var random = Forest.Random(seed:course.seed ^ seed &* 0x9E37_79B1,number:-7)
        var list: [Patch] = []
        let weather = Season.side(seed), begin = Crossing.landingHeight+Season.notice
        var below: Float = 0
        for limb in course.limbs {
            let low = max(begin,below+0.7), high = limb.height-(limb.height == last.height ? 1.6 : 1.2)
            below = limb.height
            for half in 0..<2 {
                // Drawn in any case, so that a change to one leaves the others alone.
                let kind = pick(random.unit()), there = random.unit() < 0.88
                let wide = random.within(0.6,1.0), tall = random.within(0.9,2.0)
                let place = random.unit(), aside = random.within(-1,1)
                let room = (high-low)/2, foot = low+Float(half)*room
                guard there, room > 1.5 else {continue}
                let long = min(tall,room/2)
                list.append(Patch(id:list.count,kind:kind,height:foot+long+(room-2*long)*place,
                                  angle:Climb.wrap((kind == .moss ? north : weather)+aside*(kind == .moss ? 0.8 : 1.3)),
                                  halfWidth:wide,halfLength:long))
            }
        }
        return list
    }
    /// The side on which Bark.h grows its moss.
    static let north: Float = 2.08
    private static func pick(_ share: Float) -> Kind {
        share < 0.25 ? .moss : share < 0.62 ? .seep : share < 0.85 ? .drift : .leaves
    }
}

extension Footing {
    /// How slippery the bark is. `season` must be the one that counts, from `Season.counting`.
    static func slick(_ height: Float, _ angle: Float, _ patches: [Patch], _ season: Season,
                      furrows: Float) -> (value: Float, patch: Int?) {
        var most = 0.32*season.wet(at:angle), under: Int?
        for patch in patches where abs(height-patch.height) < patch.halfLength {
            let here = patch.slick(season)*patch.cover(height,angle)
            if here > most {(most,under) = (here,patch.id)}
        }
        return (most*(1-0.3*furrows),under)
    }
    /// How far the squirrel is out in the wind, 0...1. A gust takes it on the clear bark between two rows
    /// and has let go before the last moment at which a turn for the next row can begin. Above the last
    /// row it is led to the side of the leap, and the wind leaves it alone.
    static func open(_ climb: Climb) -> Float {
        let limbs = climb.course.limbs
        guard climb.passed < limbs.count else {return 0}
        let to = limbs[climb.passed].height-climb.height
        let from = climb.passed > 0 ? climb.height-limbs[climb.passed-1].height : 9
        // The last turn begins `Drive.turn` before the row, and the wind is gone by then.
        let pace = max(climb.speed,Climb.Pace.first), calm = climb.course.drive.rows > 4 ? Drive.turn+0.12 : Self.calm
        return Season.ease(0.3,1.2,from)*Season.ease(calm*pace,(calm+0.25)*pace,to)
    }
    /// Seconds before a row from which on no gust pushes.
    static let calm: Float = 0.85
    /// Round the trunk with the wind and away from it, until the trunk itself gives shelter.
    static func push(_ angle: Float, _ season: Season) -> Float {
        let off = angle-season.windFrom
        return gale*season.gust*sinf(off)*Season.ease(-0.75,-0.1,cosf(off))
    }
}

extension Season {
    /// The bark as the rules take it. What is wet, icy or white must have looked so for as long as a row of
    /// limbs is in view before it counts, and it stops to count as soon as it looks dry.
    static func counting(metres: Float, seed: UInt32) -> Season {
        var now = Season(metres:metres,seed:seed)
        // Looked at every two metres of the way, for one shower may dry as the thaw sets in.
        for back in 1...4 {
            let before = Season(metres:metres-notice*Float(back)/4,seed:seed)
            now.wet = min(now.wet,before.wet)
            now.snow = min(now.snow,before.snow)
            now.frost = min(now.frost,before.frost)
            now.litter = min(now.litter,before.litter)
        }
        return now
    }
}

extension Course {
    /// How deep the furrows of this bark are, 0 smooth and 1 deep. They give the claws a hold when it is
    /// wet. All oaks are alike in this. Other kinds of tree will differ.
    var furrows: Float {0.5}
}
