import Foundation

/// The way from the top of one tree to the trunk of the next. The simulation only counts its
/// ticks. `Flight.swift` turns them into a picture.
struct Crossing: Equatable, Sendable {
    /// From the last grip on the old tree to the first on the new one, 1.4 s.
    static let ticks = 168
    /// Trunk to trunk, how far the squirrel drops, and where it lands above the new tree's foot.
    static let distance: Float = 5.6, drop: Float = 2.0, landingHeight: Float = 1.7
    /// Where it leaves the old bark. `landing` is on the new trunk, on the side that faces the
    /// old one, so the angle and the feel of left and right carry over.
    private(set) var launch: Climb.Hold
    let landing: Climb.Hold
    /// How fast it ran up to the edge, m/s.
    var speed = Climb.Tuning.climbSpeed
    /// How fast it still went round the trunk there, rad/s.
    var turning: Float = 0
    /// The share of the last tick of the climb that was still to go when the squirrel came over the edge.
    /// Only the picture uses it, which would else lose that time.
    var early: Float = 0
    var tick = 0
    var progress: Float {Float(tick)/Float(Self.ticks)}
    /// For the picture: it came over the edge so much of a turn earlier.
    mutating func edge(turned: Float) {launch.angle -= turned}
    /// For the picture: how far the leap is `blend` of the way through the present tick, below zero while that
    /// is still a piece of the climb. The time gained at the edge is used up evenly, so that it ends on its tick.
    func shown(_ blend: Float) -> Float {
        let since = Float(tick)-1+blend, all = Float(Self.ticks)
        return (since+early*(1-max(0,since)/all))/all
    }
}

/// Where round the trunk the squirrel was over the last metre of its way, for the camera that follows it.
/// It passed every limb there, so what comes after it on the same way does too.
struct Trail: Equatable, Sendable {
    /// One place for each `step` metres, the latest first, as turns away from the angle of now.
    private var places = SIMD32<Float>.zero
    private var gone: Float = 0
    static let step: Float = 0.03

    /// `way` metres further, up or down, with a turn of `swing`.
    mutating func go(_ way: Float, _ swing: Float) {
        places -= swing
        gone += abs(way)
        while gone >= Self.step {
            gone -= Self.step
            let old = places
            for i in 1..<32 {places[i] = old[i-1]}
            // Where it was when it came by the mark.
            places[0] = -swing*min(1,gone/max(1e-6,abs(way)))
        }
    }
    /// The angle so many metres back, seen from now.
    private func back(_ far: Float) -> Float {
        let x = (far-gone)/Self.step
        if x <= 0 {return places[0]*far/max(1e-6,gone)}
        let i = min(30,Int(x)), t = min(1,x-Float(i))
        return places[i]+(places[i+1]-places[i])*t
    }
    /// The mean of a stretch of it, heaviest in the middle, so that the camera swings evenly.
    static let near: Float = 0.29, far: Float = 0.68
    var lag: Float {
        var sum: Float = 0, all: Float = 0
        for i in 0..<9 {
            let weight = 1-abs(Float(i)-4)/5
            sum += weight*back(Self.near+(Self.far-Self.near)*(Float(i)+0.5)/9)
            all += weight
        }
        return sum/all
    }
}

/// Losing the grip with a heart to spare: the claws drag down the bark towards the open side.
struct Slip: Equatable, Sendable {
    static let ticks = 108
    let from, to: Climb.Hold
    var tick = 0
}

/// The claws tore loose for a moment on this patch.
struct Skid: Equatable, Sendable {
    let patch: Patch
    /// The tick of the run at which it happened, and the side to which the squirrel was turning.
    let tick: Int
    let side: Float
}

/// What one tick brought, in order.
enum RunEvent: Equatable, Sendable {
    case contact(Contact)
    case took(Find)
    /// The last acorn of a trail. It is worth one more.
    case trail(Int)
    /// A square hit that cost a heart. The `.collision` contact comes just before it.
    case hurt(heartsLeft: Int)
    /// Back on the bark after a slip, steering again.
    case recovered
    /// The fireball went through this limb, an index into `course.boughs`.
    case broke(Int)
    case boost(Bool)
    case leapt
    case landed
    case ended
}

