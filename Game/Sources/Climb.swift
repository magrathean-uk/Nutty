import Foundation

/// What bark and air do to the turn of the squirrel in one tick. Nothing by default, and then the climb is
/// to the last bit what it was before there was weather.
struct Footing: Equatable, Sendable {
    /// How far the claws slide, 0...1.
    var slick: Float = 0
    /// How fast the wind would carry a squirrel that does not steer round the trunk, rad/s.
    var push: Float = 0
    static let firm = Footing()

    /// The wind at its worst, rad/s: 7 cm a second over the bark.
    static let gale: Float = 0.24
    /// From this much on a hard turn tears the claws loose for a moment.
    static let loose: Float = 0.4
    /// What a slip leaves of the speed. A graze at a limb leaves 0.45.
    static let kept: Float = 0.72
}

/// Fixed-step climb simulation. Every `step` consumes exactly 1/120 s, so a run is
/// fully determined by its steer sequence.
///
/// The body is a box in the unrolled bark plane (angle across, height along) centred on
/// `(angle, height)`. Each limb is an ellipse there: `Limb.halfWidth` radians across and
/// `Limb.radius` metres along. `angle` is continuous and is never wrapped, so a renderer
/// can interpolate it; only the limb tests wrap.
///
/// On firm bark only the steer turns the body. Neutral brakes it to rest at whatever angle it has
/// reached, and the climb is equally fast all the way round the trunk. `footing` is where wet bark, ice
/// and wind come in. Only the endless run ever sets it.
struct Climb: Equatable, Sendable {
    enum Tuning {
        static let dt: Float = 1 / 120
        static let ticksPerSecond: Float = 120

        static let climbSpeed: Float = 1.5            // m/s
        static let climbAcceleration: Float = 1.5     // m/s²
        static let turnSpeed: Float = 1.57            // rad/s, 0.47 m/s across the bark
        static let turnAcceleration: Float = 5.5      // rad/s², paws driving sideways
        static let turnBraking: Float = 9             // rad/s², claws set against the slide
        static let turnResponse: Float = 12           // 1/s, eases the last part of a change
        static let slide: Float = 0.42                // part of the braking that the worst ice takes away
        static let turnSettling: Float = 0.5          // rad/s², slowest easing, so a turn ends at rest

        static let bodyHalfWidth: Float = 0.045 / Course.radius   // radians
        static let bodyHalfLength: Float = 0.11       // m
        static let scrapeDepth: Float = 0.10          // radians of overlap a shoulder can shrug off
        static let scrapeSpeedKept: Float = 0.45

        static let flame: Float = 0.10 / Course.radius   // how far beyond the shoulders the fire takes a limb, radians

        static let strideLength: Float = 0.42         // m per left/right pair
        static let leanResponse: Float = 12           // 1/s, how soon a reaching paw follows the turn
    }

    /// Two ways of running. The practice oak keeps the even walk and the steering that its tests and
    /// measurements know. In the endless wood the squirrel picks up speed and bounds.
    enum Legs: Equatable, Sendable {
        case steady, quick
        /// Turns half as strong again, so that a branch met at full speed can still be left as late
        /// as before.
        var turn: Float {self == .quick ? 1.5 : 1}
    }

    /// How the endless run picks up speed. It follows the metres of fresh bark, not the clock, so
    /// that a tree can be proved at the very pace at which it will be met.
    enum Pace {
        static let first: Float = 2.75, full: Float = 5   // m/s
        /// Full speed after this many metres, 14.8 s into a clean run.
        static let ramp: Float = 56
        /// A square hit sets the ramp back by `Tempo.fall`. It takes about four seconds to make good, six at `hard`.
        /// Back up to the pace after a landing, a slip or a brush: at most this hard, and eased out.
        static let gain: Float = 5, response: Float = 6, settling: Float = 0.5
        /// The unit of length in the wood, see `Forest.room`.
        static func room(_ warm: Float, speed: Float) -> Float {1+0.9*(Self.speed(warm)*speed/Tuning.climbSpeed-1)}
        /// `warm` is how far up the ramp the squirrel is.
        static func speed(_ warm: Float) -> Float {
            let t = min(1,max(0,warm/ramp))
            return (first*first+(full*full-first*first)*t).squareRoot()
        }
    }

    /// Where a paw goes relative to the body as it lands, and how long it then bears weight.
    enum Gait {
        static let reach: Float = 0.128               // m above the body centre
        static let spread: Float = 0.034 / Course.radius   // radians either side
        static let loaded: Float = 0.17               // of that paw's cycle, from its contact

        /// At rest the right paw bears weight a little below full reach. The left is halfway
        /// through its return, so its hold is only where that return would have begun.
        static let leftStart = Hold(height: -0.19011, angle: -spread)
        static let rightStart = Hold(height: 0.1154, angle: spread)

