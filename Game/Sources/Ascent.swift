import Foundation

/// The way from the top of one tree to the trunk of the next. The simulation only counts its
/// ticks. `Flight.swift` turns them into a picture.
struct Crossing: Equatable, Sendable {
    /// From the last grip on the old tree to the first on the new one, 1.4 s.
    static let ticks = 168
    /// Trunk to trunk, how far the squirrel drops, and where it lands above the new tree's foot.
    static let distance: Float = 5.6, drop: Float = 2.0, landingHeight: Float = 1.7
    /// No landing is higher than this. What changes slowly on the way up a tree begins here, and so never jumps.
    static let highest: Float = 3.2
    /// Where it leaves the old bark. `landing` is on the new trunk, on the side that faces the
    /// old one, so the angle and the feel of left and right carry over.
    private(set) var launch: Climb.Hold
    let landing: Climb.Hold
    /// The bolder landing, when the player has asked for it at the edge, and the tick at which they let go of it.
    /// The tree stands where `landing` says in any case.
    var bold: Climb.Hold?
    var gaveUp: Int?
    /// Ticks in the air for which the turn was not held.
    var lapses = 0
    /// How fast it ran up to the edge, m/s.
    var speed = Climb.Tuning.climbSpeed
    /// How fast it still went round the trunk there, rad/s.
    var turning: Float = 0
    /// The share of the last tick of the climb that was still to go when the squirrel came over the edge.
    /// Only the picture uses it, which would else lose that time.
    var early: Float = 0
    var tick = 0
    var progress: Float {Float(tick)/Float(Self.ticks)}
    /// Where it comes down as things stand, and how fast it runs on from there.
    var goal: Climb.Hold {gaveUp == nil ? bold ?? landing : landing}
    var entrySpeed: Float {gaveUp == nil && bold != nil ? Dare.speed : Ascent.landingSpeed}
    /// For the picture: it came over the edge so much of a turn earlier.
    mutating func edge(turned: Float) {launch.angle -= turned}
    /// For the picture: how far the leap is `blend` of the way through the present tick, below zero while that
    /// is still a piece of the climb. The time gained at the edge is used up evenly, so that it ends on its tick.
    func shown(_ blend: Float) -> Float {
        let since = Float(tick)-1+blend, all = Float(Self.ticks)
        return (since+early*(1-max(0,since)/all))/all
    }
}

/// The choice before a leap. The usual landing is always there and always safe. Now and then a string of acorns
/// leads another way: round the last metres of bark to one side, through the air, and on up the next trunk. Who
/// follows it holds the turn to that side, over the edge and a little longer, and lands higher up. Who lets go too
/// soon lands where one always lands.
struct Dare: Equatable, Sendable {
    /// The side of the picture to which one has to hold.
    let side: Float
    /// Where it ends on the next tree.
    let landing: Climb.Hold
    /// The string: on the old bark, in the air at these ticks of the leap, and on the new bark.
    let lead, flown, beyond: [Find]
    static let moments = [14,36,66,96]
    /// Where round the old trunk one is expected to leave it. The first two hang right above that place, to be seen from
    /// below, and only who comes over the edge near it has them. All ways through the air have met by the third.
    static let leaves: Float = 0.35, near: Float = 0.5, open = 2
    var count: Int {lead.count+flown.count+beyond.filter {$0.kind == .acorn}.count}

    /// It is held for the last metre of bark, but for a fifth of it, and for so many ticks in the air, but for a few.
    static let metre: Float = 1, share: Float = 0.8, air = 36, slack = 7
    /// This much of a full turn counts as held.
    static let held: Float = 0.45
    /// It comes in faster than on the usual place, m/s.
    static let speed: Float = 1.8
    /// Over so much bark below the edge the lead runs, and there nobody draws the squirrel back from it.
    static let run: Float = 2
    /// A whole string is worth so many acorns more.
    static let bonus = 3
    /// Their numbers and that of their trail begin here, apart from those of the tree.
    static let first = 1000
    /// For the picture: they are the fat ones of the year, larger than those that lie along the way.
    /// Those in the air come close to the camera and are seen against the sky.
    static let hanging: Float = 2

