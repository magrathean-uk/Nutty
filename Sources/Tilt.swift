import Foundation

/// Attitude about gravity, independent of compass heading. A calibration reading
/// spans 0.4 seconds regardless of presentation rate.
struct Tilt {
    private var recent: [(time: Double, angle: Double)] = []
    private var zero = 0.0
    private var filtered = 0.0
    private var last: Double?
    private(set) var isUpright = false
    var ready: Bool {
        guard isUpright, let a = recent.first, let b = recent.last,
              b.time - a.time >= 0.38 else {return false}
        return recent.allSatisfy { abs(Self.wrap($0.angle-b.angle)) < .pi/36 }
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
            self = Tilt()
            return 0
        }
        let dt = last.map {time-$0} ?? 0.01
        if dt > 0.10 || dt <= 0 { recent.removeAll(keepingCapacity:true) }
        last = time
        isUpright = true
        let a = atan2(x,-y)
        if idle {
            recent.removeAll {time-$0.time > 0.44}
            recent.append((time,a))
            return 0
        }
        let delta = Self.wrap(a-zero)*180/Double.pi
        let alpha = 1 - exp(-min(max(dt,0),0.1)/0.022)
        filtered += (delta-filtered)*alpha
        let t = max(0,min(1,(abs(filtered)-2)/13))
        return Float(filtered < 0 ? -t : t)
    }
    @discardableResult mutating func calibrate() -> Bool {
        guard ready, let last = recent.last else {return false}
        zero = last.angle + recent.reduce(0) { $0 + Self.wrap($1.angle-last.angle) } / Double(recent.count)
        filtered = 0
        recent.removeAll(keepingCapacity:true)
        return true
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
            case .interrupted: return "Motion stopped. Hold still or switch to drag."
            case .flat: return "Hold the phone upright to resume."
            }
        }
    }
    private var sensor = Tilt()
    private var previous: Reading?
    private var waiting: [Reading] = []
    private var current: Reading?
    private(set) var active = false
    private var fault: Fault?
    var ready: Bool { sensor.ready }

    mutating func begin(at time: Double) -> Bool {
        guard !active, let previous, previous.available <= time,
              sensor.fresh(at:time), sensor.calibrate() else {return false}
        active = true
        current = Reading(measured:previous.measured,received:previous.received,demand:0)
        return true
    }

    mutating func stop() { self = MotionSteering() }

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
        if active {
            // Even if callbacks keep running during a rendering stall, never
            // silently evict the readings required for the next physics tick.
            guard waiting.count < 64 else {interrupt();return}
            waiting.append(entry)
        }
    }
    mutating func interrupt(_ problem: Fault = .interrupted) {
        if active {fault = fault ?? problem}
        else {stop()}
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