        /// Where a paw lands once the body has gone `distance` further, turning at `lean`.
        /// It reaches into a turn by half of what the body then swings past it under load.
        static func landing(_ side: Float, body: Hold, lean: Float, after distance: Float) -> Hold {
            let pace = hypotf(Tuning.climbSpeed, lean * Course.radius)
            return Hold(height: body.height + reach + distance * Tuning.climbSpeed / pace,
                        angle: body.angle + side * spread + (distance + loaded * Tuning.strideLength / 2) * lean / pace)
        }

        // MARK: The bound

        /// 0 at a walk, with the hands in turn, and 1 when both hands and then both feet land together.
        static func bounding(_ speed: Float) -> Float {
            let t = min(1,max(0,(speed-1.7)/0.8))
            return t*t*(3-2*t)
        }
        /// Metres to a stride: 0.42 at a walk, 0.90 at 5 m/s. Never more than six bounds a second.
        static func length(_ speed: Float) -> Float {
            Tuning.strideLength+max(0,speed-2)*0.16
        }
        static func mix(_ a: Float, _ b: Float, _ t: Float) -> Float {a+(b-a)*t}
        /// The leading hand is this part of a stride ahead of the other.
        static let lead: Float = 0.10
        /// A paw's place in the stride moves by no more than this from one landing to the next.
        static let shift: Float = 0.12
        /// Which hand leads: 1 when the right one does. It changes after a few bounds, by chance.
        static func leader(_ beat: Int, _ seed: UInt32) -> Float {
            var x = seed &+ UInt32(truncatingIfNeeded:(beat+3)/6) &* 0x9E37_79B9
            x = (x ^ x >> 16) &* 0x7feb_352d
            return (x ^ x >> 15) & 1 == 0 ? 1 : -1
        }
    }

    /// The paws in the order they are kept. The feet are the hind ones.
    enum Paw: Int, CaseIterable, Sendable {
        case leftHand, rightHand, leftFoot, rightFoot
        var side: Float {self == .leftHand || self == .leftFoot ? -1 : 1}
        var isHand: Bool {self == .leftHand || self == .rightHand}
        /// Where in the stride it lands, at a walk and in a bound. The right hand sets the beat.
        func offset(_ bounding: Float, leader: Float) -> Float {
            switch self {
            case .leftHand: Gait.mix(0.5,leader*Gait.lead,bounding)
            case .rightHand: 0
            case .leftFoot: Gait.mix(0,0.345+leader*0.045,bounding)
            case .rightFoot: Gait.mix(0.5,0.345+leader*0.055,bounding)
            }
        }
        /// Metres the body travels over it while it bears weight.
        func load(_ bounding: Float) -> Float {
            isHand ? Gait.mix(Gait.loaded*Tuning.strideLength,0.145,bounding) : Gait.mix(0.092,0.18,bounding)
        }
        /// Where it lands from the middle of the body. It reaches into a turn by half of what the
        /// body then swings past it.
        func landing(_ bounding: Float, lean: Float, speed: Float) -> Hold {
            let ahead = isHand ? Gait.mix(Gait.reach,0.135,bounding) : Gait.mix(-0.016,0.010,bounding)
            let wide = isHand ? Gait.spread : Gait.mix(0.040,0.048,bounding)/Course.radius
            let into = load(bounding)/2*lean/hypotf(max(speed,Pace.first),lean*Course.radius)
            return Hold(height:ahead,angle:side*wide+into)
        }
    }

    /// One paw of a running squirrel: the bark it holds or held last, and when it comes down again.
    /// Moments are counted in strides.
    struct Step: Equatable, Sendable {
        /// Fixed on the bark from the moment it lands.
        var hold: Hold
        var landed: Float
        /// When it let go, and where it was from the middle of the body then.
        var released = Float.infinity
        var from = Hold(height:0,angle:0)
        var next: Float
        /// Metres to bear weight over, and metres gone since it landed.
        var load: Float, gone: Float = 0
        var beat: Int, offset: Float