    /// `course` is left at `from`, the side of the usual leap, for `next`.
    init?(_ course: Course, from angle: Float, to next: Course, tree: Int) {
        guard let perch = next.perch else {return nil}
        side = perch.side
        landing = .init(height:perch.height,angle:angle+perch.side*perch.turn)
        let trail = Self.first+tree, start = Self.first+tree%2*20
        func acorn(_ i: Int, _ height: Float, _ angle: Float) -> Find {
            Find(id:start+i,kind:.acorn,height:height,angle:Climb.wrap(angle),trail:trail)
        }
        // It bends away as the paws do that follow it.
        let edge = course.length, way = perch.side
        lead = [(2.6,0.0),(1.9,0.05),(1.2,0.15),(0.5,0.32)].enumerated().map {acorn($0.offset,edge-$0.element.0,angle+way*$0.element.1)}
        let up = perch.height, round = landing.angle
        flown = Self.moments.indices.map {acorn(4+$0,up,round)}
        var there = [(0.55,0.03),(1.05,0.10),(1.55,0.20)].enumerated().map {acorn(8+$0.offset,up+$0.element.0,round+way*$0.element.1)}
        if perch.heart {there.append(Find(id:start+11,kind:.heart,height:up+2.1,angle:Climb.wrap(round+way*0.30)))}
        beyond = there
        // Maple keys before the first row would send it there at more than the pace for which the landing was proved.
        guard let row = next.limbs.first, !next.finds.contains(where:{$0.kind == .speed && $0.height < row.height}) else {return nil}
        // Nothing of the tree's own may lie among them.
        for find in there {
            if next.finds.contains(where:{abs($0.height-find.height) < 0.3 && abs(Climb.wrap($0.angle-find.angle)) < 0.45}) {return nil}
        }
    }
    /// A wind that pushes makes it unfair, and so does bark that is all ice, snow or water, however short they last.
    static func fair(_ metres: Float, _ seed: UInt32) -> Bool {
        stride(from:-6 as Float,through:12,by:3).allSatisfy {
            let there = Season(metres:metres+$0,seed:seed)
            return there.gust < 0.35 && max(there.wet,there.snow,there.frost) < 0.8
        }
    }
    /// Whoever comes down higher up has less bark before the first slippery place. It has to be as much as `Patch` promises.
    static func firm(_ next: Course, from height: Float, _ metres: Float, _ seed: UInt32) -> Bool {
        Patch.all(on:next,seed:seed).allSatisfy {
            $0.height-$0.halfLength >= height+Season.notice || $0.slick(Season(metres:metres+$0.height,seed:seed)) < 0.05
        }
    }
    /// `Forest` proved the place from every degree round the trunk. By now it is known from which one it will be, so it is
    /// tried from exactly there: whoever does not steer is stopped, and whoever steers late gets by.
    static func sure(_ next: Course, _ perch: Perch, at angle: Float) -> Bool {
        let end = next.limbs[min(3,next.limbs.count-1)].height+0.5
        for steer: Float in [0,1,-1] {
            var climb = Forest.Entry(next,angle:angle,perch:perch).climb
            while climb.phase == .climbing && climb.height < end {_ = climb.step(steer:steer)}
            if climb.phase == .climbing {return false}
        }
        var climb = Forest.Entry(next,angle:angle,perch:perch).climb, driver = Forest.Driver(reaction:next.drive.patience)
        while climb.phase == .climbing && climb.height < end {
            if climb.step(steer:driver.steer(climb)).contains(.scrape) {return false}
        }
        return climb.phase == .climbing
    }
    /// The turn that takes it, for the checks. Nil while there is nothing to hold.
    static func steer(_ run: Ascent) -> Float? {
        guard let dare = run.dare else {return nil}
        if let air = run.crossing {return air.tick <= Self.air+2 ? dare.side : nil}
        return run.climb.height > run.climb.course.length-1.5 ? dare.side : nil
    }
}

/// What the camera behind the squirrel feels of its run. A push leaves it behind and a turn leans it over, both on
/// soft springs, so that nothing the squirrel does can jerk it. Only the picture uses it.
struct Sway: Equatable, Sendable {
    /// Metres behind and radians over, each with its speed.
    private(set) var back: Float = 0, over: Float = 0
    private var backing: Float = 0, leaning: Float = 0, pace: Float = 0
    private static let hardest: Float = 9, give: Float = 0.30, slow: Float = 5, quick: Float = 6.5, lean: Float = 0.050