/// A whole run: one practice oak, or tree after tree until the hearts are gone. Every tick
/// depends only on the seed, the choice of weather and the steering so far, so a run can be replayed.
struct Ascent: Equatable, Sendable {
    enum Kind: String, CaseIterable, Sendable {case practice, endless}
    static let fullHearts = 3
    /// Two seconds, so that the pace is back to normal before the row after next can be seen. At full
    /// speed that is 6.25 m/s.
    static let boostTicks = 240, boostPace: Float = 1.25

    let kind: Kind
    let seed: UInt32
    /// Whether wet bark, ice and gusts change the climb. Without it they are only seen and heard.
    private(set) var weather: Bool
    /// The slippery places of this tree. They are there to be drawn whether they count or not.
    private(set) var patches: [Patch] = []
    /// The latest slip of the claws. It is also reported as a `.scrape`.
    private(set) var skid: Skid?
    private var skidded: Set<Int> = []
    /// The climb on the tree under the paws, or the one just left while in the air.
    private(set) var climb: Climb
    /// Trees left behind. The first one is number 0.
    private(set) var tree = 0
    private(set) var hearts = Ascent.fullHearts
    private(set) var acorns = 0
    private(set) var charged = false
    private(set) var boostLeft = 0
    /// The side on which the leap to the next tree ends, known from the moment this one is reached. The
    /// next tree stands straight across the trunk from it. Nil on the practice oak.
    private(set) var crossingAngle: Float?
    /// Ids of the finds taken on this tree.
    private(set) var taken: Set<Int> = []
    private(set) var crossing: Crossing?
    private(set) var slip: Slip?
    private(set) var ticks = 0
    /// For the picture only, see `Trail`.
    private(set) var trail = Trail()
    /// When limbs of this tree broke and when it was reached, for the picture.
    private(set) var breaks: [(limb: Int, tick: Int)] = []
    private(set) var landedAt: Int?
    /// The angle of the last landing. The tree before stands on that side.
    private(set) var cameFrom: Float?
    /// Fresh height on the trees before this one.
    private var climbed = 0.0
    /// Where the climb on this tree began, and the highest bark reached on it.
    private var entry: Float = 0, high: Float = 0
    /// Each tree is grown once: the first for a retry, the next before this one is reached.
    private let first: Course
    private var upcoming: Course?
    /// Grown ahead of time away from the main thread, by number. They are the same trees either way.
    private var grown: [Int:Course] = [:]

    /// The size of a thing to pick up, all round its place on the bark.
    private static let findSize: Float = 0.03
    static let landingSpeed: Float = 0.6
    /// A slip goes this far down, further only when the way across asks for it. It ends this far
    /// beyond the edge of the limb, in radians, and at least this far from any other.
    private static let slipDrops: [Float] = [0.9, 1.2, 1.5]
    private static let slipMargin: Float = 0.15, slipRoom: Float = 0.04
    /// The boost ends early enough for the speed to be back to usual when its time is up: braking
    /// hard at first and then easing, as `Climb.Pace` has it.
    private static let boostEase = Dictionary(uniqueKeysWithValues:Tempo.allCases.map {($0,easing($0))})
    private static func easing(_ tempo: Tempo) -> Int {
        typealias Pace = Climb.Pace
        var over = (boostPace-1)*Pace.full*tempo.speed, ticks = 0
        while over > 0 {
            over -= min(Pace.gain,max(Pace.settling,over*Pace.response))*Climb.Tuning.dt
            ticks += 1
        }
        return ticks
    }

    init(_ kind: Kind = .practice, seed: UInt32 = 0, tempo: Tempo = .standard, weather: Bool = false) {
        self.init(kind,seed:seed,first:kind == .practice ? .practice : Forest(seed:seed,tempo:tempo).tree(0),weather:weather)
    }
    /// Starts on a given tree, so that the checks can place limbs and finds.
    init(_ kind: Kind, seed: UInt32, first: Course, weather: Bool = false) {
        self.kind = kind
        self.seed = seed
        // The practice oak is dry for ever.
        self.weather = weather && kind == .endless
        patches = kind == .endless ? Patch.all(on:first,seed:seed) : []
        self.first = first
        climb = Climb(course:first,legs:Self.legs(kind))
        crossingAngle = kind == .endless ? Self.way(on:first,from:0) : nil
    }
    private static func legs(_ kind: Kind) -> Climb.Legs {kind == .practice ? .steady : .quick}
    /// The next tree, as soon as it is grown, and past the last limb of this one in any case.
    var next: Course? {upcoming ?? grown[tree+1]}

