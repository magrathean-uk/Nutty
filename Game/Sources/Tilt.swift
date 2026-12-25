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
    /// Set by a start before the first reading: how long to look for the hold once they come.
    private var wait: Double?
    /// The look for the hold is that of a quick retry, which may keep the last neutral.
    private var quick = false
    /// Where gravity has pointed along the screen lately, and the sideways part of it that is neutral
    /// while the phone lies nearly flat.
    private var ground: (x: Double, y: Double)?
    private var level = 0.0
    /// Started lying down, the last neutral angle says nothing about which way is sideways. The phone's
    /// own axis does, until it is held up again.
    private var lying = false
    static let deadZone = 2.0   // degrees
    /// Below this much of gravity along the screen, the phone lies too flat for an angle in its plane.
    private static let flat = 0.28
    /// From this much on it is held up well enough to steer by the angle alone.
    private static let steep = 0.5
    /// How far back the usual hold is looked for.
    static let memory = 1.0
    /// After less than this it is too early to say that the phone is held in a new way.
    static let doubt = 0.8
    /// And this near to the last neutral, in degrees, it is taken to be held as before.
    static let sameHold = 20.0

    /// Where the phone was for most of the last second, by time. First the middle reading, then the
    /// middle half of those near it. A lean that lasts a third of a second and the jolt of the thumb
    /// are far from it and do not count. A hand that swings to and fro is neutral half way.
    private var usual: Double? {
        guard let latest = recent.last else {return nil}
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
    private static func wrap(_ x: Double) -> Double { atan2(sin(x),cos(x)) }
    /// How far the phone leans from neutral, in degrees. Held up it is the angle in the plane of the
    /// screen. The flatter it lies the less that angle means, so there the sideways part of gravity
    /// counts. Both agree where they meet.
    private func lean(_ x: Double, _ y: Double) -> Double {
        let along = hypot(x,y)
        if along >= Self.steep {return Self.wrap(atan2(x,-y)-zero)*180/Double.pi}
        let share = 1-max(0,(along-Self.flat)/(Self.steep-Self.flat))
        return asin(max(-1,min(1,(sideways(x,y,share)-level*share)/Self.steep)))*180/Double.pi
    }
    /// Gravity across the neutral direction. `share` is how flat the phone lies.
    private func sideways(_ x: Double, _ y: Double, _ share: Double) -> Double {
        let axis = lying ? zero*(1-share) : zero
        return x*cos(axis)+y*sin(axis)
    }
    /// The demand for one reading. The times have to rise.
    mutating func read(x: Double, y: Double, at time: Double, idle: Bool) -> Float {
        let dt = last.map {time-$0} ?? 0.01
        // A busy phone drops readings. That is no reason to forget how it was held before.
        if dt > 0.5 {recent.removeAll(keepingCapacity:true)}
        last = time
        if let wait {
            settled = time+wait
            self.wait = nil
        }
        let share = 1-exp(-min(dt,0.1)/0.15)
        let old = ground ?? (x,y)
        ground = (old.x+(x-old.x)*share,old.y+(y-old.y)*share)
        if idle || settled != nil {
            recent.removeAll {time-$0.time > Self.memory}
            if hypot(x,y) > Self.flat {recent.append((time,atan2(x,-y)))}
            guard !idle, let end = settled, time >= end else {return 0}
            settled = nil
            if quick {decide()} else {take(usual ?? zero)}
            return 0
        }
        let alpha = 1 - exp(-min(dt,0.1)/0.022)
        filtered += (lean(x,y)-filtered)*alpha
        let t = max(0,min(1,(abs(filtered)-Self.deadZone)/(15-Self.deadZone)))
        return Float(filtered < 0 ? -t : t)
    }
    /// Whether there has been a neutral before.
    private var calibrated = false
    private mutating func take(_ angle: Double) {
        zero = angle
        calibrated = true
        filtered = 0
        let along = ground.map {hypot($0.x,$0.y)} ?? 1
        lying = along <= Self.flat
        level = along < Self.steep ? sideways(ground!.x,ground!.y,1-max(0,(along-Self.flat)/(Self.steep-Self.flat))) : 0
        recent.removeAll(keepingCapacity:true)
    }
    /// Makes the usual hold neutral, at once and in any position. With time to spare before the climb it
    /// goes on looking for `settling` seconds and steers nothing meanwhile. Without, a quick retry keeps
    /// the last neutral, because it often comes in the middle of a lean. A phone at rest gets a new one.
    /// If the sensor has not said anything yet, its first readings decide by the same rules.
    mutating func calibrate(settling: Double = 0) {
        settled = nil
        wait = nil
        filtered = 0
        quick = settling <= 0 && calibrated
        guard let last else {
            wait = max(settling,quick ? 0.05 : 0.3)
            return
        }
        guard settling <= 0 else {
            settled = last+settling
            return
        }
        decide()
    }
    private mutating func decide() {
        guard let usual else {return take(zero)}
        if calibrated && !rested(at:usual) && abs(Self.wrap(usual-zero))*180/Double.pi <= Self.sameHold {
            take(zero)
        } else {
            take(usual)
        }
    }
    /// Forgets the readings, but not how the phone was held.
    mutating func rest() {
        let kept = zero, known = calibrated
        self = Tilt()
        (zero,calibrated) = (kept,known)
    }
}