    mutating func go(speed: Float, turning: Float) {
        let dt = Climb.Tuning.dt, most = Self.hardest*dt, gain = min(most,max(-most,speed-pace))
        pace += gain
        backing += (Self.give*gain/dt-2*Self.slow*backing-Self.slow*Self.slow*back)*dt
        back += backing*dt
        let full = Climb.Tuning.turnSpeed*Climb.Legs.quick.turn, want = Self.lean*max(-1,min(1,turning/full))
        leaning += ((want-over)*Self.quick*Self.quick-2*Self.quick*leaning)*dt
        over += leaning*dt
    }
    /// Already at this speed, so that a landing is no push.
    mutating func meet(_ speed: Float) {pace = speed}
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
    /// The burning squirrel went through this limb, an index into `course.boughs`.
    case broke(Int)
    /// It caught fire, or the last flame is out.
    case fire(Bool)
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
    /// The most hearts at this pace.
    var full: Int {tempo.hearts}
    /// The ticks of a whole blaze, and how much faster than usual the squirrel runs in it.
    static let burnTicks = Int(Blaze.burns*Climb.Tuning.ticksPerSecond), burnPace: Float = 1.12
    /// The end of the fire is seen for a second before it comes. Whatever would be met within so many seconds after it
    /// burns too, so that the latest turn that the pace allows is still in time.
    static func mercy(_ tempo: Tempo) -> Float {tempo == .easy ? 1 : 0.8}
    /// No faster than this over the edge of a tree, m/s. The squirrel gathers itself for the leap.
    static let edgePace: Float = 6.25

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
    private(set) var hearts: Int
    private(set) var acorns = 0
    /// Ticks for which it still burns, and the ticks of the run at which it caught fire and at which that went out.
    private(set) var burning = 0
    private var caught: Int?, wentOut: Int?
    /// How burnt the coat still was when it caught fire.
    private var scorched: Float = 0
    /// Limbs that this fire has taken. Each is worth one acorn more than the one before.
    private(set) var burnt = 0
    /// Up to this height the last heat still takes what it meets.
    private var spared = -Float.infinity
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
    private(set) var sway = Sway()
    /// The bolder leap to the next tree, if there is one, known as soon as that tree is.
    private(set) var dare: Dare?
    /// What is left of the last string on the bark of this tree, and how many of the present one were taken.
    private(set) var strewn: [Find] = []
    private var strung = 0, stringLength = 0, stringTrail = -1
    /// Ticks in the last metre of the bark, and for how many of them the turn was held.
    private var asked = 0, held = 0
    /// Where and how fast it came down on this tree.
    private(set) var touchdown: (hold: Climb.Hold, speed: Float)?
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

    /// The size of a thing to pick up, all round its place on the bark. They are drawn 1.7 times as large as at first,
    /// and are taken from as much further off.
    static let findSize: Float = 0.05
    static let landingSpeed: Float = 0.6
    /// A slip goes this far down, further only when the way across asks for it. It ends this far
    /// beyond the edge of the limb, in radians, and at least this far from any other.
    private static let slipDrops: [Float] = [0.9, 1.2, 1.5]
    private static let slipMargin: Float = 0.15, slipRoom: Float = 0.04
    /// The boost ends early enough for the speed to be back to usual when its time is up, and so does the fire: braking
    /// hard at first and then easing, as `Climb.Pace` has it.
    private var boostEase = 0, burnEase = 0
    private static func easing(_ course: Course, _ pace: Float) -> Int {
        typealias Pace = Climb.Pace
        var over = (pace-1)*Pace.full*course.drive.speed, ticks = 0
        while over > 0 {
            over -= min(Pace.gain,max(Pace.settling,over*Pace.response))*Climb.Tuning.dt
            ticks += 1
        }
        return ticks
    }
    private mutating func measure(_ course: Course) {
        (boostEase,burnEase) = (Self.easing(course,course.tempo.boost),Self.easing(course,Self.burnPace))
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
        hearts = first.tempo.hearts
        climb = Climb(course:first,legs:Self.legs(kind))
        crossingAngle = kind == .endless ? Self.way(on:first,from:0) : nil
        measure(first)
    }
    private static func legs(_ kind: Kind) -> Climb.Legs {kind == .practice ? .steady : .quick}
    /// The next tree, as soon as it is grown, and past the last limb of this one in any case.
    var next: Course? {upcoming ?? grown[tree+1]}
    /// Everything that was laid on the bark of this tree.
    var laid: [Find] {climb.course.finds+strewn+(dare?.lead ?? [])}