        /// Through the air in the body's own frame, 0...1 at `t`. It leaves with the bark and meets
        /// it again on the way back, so that neither end is a jerk.
        static func path(_ from: Float, _ to: Float, _ t: Float, bounding: Float) -> Float {
            let back = Gait.mix(0.20,0.15,bounding), s = 1-t
            return from*(1+2*t)*s*s+to*t*t*(3-2*t)-back*t*s*s+back*t*t*s
        }
        static func across(_ t: Float) -> Float {let u = pow(t,0.70); return u*u*(3-2*u)}
    }
    struct Steps: Equatable, Sendable {
        var leftHand, rightHand, leftFoot, rightFoot: Step
        subscript(_ paw: Paw) -> Step {
            get {
                switch paw {
                case .leftHand: leftHand
                case .rightHand: rightHand
                case .leftFoot: leftFoot
                case .rightFoot: rightFoot
                }
            }
            set {
                switch paw {
                case .leftHand: leftHand = newValue
                case .rightHand: rightHand = newValue
                case .leftFoot: leftFoot = newValue
                case .rightFoot: rightFoot = newValue
                }
            }
        }
        /// As a run or a landing begins: the right hand has hold, the left is half way back. It is the
        /// same picture as a walk at rest.
        init(at body: Hold) {
            func up(_ height: Float, _ angle: Float) -> Hold {Hold(height:body.height+height,angle:body.angle+angle)}
            rightHand = Step(hold:up(Gait.rightStart.height,Gait.rightStart.angle),landed:-0.03,next:1,
                             load:Paw.rightHand.load(0),gone:0.0126,beat:0,offset:0)
            leftHand = Step(hold:up(Gait.leftStart.height,Gait.leftStart.angle),landed:-0.5,released:-0.33,
                            next:0.5,load:Paw.leftHand.load(0),beat:-1,offset:0.5)
            // Solved for the place at which a still of a walk has it.
            let t: Float = 0.33/0.83, s = 1-t, to = Gait.reach
            leftHand.from.height = (0.0745-to*t*t*(3-2*t)+0.20*t*s*s-0.20*t*t*s)/((1+2*t)*s*s)
            leftHand.from.angle = -Gait.spread
            leftFoot = Step(hold:up(-0.016,-0.040/Course.radius),landed:0,next:1,load:Paw.leftFoot.load(0),beat:0,offset:0)
            rightFoot = Step(hold:up(-0.226,0.040/Course.radius),landed:-0.5,released:-0.28,
                             from:Hold(height:-0.108,angle:0.040/Course.radius),next:0.5,load:Paw.rightFoot.load(0),beat:-1,offset:0.5)
        }
    }

    /// A paw's fixed place on the bark, in the same continuous angle as the body.
    struct Hold: Equatable, Sendable {
        var height: Float
        var angle: Float

        /// Fit the palm and forward claws against the same oval as the
        /// shoulder sweep. Work in unrolled metres. The nearest corner of
        /// a 40 x 64 mm envelope must stay outside the wood. A smooth band
        /// gently shortens the reach before contact. Never move the body.
        func braced(_ side:Float, against boughs: [Limb], lift:Float = 0) -> Hold {
            // Two soft zones sit either side of each root. The outer
            // wrist opens early, while the inner wrist tucks towards
            // the body on contact. Both offsets are fixed on landing.
            var aiming = self
            // Let the wrist open all the way from zero. Culling inside
            // this interval would move its aim in one frame at the edge.
            let lead: Float = 0.118, extent: Float = 0.32
            for limb in boughs where abs(limb.height-height)<lead+extent {
                let x = Climb.wrap(angle-limb.angle)*Course.radius*side
                let dx = (x-limb.halfWidth*Course.radius)/0.15
                let dy = (height-limb.height+lead)/extent
                let weight = max(0,1-dx*dx-dy*dy)
                let close = (x+limb.halfWidth*Course.radius-0.025)/min(0.13,limb.halfWidth*Course.radius)
                let under = (height-limb.height+0.008)/0.202
                let inside = max(0,1-close*close-under*under)
                let curl = min(1,lift/0.012)
                let spread = 0.046*weight*weight - 0.026*inside*inside*(1-curl*curl)
                aiming.angle += side*spread/Course.radius
            }
            return aiming.supported(against:boughs)
        }

        private func supported(against boughs:[Limb]) -> Hold {
            for limb in boughs where abs(limb.height-height) < limb.radius + 0.065 {
                let x = Climb.wrap(angle-limb.angle)*Course.radius
                let w = limb.halfWidth*Course.radius
                if abs(x)>w+0.044 {continue}
                let y = height + 0.010 - limb.height
                let dx = copysign(max(0,abs(x)-0.020),x)
                let dy = copysign(max(0,abs(y)-0.032),y)
                let d = hypotf(dx/w,dy/limb.radius)
                let band: Float = 0.08
                if d >= 1+band {continue}
                let fade = 1+band-d
                let push = d <= 1-band ? 1-d : fade*fade/(4*band)
                // The body stops well before the central, degenerate case.
                // Aim out along the line back towards the wrist. The
                // contact stays fixed at the bottom of a fast approach
                // instead of shooting sideways as the palm rises.
                let h = dx/w, v = dy/limb.radius
                let arm = (y-0.064)/limb.radius
                let towards = h*h+v*arm
                let squared = h*h+arm*arm
                let delta = push*(2*d+push)
                let gain = delta/max(0.12,towards+sqrt(towards*towards+squared*delta))
                let lift = limb.radius*arm*gain
                // When the wrist spans the equator, the nearest point
                // can change from a corner to a side. Recheck the width
                // after lowering the palm, including the flat of the pad.
                let vertical = max(0,abs(y+lift)-0.032)/limb.radius
                var across = abs(dx)*gain
                if abs(x)>0.020 && vertical<1 {
                    let width = w*sqrt(max(0,1-vertical*vertical))
                    across = max(across,width-abs(dx))
                }
                return Hold(height:height+lift,angle:angle+copysign(across,x)/Course.radius)
            }
            return self
        }
    }