/// Hands each physics step the newest reading that had arrived by then. A reading never counts before
/// the sensor measured it or the app received it. Delivery and use both run on the main queue.
///
/// Nothing here can stop a climb. Readings come late when a new tree is taken up or the phone is busy.
/// Then the last one goes on steering for a moment, and after that the squirrel straightens out until
/// the next one comes.
struct MotionSteering {
    struct Reading: Equatable {
        let measured, received: Double
        let demand: Float
        var available: Double { max(measured,received) }
    }
    /// How long a reading steers when no other follows, and how long it then takes to fade.
    static let hold = 0.25, fade = 0.25
    /// After this long without a reading the sensor counts as silent, and a finger may steer.
    static let patience = 1.0

    private var sensor = Tilt()
    private var previous: Reading?
    private var waiting: [Reading] = []
    private var current: Reading?
    private var begun = 0.0
    private(set) var active = false

    /// Starts to steer at once. `settling` is how long nothing climbs yet, on the way into a climb
    /// or during a count-in: until then the phone may still find its place in the hand.
    mutating func begin(at time: Double, settling: Double = 0) {
        guard !active else {return}
        sensor.calibrate(settling:settling)
        active = true
        begun = time
        current = previous.map {Reading(measured:$0.measured,received:$0.received,demand:0)}
    }

    /// Keeps only how the phone was held, for the next start.
    mutating func stop() {
        var kept = sensor
        kept.rest()
        self = MotionSteering()
        sensor = kept
    }

    /// Takes any reading that makes sense, however late it comes.
    mutating func receive(x: Double, y: Double, measured: Double, received: Double) {
        guard measured.isFinite, received.isFinite, x.isFinite, y.isFinite, received-measured >= -0.005,
              measured > previous?.measured ?? -.infinity else {return}
        let entry = Reading(measured:measured,received:max(received,previous?.received ?? received),
                            demand:sensor.read(x:x,y:y,at:measured,idle:!active))
        previous = entry
        guard active else {return}
        // They only pile up while nothing is drawn. Then the oldest have had their time.
        if waiting.count >= 64 {current = waiting.removeFirst()}
        waiting.append(entry)
    }

    /// Whether the sensor has given nothing for so long that something else has to steer.
    func silent(at now: Double) -> Bool {
        active && now-max(begun,previous?.available ?? begun) > Self.patience
    }

    /// What steers the step that is due at `tick`, or nothing if there is no reading to go by.
    mutating func reading(at tick: Double) -> Reading? {
        guard active, tick.isFinite else {return nil}
        while let first = waiting.first, first.available <= tick {
            current = waiting.removeFirst()
        }
        guard let current, current.available <= tick else {return nil}
        let left = (Self.hold+Self.fade-(tick-current.available))/Self.fade
        guard left > 0 else {return nil}
        return left >= 1 ? current
            : Reading(measured:current.measured,received:current.received,demand:current.demand*Float(left))
    }
}