    /// Looks for a bolder leap as soon as the next tree is known. It depends on the wood alone, not on when that is.
    private mutating func look() {
        guard dare == nil, kind == .endless, crossing == nil, let next, let perch = next.perch, let side = crossingAngle else {return}
        // The metres at the edge, which are the same however one got there.
        let edge = Float(climbed)+climb.course.length-(tree == 0 ? 0 : Crossing.landingHeight)
        if Dare.fair(edge,seed) && Dare.firm(next,from:perch.height,edge,seed) && Dare.sure(next,perch,at:side+perch.side*perch.turn) {
            dare = Dare(climb.course,from:side,to:next,tree:tree)
        }
    }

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
        // Nobody draws it back from a string of acorns that it follows.
        if let dare, climb.height > climb.course.length-Dare.run, steer*dare.side >= Dare.held {return steer}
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
    var metres: Double {
        // What a bolder leap saves is counted in the air, little by little, since the hour goes by the metres.
        guard let crossing, crossing.gaveUp == nil, let bold = crossing.bold else {return climbed+Double(high)-Double(entry)}
        let t = Double(max(0,crossing.tick-Dare.air-Dare.slack))/Double(Crossing.ticks-Dare.air-Dare.slack)
        return climbed+Double(high)-Double(entry)+Double(bold.height-crossing.landing.height)*t*t*(3-2*t)
    }
    var phase: RunPhase {climb.phase}
    /// The pace at which the whole wood is climbed.
    var tempo: Tempo {first.tempo}

    mutating func start() {
        self = Ascent(kind,seed:seed,first:first,weather:weather)
        climb.start()
        climb.goesOn = kind == .endless
    }
    /// Hands over `Forest(seed:seed).tree(number)`, so that the climb never waits for it.
    mutating func expect(_ course: Course, number: Int) {
        grown[number] = course
        look()
    }
    static func == (a: Ascent, b: Ascent) -> Bool {
        a.kind == b.kind && a.seed == b.seed && a.ticks == b.ticks && a.tree == b.tree && a.hearts == b.hearts
            && a.acorns == b.acorns && a.burning == b.burning && a.burnt == b.burnt && a.boostLeft == b.boostLeft && a.taken == b.taken
            && a.crossing == b.crossing && a.slip == b.slip && a.climbed == b.climbed && a.high == b.high
            && a.strung == b.strung && a.held == b.held && a.climb == b.climb && a.upcoming == b.upcoming && a.weather == b.weather && a.skid == b.skid
    }
    /// Back below a branch of the same tree, to try it once more. The first hit ends it, and nothing in
    /// it counts. The clock runs on, so that what broke stays broken for as long as it was.
    /// `fires` leaves the fireballs of the tree where they are, for the checks that start below one.
    mutating func rehearse(from place: Climb.Hold, speed: Float, warm: Float, fires: Bool = false) {
        guard kind == .endless else {return}
        climb.again(from:place,speed:speed,warm:warm)
        climb.goesOn = true
        (hearts,boostLeft,slip,crossing,landedAt) = (1,0,nil,nil,nil)
        // No fire in practice. The coat goes on healing.
        if burning > 0 {(burning,wentOut) = (0,ticks)}
        if !fires {taken.formUnion(climb.course.finds.lazy.filter {$0.kind == .fireball}.map(\.id))}
        spared = -.infinity
        high = max(entry,place.height)
    }
    mutating func pause() {climb.pause()}
    mutating func resume() {climb.resume()}