    private(set) var phase: RunPhase = .ready
    private(set) var height: Float = 0
    /// Radians from the front of the trunk, positive to the right, continuous over turns.
    private(set) var angle: Float = 0
    private(set) var speed: Float = 0
    private(set) var angularVelocity: Float = 0
    /// Gait cycles. The left paw lands at each half cycle and the right at each whole one.
    private(set) var stride: Float = 0
    // Keep the unrestricted targets to reconstruct the swing. Audio and
    // the loaded pose both meet the same constrained patch of bark.
    /// The limbs still standing. Collision and the bracing paws see only these.
    private(set) var boughs: [Limb]
    private let grown: [Limb]
    private(set) var leftTarget = Gait.leftStart
    private(set) var rightTarget = Gait.rightStart
    var leftHold: Hold { leftTarget.braced(-1,against:boughs) }
    var rightHold: Hold { rightTarget.braced(1,against:boughs) }
    /// The turn rate, eased so that a scrape cannot jerk a paw in the air. For drawing only.
    private(set) var lean: Float = 0
    /// Primary limbs left behind, scraped or not. Each one also reports a single `.clear`.
    /// Side limbs are solid but are not counted.
    private(set) var passed: Int = 0
    /// Height of the most recently cleared row, including custom courses.
    var lastPassedHeight: Float? {passed > 0 ? limbs[passed-1].height : nil}

    /// Where the limb of the latest `.scrape` or `.collision` stood: -1 at the squirrel's far
    /// left, 0 dead ahead, 1 at its far right. A scrape is always near one end.
    private(set) var contactSide: Float = 0

    /// Instant and change of velocity from the continuous sweep. The camera
    /// uses this without moving the collision body or shifting either hold.
    struct Blow: Equatable, Sendable {
        let time, side, lostSpeed: Float
        let fatal: Bool
    }
    private(set) var blow: Blow?
    /// Seconds spent climbing; pauses are excluded.
    var elapsed: Float { Float(ticks) / Tuning.ticksPerSecond }

    /// How fast to climb, as a multiple of the usual speed. Changes are taken up gradually.
    var pace: Float = 1
    /// The squirrel is a ball of fire. Whatever limb it meets gives way, and speed and line are kept.
    var burning = false
    /// The bark under the claws and the wind at this tick.
    var footing = Footing.firm
    /// The trunk goes on in the next tree, so reaching the top reports `.finish` without halting.
    var goesOn = false
    /// Limbs broken away, and the limb of the latest square hit, as indices into `course.boughs`.
    private(set) var broken: [Int] = []
    private(set) var hit: Int?

    private(set) var ticks = 0
    let legs: Legs
    /// Metres up the ramp of the endless run.
    var warm: Float = 0
    /// The paws of a bounding squirrel. Nil on the practice oak.
    private(set) var steps: Steps?
    /// 0 at a walk, 1 in a full bound, changing over a few strides.
    private(set) var bounding: Float = 0
    /// How fast it feels: 0 at the pace of the old climb, 1 at full speed, more in a boost. It
    /// follows the speed softly, for the eye and the ear only.
    var rush: Float = 0
    /// Metres to a stride at this speed.
    var strideLength: Float {legs == .quick ? Gait.length(speed) : Tuning.strideLength}
    /// Indices into `course.boughs`. Each limb scrapes at most once.
    private var scraped: Set<Int> = []
    /// Between these two heights the body meets no limb, so there is nothing to look for. Most of the bark is like that.
    private var open = SIMD2<Float>.zero
    let course: Course
    private var limbs: [Limb] {course.limbs}

    init(course: Course = .practice, legs: Legs = .steady) {
        self.course = course
        self.legs = legs
        if legs == .quick {steps = Steps(at:Hold(height:0,angle:0))}
        grown = course.boughs
        boughs = grown
    }

    /// Alternative limbs let the checks place obstacles precisely. There are no side limbs
    /// unless they are given.
    init(limbs: [Limb], sideLimbs: [Limb] = []) {
        self.init(course: Course(length: Course.length, limbs: limbs, sideLimbs: sideLimbs))
    }

    mutating func start() {
        self = Climb(course: course, legs: legs)
        phase = .climbing
    }

    mutating func pause() { if phase == .climbing { phase = .paused } }

    mutating func resume() { if phase == .paused { phase = .climbing } }

