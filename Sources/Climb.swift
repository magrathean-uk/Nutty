import Foundation

/// Fixed-step climb simulation. Every `step` consumes exactly 1/120 s, so a run is
/// fully determined by its steer sequence.
///
/// The body is a box in the unrolled bark plane (angle across, height along) centred on
/// `(angle, height)`. Each limb is an ellipse there: `Limb.halfWidth` radians across and
/// `Limb.radius` metres along. `angle` is continuous and is never wrapped, so a renderer
/// can interpolate it; only the limb tests wrap.
struct Climb: Equatable, Sendable {
    enum Tuning {
        static let dt: Float = 1 / 120
        static let ticksPerSecond: Float = 120

        static let climbSpeed: Float = 1.5            // m/s
        static let climbAcceleration: Float = 1.5     // m/s²
        static let climbBraking: Float = 4            // m/s²
        static let turnSpeed: Float = 1.57            // rad/s, 0.47 m/s across the bark
        static let turnAcceleration: Float = 5.5      // rad/s², paws driving sideways
        static let turnBraking: Float = 9             // rad/s², claws set against the slide
        static let turnResponse: Float = 12           // 1/s, eases the last part of a change

        static let bodyHalfWidth: Float = 0.045 / Course.radius   // radians
        static let bodyHalfLength: Float = 0.11       // m
        static let scrapeDepth: Float = 0.10          // radians of overlap a shoulder can shrug off
        static let scrapeSpeedKept: Float = 0.45

        /// The oak leans, so the far side overhangs and an idle squirrel slips round to
        /// the front. Level bark within `leanStart` holds still.
        static let leanSlip: Float = 0.70             // rad/s
        static let leanStart: Float = 0.25            // radians from the front
        static let leanFull: Float = 0.9
        /// Climbing the overhang is slow, so circling is free but is no shortcut past the limbs.
        static let overhangFull: Float = 1.2           // radians from the front
        static let overhangSpeed: Float = 0.1         // m/s

        static let strideLength: Float = 0.42         // m per left/right pair
        static let sweepSamples = 4
    }

    private(set) var phase: RunPhase = .ready
    private(set) var height: Float = 0
    /// Radians from the front of the trunk, positive to the right, continuous over turns.
    private(set) var angle: Float = 0
    private(set) var speed: Float = 0
    private(set) var angularVelocity: Float = 0
    /// Gait cycles. The left paw lands at each half cycle and the right at each whole one.
    private(set) var stride: Float = 0
    /// Limbs left behind, scraped or not. Each one also reports a single `.clear`.
    private(set) var passed: Int = 0
    /// Seconds spent climbing; pauses are excluded.
    var elapsed: Float { Float(ticks) / Tuning.ticksPerSecond }

    private var ticks = 0
    private var scraped: Int?
    /// Ordered by height, spaced so that the body meets only one at a time.
    private let limbs: [Limb]

    init() { self.init(limbs: Course.limbs) }

    /// Alternative limbs let the checks place obstacles precisely.
    init(limbs: [Limb]) { self.limbs = limbs }

    mutating func start() {
        self = Climb(limbs: limbs)
        phase = .climbing
    }

    mutating func pause() { if phase == .climbing { phase = .paused } }

    mutating func resume() { if phase == .paused { phase = .climbing } }

    mutating func step(steer: Float) -> [Contact] {
        guard phase == .climbing else { return [] }
        ticks += 1
        turn(steer.isFinite ? min(max(steer, -1), 1) : 0)
        climb()

        let from = (height: height, angle: angle)
        let rise = min(speed * Tuning.dt, Course.length - height)
        let swing = angularVelocity * Tuning.dt
        var obstacles: [Contact] = []

        for sample in 1...Tuning.sweepSamples {
            let t = Float(sample) / Float(Tuning.sweepSamples)
            height = from.height + rise * t
            angle = from.angle + swing * t
            if let contact = touchLimb() {
                obstacles.append(contact)
                if contact == .collision { break }
            }
        }

        var contacts = advanceStride(by: hypotf(height - from.height, (angle - from.angle) * Course.radius))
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
        let driven = steer * Tuning.turnSpeed + Self.slip(at: angle)
        let target = min(max(driven, -Tuning.turnSpeed), Tuning.turnSpeed)
        let change = target - angularVelocity
        let braking = change * angularVelocity < 0
        let grip = (braking ? Tuning.turnBraking : Tuning.turnAcceleration) * Tuning.dt
        let eased = change * Tuning.turnResponse * Tuning.dt
        angularVelocity += min(max(eased, -grip), grip)
    }

    private mutating func climb() {
        let overhang = Self.ease(abs(Self.wrap(angle)), from: Tuning.leanFull, to: Tuning.overhangFull)
        let target = Tuning.climbSpeed + (Tuning.overhangSpeed - Tuning.climbSpeed) * overhang
        speed = speed < target
            ? min(target, speed + Tuning.climbAcceleration * Tuning.dt)
            : max(target, speed - Tuning.climbBraking * Tuning.dt)
    }

    /// Idle turn rate towards the front. Beyond `leanFull` it stays level instead of growing,
    /// so no held tilt can balance against it on the clear far side of the trunk.
    private static func slip(at angle: Float) -> Float {
        let offset = wrap(angle)
        return -copysign(Tuning.leanSlip * ease(abs(offset), from: Tuning.leanStart, to: Tuning.leanFull), offset)
    }

    private static func ease(_ value: Float, from low: Float, to high: Float) -> Float {
        let t = min(max((value - low) / (high - low), 0), 1)
        return t * t * (3 - 2 * t)
    }

    private mutating func advanceStride(by distance: Float) -> [Contact] {
        let before = Int(stride * 2)
        stride += distance / Tuning.strideLength
        let after = Int(stride * 2)
        guard after > before else { return [] }
        return [after.isMultiple(of: 2) ? .right : .left]
    }

    // MARK: - Limbs

    private mutating func touchLimb() -> Contact? {
        guard passed < limbs.count else { return nil }
        let limb = limbs[passed]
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
        guard scraped != passed else { return nil }
        scraped = passed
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