    /// The trees stand nearly in a line. As a leap ends, the trunk ahead then hides the place of the one
    /// after it from both cameras, and that one can be there without ever having come.
    static let bend: Float = 0.4
    /// Where the way leads on from a tree that was reached at `arrival`: as near as the bend allows to
    /// the middle of an opening in the last row. It depends on the trees alone and not on the player.
    static func way(on course: Course, from arrival: Float) -> Float {
        guard let last = course.limbs.last else {return arrival}
        let row = course.boughs.filter {abs($0.height-last.height) < 0.6}
        func room(_ angle: Float) -> Float {row.map {abs(Climb.wrap(angle-$0.angle))-$0.halfWidth}.min()!}
        return (-8...8).map {arrival+bend*Float($0)/8}.max {room($0) < room($1)}!
    }
    /// Above the last row nothing is left to dodge, and the squirrel runs round to the side from which it
    /// leaps, as fast as its paws can turn. Close to that side the player steers as ever.
    private func led(_ steer: Float) -> Float {
        guard kind == .endless, climb.course.top == .broken, climb.passed == climb.course.limbs.count,
              let last = climb.course.limbs.last, let side = crossingAngle else {return steer}
        // The side limbs of the row may reach a little higher than the one that counts.
        let clear = climb.course.boughs.filter {abs($0.height-last.height) < 0.6}.map {$0.height+$0.radius}.max()!
        // Nor may it be drawn away from anything that can still be taken.
        let sweets = climb.course.finds.last.map {$0.height+Self.findSize} ?? 0
        guard climb.height-Climb.Tuning.bodyHalfLength > max(clear+0.02,sweets) else {return steer}
        let way = Climb.wrap(side-climb.angle), v = climb.angularVelocity
        let coming = v*abs(v)/(2*Climb.Tuning.turnBraking*climb.legs.turn*(1-Climb.Tuning.slide*climb.footing.slick))+v*0.09
        let round = min(1,max(-1,(way-coming)*4)), share = min(1,abs(way)/0.6)
        return steer+(round-steer)*share
    }
    /// Fresh metres of bark climbed. Falling, slipping and flying add nothing.
    var metres: Double {climbed+Double(high)-Double(entry)}
    var phase: RunPhase {climb.phase}
    /// The pace at which the whole wood is climbed.
    var tempo: Tempo {first.tempo}

    mutating func start() {
        self = Ascent(kind,seed:seed,first:first,weather:weather)
        climb.start()
        climb.goesOn = kind == .endless
    }
    /// Hands over `Forest(seed:seed).tree(number)`, so that the climb never waits for it.
    mutating func expect(_ course: Course, number: Int) {grown[number] = course}
    static func == (a: Ascent, b: Ascent) -> Bool {
        a.kind == b.kind && a.seed == b.seed && a.ticks == b.ticks && a.tree == b.tree && a.hearts == b.hearts
            && a.acorns == b.acorns && a.charged == b.charged && a.boostLeft == b.boostLeft && a.taken == b.taken
            && a.crossing == b.crossing && a.slip == b.slip && a.climbed == b.climbed && a.high == b.high
            && a.climb == b.climb && a.upcoming == b.upcoming && a.weather == b.weather && a.skid == b.skid
    }
    /// Back below a branch of the same tree, to try it once more. The first hit ends it, and nothing in
    /// it counts. The clock runs on, so that what broke stays broken for as long as it was.
    mutating func rehearse(from place: Climb.Hold, speed: Float, warm: Float) {
        guard kind == .endless else {return}
        climb.again(from:place,speed:speed,warm:warm)
        climb.goesOn = true
        (hearts,charged,boostLeft,slip,crossing,landedAt) = (1,false,0,nil,nil,nil)
        high = max(entry,place.height)
    }
    mutating func pause() {climb.pause()}
    mutating func resume() {climb.resume()}