    mutating func step(steer: Float) -> [Contact] {
        guard phase == .climbing else { return [] }
        ticks += 1
        let leaned = lean
        turn(steer.isFinite ? min(max(steer, -1), 1) : 0)
        pickUp()
        lean += (angularVelocity - lean) * Tuning.leanResponse * Tuning.dt

        let from = Hold(height: height, angle: angle)
        let obstacles = move()
        if legs == .quick {warm = min(Pace.ramp, warm + height - from.height)}
        var contacts = legs == .quick ? bound(from: from, lean: leaned) : advanceStride(from: from, lean: leaned)
        contacts += obstacles
        if phase == .impact { return contacts }

        if passed < limbs.count {
            let limb = limbs[passed]
            if height - Tuning.bodyHalfLength > limb.height + limb.radius {
                passed += 1
                contacts.append(.clear)
            }
        }
        if height >= course.length {
            height = course.length
            if !goesOn { halt(.summit) }
            contacts.append(.finish)
        }
        return contacts
    }

    // MARK: - Falls and leaps

    /// Arrives on a trunk part way up, already climbing, with the paws placed as at a start.
    /// `ticks` carries the climbing clock over from the last tree.
    mutating func land(at place: Hold, speed arriving: Float, ticks carried: Int) {
        let (warmed, felt) = (warm, rush)
        start()
        (warm, rush) = (warmed, felt)
        height = place.height
        angle = place.angle
        speed = arriving
        ticks = carried
        passed = limbs.prefix { $0.height + $0.radius < place.height - Tuning.bodyHalfLength }.count
        leftTarget = Hold(height: place.height + Gait.leftStart.height, angle: place.angle + Gait.leftStart.angle)
        rightTarget = Hold(height: place.height + Gait.rightStart.height, angle: place.angle + Gait.rightStart.angle)
        if legs == .quick {steps = Steps(at: place)}
    }

    /// How fast this tree is climbed as warm as the squirrel is now, without a boost.
    var fullPace: Float { Pace.speed(warm) * course.drive.speed }

    /// Back on a lower place of the same tree, for practice. What a fireball broke stays broken.
    mutating func again(from place: Hold, speed: Float, warm: Float) {
        let gone = broken
        land(at: place, speed: speed, ticks: ticks)
        self.warm = warm
        for limb in gone { shatter(limb) }
    }

    /// Takes back the end that a square hit brought, so that the squirrel can slide clear.
    mutating func catchHold() {
        guard phase == .impact else { return }
        phase = .climbing
        warm = max(0, warm - course.tempo.fall)
        if let hit { scraped.remove(hit) }
    }

    /// The claws tear loose on a slippery place in a hard turn. It costs speed and nothing else.
    mutating func skid() {
        guard phase == .climbing else { return }
        contactSide = angularVelocity < 0 ? -1 : 1
        blow = Blow(time: elapsed, side: contactSide, lostSpeed: speed * (1 - course.tempo.kept), fatal: false)
        speed *= course.tempo.kept
    }

    /// Runs without its strides, for proving a tree. The path of the body is the same.
    mutating func barefoot() {steps = nil}

    /// About to start from the ground at this angle.
    mutating func stand(at place: Float) {angle = place}

    /// Goes on from where another climb is, on a trunk of its own, for proving a tree. Nothing was touched so far.
    mutating func take(_ other: Climb) {
        (phase,height,angle,speed,angularVelocity) = (other.phase,other.height,other.angle,other.speed,other.angularVelocity)
        (lean,warm,ticks,open) = (other.lean,other.warm,other.ticks,.zero)
        barefoot()
        passed = limbs.prefix { $0.height + $0.radius < height - Tuning.bodyHalfLength }.count
    }

    /// Already running at the pace of the place and turning steadily, for proving a tree from there.
    mutating func run(from place: Hold, steer: Float) {
        start()
        barefoot()
        height = place.height
        angle = place.angle
        warm = min(Pace.ramp, max(0, course.warm + place.height))
        speed = fullPace
        angularVelocity = steer * Tuning.turnSpeed * legs.turn
        lean = angularVelocity
        passed = limbs.prefix { $0.height + $0.radius < place.height - Tuning.bodyHalfLength }.count
    }

    /// One tick of a slip, moved by hand. The claws drag, so both paws travel with the body.
    mutating func slide(to place: Hold) {
        guard phase == .climbing else { return }
        ticks += 1
        lean -= lean * Tuning.leanResponse * Tuning.dt
        let up = place.height - height, across = place.angle - angle
        leftTarget.height += up
        leftTarget.angle += across
        rightTarget.height += up
        rightTarget.angle += across
        for paw in Paw.allCases where steps != nil {
            steps![paw].hold.height += up
            steps![paw].hold.angle += across
        }
        rush += (0 - rush) * 3 * Tuning.dt
        height = place.height
        angle = place.angle
    }

