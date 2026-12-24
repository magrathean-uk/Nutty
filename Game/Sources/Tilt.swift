import Foundation

/// Attitude about gravity, independent of compass heading. The way the phone was held over the
/// last second is its neutral. Nobody has to hold it still first.
struct Tilt {
    private var recent: [(time: Double, angle: Double)] = []
    private var zero = 0.0
    private var filtered = 0.0
    private var last: Double?
    /// Until this moment the phone may still be on its way to where it will be held.
    private var settled: Double?
    private(set) var isUpright = false
    static let deadZone = 2.0   // degrees
    /// How far back the usual hold is looked for.
    static let memory = 1.0
    /// After less than this it is too early to say that the phone is held in a new way.
    static let doubt = 0.8
    /// And this near to the last neutral, in degrees, it is taken to be held as before.
    static let sameHold = 20.0
    var ready: Bool {isUpright && !recent.isEmpty}

    /// Where the phone was for most of the last second, by time. First the middle reading, then the
    /// middle half of those near it. A lean that lasts a third of a second and the jolt of the thumb
    /// are far from it and do not count. A hand that swings to and fro is neutral half way.
    private var usual: Double? {
        guard isUpright, let latest = recent.last else {return nil}
        // Unwrap around the last attitude. A gap in the readings counts as one ordinary sample.
        var previous = recent[0].time-0.01
        let held = recent.map {item -> Held in
            defer {previous = item.time}
            return (Self.wrap(item.angle-latest.angle),min(0.04,max(0.001,item.time-previous)))
        }.sorted {$0.angle < $1.angle}
        func near(_ angle: Double) -> [Held] {held.filter {abs($0.angle-angle)*180/Double.pi <= Self.stray}}
        var hold = near(Self.centre(held,share:0.02))
        // Held in two places far apart, the middle is where it hardly was. Then the later one counts.
        if Self.weight(hold)*4 < Self.weight(held) {hold = near(0)}
        return Self.wrap(latest.angle+Self.centre(hold,share:0.5))
    }
    private typealias Held = (angle: Double, weight: Double)
    /// A reading further than this from the middle one, in degrees, is a movement and not the hold.
    private static let stray = 8.0
    private static func weight(_ held: [Held]) -> Double {held.reduce(0) {$0+$1.weight}}
    /// The mean of the middle share of the readings, which come in order of their angle. There is at
    /// least one.
    private static func centre(_ held: [Held], share: Double) -> Double {
        let all = weight(held), low = all*(1-share)/2, high = all-low
        var passed = 0.0, sum = 0.0
        for item in held {
            sum += item.angle*max(0,min(passed+item.weight,high)-max(passed,low))
            passed += item.weight
        }
        return sum/(high-low)
    }
    /// The phone has rested within three degrees of `angle` for most of the last second.
    private func rested(at angle: Double) -> Bool {
        guard let first = recent.first, let latest = recent.last, latest.time-first.time >= Self.doubt else {return false}
        let near = recent.count {abs(Self.wrap($0.angle-angle))*180/Double.pi <= 3}
        return near*5 >= recent.count*4
    }
    /// Motion timestamps and CACurrentMediaTime share the boot clock. Allow a
    /// small query race but never keep steering with an old gravity sample.
    func fresh(at now: Double) -> Bool {
        guard let last, now.isFinite else { return false }
        return (-0.005...0.100).contains(now-last)
    }
    private static func wrap(_ x: Double) -> Double { atan2(sin(x),cos(x)) }
    mutating func read(x: Double, y: Double, at time: Double, idle: Bool) -> Float {
        guard time.isFinite, x.isFinite, y.isFinite, hypot(x,y)>0.28 else {
            // Which way is down is lost for now, but not how the phone was held.
            rest()
            return 0
        }
        let dt = last.map {time-$0} ?? 0.01
        if dt > 0.10 || dt <= 0 { recent.removeAll(keepingCapacity:true) }
        last = time
        isUpright = true
        let a = atan2(x,-y)
        if idle || settled != nil {
            recent.removeAll {time-$0.time > Self.memory}
            recent.append((time,a))
            guard !idle, let end = settled, time >= end else {return 0}
            settled = nil
            take(usual ?? a)
            return 0
        }
        let delta = Self.wrap(a-zero)*180/Double.pi
        let alpha = 1 - exp(-min(max(dt,0),0.1)/0.022)
        filtered += (delta-filtered)*alpha
        let t = max(0,min(1,(abs(filtered)-Self.deadZone)/(15-Self.deadZone)))
        return Float(filtered < 0 ? -t : t)
    }
    /// Whether there has been a neutral before.
    private var calibrated = false
    private mutating func take(_ angle: Double) {
        zero = angle
        calibrated = true
        filtered = 0
        recent.removeAll(keepingCapacity:true)
    }
    /// Makes the usual hold neutral, at once. With time to spare before the climb it goes on looking
    /// for `settling` seconds and steers nothing meanwhile. Without, a quick retry keeps the last
    /// neutral, because it often comes in the middle of a lean. A phone at rest gets a new one.
    @discardableResult mutating func calibrate(settling: Double = 0) -> Bool {
        guard let usual, let last else {return false}
        settled = nil
        if settling > 0 {
            settled = last+settling
            filtered = 0
        } else if calibrated && !rested(at:usual) && abs(Self.wrap(usual-zero))*180/Double.pi <= Self.sameHold {
            take(zero)
        } else {
            take(usual)
        }
        return true
    }
    /// Forgets the readings, but not how the phone was held.
    mutating func rest() {
        let kept = zero, known = calibrated
        self = Tilt()
        (zero,calibrated) = (kept,known)
    }
}

