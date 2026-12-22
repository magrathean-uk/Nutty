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
        static let sweepSamples = 4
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
    }

    private(set) var phase: RunPhase = .ready
    private(set) var height: Float = 0
    /// Radians from the front of the trunk, positive to the right, continuous over turns.
    private(set) var angle: Float = 0
    private(set) var speed: Float = 0
    private(set) var angularVelocity: Float = 0
    /// Gait cycles. The left paw lands at each half cycle and the right at each whole one.
    private(set) var stride: Float = 0
    /// Each paw's latest contact.
    private(set) var leftHold = Gait.leftStart
    private(set) var rightHold = Gait.rightStart
    /// The turn rate, eased so that a scrape cannot jerk a paw in the air. For drawing only.
    private(set) var lean: Float = 0
    /// Primary limbs left behind, scraped or not. Each one also reports a single `.clear`.
    /// Side limbs are solid but are not counted.
    private(set) var passed: Int = 0
    /// Seconds spent climbing; pauses are excluded.
    var elapsed: Float { Float(ticks) / Tuning.ticksPerSecond }

    private var ticks = 0
    /// Indices into `limbs + sideLimbs`; each limb scrapes at most once.
    private var scraped: Set<Int> = []
    /// Ordered by height.
    private let limbs: [Limb]
    private let sideLimbs: [Limb]

    init() { self.init(limbs: Course.limbs, sideLimbs: Course.sideLimbs) }

    /// Alternative limbs let the checks place obstacles precisely. There are no side limbs
    /// unless they are given.
    init(limbs: [Limb], sideLimbs: [Limb] = []) {
        self.limbs = limbs
        self.sideLimbs = sideLimbs
    }

    mutating func start() {
        self = Climb(limbs: limbs, sideLimbs: sideLimbs)
        phase = .climbing
    }

    mutating func pause() { if phase == .climbing { phase = .paused } }

    mutating func resume() { if phase == .paused { phase = .climbing } }

    mutating func step(steer: Float) -> [Contact] {
        guard phase == .climbing else { return [] }
        ticks += 1
        let leaned = lean
        turn(steer.isFinite ? min(max(steer, -1), 1) : 0)
        speed = min(Tuning.climbSpeed, speed + Tuning.climbAcceleration * Tuning.dt)
        lean += (angularVelocity - lean) * Tuning.leanResponse * Tuning.dt

        let from = (height: height, angle: angle)
        let rise = min(speed * Tuning.dt, Course.length - height)
        let swing = angularVelocity * Tuning.dt
        var obstacles: [Contact] = []

        for sample in 1...Tuning.sweepSamples {
            let t = Float(sample) / Float(Tuning.sweepSamples)
            height = from.height + rise * t
            angle = from.angle + swing * t
            obstacles += touchLimbs()
            if phase == .impact { break }
        }

        var contacts = advanceStride(from: Hold(height: from.height, angle: from.angle), lean: leaned)
        contacts += obstacles
        if phase == .impact { return contacts }

        if passed < limbs.count {
            let limb = limbs[passed]
            if height - Tuning.bodyHalfLength > limb.height + limb.radius {
                passed += 1
                contacts.append(.clear)
            }
        }
        if height >= Course.length {
            height = Course.length
            halt(.summit)
            contacts.append(.finish)
        }
        return contacts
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
        if right { rightHold = hold } else { leftHold = hold }
        return [right ? .right : .left]
    }

    // MARK: - Limbs

    private mutating func touchLimbs() -> [Contact] {
        var contacts: [Contact] = []
        for index in 0..<(limbs.count + sideLimbs.count) {
            let limb = index < limbs.count ? limbs[index] : sideLimbs[index - limbs.count]
            guard let contact = touch(limb, index: index) else { continue }
            contacts.append(contact)
            if contact == .collision { break }
        }
        return contacts
    }

    private mutating func touch(_ limb: Limb, index: Int) -> Contact? {
        let gap = max(0, abs(height - limb.height) - Tuning.bodyHalfLength)
        guard gap < limb.radius else { return nil }

        let across = abs(Self.wrap(angle - limb.angle)) - Tuning.bodyHalfWidth
        let level = gap / limb.radius
        guard across < limb.halfWidth * (1 - level * level).squareRoot() else { return nil }

        // Judge by the whole limb, not the part met so far: its rounded underside would
        // otherwise make every square hit begin as a scrape.
        if limb.halfWidth - across > Tuning.scrapeDepth {
            halt(.impact)
            return .collision
        }
        guard scraped.insert(index).inserted else { return nil }
        speed *= Tuning.scrapeSpeedKept
        // The limb stops any slide into it; movement away from it is kept.
        if angularVelocity * Self.wrap(limb.angle - angle) > 0 { angularVelocity = 0 }
        return .scrape
    }

    private mutating func halt(_ end: RunPhase) {
        phase = end
        speed = 0
        angularVelocity = 0
    }

    /// Nearest equivalent angle in -π...π.
    static func wrap(_ angle: Float) -> Float { remainderf(angle, 2 * .pi) }
}