    /// Whether the body box, grown by `margin` metres all round, passes over a point on a
    /// straight move. Exact round the seam.
    static func sweeps(from: Hold, to: Hold, over point: Hold, margin: Float) -> Bool {
        let dx = Double(to.angle - from.angle), dy = Double(to.height - from.height)
        let middle = remainder(Double(from.angle) + dx / 2 - Double(point.angle), 2 * .pi)
        return Span.slab(middle - dx / 2, dx, Double(Tuning.bodyHalfWidth + margin / Course.radius))
            .and(.slab(Double(from.height - point.height), dy, Double(Tuning.bodyHalfLength + margin))).entry != nil
    }

    // MARK: - Movement

    /// Towards the pace of the moment.
    private mutating func pickUp() {
        if legs == .steady {
            let target = Tuning.climbSpeed * pace, change = Tuning.climbAcceleration * Tuning.dt
            speed = speed <= target ? min(target, speed + change) : max(target, speed - change)
            return
        }
        let change = fullPace * pace - speed
        let eased = min(Pace.gain, max(Pace.settling, abs(change) * Pace.response)) * Tuning.dt
        speed += copysign(min(abs(change), eased), change)
        let felt = max(0, speed - Tuning.climbSpeed) / (Pace.full - Tuning.climbSpeed)
        rush += (felt - rush) * 3 * Tuning.dt
    }

    private mutating func turn(_ steer: Float) {
        // A squirrel that drives round the trunk with all its strength holds against the wind.
        let target = steer * Tuning.turnSpeed * legs.turn + footing.push * (1 - abs(steer))
        let change = target - angularVelocity
        let braking = change * angularVelocity < 0
        // The claws can still push off on a slippery place, so a turn begins as fast as ever. What it
        // takes longer to do is to stop.
        let hold = braking || abs(target) < abs(angularVelocity) ? 1 - Tuning.slide * footing.slick : 1
        let grip = (braking ? Tuning.turnBraking : Tuning.turnAcceleration) * legs.turn * hold * Tuning.dt
        let eased = max(abs(change) * Tuning.turnResponse * hold, Tuning.turnSettling) * Tuning.dt
        angularVelocity += copysign(min(abs(change), eased, grip), change)
    }

    /// Moves through one tick, stopping at each touch. After a scrape the rest of the tick runs
    /// at the new velocity, so a slide that the limb has stopped goes no deeper.
    private mutating func move() -> [Contact] {
        var contacts: [Contact] = []
        var left: Float = 1
        while true {
            let rise = min(speed * Tuning.dt * left, course.length - height)
            let swing = angularVelocity * Tuning.dt * left
            if height <= open.x || height + rise >= open.y {open = opening()}
            let touch = height > open.x && height + rise < open.y ? nil : firstTouch(rise: rise, swing: swing)
            let part = touch.map { Float($0.time) } ?? 1
            height += rise * part
            angle += swing * part
            guard let touch else { return contacts }

            contactSide = touch.side
            if burning {
                shatter(touch.index)
                left *= 1 - part
                continue
            }
            let losesTurn = touch.fatal || angularVelocity * touch.side > 0
            let riseLost = touch.fatal ? speed : speed * (1 - Tuning.scrapeSpeedKept)
            let swingLost = losesTurn ? angularVelocity * Course.radius : 0
            blow = Blow(time:elapsed - Tuning.dt * left * (1 - part),side:touch.side,
                        lostSpeed:hypotf(riseLost,swingLost),fatal:touch.fatal)
            if touch.fatal {
                hit = touch.index
                halt(.impact)
                return contacts + [.collision]
            }
            contacts.append(.scrape)
            scraped.insert(touch.index)
            speed *= Tuning.scrapeSpeedKept
            // The limb stops any slide into it; movement away from it is kept.
            if angularVelocity * touch.side > 0 { angularVelocity = 0 }
            left *= 1 - part
        }
    }

    /// The heights round this one at which no limb stands, or nothing at all beside a limb.
    private func opening() -> SIMD2<Float> {
        // A hair more than the test itself takes, for that is worked out more finely.
        var low = -Float.infinity, high = Float.infinity
        let reach = Tuning.bodyHalfLength + 0.001
        for limb in grown {
            let extent = limb.radius + reach
            if limb.height + extent <= height {low = max(low, limb.height + extent)}
            else if limb.height - extent > height {high = min(high, limb.height - extent)}
            else {return [.infinity, -.infinity]}
        }
        return [low, high]
    }

    private mutating func shatter(_ index: Int) {
        broken.append(index)
        boughs = grown.indices.filter { !broken.contains($0) }.map { grown[$0] }
    }