/// A sample cannot affect physics before the sensor measured it or the app
/// received it. Delivery and consumption both run on the main queue. Reject
/// a discontinuity even if a fresh reading arrives before the next draw.
struct MotionSteering {
    struct Reading: Equatable {
        let measured, received: Double
        let demand: Float
        var available: Double { max(measured,received) }
    }
    enum Fault: Equatable {
        case interrupted, flat
        var message: String {
            switch self {
            case .interrupted: return "Motion stopped. Resume, or steer by drag in Options."
            case .flat: return "Hold the phone upright to resume."
            }
        }
    }
    enum Preparation {
        /// The sensor has only just been switched on.
        case waking
        case upright, missing, ready

        var instruction: String {
            switch self {
            case .waking, .ready: return "Tilt left or right to dodge branches"
            case .upright: return "Raise the phone to steer by tilt"
            case .missing: return "No motion reading. Steer by drag in Options."
            }
        }
    }
    private var idleIssue: Fault?
    private var sensor = Tilt()
    private var previous: Reading?
    private var waiting: [Reading] = []
    private var current: Reading?
    private(set) var active = false
    private var fault: Fault?
    var ready: Bool { sensor.ready }

    func preparation(at now:Double) -> Preparation {
        if idleIssue == .flat {return .upright}
        if idleIssue != nil {return .missing}
        guard let previous else {return .waking}
        guard sensor.fresh(at:now) else {return .missing}
        return previous.available<=now && ready ? .ready : .waking
    }

    /// Starts to steer at once. `settling` is how long nothing climbs yet, on the way into a climb
    /// or during a count-in: until then the phone may still find its place in the hand.
    mutating func begin(at time: Double, settling: Double = 0) -> Bool {
        guard !active, let previous, previous.available <= time,
              sensor.fresh(at:time), sensor.calibrate(settling:settling) else {return false}
        active = true
        current = Reading(measured:previous.measured,received:previous.received,demand:0)
        return true
    }

    /// Keeps only how the phone was held, for the next start.
    mutating func stop() {
        var kept = sensor
        kept.rest()
        self = MotionSteering()
        sensor = kept
    }

    mutating func receive(x: Double, y: Double, measured: Double, received: Double) {
        guard fault == nil else {return}
        let timely = measured.isFinite && received.isFinite &&
                     (-0.005...0.100).contains(received-measured)
        guard timely, x.isFinite, y.isFinite else { interrupt();return }
        if let previous {
            if measured == previous.measured {return}
            let gap = measured-previous.measured
            if gap <= 0 || gap > 0.100 || received < previous.received || received-previous.received > 0.100 {
                interrupt()
                if active {return}
            }
        }
        let value = sensor.read(x:x,y:y,at:measured,idle:!active)
        guard sensor.isUpright else { interrupt(.flat);return }
        let entry = Reading(measured:measured,received:received,demand:value)
        previous = entry
        idleIssue = nil
        if active {
            // Even if callbacks keep running during a rendering stall, never
            // silently evict the readings required for the next physics tick.
            guard waiting.count < 64 else {interrupt();return}
            waiting.append(entry)
        }
    }
    mutating func interrupt(_ problem: Fault = .interrupted) {
        if active {fault = fault ?? problem}
        else {stop(); idleIssue = problem}
    }

    func problem(at now: Double) -> Fault? {
        guard active else {return nil}
        if let fault {return fault}
        return sensor.fresh(at:now) ? nil : .interrupted
    }

    mutating func reading(at tick: Double) -> Reading? {
        guard active, fault == nil, tick.isFinite else {return nil}
        while let first = waiting.first, first.available <= tick {
            current = waiting.removeFirst()
        }
        guard let current, current.available <= tick, tick-current.measured <= 0.100 else {return nil}
        return current
    }
}

