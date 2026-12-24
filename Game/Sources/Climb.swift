import Foundation

/// Fixed-step climb simulation. Every `step` consumes exactly 1/120 s, so a run is
/// fully determined by its steer sequence.
///
/// The body is a box in the unrolled bark plane (angle across, height along) centred on
/// `(angle, height)`. Each limb is an ellipse there: `Limb.halfWidth` radians across and
/// `Limb.radius` metres along. `angle` is continuous and is never wrapped, so a renderer
/// can interpolate it; only the limb tests wrap.
///
/// Only the steer turns the body. Neutral brakes it to rest at whatever angle it has reached,
/// and the climb is equally fast all the way round the trunk.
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
        static let turnSettling: Float = 0.5          // rad/s², slowest easing, so a turn ends at rest

        static let bodyHalfWidth: Float = 0.045 / Course.radius   // radians
        static let bodyHalfLength: Float = 0.11       // m
        static let scrapeDepth: Float = 0.10          // radians of overlap a shoulder can shrug off
        static let scrapeSpeedKept: Float = 0.45

        static let strideLength: Float = 0.42         // m per left/right pair
        static let leanResponse: Float = 12           // 1/s, how soon a reaching paw follows the turn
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
    /// The next square hit breaks the limb instead of ending the climb.
    var charged = false
    /// The trunk goes on in the next tree, so reaching the top reports `.finish` without halting.
    var goesOn = false
    /// Limbs broken away, and the limb of the latest square hit, as indices into `course.boughs`.
    private(set) var broken: [Int] = []
    private(set) var hit: Int?

    private(set) var ticks = 0
    /// Indices into `course.boughs`. Each limb scrapes at most once.
    private var scraped: Set<Int> = []
    let course: Course
    private var limbs: [Limb] {course.limbs}

    init(course: Course = .practice) {
        self.course = course
        grown = course.boughs
        boughs = grown
    }

    /// Alternative limbs let the checks place obstacles precisely. There are no side limbs
    /// unless they are given.
    init(limbs: [Limb], sideLimbs: [Limb] = []) {
        self.init(course: Course(length: Course.length, limbs: limbs, sideLimbs: sideLimbs))
    }

    mutating func start() {
        self = Climb(course: course)
        phase = .climbing
    }

    mutating func pause() { if phase == .climbing { phase = .paused } }

    mutating func resume() { if phase == .paused { phase = .climbing } }

    mutating func step(steer: Float) -> [Contact] {
        guard phase == .climbing else { return [] }
        ticks += 1
        let leaned = lean
        turn(steer.isFinite ? min(max(steer, -1), 1) : 0)
        let target = Tuning.climbSpeed * pace, change = Tuning.climbAcceleration * Tuning.dt
        speed = speed <= target ? min(target, speed + change) : max(target, speed - change)
        lean += (angularVelocity - lean) * Tuning.leanResponse * Tuning.dt

        let from = Hold(height: height, angle: angle)
        let obstacles = move()
        var contacts = advanceStride(from: from, lean: leaned)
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
        start()
        height = place.height
        angle = place.angle
        speed = arriving
        ticks = carried
        passed = limbs.prefix { $0.height + $0.radius < place.height - Tuning.bodyHalfLength }.count
        leftTarget = Hold(height: place.height + Gait.leftStart.height, angle: place.angle + Gait.leftStart.angle)
        rightTarget = Hold(height: place.height + Gait.rightStart.height, angle: place.angle + Gait.rightStart.angle)
    }

    /// Takes back the end that a square hit brought, so that the squirrel can slide clear.
    mutating func catchHold() {
        guard phase == .impact else { return }
        phase = .climbing
        if let hit { scraped.remove(hit) }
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

    private mutating func turn(_ steer: Float) {
        let target = steer * Tuning.turnSpeed
        let change = target - angularVelocity
        let braking = change * angularVelocity < 0
        let grip = (braking ? Tuning.turnBraking : Tuning.turnAcceleration) * Tuning.dt
        let eased = max(abs(change) * Tuning.turnResponse, Tuning.turnSettling) * Tuning.dt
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
            let touch = firstTouch(rise: rise, swing: swing)
            let part = touch.map { Float($0.time) } ?? 1
            height += rise * part
            angle += swing * part
            guard let touch else { return contacts }

            contactSide = touch.side
            if touch.fatal && charged {
                // The limb gives way; speed and line are kept.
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

    private mutating func shatter(_ index: Int) {
        charged = false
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
        let wide = Double(Tuning.bodyHalfWidth), long = Double(Tuning.bodyHalfLength)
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