    private mutating func advanceStride(from body: Hold, lean leaned: Float) -> [Contact] {
        let start = stride
        stride += hypotf(height - body.height, (angle - body.angle) * Course.radius) / Tuning.strideLength
        let after = Int(stride * 2)
        guard after > Int(start * 2) else { return [] }

        // The body's place at the contact itself, part way through this step.
        let part = (Float(after) / 2 - start) / (stride - start)
        let right = after.isMultiple(of: 2)
        let place = Hold(height: body.height + (height - body.height) * part,
                         angle: body.angle + (angle - body.angle) * part)
        let hold = Gait.landing(right ? 1 : -1, body: place, lean: leaned + (lean - leaned) * part, after: 0)
        if right { rightTarget = hold } else { leftTarget = hold }
        return [right ? .right : .left]
    }

    /// The strides of the endless run. Every paw has its own next landing, so that the change from a
    /// walk to a bound, or from one leading hand to the other, only moves landings to come. A paw on
    /// the bark never moves.
    private mutating func bound(from body: Hold, lean leaned: Float) -> [Contact] {
        let way = hypotf(height - body.height, (angle - body.angle) * Course.radius)
        guard way > 0, var paws = steps else { return [] }
        let start = stride, length = strideLength
        stride += way / length
        let most = 2.5 * Tuning.dt
        bounding += min(most, max(-most, Gait.bounding(speed) - bounding))
        func place(_ part: Float) -> Hold {
            Hold(height: body.height + (height - body.height) * part, angle: body.angle + (angle - body.angle) * part)
        }
        var landings: [(Float, Contact)] = []
        for paw in Paw.allCases {
            var step = paws[paw]
            step.gone += way
            if step.released == .infinity && step.gone >= step.load {
                let part = max(0, 1 - (step.gone - step.load) / way), at = place(part)
                step.released = start + (stride - start) * part
                step.from = Hold(height: step.hold.height - at.height, angle: step.hold.angle - at.angle)
            }
            if stride >= step.next {
                let part = min(1, max(0, (step.next - start) / (stride - start))), at = place(part)
                let reach = paw.landing(bounding, lean: leaned + (lean - leaned) * part, speed: speed)
                let beat = step.beat + 1
                let goal = paw.offset(bounding, leader: Gait.leader(beat + 1, course.seed))
                let offset = step.offset + min(Gait.shift, max(-Gait.shift, goal - step.offset))
                step = Step(hold: Hold(height: at.height + reach.height, angle: at.angle + reach.angle), landed: step.next,
                            next: Float(beat + 1) + offset, load: paw.load(bounding), beat: beat, offset: offset)
                step.gone = way * (1 - part)
                switch paw {
                case .leftHand: leftTarget = step.hold; landings.append((part, .left))
                case .rightHand: rightTarget = step.hold; landings.append((part, .right))
                // At a walk the feet follow the hands so closely that nobody hears them.
                case .leftFoot: if bounding > 0.5 {landings.append((part, .hind))}
                case .rightFoot: break
                }
            }
            paws[paw] = step
        }
        steps = paws
        if landings.count > 1 {landings.sort { $0.0 < $1.0 }}
        return landings.map(\.1)
    }

    // MARK: - Limbs

    private struct Touch {
        var time: Double     // fraction of the move
        var index: Int
        var fatal: Bool
        var side: Float
    }

    /// An open interval of time, as a fraction of a move. Empty unless `start < end`.
    private struct Span {
        var start = Double.infinity
        var end = -Double.infinity

        /// While `|x + dx·t| < half`.
        static func slab(_ x: Double, _ dx: Double, _ half: Double) -> Span {
            guard half > 0 else { return Span() }
            if dx == 0 { return abs(x) < half ? Span(start: -.infinity, end: .infinity) : Span() }
            let a = (-half - x) / dx, b = (half - x) / dx
            return Span(start: min(a, b), end: max(a, b))
        }

        /// While `(x + dx·t, y + dy·t)` is inside the unit circle.
        static func circle(_ x: Double, _ dx: Double, _ y: Double, _ dy: Double) -> Span {
            let square = dx * dx + dy * dy, cross = x * dy - y * dx
            guard cross * cross < square else { return Span() }
            let middle = -(x * dx + y * dy) / square, half = (square - cross * cross).squareRoot() / square
            return Span(start: middle - half, end: middle + half)
        }

        func and(_ other: Span) -> Span { Span(start: max(start, other.start), end: min(end, other.end)) }

        mutating func add(_ other: Span) {
            guard other.start < other.end else { return }
            start = min(start, other.start)
            end = max(end, other.end)
        }

        /// The first moment inside this move, if there is one.
        var entry: Double? {
            let t = max(start, 0)
            return t < min(end, 1) ? t : nil
        }
    }