    mutating func step(steer: Float) -> [RunEvent] {
        guard phase == .climbing else {return []}
        ticks += 1
        if crossing != nil {return smoulder()+fly(steer)}
        var events = smoulder()
        // Fire and boost together: the boost waits.
        if boostLeft > 0 && burning == 0 {
            boostLeft -= 1
            if boostLeft == 0 {events.append(.boost(false))}
        }
        let from = Climb.Hold(height:climb.height,angle:climb.angle)
        let slipping = slip != nil
        var contacts: [Contact] = []
        if slipping {
            events += slide()
        } else {
            climb.pace = pace
            climb.burning = burning > 0 || climb.height-Climb.Tuning.bodyHalfLength < spared
            let broken = climb.broken.count, under = tread()
            contacts = climb.step(steer:led(steer))
            if let under, abs(climb.angularVelocity) > Self.hard, climb.footing.slick >= Footing.loose,
               phase == .climbing, !contacts.contains(.scrape), skidded.insert(under).inserted {
                climb.skid()
                skid = Skid(patch:patches[under],tick:ticks,side:climb.contactSide)
                contacts.append(.scrape)
            }
            high = max(high,climb.height)
            if let dare, climb.height > climb.course.length-Dare.metre {
                asked += 1
                if steer*dare.side >= Dare.held {held += 1}
            }
            for contact in contacts {
                events.append(contact == .finish && kind == .endless ? .leapt : .contact(contact))
            }
            for limb in climb.broken.dropFirst(broken) {
                burnt += 1
                acorns += burnt*tempo.worth
                breaks.append((limb,ticks))
                events.append(.broke(limb))
            }
        }
        trail.go(climb.height-from.height,climb.angle-from.angle)
        sway.go(speed:slipping ? 0 : climb.speed,turning:slipping ? 0 : climb.angularVelocity)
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
            look()
        }
        if contacts.contains(.finish) {
            crossing = Crossing(launch:.init(height:climb.height,angle:climb.angle),
                                landing:.init(height:Crossing.landingHeight,angle:crossingAngle ?? climb.angle),
                                speed:climb.speed,turning:climb.angularVelocity)
            if let dare, asked > 0, Float(held) >= Dare.share*Float(asked) {crossing?.bold = dare.landing}
            crossing?.early = 1-min(1,(climb.height-from.height)/max(1e-6,climb.speed*Climb.Tuning.dt))
        }
        return events
    }

    /// How fast to run now, as a share of the usual speed.
    private var pace: Float {
        let wish = burning > burnEase ? Self.burnPace : burning > 0 ? 1 : boostLeft > boostEase ? tempo.boost : 1
        // Only the faster woods come to this.
        let usual = climb.fullPace, fast = max(climb.speed,usual*wish)
        guard kind == .endless, usual*wish > Self.edgePace, climb.course.top == .broken else {return wish}
        let brake = (fast*fast-Self.edgePace*Self.edgePace)/(2*Climb.Pace.gain)+0.9
        return climb.course.length-climb.height < brake ? Self.edgePace/usual : wish
    }

    // MARK: - Fire

    /// One tick of the fire. What it would meet in the moment after its last flame burns too.
    private mutating func smoulder() -> [RunEvent] {
        guard burning > 0 else {return []}
        burning -= 1
        guard burning == 0 else {return []}
        wentOut = ticks
        if crossing == nil {
            let long = Climb.Tuning.bodyHalfLength, far = climb.height+long+climb.speed*Self.mercy(tempo)
            spared = climb.boughs.filter {$0.height+$0.radius > climb.height-long && $0.height-$0.radius < far}
                .map {$0.height+$0.radius}.max() ?? spared
        }
        return [.fire(false)]
    }
    /// The fire as pictures and sound need it, `blend` of the way through the latest tick.
    func blaze(_ blend: Float = 1) -> Blaze {
        let now = Float(ticks)-1+blend, second = Climb.Tuning.ticksPerSecond
        if burning > 0, let caught {
            var fire = Blaze.at(since:max(0,now-Float(caught))/second,left:(Float(burning)+1-blend)/second,out:nil)
            // A coat that was still healing stays as burnt as it was until this fire has overtaken it.
            fire.singe = max(scorched,fire.singe)
            return fire
        }
        return .at(since:nil,left:0,out:wentOut.map {max(0,now-Float($0))/second})
    }

    // MARK: - Weather

    /// A turn as fast as this tears the claws loose on a slippery patch, rad/s. Full tilt gives 2.36.
    static let hard: Float = 1.0

    /// Feels the bark and the wind of this tick. Returns the patch under the body, if it is on one.
    private mutating func tread() -> Int? {
        guard weather else {return nil}
        // Fire dries the bark under the claws, and what blows does not turn it.
        guard burning == 0 else {
            climb.footing = .firm
            return nil
        }
        let season = Season.counting(metres:Float(metres),seed:seed)
        let (slick,patch) = Footing.slick(climb.height,climb.angle,patches,season,furrows:climb.course.furrows)
        climb.footing = Footing(slick:min(1,slick*tempo.bite),push:Footing.push(climb.angle,season)*Footing.open(climb)*tempo.bite)
        return patch
    }
    /// The player may turn this off and on in the middle of a run.
    mutating func heed(_ weather: Bool) {
        self.weather = weather && kind == .endless
        climb.footing = .firm
    }

    // MARK: - Between the trees

    private mutating func fly(_ steer: Float) -> [RunEvent] {
        crossing?.tick += 1
        sway.go(speed:crossing?.speed ?? 0,turning:0)
        if let dare, let air = crossing, air.bold != nil, air.gaveUp == nil {
            if air.tick <= Dare.air && steer*dare.side < Dare.held {
                crossing?.lapses += 1
                if air.lapses >= Dare.slack {crossing?.gaveUp = air.tick}
            }
            // They hang in its way, so whoever flies there has them.
            let off = abs(Climb.wrap(air.launch.angle-air.landing.angle-dare.side*Dare.leaves))
            if let i = Dare.moments.firstIndex(of:air.tick), i >= Dare.open || off < Dare.near {return take(dare.flown[i])}
        }
        guard let flight = crossing, flight.tick >= Crossing.ticks, let course = upcoming else {return []}
        let goal = flight.goal, speed = flight.entrySpeed
        climbed += Double(high)-Double(entry)
        // Heights count from the usual landing, so whoever comes down above it has those metres already.
        entry = flight.landing.height
        high = goal.height
        touchdown = (goal,speed)
        strewn = dare?.beyond ?? []
        (asked,held,dare) = (0,0,nil)
        sway.meet(speed)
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
        climb.land(at:goal,speed:speed,ticks:clock)
        climb.goesOn = true
        spared = -.infinity
        measure(course)
        look()
        return [.landed]
    }

    // MARK: - Finds

    private mutating func gather(from: Climb.Hold) -> [RunEvent] {
        var events: [RunEvent] = []
        let to = Climb.Hold(height:climb.height,angle:climb.angle)
        let reach = Climb.Tuning.bodyHalfLength+Self.findSize
        func touches(_ find: Find) -> Bool {
            find.height > min(from.height,to.height)-reach
                && find.height < max(from.height,to.height)+reach && !taken.contains(find.id)
                && Climb.sweeps(from:from,to:to,over:.init(height:find.height,angle:find.angle),margin:Self.findSize)
        }
        for find in strewn where touches(find) {events += take(find)}
        if let dare {for find in dare.lead where touches(find) {events += take(find)}}
        for find in climb.course.finds where touches(find) {
            taken.insert(find.id)
            events.append(.took(find))
            switch find.kind {
            case .acorn:
                acorns += tempo.worth
                if find.trail >= 0 && climb.course.finds.allSatisfy({
                    $0.kind != .acorn || $0.trail != find.trail || taken.contains($0.id)}) {
                    acorns += tempo.worth
                    events.append(.trail(find.trail))
                }
            case .heart:
                if hearts < full {hearts += 1} else {acorns += tempo.worth}
            case .speed:
                if boostLeft == 0 {events.append(.boost(true))}
                boostLeft = tempo.boostTicks(climb.course.drive)
            case .fireball:
                if burning == 0 {
                    (scorched,caught,burnt) = (blaze().singe,ticks,0)
                    events.append(.fire(true))
                }
                // Another one while it burns starts the time again. The flames do not catch anew.
                burning = Self.burnTicks
            }
        }
        return events
    }

    /// One of the string that leads to a bolder landing.
    private mutating func take(_ find: Find) -> [RunEvent] {
        taken.insert(find.id)
        var events = [RunEvent.took(find)]
        if find.kind == .heart {
            if hearts < full {hearts += 1} else {acorns += tempo.worth}
            return events
        }
        // A new string begins. What is left over on the bark from one that was let go is never the whole of it.
        if find.trail != stringTrail {(stringTrail,strung,stringLength) = (find.trail,0,dare?.count ?? 0)}
        acorns += tempo.worth
        strung += 1
        if strung == stringLength {
            acorns += Dare.bonus*tempo.worth
            events.append(.trail(find.trail))
        }
        return events
    }
    /// How far along its string an acorn is, for the ear. Nil for one of the tree's own.
    func place(inString find: Find) -> Int? {find.trail < Dare.first ? nil : find.id%20}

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