    mutating func step(steer: Float) -> [RunEvent] {
        guard phase == .climbing else {return []}
        ticks += 1
        if crossing != nil {return fly()}
        var events: [RunEvent] = []
        if boostLeft > 0 {
            boostLeft -= 1
            if boostLeft == 0 {events.append(.boost(false))}
        }
        let from = Climb.Hold(height:climb.height,angle:climb.angle)
        let slipping = slip != nil
        var contacts: [Contact] = []
        if slipping {
            events += slide()
        } else {
            climb.pace = boostLeft > Self.boostEase[tempo]! ? Self.boostPace : 1
            climb.charged = charged
            let broken = climb.broken.count, under = tread()
            contacts = climb.step(steer:led(steer))
            if let under, abs(climb.angularVelocity) > Self.hard, climb.footing.slick >= Footing.loose,
               phase == .climbing, !contacts.contains(.scrape), skidded.insert(under).inserted {
                climb.skid()
                skid = Skid(patch:patches[under],tick:ticks,side:climb.contactSide)
                contacts.append(.scrape)
            }
            high = max(high,climb.height)
            for contact in contacts {
                events.append(contact == .finish && kind == .endless ? .leapt : .contact(contact))
            }
            if climb.broken.count > broken, let limb = climb.broken.last {
                charged = false
                breaks.append((limb,ticks))
                events.append(.broke(limb))
            }
        }
        trail.go(climb.height-from.height,climb.angle-from.angle)
        guard kind == .endless else {
            if phase != .climbing {events.append(.ended)}
            return events
        }
        // Finds are swept up before a hit is counted, so that a hit also ends a boost just taken.
        let found = gather(from:from)
        let square = contacts.contains(.collision)
        if square {
            // In a boost a late player cannot turn in time, so there a hit costs the boost and no heart.
            if boostLeft == 0 {hearts -= 1}
            events.append(.hurt(heartsLeft:hearts))
        }
        events += found
        if square {
            if boostLeft > 0 {
                boostLeft = 0
                events.append(.boost(false))
            }
            climb.pace = 1
            if hearts > 0 {
                climb.catchHold()
                slip = planSlip()
            } else {
                events.append(.ended)
            }
            return events
        }
        if upcoming == nil && climb.passed == climb.course.limbs.count {
            // Grown here only if nobody else has done it in all the time of the climb.
            upcoming = grown[tree+1] ?? Forest(seed:seed,tempo:tempo).tree(tree+1)
        }
        if contacts.contains(.finish) {
            crossing = Crossing(launch:.init(height:climb.height,angle:climb.angle),
                                landing:.init(height:Crossing.landingHeight,angle:crossingAngle ?? climb.angle),
                                speed:climb.speed,turning:climb.angularVelocity)
            crossing?.early = 1-min(1,(climb.height-from.height)/max(1e-6,climb.speed*Climb.Tuning.dt))
        }
        return events
    }

    // MARK: - Weather

    /// A turn as fast as this tears the claws loose on a slippery patch, rad/s. Full tilt gives 2.36.
    static let hard: Float = 1.0

    /// Feels the bark and the wind of this tick. Returns the patch under the body, if it is on one.
    private mutating func tread() -> Int? {
        guard weather else {return nil}
        let season = Season.counting(metres:Float(metres),seed:seed)
        let (slick,patch) = Footing.slick(climb.height,climb.angle,patches,season,furrows:climb.course.furrows)
        climb.footing = Footing(slick:slick,push:Footing.push(climb.angle,season)*Footing.open(climb))
        return patch
    }
    /// The player may turn this off and on in the middle of a run.
    mutating func heed(_ weather: Bool) {
        self.weather = weather && kind == .endless
        climb.footing = .firm
    }

    // MARK: - Between the trees

    private mutating func fly() -> [RunEvent] {
        crossing?.tick += 1
        guard let flight = crossing, flight.tick >= Crossing.ticks, let course = upcoming else {return []}
        climbed = metres
        entry = flight.landing.height
        high = entry
        tree += 1
        taken = []
        breaks = []
        patches = Patch.all(on:course,seed:seed)
        skidded = []
        skid = nil
        landedAt = ticks
        cameFrom = flight.landing.angle
        crossing = nil
        trail = Trail()
        crossingAngle = Self.way(on:course,from:flight.landing.angle)
        upcoming = nil
        grown = grown.filter {$0.key > tree}
        let clock = climb.ticks+Crossing.ticks, warm = climb.warm, rush = climb.rush
        climb = Climb(course:course,legs:Self.legs(kind))
        // It is as warm as it was before the leap, so the pace is back within a second.
        (climb.warm,climb.rush) = (warm,rush)
        climb.land(at:flight.landing,speed:Self.landingSpeed,ticks:clock)
        climb.goesOn = true
        return [.landed]
    }

    // MARK: - Finds