    /// The earliest new scrape or fatal overlap on a straight move, solved exactly.
    ///
    /// Box against ellipse is the body's centre against the ellipse grown by the box. That shape
    /// is convex, so a move is inside it for one interval at most. It is fatal while the overlap
    /// across the whole limb also exceeds `scrapeDepth`: across the whole limb, because its
    /// rounded underside would otherwise make every square hit begin as a scrape. All limits are
    /// strict, so a tangent is clear. Exact for limbs with a gap round the back wider than the
    /// body and one step's turn, since only the nearest copy round the trunk is tested.
    private func firstTouch(rise: Float, swing: Float) -> Touch? {
        let dx = Double(swing), dy = Double(rise)
        let wide = Double(Tuning.bodyHalfWidth + (burning ? Tuning.flame : 0)), long = Double(Tuning.bodyHalfLength)
        var first: Touch?
        for (index, limb) in grown.enumerated() where !broken.contains(index) {
            let halfWidth = Double(limb.halfWidth), radius = Double(limb.radius)

            // The body from the limb, skipping limbs whose bounds the move never enters.
            let y = Double(height) - Double(limb.height)
            guard abs(y + dy / 2) < long + radius + abs(dy) / 2 else { continue }
            let middle = remainder(Double(angle) + dx / 2 - Double(limb.angle), 2 * .pi)
            let reach = wide + halfWidth
            guard abs(middle) < reach + abs(dx) / 2 else { continue }
            let x = middle - dx / 2

            // The grown ellipse: a cross of two boxes with an ellipse at each inner corner.
            var overlap = Span()
            overlap.add(Span.slab(x, dx, wide).and(.slab(y, dy, long + radius)))
            overlap.add(Span.slab(x, dx, reach).and(.slab(y, dy, long)))
            for (cx, cy) in [(-wide, -long), (wide, -long), (-wide, long), (wide, long)] {
                overlap.add(.circle((x - cx) / halfWidth, dx / halfWidth, (y - cy) / radius, dy / radius))
            }
            let deep = overlap.and(.slab(x, dx, reach - Double(Tuning.scrapeDepth))).entry
            guard let time = scraped.contains(index) ? deep : overlap.entry,
                  time < first?.time ?? .infinity else { continue }
            let side = Float(-(x + dx * time) / reach)
            first = Touch(time: time, index: index, fatal: time == deep, side: min(max(side, -1), 1))
        }
        return first
    }

    private mutating func halt(_ end: RunPhase) {
        phase = end
        speed = 0
        angularVelocity = 0
    }

    /// Nearest equivalent angle in -π...π.
    static func wrap(_ angle: Float) -> Float { remainderf(angle, 2 * .pi) }
}

// The part of the paces that needs the climb. World.swift stands by itself.
extension Tempo {
    /// What a slip of the claws leaves of the speed.
    var kept: Float {self == .hard ? 0.58 : Footing.kept}
    /// What tree `number` asks for. The pace changes only from one tree to the next, in the leap, where nobody sees it.
    func drive(_ number: Int) -> Drive {
        switch self {
        case .easy: .easy
        // The first oak is the one on which everybody learns, and stays as it was.
        case .standard: number == 0 ? .usual : .grown(number)
        case .hard: .hard(number)
        }
    }
}

extension Drive {
    /// Seconds for the turn itself, when one comes in dead on the middle of a limb.
    static let turn: Float = 0.44

    /// From 1.25 times the usual speed to 1.39 on the second tree, where the first fire lies, 1.7 on the third, and slowly on.
    static func hard(_ number: Int) -> Drive {
        let t: Float = number < 2 ? Float(number)*0.32 : 1, late = min(1,max(0,Float(number)-2)/6)
        return Drive(speed:1.25+0.45*t+0.15*late,warning:0.55-0.13*t,ask:0.55+0.30*t,wall:0.12+0.16*t,tight:0.5+0.5*t)
    }
    /// The usual woods after the first oak: hardly faster at first, but their rows come sooner one after the other.
    static func grown(_ number: Int) -> Drive {
        let t = min(1,Float(number-1)/4), late = min(1,max(0,Float(number)-5)/15)
        return Drive(speed:1.06+0.14*t+0.15*late,warning:0.73-0.20*t-0.03*late,ask:0.48+0.17*t,wall:0.05+0.08*t,tight:0.3+0.3*t)
    }
    /// A row is in view for the warning and the turn, and the next one stands just so far on that it is not seen before.
    fileprivate init(speed: Float, warning: Float, ask: Float, wall: Float, tight: Float) {
        let metres = (warning+Self.turn)*speed*Climb.Pace.full, room = Climb.Pace.room(Climb.Pace.ramp,speed:speed), near = metres/room
        self.init(speed:speed,gaps:(near+0.42/room)/3.4*1.04,near:near,sight:near*1.05,warning:warning,ask:ask,wall:wall,tight:tight,rows:5)
    }
}