    private mutating func gather(from: Climb.Hold) -> [RunEvent] {
        var events: [RunEvent] = []
        let to = Climb.Hold(height:climb.height,angle:climb.angle)
        let reach = Climb.Tuning.bodyHalfLength+Self.findSize
        for find in climb.course.finds where find.height > min(from.height,to.height)-reach
            && find.height < max(from.height,to.height)+reach && !taken.contains(find.id)
            && Climb.sweeps(from:from,to:to,over:.init(height:find.height,angle:find.angle),margin:Self.findSize) {
            taken.insert(find.id)
            events.append(.took(find))
            switch find.kind {
            case .acorn:
                acorns += 1
                if find.trail >= 0 && climb.course.finds.allSatisfy({
                    $0.kind != .acorn || $0.trail != find.trail || taken.contains($0.id)}) {
                    acorns += 1
                    events.append(.trail(find.trail))
                }
            case .heart:
                if hearts < Self.fullHearts {hearts += 1} else {acorns += 1}
            case .speed:
                if boostLeft == 0 {events.append(.boost(true))}
                boostLeft = Self.boostTicks
            case .fireball:
                if charged {acorns += 1} else {charged = true}
            }
        }
        return events
    }

    // MARK: - Slips

    private mutating func slide() -> [RunEvent] {
        guard var fall = slip else {return []}
        fall.tick += 1
        let t = Float(fall.tick)/Float(Slip.ticks)
        climb.slide(to:Self.along(fall.from,fall.to,t))
        if fall.tick < Slip.ticks {
            slip = fall
            return []
        }
        slip = nil
        return [.recovered]
    }

    /// Eased so that neither speed nor acceleration jumps at either end.
    private static func along(_ from: Climb.Hold, _ to: Climb.Hold, _ t: Float) -> Climb.Hold {
        if t >= 1 {return to}
        let eased = t*t*t*(t*(t*6-15)+10)
        return .init(height:from.height+(to.height-from.height)*eased,
                     angle:from.angle+(to.angle-from.angle)*eased)
    }

    /// Down and across to open bark: preferably the nearer side of the limb that was hit, from
    /// which straight up misses it. Where both sides are shut, the nearest other opening.
    private func planSlip() -> Slip? {
        guard let index = climb.hit else {return nil}
        let limbs = climb.boughs, struck = climb.course.boughs[index]
        let from = Climb.Hold(height:climb.height,angle:climb.angle)
        let body = Climb.Tuning.bodyHalfWidth, long = Climb.Tuning.bodyHalfLength
        // Start far enough under the lowest limb of this row to leave time to steer.
        let row = limbs.filter {abs($0.height-struck.height) < 0.6}
        let under = row.map {$0.height-$0.radius}.min()! - long - Self.slipDrops[0]
        func sides(_ limb: Limb) -> [Float] {
            let centre = from.angle+Climb.wrap(limb.angle-from.angle)
            let reach = limb.halfWidth+body+Self.slipMargin
            return [centre-reach,centre+reach].sorted {abs($0-from.angle) < abs($1-from.angle)}
        }
        let others = row.flatMap(sides).sorted {abs($0-from.angle) < abs($1-from.angle)}
        for angle in sides(struck)+others {
            for drop in Self.slipDrops {
                let to = Climb.Hold(height:max(0,min(from.height-drop,under)),angle:angle)
                let open = limbs.allSatisfy {limb in
                    limb.height+limb.radius < to.height-long || limb.height-limb.radius > struck.height+0.4
                        || abs(Climb.wrap(angle-limb.angle)) >= limb.halfWidth+body
                            + (limb == struck ? Self.slipMargin-0.001 : Self.slipRoom)
                }
                if open && limbs.allSatisfy({$0 == struck || !Self.crosses(from,to,$0)}) {
                    return Slip(from:from,to:to)
                }
            }
        }
        // Only a row with no opening at all gets here. Drop well under it, with time to look.
        return Slip(from:from,to:.init(height:max(0,under-Self.slipDrops[2]),angle:from.angle))
    }

    /// Whether the slide would drag the body through this limb.
    private static func crosses(_ from: Climb.Hold, _ to: Climb.Hold, _ limb: Limb) -> Bool {
        (1...24).contains {
            let place = along(from,to,Float($0)/24)
            let x = max(0,abs(Climb.wrap(place.angle-limb.angle))-Climb.Tuning.bodyHalfWidth)/limb.halfWidth
            let y = max(0,abs(place.height-limb.height)-Climb.Tuning.bodyHalfLength)/limb.radius
            return x*x+y*y < 1
        }
    }
}
