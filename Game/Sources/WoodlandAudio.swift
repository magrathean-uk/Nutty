import AVFoundation
import Foundation
import os

/// Close bark contacts over a quiet woodland bed. Call every method on the main thread.
///
/// Each source is rendered or loaded once into an immutable PCM buffer.
/// Playback uses AVAudioPlayerNode. Contact and cue mixing happens before scheduling.
/// Calls return at once: the session, engine and graph live on one private serial queue.
///
/// Optional bundle clips (missing or unreadable ones are synthesised):
/// `forest.wav` (seamless loop), `crack.wav`, `friction.wav`, `grip1.wav` ... `grip4.wav`.
/// The grips are raw material: only their first milliseconds are used, one grain per claw.
final class WoodlandAudio {
    private let conductor = Conductor()

    init() {}

    deinit {
        // The block keeps the conductor alive until its engine has stopped on its own queue.
        let conductor = conductor
        conductor.queue.async { conductor.shutDown() }
    }

    /// Starts or resumes. Safe to repeat, and the way back from a system interruption.
    func start() {
        conductor.queue.async { [conductor] in conductor.start() }
    }

    /// Send one small snapshot each draw. The mixing queue samples it at 50 Hz.
    func move(_ run:Climb, forestTime:Float) { conductor.move(Passage(run,forestTime:forestTime)) }

    /// Set every frame: how far through a leap, from 0 to 1, or nil on bark.
    func flight(_ progress: Float?) { conductor.flight(progress) }

    /// While on, the steps and the passing air are a little quicker and brighter.
    func boost(_ on: Bool) { conductor.boost(on) }

    /// Set every frame, each from 0 to 1: rain falling now, water still on the wood and how far
    /// the hour has gone into night. The mix follows gently, so a sudden value never switches.
    func surroundings(rain: Float, wet: Float, night: Float) {
        conductor.surroundings(Surroundings(rain:rain,wet:wet,night:night))
    }

    /// Fades out. A collision or summit sound that is already playing finishes first.
    func pause() {
        conductor.queue.async { [conductor] in conductor.pause() }
    }

    /// Fades the woodland quickly, lets a collision or summit sound finish, then releases
    /// the audio engine. `start()` works again afterwards.
    func stop() {
        conductor.move(.still)
        conductor.flight(nil)
        conductor.boost(false)
        conductor.queue.async { [conductor] in conductor.stop() }
    }

    /// `surface` describes what was touched. Without it the bark is bare and a scrape is central.
    func play(_ contact: Contact, surface: ContactSurface = ContactSurface()) {
        let now = ProcessInfo.processInfo.systemUptime
        conductor.queue.async { [conductor] in conductor.play(contact, surface, at: now) }
    }

    /// A moment of the endless run. `side` runs from -1 at the squirrel's left to 1 at its right.
    func play(_ cue: RunCue, side: Float = 0) {
        let now = ProcessInfo.processInfo.systemUptime
        conductor.queue.async { [conductor] in conductor.play(cue, side:side, at: now) }
    }
}

/// What the run reports besides contacts. Each is wood, claws, shell, seeds or air.
enum RunCue: Equatable, Sendable {
    /// Place of an acorn in its trail, from 0 to 4. Each sounds a little higher than the last.
    case acorn(step: Int)
    case trail, heart, speed, charge, breakLimb, slip, recovered, leap, land, ended

    static let acornSteps = 5
    /// Takes of each sound, so that none has to follow itself.
    static let takes = 3
    static let all: [RunCue] = (0 ..< acornSteps).map { .acorn(step:$0) }
        + [.trail, .heart, .speed, .charge, .breakLimb, .slip, .recovered, .leap, .land, .ended]

    /// Index into `all`. A step out of range takes the nearest one.
    var slot: Int {
        switch self {
        case .acorn(let step): return min(max(step, 0), Self.acornSteps - 1)
        case .trail: return 5
        case .heart: return 6
        case .speed: return 7
        case .charge: return 8
        case .breakLimb: return 9
        case .slip: return 10
        case .recovered: return 11
        case .leap: return 12
        case .land: return 13
        case .ended: return 14
        }
    }
    /// Finds have their own players, so that a trail cannot cut off a breaking limb.
    var voice: ContactCues.Voice { slot < 9 ? .finds : .moments }
}

/// What a contact touched. Values out of range are clamped, and ones that are not finite count as 0.
struct ContactSurface: Equatable, Sendable {
    /// Growth under a planted paw, from 0 on bare bark to 1 on dense moss. Grips only.
    let moss: Float
    /// From -1 at the squirrel's left to 1 at its right.
    let side: Float
    /// Fraction of a full blow, or the strength of the passing air.
    let strength: Float

    init(moss: Float = 0, side: Float = 0, strength: Float = 1) {
        self.moss = moss.isFinite ? min(max(moss, 0), 1) : 0
        self.side = side.isFinite ? min(max(side, -1), 1) : 0
        self.strength = strength.isFinite ? min(max(strength,0),1) : 0
    }

    /// Reads the surface from the run, straight after the `step` that reported `contact`.
    /// `growth` takes a hold's angle and height. The angle is continuous and may pass ±π.
    init(_ contact: Contact, in run: Climb, growth: (_ angle: Float, _ height: Float) -> Float) {
        switch contact {
        case .left: self.init(moss: growth(run.leftHold.angle, run.leftHold.height))
        case .right: self.init(moss: growth(run.rightHold.angle, run.rightHold.height))
        case .scrape, .collision:
            let speed = run.blow?.lostSpeed ?? 0
            // In the endless run a brush at the first pace is half as loud as one at full speed.
            self.init(side:run.contactSide,strength:speed/(run.legs == .quick ? 3.4 : Climb.Tuning.climbSpeed))
        case .clear:
            guard let height = run.lastPassedHeight else {self.init(strength:0);return}
            // The nearer edge makes the louder swish. The two flanking
            // boughs can balance each other, even across the angular seam.
            var total:Float = 0, direction:Float = 0, nearest:Float = 0
            for b in run.boughs where b.height==height {
                let delta = Climb.wrap(b.angle-run.angle)
                let gap = max(0,abs(delta)-b.halfWidth-Climb.Tuning.bodyHalfWidth)*Course.radius
                let weight = 1/(1+powf(gap/0.115,2))
                total += weight
                direction += weight*copysign(1,delta)
                nearest = max(nearest,weight)
            }
            self.init(side:direction/max(total,0.001),strength:sqrt(nearest)*MixLevels.pace(run.speed))
        case .hind: self.init(moss:run.steps.map {growth($0.leftFoot.hold.angle,$0.leftFoot.hold.height)} ?? 0)
        case .finish: self.init()
        }
    }
}

// MARK: - Shared decisions

/// Chooses the buffer and level for each contact. The live conductor and the offline replay
/// both ask this, so they differ only in the seed.
struct ContactCues {
    enum Voice {
        case grips, scrapes, impacts, finds, moments
        /// Players taken in turn, each cutting off its own previous sound.
        var players: Int {
            switch self {
            case .grips: return 6
            case .scrapes: return 2
            case .impacts: return 3
            case .finds: return 4
            case .moments: return 3
            }
        }
    }

    struct Cue {
        let buffer: AVAudioPCMBuffer
        let volume: Float
        let voice: Voice
        /// Turns a sound rendered in the middle towards one ear, from -1 to 1.
        var side: Float = 0
        /// A limb that breaks takes with it whatever was dragging on it.
        var endsScrape = false
        var seconds: TimeInterval { Double(buffer.frameLength) / SoundBank.sampleRate }
    }

    /// Takes of one paw that must pass before any of them can be heard again.
    static let memory = 5

    private var random: Noise
    private var recent: [[Int]] = [[], []]
    private var lastGrip: TimeInterval = -1
    private var hindRight = false
    private var lastScrape: TimeInterval = -1
    private var lastImpact: TimeInterval = -1
    private var lastClear: TimeInterval = -1

    init(seed: UInt64) { random = Noise(seed: seed) }

    /// `now` only needs to increase. `speed` is the smoothed `MixLevels.speed`.
    /// `boosted` picks the quicker, brighter take of a step, and `wet` softens it. Nil when the contact follows its own kind too closely.
    mutating func cue(_ contact: Contact, _ surface: ContactSurface, at now: TimeInterval,
                      speed: Float, boosted: Bool = false, wet: Float = 0, from bank: SoundBank) -> Cue? {
        switch contact {
        case .left, .right:
            let gap = now - lastGrip
            // In a bound the second hand follows a tenth of a stride after the first.
            guard gap > 0.007 else { return nil }
            lastGrip = now
            let right = contact == .right
            var buffer = bank.grip(right: right, take: take(right ? 1 : 0), growth: growth(surface.moss),
                                   boosted: boosted)
            // Dry bark draws no extra number, so a dry climb chooses exactly as before.
            if wet > 0 {
                buffer = bank.damped(buffer, wet: wet, tick: random.index(SoundBank.wetTicks), right: right)
            }
            let density = gap < 0.12 ? Float(0.6 + 0.4 * gap / 0.12) : 1
            return Cue(buffer: buffer, volume: (0.20 + 0.08 * speed) * density * jitter(0.18), voice: .grips)
        case .hind:
            // Both feet at once push off with the weight of the body, softer than claws that catch.
            hindRight.toggle()
            var buffer = bank.grip(right: hindRight, take: take(hindRight ? 1 : 0), growth: growth(max(0.35, surface.moss)))
            if wet > 0 {
                buffer = bank.damped(buffer, wet: wet, tick: random.index(SoundBank.wetTicks), right: hindRight)
            }
            return Cue(buffer: buffer, volume: (0.13 + 0.05 * speed) * jitter(0.18), voice: .grips)
        case .scrape:
            guard now - lastScrape > 0.12 else { return nil }
            lastScrape = now
            let options = surface.side < -0.33 ? bank.scrapesLeft
                : surface.side > 0.33 ? bank.scrapesRight : bank.scrapesCentre
            var buffer = pick(options)
            if wet > 0 {buffer = bank.damped(buffer,wet:wet)}
            return Cue(buffer:buffer,volume:(0.17 + 0.29*surface.strength)*jitter(0.15),voice:.scrapes)
        case .collision:
            guard now - lastImpact > 0.3 else { return nil }
            lastImpact = now
            return Cue(buffer:directional(bank.collisions,side:surface.side),
                       volume:0.72*(0.25+0.75*surface.strength),voice:.impacts)
        case .clear:
            guard now - lastClear > 0.2 else { return nil }
            lastClear = now
            return Cue(buffer:directional(bank.clears,side:surface.side),
                       volume:0.24*surface.strength*jitter(0.15),voice:.impacts)
        case .finish:
            return Cue(buffer: bank.finish, volume: 0.42, voice: .impacts)
        }
    }

    private mutating func take(_ paw: Int) -> Int {
        var take = random.index(SoundBank.gripTakes)
        while recent[paw].contains(take) { take = random.index(SoundBank.gripTakes) }
        recent[paw].append(take)
        if recent[paw].count > Self.memory { recent[paw].removeFirst() }
        return take
    }

    /// Growth is patchy, so a value between two rendered levels lands on either in proportion.
    private mutating func growth(_ moss: Float) -> Int {
        let place = moss * Float(SoundBank.growthLevels.count - 1)
        let level = Int(place)
        return random.unit() < place - Float(level) ? level + 1 : level
    }

    private mutating func directional(_ options:[AVAudioPCMBuffer],side:Float) -> AVAudioPCMBuffer {
        let count = options.count/3
        let band = side < -0.22 ? 0 : side > 0.22 ? 2 : 1
        return options[band*count+random.index(count)]
    }

    private mutating func pick(_ options: [AVAudioPCMBuffer]) -> AVAudioPCMBuffer {
        options[random.index(options.count)]
    }

    private mutating func jitter(_ amount: Float) -> Float { 1 + amount * random.next() }
}

/// Chooses a take for each run cue, never the same one twice running.
struct RunCues {
    private var random: Noise
    private var last = [Int](repeating: -1, count: RunCue.all.count)

    init(seed: UInt64) { random = Noise(seed: seed) }

    mutating func cue(_ cue: RunCue, side: Float, from bank: SoundBank) -> ContactCues.Cue {
        let slot = cue.slot
        // Acorns share one memory: the step changes, the hand that taps should too.
        let memory = slot < RunCue.acornSteps ? 0 : slot
        var take = random.index(RunCue.takes)
        if take == last[memory] { take = (take + 1 + random.index(RunCue.takes - 1)) % RunCue.takes }
        last[memory] = take
        return ContactCues.Cue(buffer: bank.run(cue, take: take), volume: 1, voice: cue.voice,
                               side: side.isFinite ? min(max(side, -1), 1) : 0, endsScrape: cue == .breakLimb)
    }
}

extension Surroundings {
    /// The weather and the hour as they are drawn.
    init(_ pose: ViewPose) {self.init(rain:pose.sky.x,wet:pose.sky.y,night:pose.light.skylight.w)}
}

extension Ascent {
    /// What one tick of an endless run sounds like, apart from the contacts with the bark.
    func cues(_ news: [RunEvent]) -> [(cue: RunCue, side: Float)] {
        guard kind == .endless else {return []}
        func side(_ angle: Float) -> Float {max(-1,min(1,Climb.wrap(angle-climb.angle)*2))}
        return news.compactMap { event in
            switch event {
            case .took(let find):
                switch find.kind {
                case .acorn:
                    let step = climb.course.finds.filter {
                        $0.kind == .acorn && $0.trail == find.trail && taken.contains($0.id)}.count-1
                    return (.acorn(step:step),side(find.angle))
                case .heart: return (.heart,side(find.angle))
                case .speed: return (.speed,side(find.angle))
                case .fireball: return (.charge,side(find.angle))
                }
            case .trail: return (.trail,0)
            case .hurt(let left): return left > 0 ? (.slip,climb.contactSide) : nil
            case .recovered: return (.recovered,0)
            case .broke(let limb): return (.breakLimb,side(climb.course.boughs[limb].angle))
            case .leapt: return (.leap,0)
            case .landed: return (.land,0)
            case .ended: return (.ended,0)
            case .contact, .boost: return nil
            }
        }
    }
}

/// A soft wash at the ears as we pass the side of a bough. Distances
/// are on the unrolled trunk. The centre of a straight-on hit sounds
/// in front. Neighbouring limbs contribute continuously across the seam.
struct Passage: Sendable, Equatable {
    let pace, proximity, side: Float
    private(set) var rustle:Float = 0
    /// How fast the endless run feels, 0 on the practice oak. See `Climb.rush`.
    private(set) var rush:Float = 0
    static let still = Passage(pace:0, proximity:0, side:0)

    private init(pace:Float, proximity:Float, side:Float) {
        self.pace = pace
        self.proximity = proximity
        self.side = side
    }

    init(_ run:Climb, forestTime:Float? = nil) {
        self.init(speed:run.speed, height:run.height, angle:run.angle, limbs:run.boughs)
        rustle = OakBreeze.rustle(time:forestTime ?? run.elapsed,height:run.height,angle:run.angle)
        rush = run.rush
    }

    init(speed:Float, height:Float, angle:Float, limbs:[Limb]) {
        let pace = MixLevels.pace(speed)
        guard pace>0, angle.isFinite, height.isFinite else {self = .still;return}
        var total:Float = 0, direction:Float = 0, open:Float = 1
        for limb in limbs where abs(limb.height-height)<0.58 {
            let y = limb.height-height
            let x = Climb.wrap(limb.angle-angle)*Course.radius
            let clearance = max(0,abs(x)-limb.halfWidth*Course.radius)
            let u = clearance/0.29, v = y/0.58
            let reach = max(0,1-u*u-v*v)
            let weight = reach*reach
            open *= 1-weight
            total += weight
            direction += weight*x/sqrt(x*x+y*y+0.0016)
        }
        let near = 1-open
        self.init(pace:pace,proximity:near,side:near*direction/max(0.0001,total))
    }
}

/// The weather and the hour as the game tells them. Out of range values are clamped, and ones
/// that are not finite count as 0.
struct Surroundings: Equatable, Sendable {
    var rain, wet, night: Float

    init(rain: Float = 0, wet: Float = 0, night: Float = 0) {
        func unit(_ value: Float) -> Float { value.isFinite ? min(max(value, 0), 1) : 0 }
        self.rain = unit(rain)
        self.wet = unit(wet)
        self.night = unit(night)
    }
}

/// Bus levels, advanced once every `tick` by the live conductor and by the offline replay.
struct MixLevels {
    static let tick: TimeInterval = 1.0 / 50.0
    /// How long a collision holds the ambience down.
    static let duck: TimeInterval = 0.8
    /// Automatic climbing speed, in metres per second, at which the air rush is full.
    private static let fullSpeed: Float = 1.5

    var ambience: Float = 0
    var contacts: Float = 0
    /// Climbing speed, from 0 to 1.
    var speed: Float = 0
    private(set) var proximity: Float = 0
    private var direction: Float = 0

    private var rustle:Float = 0
    /// The wind of the run itself, beyond the pace of the old climb.
    private var rush:Float = 0
    /// Seconds to leave the wood behind in a leap, and for it to come back on landing.
    private static let takeOff: Float = 0.3, landing: Float = 0.4
    private var aloft: Float = 0
    private var swell: Float = 0
    private var surge: Float = 0
    /// How far the mix has gone from bark to open air, eased at both ends.
    private var lift: Float { aloft * aloft * (3 - 2 * aloft) }
    /// Weather and hour, following what the frames say.
    private(set) var around = Surroundings()
    /// Birds fall silent at night, and most of them in rain.
    private var hush: Float { max(around.night, 0.7 * around.rain) }
    private var wood: Float { (0.50 - 0.12 * speed - 0.07 * rush + 0.045 * rustle) * (1 - lift) }
    var forest: Float { wood * (1 - hush) }
    /// The same wood without its birds, taking the forest's place so that no hole opens.
    var dusk: Float { wood * hush * (1 - 0.3 * around.night) }
    /// Rain drowns most of the small sounds of the night.
    var nightBed: Float { 0.24 * around.night * (1 - 0.6 * around.rain) * (1 - lift) }
    /// Drops close to the ears. They arrive first, and a few linger on straight after rain.
    var patter: Float { max(0.32 * Self.ease(around.rain / 0.3), 0.07 * dripping * around.wet) * (1 - lift) }
    /// Heavier rain is many more drops before it is louder ones.
    var downpour: Float { 0.52 * Self.ease((around.rain - 0.1) / 0.8) * (1 - lift) }
    var wash: Float { 0.45 * around.rain * around.rain * (1 - lift) }
    /// How far the rain has stopped, leaving the drips to be heard.
    private var dripping: Float { 1 - Self.ease(around.rain / 0.3) }
    var drips: Float { 0.26 * min(1, 1.4 * around.wet) * dripping * (1 - lift) }
    private static func ease(_ x: Float) -> Float {
        let t = min(max(x, 0), 1)
        return t * t * (3 - 2 * t)
    }

    /// Every loop with its level in one ear, in the order the graph plays them.
    func beds(_ bank: SoundBank, _ weather: WeatherLoops, channel: Int) -> [(loop: AVAudioPCMBuffer, level: Float)] {
        var levels = gains
        levels[2] = airLevel(channel)
        return zip(bank.beds + weather.beds, levels).map { ($0, $1) }
    }
    /// One for each of `SoundBank.beds`, then one for each of `WeatherLoops.beds`.
    var gains: [Float] { [forest, lowAir, highAir, dusk, nightBed, patter, downpour, wash, drips] }
    var lowAir: Float {
        (0.05 + 0.30 * speed + 0.17 * rush + 0.066 * rustle) * (1 - lift) + (0.22 + 0.12 * swell) * lift
    }
    // Move only the high part of the air. Leave the broad canopy bed
    // and the lower wind in place so the whole wood never swings about.
    var highAir: Float {
        0.22 * speed * speed * (1+0.80*rush) * (1+0.55*proximity) * (1+0.21*rustle) * (1+0.45*surge) * (1 - lift)
            + (0.14 + 0.16 * swell) * lift
    }
    var balance: Float { 0.38 * direction * (1 - lift) }
    func airLevel(_ channel:Int) -> Float {
        // Stereo AVAudioPlayerNode.pan attenuates the far ear linearly.
        highAir * (1-max(0,channel==0 ? balance : -balance))
    }

    static func pace(_ metresPerSecond: Float) -> Float {
        metresPerSecond.isFinite ? min(max(metresPerSecond / fullSpeed, 0), 1) : 0
    }

    mutating func advance(_ dt: Float, running: Bool, ducked: Bool, contactsOpen: Bool, air: Passage,
                          flight: Float? = nil, boosted: Bool = false, surroundings: Surroundings = Surroundings()) {
        // Nothing can be heard yet, so a run that begins at night does not begin with birdsong.
        if ambience < 0.004 {
            around = surroundings
        } else {
            follow(&around.rain, surroundings.rain, dt, tau: 1)
            follow(&around.wet, surroundings.wet, dt, tau: 1)
            follow(&around.night, surroundings.night, dt, tau: 1.2)
        }
        // A straight run of fixed length, so that the bed is wholly back when it says.
        aloft = flight == nil ? max(0, aloft - dt / Self.landing) : min(1, aloft + dt / Self.takeOff)
        // The air is loudest half way across.
        let across = flight.map { $0.isFinite ? sin(.pi * min(max($0, 0), 1)) : 0 } ?? 0
        approach(&swell, across, dt, tau: 0.1)
        approach(&surge, boosted ? 1 : 0, dt, tau: 0.2)
        let bed: Float = running ? (ducked ? 0.45 : 1) : 0
        approach(&ambience, bed, dt, tau: bed > ambience ? 0.4 : 0.05)
        approach(&contacts, contactsOpen ? 1 : 0, dt, tau: 0.03)
        approach(&speed, air.pace, dt, tau: 0.15)
        approach(&proximity,air.proximity,dt,tau:0.045)
        approach(&direction,air.side,dt,tau:0.045)
        approach(&rustle,air.rustle,dt,tau:0.10)
        approach(&rush,air.rush.isFinite ? min(max(air.rush,0),1.4) : 0,dt,tau:0.15)
    }

    private func approach(_ value: inout Float, _ target: Float, _ dt: Float, tau: Float) {
        value += (target - value) * (1 - exp(-dt / tau))
    }

    /// As `approach`, but arrives, so that a clear day is exactly a clear day again.
    private func follow(_ value: inout Float, _ target: Float, _ dt: Float, tau: Float) {
        approach(&value, target, dt, tau: tau)
        if abs(target - value) < 0.0005 { value = target }
    }
}

// MARK: - Playback control

/// Sole owner of the audio session, engine and mix. Apart from `init` and `move`,
/// everything here runs on `queue`, which is what makes the unchecked conformance sound.
private final class Conductor: @unchecked Sendable {
    private enum State { case stopped, running, pausing, paused, stopping }
    private typealias Action = @Sendable (Conductor) -> Void

    /// Launches tried before waiting for `start()` or a system event. About half a minute.
    private static let maxAttempts = 8

    let queue = DispatchQueue(label: "WoodlandAudio", qos: .userInitiated, autoreleaseFrequency: .workItem)

    private var state = State.stopped
    private var bank: SoundBank?
    /// Follows the bank a moment later, so that the climb is not kept waiting for it.
    private var weather: WeatherLoops?
    private var graph: AudioGraph?
    private var needsRebuild = false
    private var interrupted = false
    private var activating = false
    private var attempts = 0
    private var nextAttempt: TimeInterval = 0
    private var retryDelay: TimeInterval = 0.5
    private var settledAt: TimeInterval = 0

    private var timer: DispatchSourceTimer?
    private var lastTick: TimeInterval = 0
    private var observers: [NSObjectProtocol] = []

    /// What the frames last said about the air.
    private struct Sky: Sendable {
        var passage = Passage.still
        var flight: Float?
        var boost = false
        var surroundings = Surroundings()
    }
    /// Set every frame and read once a tick, so frames never pile up work on the queue.
    private let sky = OSAllocatedUnfairLock(initialState: Sky())
    private var levels = MixLevels()
    private var duckUntil: TimeInterval = 0
    private var tailUntil: TimeInterval = 0

    private var cues = ContactCues(seed: UInt64.random(in: 1 ... UInt64.max))
    private var runCues = RunCues(seed: UInt64.random(in: 1 ... UInt64.max))
    /// The run has ended, so the next start is a new one.
    private var over = false

    init() {
        observeSystem()
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let loaded = SoundBank.load()
            guard let self else { return }
            self.queue.async {
                self.bank = loaded
                self.resume()
            }
            guard let weather = loaded?.makeWeather() else { return }
            self.queue.async {
                self.weather = weather
                // A graph that cannot take it now is built again when the climb resumes.
                if let graph = self.graph, !graph.add(weather) { self.needsRebuild = true }
            }
        }
    }

    func shutDown() {
        state = .stopped
        stopTimer()
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        retireGraph()
    }

    // MARK: Control

    func start() {
        // Nothing from a run that has ended or been left belongs to the next one.
        // A pause keeps its sounds, because the same run carries on.
        if over || state == .stopping || state == .stopped { hush() }
        over = false
        interrupted = false
        state = .running
        levels.contacts = 1
        tailUntil = 0
        resetRetries()
        resume()
    }

    private func hush() {
        levels.contacts = 0
        graph?.setLevels(levels)
        graph?.hush()
    }

    /// Called from the main thread, like the two below. Only a few values are copied under the lock.
    func move(_ air:Passage) { sky.withLock { $0.passage = air } }
    func flight(_ progress:Float?) { sky.withLock { $0.flight = progress } }
    func boost(_ on:Bool) { sky.withLock { $0.boost = on } }
    func surroundings(_ around:Surroundings) { sky.withLock { $0.surroundings = around } }

    func pause() {
        guard state == .running else { return }
        state = .pausing
        startTimer()
    }

    func stop() {
        guard state != .stopped else { return }
        state = .stopping
        startTimer()
    }

    /// `now` is when the contact happened, so spacing is right even if the queue was busy.
    func play(_ contact: Contact, _ surface: ContactSurface, at now: TimeInterval) {
        // A contact held up behind an engine launch is dropped, not heard late.
        guard ProcessInfo.processInfo.systemUptime - now < 0.1 else { return }
        // Impact and summit are often reported in the same frame as the pause.
        let ending = contact == .collision || contact == .finish
        guard state == .running || (state == .pausing && ending),
              let bank, let graph, graph.engine.isRunning else { return }

        let boosted = sky.withLock { $0.boost }
        guard let cue = cues.cue(contact, surface, at: now, speed: levels.speed, boosted: boosted,
                                 wet: levels.around.wet, from: bank) else { return }
        if contact == .collision { duckUntil = now + MixLevels.duck }
        if ending { tailUntil = now + cue.seconds }
        graph.play(cue)
    }

    func play(_ cue: RunCue, side: Float, at now: TimeInterval) {
        let ending = cue == .ended
        if ending {
            over = true
            boost(false)
        }
        // As for a contact: late is dropped, and the last sound may arrive with the pause.
        guard ProcessInfo.processInfo.systemUptime - now < 0.1,
              state == .running || (state == .pausing && ending),
              let bank, let graph, graph.engine.isRunning else { return }

        let made = runCues.cue(cue, side:side, from: bank)
        if cue == .breakLimb { duckUntil = now + MixLevels.duck }
        if ending { tailUntil = max(tailUntil, now + made.seconds) }
        graph.play(made)
    }

    // MARK: Engine lifetime

    private var canLaunch: Bool {
        state == .running && !interrupted && bank != nil && attempts < Self.maxAttempts
    }

    private func resume() {
        guard state == .running else { return }
        startTimer()
        launchIfNeeded()
    }

    private func resetRetries() {
        attempts = 0
        nextAttempt = 0
        retryDelay = 0.5
    }

    private func launchIfNeeded() {
        guard canLaunch, !activating else { return }
        if let graph, !needsRebuild {
            if graph.engine.isRunning || graph.run() { return }
        }
        retireGraph()
        attempts += 1
        nextAttempt = ProcessInfo.processInfo.systemUptime + retryDelay
        retryDelay = min(retryDelay * 2, 8)
        activating = true
        activateSession { [weak self] in self?.finishLaunch(activated: $0) }
    }

    /// The game may have paused, stopped or been interrupted while the session activated.
    private func finishLaunch(activated: Bool) {
        activating = false
        // A fresh engine may follow a retry or an audio-route change.
        // Let the wood carry on through the silence. Restarting every bed
        // at zero would repeat the same birdsong on each attempt.
        let clock = UInt64(ProcessInfo.processInfo.systemUptime * SoundBank.sampleRate)
        guard activated, state == .running, !interrupted,
              let bank, let fresh = AudioGraph(bank:bank,weather:weather,ambientFrame:clock) else { return }
        levels.ambience = 0
        fresh.setLevels(levels)
        graph = fresh
        guard fresh.run() else {
            retireGraph()
            return
        }
        needsRebuild = false
        settledAt = ProcessInfo.processInfo.systemUptime + 2
        // The timer may have stopped if this was the last attempt allowed.
        startTimer()
    }

    /// Stops the engine now but releases it later. A configuration notification in flight can
    /// hold the last reference, and freeing the engine on its own notifying thread can deadlock.
    private func retireGraph() {
        guard let old = graph else { return }
        graph = nil
        old.shutDown()
        queue.asyncAfter(deadline: .now() + 1) { withExtendedLifetime(old) {} }
    }

    /// Always completes on `queue`.
    private func activateSession(_ completion: @escaping @Sendable (Bool) -> Void) {
        #if os(macOS)
        completion(true)
        #else
        // Ambient obeys the silent switch and mixes with the player's own music.
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.ambient, mode: .default)
            if #available(iOS 27.0, tvOS 27.0, *) {
                session.activate(options: []) { [queue] activated, _ in
                    queue.async { completion(activated) }
                }
            } else {
                try session.setActive(true)
                completion(true)
            }
        } catch {
            completion(false)
        }
        #endif
    }

    /// Handlers run on whichever thread posts, so each only reads the note and hops to `queue`.
    private func observeSystem() {
        observe(.AVAudioEngineConfigurationChange) { note -> Action? in
            let changed = (note.object as AnyObject?).map(ObjectIdentifier.init)
            return { $0.configurationChanged(changed) }
        }
        #if !os(macOS)
        if #available(iOS 27.0, tvOS 27.0, *) {
            observe(AVAudioSession.didBecomeInactiveNotification) { note -> Action? in
                let context = note.userInfo?[AVAudioSession.deactivationContextKey]
                    as? AVAudioSession.DeactivationContext
                guard context?.source != .app else { return nil }
                return { $0.interruptionBegan() }
            }
            observe(AVAudioSession.resumptionRecommendationNotification) { note -> Action? in
                let context = note.userInfo?[AVAudioSession.resumptionContextKey]
                    as? AVAudioSession.ResumptionContext
                guard context?.recommendation == .shouldResume else { return nil }
                return { $0.interruptionEnded() }
            }
        } else {
            observe(AVAudioSession.interruptionNotification) { note -> Action? in
                let type = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
                if type == AVAudioSession.InterruptionType.began.rawValue { return { $0.interruptionBegan() } }
                let options = note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
                guard AVAudioSession.InterruptionOptions(rawValue: options).contains(.shouldResume) else { return nil }
                return { $0.interruptionEnded() }
            }
        }
        observe(AVAudioSession.mediaServicesWereResetNotification) { _ -> Action? in
            return { conductor in
                conductor.needsRebuild = true
                conductor.resetRetries()
                conductor.resume()
            }
        }
        #endif
    }

    private func observe(_ name: Notification.Name,
                         _ read: @escaping @Sendable (Notification) -> Action?) {
        observers.append(NotificationCenter.default.addObserver(forName: name, object: nil,
                                                                queue: nil) { [weak self, queue] note in
            guard let action = read(note) else { return }
            queue.async { [weak self] in self.map(action) }
        })
    }

    private func interruptionBegan() {
        interrupted = true
        needsRebuild = true
    }

    /// Only resumes a climb that is still running; a paused game waits for `start()`.
    private func interruptionEnded() {
        guard interrupted else { return }
        interrupted = false
        resetRetries()
        resume()
    }

    private func configurationChanged(_ changed: ObjectIdentifier?) {
        // The engine stops itself for a real change. One still running needs no rebuild.
        guard let graph, changed == ObjectIdentifier(graph.engine), !graph.engine.isRunning else { return }
        engineStopped()
    }

    private func engineStopped() {
        guard !needsRebuild else { return }
        needsRebuild = true
        // Route changes arrive in bursts, so let the hardware settle first.
        nextAttempt = max(nextAttempt, ProcessInfo.processInfo.systemUptime + 0.25)
    }

    // MARK: Mixing

    private func startTimer() {
        guard timer == nil else { return }
        lastTick = ProcessInfo.processInfo.systemUptime
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now() + MixLevels.tick, repeating: MixLevels.tick, leeway: .milliseconds(2))
        timer.setEventHandler { [weak self] in self?.update() }
        timer.activate()
        self.timer = timer
    }

    private func stopTimer() {
        timer?.cancel()
        timer = nil
    }

    private func update() {
        let now = ProcessInfo.processInfo.systemUptime
        let dt = Float(min(max(now - lastTick, 0), 0.1))
        lastTick = now

        if state == .running {
            if needsRebuild || graph?.engine.isRunning != true {
                // Nothing to do until `start()` or a system event, so do not keep ticking.
                guard canLaunch else { return stopTimer() }
                if graph != nil { engineStopped() }
                if now >= nextAttempt { launchIfNeeded() }
            } else if attempts > 0, now >= settledAt {
                resetRetries()
            }
        }

        let running = state == .running
        let holdingTail = !running && now < tailUntil
        let air = sky.withLock { $0 }
        levels.advance(dt, running: running, ducked: now < duckUntil,
                       contactsOpen: running || holdingTail, air: air.passage,
                       flight: air.flight, boosted: air.boost, surroundings: air.surroundings)
        graph?.setLevels(levels)

        guard !running else { return }
        let audible = graph?.engine.isRunning == true && (levels.ambience > 0.004 || levels.contacts > 0.004)
        guard !audible else { return }
        if state == .pausing {
            graph?.engine.pause()
            state = .paused
        } else if state == .stopping {
            retireGraph()
            state = .stopped
        }
        stopTimer()
    }
}

// MARK: - Playback graph

/// Fixed set of players feeding two buses. Rebuilt whole when the output route changes.
/// Built, used and released only on the conductor's queue.
final class AudioGraph: @unchecked Sendable {
    /// Round-robin players that stay started, so a contact only has to schedule a buffer.
    final class Voices {
        let players: [AVAudioPlayerNode]
        private var next = 0
        init(_ count: Int) { players = (0 ..< count).map { _ in AVAudioPlayerNode() } }

        func play(_ buffer: AVAudioPCMBuffer, volume: Float, side: Float = 0) {
            let player = players[next]
            next = (next + 1) % players.count
            // A gain change on a reused player may ramp in after the
            // claws strike. Apply it to this sound on the mixing queue,
            // before scheduling. Never write into a buffer still playing.
            let n = buffer.frameLength
            guard let copy = AVAudioPCMBuffer(pcmFormat:buffer.format,frameCapacity:n),
                  let source = buffer.floatChannelData, let dest = copy.floatChannelData else {return}
            copy.frameLength = n
            for ch in 0..<Int(buffer.format.channelCount) {
                let x = source[ch], y = dest[ch]
                // The far ear is turned down, never the near one up.
                let gain = volume * (1 - 0.6 * max(0, ch == 0 ? side : -side))
                for i in 0..<Int(n) {y[i] = x[i]*gain}
            }
            player.scheduleBuffer(copy,at:nil,options:.interrupts,completionHandler:nil)
        }

        /// Cuts off whatever is sounding, by putting a moment of silence in its place.
        func hush(_ format: AVAudioFormat) {
            guard let silence = AVAudioPCMBuffer(pcmFormat:format,frameCapacity:64),
                  let data = silence.floatChannelData else {return}
            silence.frameLength = 64
            for ch in 0..<Int(format.channelCount) {data[ch].update(repeating:0,count:64)}
            for player in players {player.scheduleBuffer(silence,at:nil,options:.interrupts,completionHandler:nil)}
        }
    }

    let engine = AVAudioEngine()
    private let grips = Voices(ContactCues.Voice.grips.players)
    private let scrapes = Voices(ContactCues.Voice.scrapes.players)
    private let impacts = Voices(ContactCues.Voice.impacts.players)
    private let finds = Voices(ContactCues.Voice.finds.players)
    private let moments = Voices(ContactCues.Voice.moments.players)
    private let format: AVAudioFormat
    /// The forest and the two airs, then one player for each of `WeatherLoops.beds`.
    private let beds: [AVAudioPlayerNode]
    private let ambientFrame: UInt64
    /// Weather players are left stopped until they have something to play.
    private var waiting: [AVAudioPlayerNode]
    private let ambienceBus = AVAudioMixerNode()
    private let contactBus = AVAudioMixerNode()
    private let players: [AVAudioPlayerNode]

    /// Point into the read-only PCM sample planes. The descriptor and
    /// its source outlive the view, even after the engine retires.
    private final class SliceStorage: @unchecked Sendable {
        let source:AVAudioPCMBuffer
        let list:UnsafeMutableAudioBufferListPointer

        init(_ source:AVAudioPCMBuffer, at first:Int) {
            self.source = source
            let count = Int(source.format.channelCount)
            list = AudioBufferList.allocate(maximumBuffers:count)
            let bytes = (Int(source.frameLength)-first)*MemoryLayout<Float>.stride
            let data = source.floatChannelData!
            for channel in 0..<count {
                list[channel] = AudioBuffer(mNumberChannels:1,mDataByteSize:UInt32(bytes),
                                             mData:UnsafeMutableRawPointer(data[channel]+first))
            }
        }

        deinit {list.unsafeMutablePointer.deallocate()}
    }

    static func remainder(of loop:AVAudioPCMBuffer, at frame:UInt64) -> AVAudioPCMBuffer? {
        guard loop.frameLength>0, !loop.format.isInterleaved, loop.stride==1,
              loop.floatChannelData != nil else {return nil}
        let first = Int(frame % UInt64(loop.frameLength))
        guard first>0 else {return nil}
        let storage = SliceStorage(loop,at:first)
        let tail = AVAudioPCMBuffer(pcmFormat:loop.format,bufferListNoCopy:storage.list.unsafePointer) {
            [storage] _ in withExtendedLifetime(storage) {}
        }
        tail?.frameLength = loop.frameLength-AVAudioFrameCount(first)
        return tail
    }

    init?(bank: SoundBank, weather: WeatherLoops? = nil, ambientFrame:UInt64 = 0) {
        beds = (0 ..< 9).map { _ in AVAudioPlayerNode() }
        // Weather and night are silent until the first levels say otherwise.
        for bed in beds.dropFirst(bank.beds.count) {bed.volume = 0}
        waiting = Array(beds.dropFirst(bank.beds.count))
        self.ambientFrame = ambientFrame
        players = beds + grips.players + scrapes.players + impacts.players
            + finds.players + moments.players
        format = bank.format

        #if !AUDIO_PROOF
        // With no output device this format is empty, and connecting would raise an exception.
        let output = engine.outputNode.outputFormat(forBus: 0)
        guard output.sampleRate > 0, output.channelCount > 0 else { return nil }
        #endif

        do {
            for bus in [ambienceBus, contactBus] {
                engine.attach(bus)
                try connect(bus, to: engine.mainMixerNode, format: bank.format)
            }
            for (index, player) in players.enumerated() {
                engine.attach(player)
                try connect(player, to: index < beds.count ? ambienceBus : contactBus, format: bank.format)
            }
        } catch {
            return nil
        }
        for (player, loop) in zip(beds, bank.beds) {
            Self.schedule(loop, on: player, at: ambientFrame)
        }
        if let weather {
            for (player, loop) in zip(waiting, weather.beds) {Self.schedule(loop, on: player, at: ambientFrame)}
            waiting = []
        }
        #if AUDIO_PROOF
        do {
            try engine.enableManualRenderingMode(.offline,format:bank.format,maximumFrameCount:1024)
        } catch {return nil}
        #elseif PRESENTATION_TEST
        engine.mainMixerNode.outputVolume = 0
        #else
        let env = ProcessInfo.processInfo.environment
        if env["NUTTY_AUDIT_MUTE"] == "1" {
            engine.mainMixerNode.outputVolume = 0
        }
        #endif
        engine.prepare()
    }

    /// Queues the remainder once, then the full loop on the next sample. Each layer has its
    /// own period. Both channels agree.
    private static func schedule(_ loop: AVAudioPCMBuffer, on player: AVAudioPlayerNode, at frame: UInt64) {
        if let tail = remainder(of:loop,at:frame) {
            player.scheduleBuffer(tail,at:nil,options:[],completionHandler:nil)
        }
        player.scheduleBuffer(loop, at: nil, options: .loops, completionHandler: nil)
    }

    /// Brings the weather into a graph already playing, in step with the forest, which the dusk
    /// bed must match. False when the engine is not running to take it.
    func add(_ weather: WeatherLoops) -> Bool {
        guard !waiting.isEmpty else {return true}
        guard engine.isRunning else {return false}
        // A tenth of a second ahead, so that every player is ready by then.
        let lead: AVAudioFramePosition = 4_800
        var frame = ambientFrame, start: AVAudioTime?
        if let now = beds[0].lastRenderTime, now.isSampleTimeValid, let played = beds[0].playerTime(forNodeTime: now) {
            frame += UInt64(max(0, played.sampleTime + lead))
            start = AVAudioTime(sampleTime: now.sampleTime + lead, atRate: now.sampleRate)
        }
        do {
            for (player, loop) in zip(waiting, weather.beds) {
                Self.schedule(loop, on: player, at: frame)
                if #available(iOS 27.0, macOS 27.0, tvOS 27.0, *) {
                    try player.playAudio(at: start)
                } else {
                    player.play(at: start)
                }
            }
        } catch {
            return false
        }
        waiting = []
        return true
    }

    /// Before the 27 systems a bad connection raises an exception that Swift cannot catch.
    private func connect(_ node: AVAudioNode, to mixer: AVAudioMixerNode, format: AVAudioFormat) throws {
        if #available(iOS 27.0, macOS 27.0, tvOS 27.0, *) {
            try engine.connectNode(node, to: mixer, format: format)
        } else {
            engine.connect(node, to: mixer, format: format)
        }
    }

    /// Starts or resumes the engine. The older play() raises if the engine is not running.
    func run() -> Bool {
        #if AUDIO_PROOF
        guard engine.isInManualRenderingMode else {return false}
        #endif
        do {
            try engine.start()
            for player in players where !player.isPlaying && !waiting.contains(player) {
                guard engine.isRunning else { return false }
                if #available(iOS 27.0, macOS 27.0, tvOS 27.0, *) {
                    try player.playAudio()
                } else {
                    player.play()
                }
            }
        } catch {
            return false
        }
        return engine.isRunning
    }

    func play(_ cue: ContactCues.Cue) {
        if cue.endsScrape {scrapes.hush(format)}
        switch cue.voice {
        case .grips: grips.play(cue.buffer, volume: cue.volume)
        case .scrapes: scrapes.play(cue.buffer, volume: cue.volume)
        case .impacts: impacts.play(cue.buffer, volume: cue.volume)
        case .finds: finds.play(cue.buffer, volume: cue.volume, side: cue.side)
        case .moments: moments.play(cue.buffer, volume: cue.volume, side: cue.side)
        }
    }

    /// Silences the run cues. Contacts are too short to need it.
    func hush() {
        finds.hush(format)
        moments.hush(format)
    }

    func setLevels(_ levels: MixLevels) {
        ambienceBus.outputVolume = levels.ambience
        contactBus.outputVolume = levels.contacts
        for (player, gain) in zip(beds, levels.gains) {player.volume = gain}
        beds[2].pan = levels.balance
    }

    func shutDown() { engine.stop() }
}

// MARK: - Sound bank

/// Every buffer the game can play. Never modified after loading.
final class SoundBank: @unchecked Sendable {
    static let sampleRate: Double = 48_000
    /// Different gestures for each paw, none of them shared or mirrored.
    static let gripTakes = 10
    /// Moss or lichen cover at which every gesture is rendered.
    static let growthLevels: [Float] = [0, 0.5, 1]

    let format: AVAudioFormat
    let forest: AVAudioPCMBuffer
    let lowAir: AVAudioPCMBuffer
    let highAir: AVAudioPCMBuffer
    var beds: [AVAudioPCMBuffer] { [forest, lowAir, highAir] }
    /// Small sounds of water under a claw.
    static let wetTicks = 6
    private let ticks: [[Float]]
    /// Ordered by take, then by growth.
    private let gripsLeft: [AVAudioPCMBuffer]
    private let gripsRight: [AVAudioPCMBuffer]
    /// The same steps, quicker and brighter, for a boost.
    private let quickLeft: [AVAudioPCMBuffer]
    private let quickRight: [AVAudioPCMBuffer]
    /// Ordered by `RunCue.slot`, then by take.
    private let runTakes: [AVAudioPCMBuffer]
    let scrapesLeft: [AVAudioPCMBuffer]
    let scrapesCentre: [AVAudioPCMBuffer]
    let scrapesRight: [AVAudioPCMBuffer]
    let collisions: [AVAudioPCMBuffer]
    let clears: [AVAudioPCMBuffer]
    let finish: AVAudioPCMBuffer

    static func load(_ bundle: Bundle = .main) -> SoundBank? {
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2) else { return nil }
        return SoundBank(format, bundle)
    }

    /// The loops of rain and night. Made apart from the bank, a tenth of a second or so of work
    /// that nothing at the start of a climb should wait for.
    func makeWeather() -> WeatherLoops? { WeatherLoops(self) }

    func grip(right: Bool, take: Int, growth: Int, boosted: Bool = false) -> AVAudioPCMBuffer {
        let steps = boosted ? (right ? quickRight : quickLeft) : (right ? gripsRight : gripsLeft)
        return steps[take * Self.growthLevels.count + growth]
    }

    func run(_ cue: RunCue, take: Int) -> AVAudioPCMBuffer { runTakes[cue.slot * RunCue.takes + take] }

    /// A contact on wet bark: duller and a little softer, and for a paw the tick of water. Made
    /// afresh each time, since the amount is continuous. The buffer itself when it is dry.
    func damped(_ dry: AVAudioPCMBuffer, wet: Float, tick: Int? = nil, right: Bool = false) -> AVAudioPCMBuffer {
        let amount = wet.isFinite ? min(max(wet, 0), 1) : 0
        let n = Int(dry.frameLength)
        guard amount > 0, let copy = AVAudioPCMBuffer(pcmFormat: dry.format, frameCapacity: dry.frameLength),
              let source = dry.floatChannelData, let dest = copy.floatChannelData else { return dry }
        copy.frameLength = dry.frameLength
        var top: Float = 0
        for ch in 0 ..< 2 {
            var shade = LowPass(2_200)
            for i in 0 ..< n {
                let x = source[ch][i]
                top = max(top, abs(x))
                dest[ch][i] = (x + 0.8 * amount * (shade.process(x) - x)) * (1 - 0.18 * amount)
            }
            // The filter may still hold a little where the clip stops.
            for i in 0 ..< min(96, n) { dest[ch][n - 1 - i] *= Float(i) / 96 }
        }
        if let tick {
            let water = ticks[tick], first = 144
            // Under the near ear, and in proportion to the step so that a light one stays light.
            for ch in 0 ..< 2 {
                let gain = 0.16 * amount * top * (ch == (right ? 1 : 0) ? 1 : 0.45)
                for i in 0 ..< max(0, min(water.count, n - first)) { dest[ch][first + i] += water[i] * gain }
            }
        }
        return copy
    }

    private init?(_ format: AVAudioFormat, _ bundle: Bundle) {
        func buffer(_ clip: Clip) -> AVAudioPCMBuffer? { clip.buffer(format) }
        func buffers(_ clips: [Clip]) -> [AVAudioPCMBuffer]? {
            let made = clips.compactMap(buffer)
            return made.count == clips.count && !made.isEmpty ? made : nil
        }

        let bed = Clip.bundled("forest", in: bundle, limit: 90, loop: true) ?? Synth.forest()
        let wood = (1 ... 4).map { number in
            (Clip.bundled("grip\(number)", in: bundle, limit: 0.35) ?? Synth.grip(number)).levelled(peak: 0.9).strongest
        }
        let friction = Clip.bundled("friction", in: bundle, limit: 1.2) ?? Synth.scrape()
        let split = Clip.bundled("crack",in:bundle,limit:3)
        // The run's sounds are made alongside the rest, so that loading takes little longer.
        let rendering = DispatchGroup()
        let rendered = OSAllocatedUnfairLock(initialState:
            [Clip?](repeating: nil, count: RunCue.all.count * RunCue.takes))
        let drag = friction.highPassed(350).strongest, snap = split?.strongest
        for cue in RunCue.all {
            for take in 0 ..< RunCue.takes {
                DispatchQueue.global(qos: .userInitiated).async(group: rendering) {
                    let clip = Synth.cue(cue, take: take, wood: wood, friction: drag, crack: snap)
                    rendered.withLock { $0[cue.slot * RunCue.takes + take] = clip }
                }
            }
        }
        let crack = Synth.collision(split)
        // Choose pitch independently of direction. Bake the far ear once,
        // so the real-time graph and offline film play identical samples.
        func spatial(_ sounds:[Clip],far:Float) -> [Clip] {
            let centre = sounds.map { value -> Clip in
                let mono = zip(value.left,value.right).map {($0+$1)*0.5}
                return Clip(left:mono,right:mono).levelled(peak:0.90)
            }
            return centre.map {$0.heard(right:false,far:far)} + centre
                 + centre.map {$0.heard(right:true,far:far)}
        }
        let blows = spatial([0.973,1.039].map {crack.resampled($0)},far:0.68)
        let swishes = spatial((1...2).map {Synth.leaves($0,seconds:0.55)},far:0.59)

        /// One gain for all growth levels of a take, so moss softens it, and one strength for
        /// each take, so that a light step is also a different sound. A take and its boosted
        /// form are rendered together, away from the rest.
        func paws(right: Bool) -> (plain: [Clip], quick: [Clip]) {
            let made = OSAllocatedUnfairLock(initialState:
                [(plain: [Clip], quick: [Clip])?](repeating: nil, count: Self.gripTakes))
            DispatchQueue.concurrentPerform(iterations: Self.gripTakes) { take in
                let seed = UInt64(3_000 + take * 2 + (right ? 1 : 0))
                let place = Float(take) * 0.618 + (right ? 0.31 : 0)
                let strength = 0.52 + 0.38 * (place - place.rounded(.down))
                let clips = Self.growthLevels.map { Synth.paw(seed, moss: $0, wood: wood) }
                let gain = strength / max(clips[0].peak, 1e-6)
                let plain = clips.map { $0.scaled(gain).heard(right: right) }
                let quick = plain.map { $0.quickened() }
                made.withLock { $0[take] = (plain, quick) }
            }
            let takes = made.withLock { $0 }.compactMap { $0 }
            return (takes.flatMap { $0.plain }, takes.flatMap { $0.quick })
        }
        let stepsLeft = paws(right: false), stepsRight = paws(right: true)
        // The recording is nearly all rumble, which would otherwise set the level.
        let drags = [0.9, 1.0, 1.12].enumerated().map { number, rate in
            Synth.drag(number, over: friction.resampled(rate).highPassed(350).levelled(peak: 0.7)).levelled(peak: 0.9)
        }

        rendering.wait()

        guard let quickLeft = buffers(stepsLeft.quick), let quickRight = buffers(stepsRight.quick),
              let runTakes = buffers(rendered.withLock { $0 }.compactMap { $0 }),
              runTakes.count == RunCue.all.count * RunCue.takes,
              let forest = buffer(bed.levelled(rms: 0.1)),
              let lowAir = buffer(Synth.air(low: true).levelled(rms: 0.1)),
              let highAir = buffer(Synth.air(low: false).levelled(rms: 0.1)),
              let gripsLeft = buffers(stepsLeft.plain),
              let gripsRight = buffers(stepsRight.plain),
              let scrapesLeft = buffers(drags.map { $0.heard(right: false, far: 0.45) }),
              let scrapesCentre = buffers(drags),
              let scrapesRight = buffers(drags.map { $0.heard(right: true, far: 0.45) }),
              let collisions = buffers(blows),
              let clears = buffers(swishes),
              let finish = buffer(Synth.leaves(9, seconds: 2.4).levelled(peak: 0.9))
        else { return nil }

        self.format = format
        self.forest = forest
        self.lowAir = lowAir
        self.highAir = highAir
        ticks = (0 ..< Self.wetTicks).map(Synth.wetTick)
        self.gripsLeft = gripsLeft
        self.gripsRight = gripsRight
        self.quickLeft = quickLeft
        self.quickRight = quickRight
        self.runTakes = runTakes
        self.scrapesLeft = scrapesLeft
        self.scrapesCentre = scrapesCentre
        self.scrapesRight = scrapesRight
        self.collisions = collisions
        self.clears = clears
        self.finish = finish
    }
}

/// Every loop of the weather and the night. Never modified after loading.
final class WeatherLoops: @unchecked Sendable {
    /// The forest with its birds filtered away, sample for sample in step with it.
    let dusk: AVAudioPCMBuffer
    let night: AVAudioPCMBuffer
    /// Single drops near the ears, then the many of a heavy shower, the wash behind and the drips after.
    let patter: AVAudioPCMBuffer
    let downpour: AVAudioPCMBuffer
    let wash: AVAudioPCMBuffer
    let drips: AVAudioPCMBuffer
    var beds: [AVAudioPCMBuffer] { [dusk, night, patter, downpour, wash, drips] }

    fileprivate init?(_ bank: SoundBank) {
        guard let data = bank.forest.floatChannelData else { return nil }
        let count = Int(bank.forest.frameLength)
        let forest = Clip(left: Array(UnsafeBufferPointer(start: data[0], count: count)),
                          right: Array(UnsafeBufferPointer(start: data[1], count: count)))
        let makers: [@Sendable () -> Clip] = [
            { Synth.dusk(forest) }, { Synth.night() }, { Synth.patter() },
            { Synth.downpour() }, { Synth.wash() }, { Synth.drips() }]
        let made = OSAllocatedUnfairLock(initialState: [Clip?](repeating: nil, count: makers.count))
        DispatchQueue.concurrentPerform(iterations: makers.count) { place in
            let clip = makers[place]()
            made.withLock { $0[place] = clip }
        }
        let loops = made.withLock { $0 }.compactMap { $0?.buffer(bank.format) }
        guard loops.count == makers.count else { return nil }
        dusk = loops[0]
        night = loops[1]
        patter = loops[2]
        downpour = loops[3]
        wash = loops[4]
        drips = loops[5]
    }
}

// MARK: - Offline clips

/// Stereo samples at 48 kHz while they are being prepared.
private struct Clip {
    var left: [Float]
    var right: [Float]
    var count: Int { left.count }

    init(left: [Float], right: [Float]) {
        self.left = left
        self.right = right
    }

    init(seconds: Double) {
        let frames = Int(seconds * SoundBank.sampleRate)
        left = [Float](repeating: 0, count: frames)
        right = left
    }

    /// Nil when the file is absent, unreadable, silent or damaged, so a fallback is used.
    static func bundled(_ name: String, in bundle: Bundle, limit: Double, loop: Bool = false) -> Clip? {
        guard let url = bundle.url(forResource: name, withExtension: "wav"),
              let file = try? AVAudioFile(forReading: url) else { return nil }
        let rate = file.processingFormat.sampleRate
        guard rate >= 8_000, file.length > 64 else { return nil }
        let wanted = Int64((limit + (loop ? 1 : 0)) * rate)
        let frames = AVAudioFrameCount(min(file.length, wanted))
        guard let pcm = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: frames),
              (try? file.read(into: pcm, frameCount: frames)) != nil,
              pcm.frameLength > 64, let data = pcm.floatChannelData else { return nil }

        let count = Int(pcm.frameLength)
        let stereo = file.processingFormat.channelCount > 1
        var clip = Clip(left: Array(UnsafeBufferPointer(start: data[0], count: count)),
                        right: Array(UnsafeBufferPointer(start: data[stereo ? 1 : 0], count: count)))
        guard clip.left.allSatisfy(\.isFinite), clip.right.allSatisfy(\.isFinite), clip.peak > 0.001 else { return nil }

        let truncated = file.length > Int64(count)
        if !loop { clip = clip.trimmedOnset() }
        if rate != SoundBank.sampleRate { clip = clip.resampled(rate / SoundBank.sampleRate, loop: loop && !truncated) }
        if loop { return truncated ? clip.loopable(fade: Int(SoundBank.sampleRate)) : clip }
        clip.fadeEdges()
        return clip
    }

    var peak: Float {
        max(left.reduce(0) { max($0, abs($1)) }, right.reduce(0) { max($0, abs($1)) })
    }

    func scaled(_ gain: Float) -> Clip { Clip(left: left.map { $0 * gain }, right: right.map { $0 * gain }) }

    func levelled(peak target: Float) -> Clip { scaled(target / max(peak, 1e-6)) }

    /// Loudness match for beds, limited so that no sample can exceed 0.9.
    func levelled(rms target: Float) -> Clip {
        let energy = left.reduce(0.0) { $0 + Double($1 * $1) } + right.reduce(0.0) { $0 + Double($1 * $1) }
        let rms = Float((energy / Double(max(count * 2, 1))).squareRoot())
        return scaled(min(target / max(rms, 1e-6), 0.9 / max(peak, 1e-6)))
    }

    /// Removes leading silence so a paw sounds on the frame it lands.
    func trimmedOnset() -> Clip {
        let threshold = peak * 0.03
        let onset = (0 ..< count).first { max(abs(left[$0]), abs(right[$0])) > threshold } ?? 0
        let from = min(max(onset - 48, 0), max(count - 64, 0))
        return Clip(left: Array(left[from...]), right: Array(right[from...]))
    }

    mutating func fadeEdges(head: Int = 24, tail: Int = 960) {
        for i in 0 ..< min(head, count) {
            let gain = Float(i) / Float(head)
            left[i] *= gain
            right[i] *= gain
        }
        let length = min(tail, count / 3)
        for i in 0 ..< length {
            let gain = Float(i) / Float(length)
            left[count - 1 - i] *= gain
            right[count - 1 - i] *= gain
        }
    }

    /// Blends the surplus end into the beginning, leaving a loop `fade` samples shorter.
    func loopable(fade: Int) -> Clip {
        let length = count - fade
        guard fade > 0, length > fade else { return self }
        func blend(_ x: [Float]) -> [Float] {
            var out = Array(x[0 ..< length])
            for i in 0 ..< fade {
                let angle = Float(i) / Float(fade) * .pi / 2
                out[i] = x[i] * sin(angle) + x[length + i] * cos(angle)
            }
            return out
        }
        return Clip(left: blend(left), right: blend(right))
    }

    /// Cubic resampling. A rate above one is shorter and higher. Loops interpolate across the seam.
    func resampled(_ rate: Double, loop: Bool = false) -> Clip {
        guard rate != 1, rate > 0, count > 4 else { return self }
        let length = max(Int((Double(count) / rate).rounded()), 1)
        let step = Double(count) / Double(length)
        func convert(_ x: [Float]) -> [Float] {
            let n = x.count
            func at(_ i: Int) -> Float { loop ? x[(i + n) % n] : x[min(max(i, 0), n - 1)] }
            return (0 ..< length).map { frame in
                let position = Double(frame) * step
                let i = Int(position)
                let t = Float(position - Double(i))
                let a = at(i - 1), b = at(i), c = at(i + 1), d = at(i + 2)
                let slope = c - a
                let curve = 2 * a - 5 * b + 4 * c - d
                let bend = 3 * (b - c) + d - a
                return b + 0.5 * t * (slope + t * (curve + t * bend))
            }
        }
        return Clip(left: convert(left), right: convert(right))
    }

    /// One channel, since summing a spaced recording can cancel.
    var strongest: [Float] {
        let leftEnergy = left.reduce(0) { $0 + $1 * $1 }
        let rightEnergy = right.reduce(0) { $0 + $1 * $1 }
        return leftEnergy >= rightEnergy ? left : right
    }

    /// Third order, for lifting contact detail out of a recording's rumble.
    func highPassed(_ hertz: Float) -> Clip {
        func filter(_ x: [Float]) -> [Float] {
            var a = LowPass(hertz), b = LowPass(hertz), c = LowPass(hertz)
            return x.map { value in
                let once = value - a.process(value)
                let twice = once - b.process(once)
                return twice - c.process(twice)
            }
        }
        return Clip(left: filter(left), right: filter(right))
    }

    /// Reads the left channel as the near ear and the right, times `far`, as the far one,
    /// which also hears the sound duller and 0.19 ms late.
    func heard(right side: Bool, far gain: Float = 1) -> Clip {
        let delay = 9
        var near = [Float](repeating: 0, count: count + delay)
        var far = near
        var shade = LowPass(6_500)
        for i in 0 ..< count {
            near[i] = left[i]
            far[i + delay] = gain * shade.process(right[i])
        }
        return side ? Clip(left: far, right: near) : Clip(left: near, right: far)
    }

    /// A step a tenth shorter with more of its edge, no louder than before.
    func quickened() -> Clip {
        func edged(_ x: [Float]) -> [Float] {
            var body = LowPass(2_500)
            return x.map { $0 + 0.7 * ($0 - body.process($0)) }
        }
        var quick = resampled(1.1)
        let top = quick.peak
        quick = Clip(left: edged(quick.left), right: edged(quick.right))
        quick = quick.levelled(peak: top)
        quick.fadeEdges()
        return quick
    }

    func buffer(_ format: AVAudioFormat) -> AVAudioPCMBuffer? {
        guard count > 0, right.count == count, format.channelCount == 2,
              let pcm = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count)),
              let data = pcm.floatChannelData else { return nil }
        pcm.frameLength = AVAudioFrameCount(count)
        left.withUnsafeBufferPointer { data[0].update(from: $0.baseAddress!, count: count) }
        right.withUnsafeBufferPointer { data[1].update(from: $0.baseAddress!, count: count) }
        return pcm
    }
}

// MARK: - Synthesis

/// Small xorshift generator: quick, repeatable and allocation free.
private struct Noise {
    private var state: UInt64
    init(seed: UInt64) { state = (seed &* 0x9E37_79B9_7F4A_7C15) | 1 }

    private mutating func bits() -> UInt64 {
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return state
    }

    /// -1 ... 1
    mutating func next() -> Float { Float(bits() >> 40) / Float(1 << 23) - 1 }
    /// 0 ... 1
    mutating func unit() -> Float { Float(bits() >> 40) / Float(1 << 24) }
    mutating func range(_ low: Float, _ high: Float) -> Float { low + (high - low) * unit() }
    mutating func index(_ count: Int) -> Int { Int((bits() >> 33) % UInt64(max(count, 1))) }
}

private struct LowPass {
    private var k: Float
    private var y: Float = 0
    init(_ hertz: Float) { k = 1 - exp(-2 * .pi * hertz / Float(SoundBank.sampleRate)) }
    mutating func process(_ x: Float) -> Float {
        y += k * (x - y)
        return y
    }
    /// Moves the edge without losing what the filter holds.
    mutating func tune(_ hertz: Float) { k = 1 - exp(-2 * .pi * hertz / Float(SoundBank.sampleRate)) }
}

private struct Band {
    private var top: LowPass
    private var bottom: LowPass
    init(_ low: Float, _ high: Float) {
        top = LowPass(high)
        bottom = LowPass(low)
    }
    mutating func process(_ x: Float) -> Float {
        let y = top.process(x)
        return y - bottom.process(y)
    }
}

private enum Synth {
    private static let rate = Float(SoundBank.sampleRate)

    /// A damped wood resonance.
    private static func ring(_ clip: inout Clip, at start: Float, hertz: Float, decay: Float,
                             level: Float, pan: Float = 0, drop: Float = 0) {
        let first = Int(start * rate)
        let length = min(Int(decay * 7 * rate), clip.count - first)
        guard first >= 0, length > 0 else { return }
        var phase: Float = 0
        for i in 0 ..< length {
            let t = Float(i) / rate
            phase += 2 * .pi * hertz * (1 + drop * exp(-t / 0.02)) / rate
            if phase > 2 * .pi { phase -= 2 * .pi }
            let value = sin(phase) * level * min(t / 0.0004, 1) * exp(-t / decay)
            clip.left[first + i] += value * (1 - max(pan, 0))
            clip.right[first + i] += value * (1 + min(pan, 0))
        }
    }

    /// A short burst of filtered noise: a claw tick, fibre snap or falling crumb.
    private static func burst(_ clip: inout Clip, _ noise: inout Noise, at start: Float, decay: Float,
                              low: Float, high: Float, level: Float, pan: Float = 0) {
        let first = Int(start * rate)
        let length = min(Int(decay * 7 * rate), clip.count - first)
        guard first >= 0, length > 0 else { return }
        var band = Band(low, high)
        for i in 0 ..< length {
            let t = Float(i) / rate
            let value = band.process(noise.next()) * level * min(t / 0.0002, 1) * exp(-t / decay)
            clip.left[first + i] += value * (1 - max(pan, 0))
            clip.right[first + i] += value * (1 + min(pan, 0))
        }
    }

    /// The first few milliseconds of a recorded wood contact, played faster for a smaller body.
    private static func grain(_ clip: inout Clip, _ wood: [Float], at start: Float, pitch: Float, decay: Float,
                              low: Float, high: Float, level: Float, pan: Float) {
        let first = Int(start * rate)
        let length = min(Int(decay * 7 * rate), clip.count - first, Int(Float(wood.count - 2) / pitch))
        guard first >= 0, length > 0 else { return }
        var band = Band(low, high)
        for i in 0 ..< length {
            let place = Float(i) * pitch
            let j = Int(place)
            let sample = wood[j] + (wood[j + 1] - wood[j]) * (place - Float(j))
            let t = Float(i) / rate
            let value = band.process(sample) * level * min(t / 0.0002, 1) * exp(-t / decay)
            clip.left[first + i] += value * (1 - max(pan, 0))
            clip.right[first + i] += value * (1 + min(pan, 0))
        }
    }

    /// Four claws of a light forepaw catching one after another, a trace of the trunk answering,
    /// then the claws unhooking about 50 ms later, when `Climb.Gait` lifts the paw at full speed.
    /// Moss takes the edge off the claws and adds soft fibres. Left is the near ear, right the far.
    static func paw(_ seed: UInt64, moss: Float, wood: [[Float]]) -> Clip {
        // Drawn apart from the noise, so that every growth level keeps the same gesture.
        var gesture = Noise(seed: seed), noise = Noise(seed: seed + 9_001)
        var clip = Clip(seconds: 0.11)
        let edge = 1 - 0.8 * moss
        let lead = gesture.index(4)
        let trunk = gesture.range(230, 430)
        let answer = gesture.range(0.10, 0.18)
        ring(&clip, at: 0.0008, hertz: trunk, decay: gesture.range(0.006, 0.011), level: answer * (1 - 0.55 * moss), pan: -0.25)
        ring(&clip, at: 0.0008, hertz: trunk * gesture.range(1.7, 2.4), decay: 0.005, level: answer * 0.45 * edge, pan: -0.3)

        var at: Float = 0.0006
        for claw in 0 ..< 4 {
            let weight = claw == lead ? 1 : gesture.range(0.2, 0.65)
            let pan = gesture.range(-0.58, -0.34)
            grain(&clip, wood[gesture.index(wood.count)], at: at, pitch: gesture.range(1.2, 1.9),
                  decay: gesture.range(0.0022, 0.005), low: gesture.range(500, 1_100), high: 9_000 - 6_800 * moss,
                  level: weight * edge, pan: pan)
            burst(&clip, &noise, at: at, decay: gesture.range(0.0006, 0.0016), low: gesture.range(1_600, 3_000),
                  high: 9_500 - 6_500 * moss, level: weight * 0.55 * edge, pan: pan)
            ring(&clip, at: at, hertz: gesture.range(1_200, 3_300), decay: gesture.range(0.0012, 0.0035),
                 level: weight * 0.10 * edge, pan: pan)
            at += gesture.range(0.0012, 0.0085)
        }

        var off = gesture.range(0.044, 0.060)
        burst(&clip, &noise, at: off, decay: 0.005, low: 1_400, high: 5_000, level: 0.05 + 0.04 * moss, pan: -0.4)
        for _ in 0 ..< 2 + gesture.index(3) {
            burst(&clip, &noise, at: off, decay: gesture.range(0.0005, 0.0014), low: gesture.range(2_000, 3_600),
                  high: 9_500 - 6_000 * moss, level: gesture.range(0.12, 0.32) * edge, pan: gesture.range(-0.58, -0.34))
            off += gesture.range(0.002, 0.0075)
        }

        if moss > 0 {
            burst(&clip, &noise, at: 0.001, decay: 0.010, low: 250, high: 1_300, level: 0.36 * moss, pan: -0.35)
            for _ in 0 ..< 14 {
                let start = gesture.range(0.001, 0.055)
                burst(&clip, &noise, at: start, decay: gesture.range(0.002, 0.006),
                      low: gesture.range(600, 1_300), high: gesture.range(2_200, 4_000),
                      level: gesture.range(0.06, 0.24) * moss * (1 - 12 * start), pan: gesture.range(-0.6, -0.3))
            }
            var softL = LowPass(9_000 - 5_800 * moss), softR = softL
            for i in 0 ..< clip.count {
                clip.left[i] = softL.process(clip.left[i])
                clip.right[i] = softR.process(clip.right[i])
            }
        }
        clip.fadeEdges()
        return clip
    }

    /// A shoulder dragging past a limb: friction that sticks and slips, with a few fibres catching.
    static func drag(_ number: Int, over friction: Clip) -> Clip {
        var noise = Noise(seed: UInt64(640 + number))
        let source = friction.strongest
        var clip = Clip(left: source, right: source)
        var grip: Float = 0, target: Float = 1, hold = 0
        for i in 0 ..< clip.count {
            if hold == 0 {
                target = noise.range(0.15, 1)
                hold = Int(noise.range(0.004, 0.022) * rate)
            }
            hold -= 1
            grip += (target - grip) * 0.006
            clip.left[i] *= grip
            clip.right[i] *= grip
        }
        let length = Float(clip.count) / rate
        for _ in 0 ..< 8 {
            let start = noise.range(0.002, 0.7 * length)
            burst(&clip, &noise, at: start, decay: noise.range(0.0008, 0.003), low: noise.range(900, 2_200),
                  high: noise.range(4_500, 9_000), level: noise.range(0.12, 0.45) * (1 - start / length))
        }
        clip.fadeEdges()
        return clip
    }

    /// Stands in for a recorded wood contact.
    /// Several claws catching bark a few milliseconds apart, over a soft pad.
    static func grip(_ number: Int) -> Clip {
        var noise = Noise(seed: UInt64(100 + number * 37))
        var clip = Clip(seconds: 0.15)
        var at: Float = 0.0005
        for claw in 0 ..< 3 + number % 2 {
            let level: Float = claw == 0 ? 1 : noise.range(0.35, 0.8)
            burst(&clip, &noise, at: at, decay: noise.range(0.0012, 0.003),
                  low: noise.range(900, 1_700), high: noise.range(5_500, 10_000), level: level * 1.3)
            ring(&clip, at: at, hertz: noise.range(620, 980), decay: noise.range(0.006, 0.012), level: level * 0.24)
            ring(&clip, at: at, hertz: noise.range(1_500, 2_700), decay: noise.range(0.003, 0.006), level: level * 0.17)
            at += noise.range(0.003, 0.009)
        }
        ring(&clip, at: 0.001, hertz: noise.range(150, 215), decay: 0.016, level: 0.3, drop: 0.3)
        burst(&clip, &noise, at: at, decay: 0.016, low: 1_600, high: 6_000, level: 0.16)
        clip.fadeEdges()
        return clip
    }

    /// Fur and claws dragging: dense irregular grains, not a steady hiss.
    static func scrape() -> Clip {
        var noise = Noise(seed: 811)
        var clip = Clip(seconds: 0.5)
        var at: Float = 0.001
        while at < 0.42 {
            let shape = min(at / 0.03, 1) * exp(-at / 0.17)
            burst(&clip, &noise, at: at, decay: noise.range(0.001, 0.005),
                  low: noise.range(500, 1_800), high: noise.range(3_000, 7_500),
                  level: shape * noise.range(0.25, 1), pan: noise.range(-0.5, 0.5))
            at += noise.range(0.0012, 0.0055) * (1 + at * 2)
        }
        for _ in 0 ..< 5 {
            ring(&clip, at: noise.range(0, 0.2), hertz: noise.range(320, 900), decay: 0.012,
                 level: 0.14, pan: noise.range(-0.4, 0.4))
        }
        clip.fadeEdges()
        return clip
    }

    /// Body blow, limb resonance, splitting fibres, then crumbs of bark.
    static func collision(_ recording:Clip?) -> Clip {
        var noise = Noise(seed: 4_057)
        var clip = Clip(seconds: 0.68)
        ring(&clip, at: 0.001, hertz: 74, decay: 0.09, level: 0.8, drop: 0.9)
        burst(&clip, &noise, at: 0.0005, decay: 0.006, low: 300, high: 9_000, level: 1.6)
        for (hertz, decay, level) in [(176, 0.075, 0.42), (311, 0.052, 0.34), (523, 0.036, 0.27),
                                      (874, 0.024, 0.2), (1_430, 0.014, 0.15)] as [(Float, Float, Float)] {
            ring(&clip, at: 0.001, hertz: hertz, decay: decay, level: level, pan: noise.range(-0.25, 0.25))
        }
        var at: Float = 0.012
        for _ in 0 ..< 13 {
            let level = exp(-at / 0.13)
            let pan = noise.range(-0.6, 0.6)
            burst(&clip, &noise, at: at, decay: noise.range(0.001, 0.005), low: 800, high: 9_500,
                  level: level * noise.range(0.5, 1.3), pan: pan)
            ring(&clip, at: at, hertz: noise.range(700, 2_400), decay: 0.006, level: level * 0.2, pan: pan)
            at += noise.range(0.007, 0.034)
        }
        for _ in 0 ..< 16 {
            let start = noise.range(0.18, 0.65)
            burst(&clip, &noise, at: start, decay: 0.002, low: 1_800, high: 7_000,
                  level: 0.14 * exp(-(start - 0.18) / 0.18), pan: noise.range(-0.9, 0.9))
        }
        if let recording {
            // The recorded split dominates. A small padded body hit starts
            // just before it and the short wood resonance outlives it.
            clip = clip.levelled(peak:0.19)
            let wood = recording.levelled(peak:0.86)
            let delay = Int(0.003*rate)
            for i in 0..<min(wood.count,clip.count-delay) {
                clip.left[delay+i] += wood.left[i]
                clip.right[delay+i] += wood.right[i]
            }
        }
        clip.fadeEdges()
        return clip
    }

    // MARK: Run cues

    /// A short hollow or solid body of wood or shell, set ringing by a recorded contact.
    private static func knock(_ clip: inout Clip, _ wood: [Float], at start: Float, pitch: Float,
                              body: [(hertz: Float, decay: Float, level: Float)], edge: Float,
                              level: Float, pan: Float = 0) {
        let reach = body.reduce(Float(0.01)) { max($0, $1.decay) }
        var struck = [Float](repeating: 0, count: Int(reach * 7 * rate))
        for i in 0 ..< struck.count {
            let place = Float(i) * pitch
            let j = Int(place)
            guard j + 1 < wood.count else { break }
            struck[i] = (wood[j] + (wood[j + 1] - wood[j]) * (place - Float(j))) * exp(-Float(i) / (0.004 * rate))
        }
        var out = struck.map { $0 * edge }
        for part in body {
            // Two poles: the contact supplies the grain, the body only colours and holds it.
            let turn = 2 * Float.pi * part.hertz / rate, fall = exp(-1 / (part.decay * rate))
            let a = 2 * fall * cos(turn), b = -fall * fall
            var one: Float = 0, two: Float = 0
            var ringing = [Float](repeating: 0, count: struck.count)
            for i in 0 ..< struck.count {
                let y = struck[i] + a * one + b * two
                two = one
                one = y
                ringing[i] = y
            }
            let gain = part.level / max(ringing.reduce(0) { max($0, abs($1)) }, 1e-6)
            for i in out.indices { out[i] += ringing[i] * gain }
        }
        lay(&clip, out, at: start, level: level, pan: pan)
    }

    /// Adds one channel at `level` for its loudest sample.
    private static func lay(_ clip: inout Clip, _ sound: [Float], at start: Float, level: Float, pan: Float = 0) {
        let first = Int(start * rate)
        let length = min(sound.count, clip.count - first)
        guard first >= 0, length > 0 else { return }
        let gain = level / max(sound.reduce(0) { max($0, abs($1)) }, 1e-6)
        for i in 0 ..< length {
            // The body may still be ringing where the clip or the sound stops.
            let value = sound[i] * gain * min(Float(length - i) / 96, 1)
            clip.left[first + i] += value * (1 - max(pan, 0))
            clip.right[first + i] += value * (1 + min(pan, 0))
        }
    }

    /// Claws over bark for as long as asked, from overlapping pieces of the recorded friction,
    /// sticking and slipping. `from` and `to` are the upper edge of its tone in hertz.
    private static func drawn(_ noise: inout Noise, _ friction: [Float], seconds: Float,
                              from: Float, to: Float) -> [Float] {
        var out = [Float](repeating: 0, count: Int(seconds * rate))
        let piece = min(Int(0.06 * rate), friction.count / 2)
        guard piece > 8 else { return out }
        var start = 0
        while start < out.count {
            let pace = noise.range(0.65, 1.05)
            let source = noise.index(friction.count - Int(Float(piece) * 1.1) - 2)
            // Every piece pulls equally, so that the recording's quiet tail leaves no hole.
            var energy: Float = 0
            for i in source ..< source + piece { energy += friction[i] * friction[i] }
            let even = 1 / max((energy / Float(piece)).squareRoot(), 0.02)
            for i in 0 ..< min(piece, out.count - start) {
                let place = Float(source) + Float(i) * pace
                let j = min(max(Int(place), 0), friction.count - 2)
                let window = sin(.pi * Float(i) / Float(piece))
                out[start + i] += (friction[j] + (friction[j + 1] - friction[j]) * (place - Float(j))) * window * even
            }
            start += piece / 2
        }
        var grip: Float = 0, target: Float = 1, hold = 0, tone = LowPass(from)
        for i in out.indices {
            if hold == 0 {
                target = noise.range(0.3, 1)
                hold = Int(noise.range(0.008, 0.045) * rate)
                tone.tune(from + (to - from) * Float(i) / Float(out.count))
            }
            hold -= 1
            grip += (target - grip) * 0.006
            out[i] = tone.process(out[i] * grip)
        }
        return out
    }

    /// The hollow shell of one acorn, tapped. Each step of a trail is a ninth of an octave higher.
    private static func shell(_ clip: inout Clip, _ noise: inout Noise, _ wood: [[Float]], at: Float,
                              step: Int, level: Float, pan: Float) {
        let lift = powf(2, Float(step) / 9)
        let hollow = noise.range(1_080, 1_160) * lift
        knock(&clip, wood[noise.index(wood.count)], at: at, pitch: noise.range(1.35, 1.55) * lift,
              body: [(hollow, 0.011, 1), (hollow * 2.23, 0.006, 0.5), (hollow * 3.9, 0.003, 0.2)],
              edge: 0.3, level: level, pan: pan)
        burst(&clip, &noise, at: at, decay: 0.0006, low: 2_400 * lift, high: 8_500, level: level * 0.25, pan: pan)
    }

    /// One soft landing of a paw: claws close together over the trunk's answer.
    private static func paws(_ clip: inout Clip, _ noise: inout Noise, _ wood: [[Float]], at: Float,
                             level: Float, pan: Float) {
        var when = at
        for claw in 0 ..< 4 {
            let weight = level * (claw == 0 ? 1 : noise.range(0.35, 0.75))
            grain(&clip, wood[noise.index(wood.count)], at: when, pitch: noise.range(1.0, 1.6),
                  decay: noise.range(0.003, 0.006), low: noise.range(450, 900), high: 8_000,
                  level: weight, pan: pan)
            burst(&clip, &noise, at: when, decay: 0.001, low: 1_800, high: 8_000, level: weight * 0.45, pan: pan)
            when += noise.range(0.0015, 0.006)
        }
        knock(&clip, wood[noise.index(wood.count)], at: at, pitch: noise.range(0.5, 0.65),
              body: [(noise.range(190, 250), 0.018, 1), (noise.range(420, 520), 0.011, 0.6)],
              edge: 0.15, level: level * 0.7, pan: pan * 0.5)
    }

    /// A sound of the run at its playing level. Takes differ in gesture, not in loudness.
    static func cue(_ cue: RunCue, take: Int, wood: [[Float]], friction: [Float], crack: [Float]?) -> Clip {
        // The steps of one take share a seed, so that only their height changes.
        let slot = cue.slot < RunCue.acornSteps ? 0 : cue.slot
        var noise = Noise(seed: UInt64(11_000 + slot * 31 + take * 977))
        var clip: Clip
        let top: Float
        switch cue {
        case .acorn:
            clip = Clip(seconds: 0.14)
            top = 0.24
            shell(&clip, &noise, wood, at: 0.001, step: cue.slot, level: 1, pan: noise.range(-0.15, 0.15))
            // The cup rocks once on the bark.
            shell(&clip, &noise, wood, at: noise.range(0.026, 0.038), step: cue.slot, level: 0.2,
                  pan: noise.range(-0.2, 0.2))

        case .trail:
            clip = Clip(seconds: 0.55)
            top = 0.30
            var at: Float = 0.001
            for n in 0 ..< 4 {
                shell(&clip, &noise, wood, at: at, step: [2, 3, 4, 4][n], level: n == 3 ? 1 : 0.65,
                      pan: noise.range(-0.35, 0.35))
                at += noise.range(0.055, 0.072)
            }
            // They settle against one another.
            for _ in 0 ..< 9 {
                let start = noise.range(0.22, 0.42)
                shell(&clip, &noise, wood, at: start, step: noise.index(5), level: 0.3 * (0.5 - start) / 0.28,
                      pan: noise.range(-0.5, 0.5))
            }

        case .heart:
            clip = Clip(seconds: 0.62)
            top = 0.36
            for (at, level) in [(0.004, 1.0), (noise.range(0.235, 0.27), 0.72)] as [(Float, Float)] {
                knock(&clip, wood[noise.index(wood.count)], at: at, pitch: noise.range(0.32, 0.4),
                      body: [(noise.range(165, 185), 0.042, 1), (noise.range(390, 430), 0.028, 0.65),
                             (noise.range(760, 840), 0.012, 0.2)], edge: 0.1, level: level)
                burst(&clip, &noise, at: at, decay: 0.014, low: 180, high: 900, level: level * 0.55)
            }

        case .speed:
            clip = Clip(seconds: 0.6)
            top = 0.30
            // Each seed spins, so its wing beats the air several times as it goes by.
            for _ in 0 ..< 22 {
                let start = noise.range(0.002, 0.36), beat = noise.range(0.009, 0.016)
                let swell = sin(.pi * (start + 0.05) / 0.5), pan = -0.7 + 3.4 * start + noise.range(-0.2, 0.2)
                let low = noise.range(1_300, 2_800) * (1 + start)
                for n in 0 ..< 6 {
                    burst(&clip, &noise, at: start + beat * Float(n), decay: 0.0022, low: low, high: low * 2.6,
                          level: swell * swell * (1 - Float(n) / 7) * noise.range(0.5, 1),
                          pan: min(max(pan, -0.8), 0.8))
                }
            }
            var air = Band(500, 3_200)
            var rush = [Float](repeating: 0, count: Int(0.55 * rate))
            for i in rush.indices {
                let swell = sin(.pi * Float(i) / Float(rush.count))
                rush[i] = air.process(noise.next()) * swell * swell
            }
            lay(&clip, rush, at: 0.002, level: 0.35)

        case .charge:
            clip = Clip(seconds: 1.1)
            top = 0.30
            // Dry husk catching: many ticks at first, then fewer and weaker.
            var at: Float = 0.002
            while at < 0.9 {
                let heat = exp(-at / 0.22)
                burst(&clip, &noise, at: at, decay: noise.range(0.0004, 0.0022), low: noise.range(1_100, 3_500),
                      high: noise.range(5_000, 10_000), level: (0.12 + 0.88 * heat) * noise.range(0.2, 1),
                      pan: noise.range(-0.4, 0.4))
                if noise.unit() < 0.18 * heat {
                    grain(&clip, wood[noise.index(wood.count)], at: at, pitch: noise.range(2, 2.8), decay: 0.003,
                          low: 900, high: 7_000, level: heat * 0.7, pan: noise.range(-0.3, 0.3))
                }
                at += noise.range(0.004, 0.02) / (0.18 + heat)
            }
            // The faint ember left in the husk.
            var glow = Band(350, 1_600)
            var ember = [Float](repeating: 0, count: Int(0.95 * rate))
            var breath: Float = 1, target: Float = 1
            for i in ember.indices {
                if i % 2_400 == 0 { target = noise.range(0.4, 1) }
                breath += (target - breath) * 0.002
                let t = Float(i) / rate
                ember[i] = glow.process(noise.next()) * breath * min(t / 0.08, 1) * min((0.95 - t) / 0.5, 1)
            }
            lay(&clip, ember, at: 0.05, level: 0.11)

        case .breakLimb:
            clip = Clip(seconds: 0.9)
            top = 0.71
            burst(&clip, &noise, at: 0.0005, decay: 0.004, low: 900, high: 12_000, level: 1.5)
            if let crack {
                lay(&clip, crack, at: 0.001, level: 1)
                // The rest of the thickness goes a moment later.
                lay(&clip, crack, at: noise.range(0.028, 0.04), level: 0.45, pan: noise.range(-0.3, 0.3))
            } else {
                for _ in 0 ..< 6 {
                    burst(&clip, &noise, at: noise.range(0.001, 0.035), decay: noise.range(0.003, 0.008),
                          low: noise.range(500, 1_400), high: 9_500, level: noise.range(0.7, 1.2))
                }
            }
            knock(&clip, wood[noise.index(wood.count)], at: 0.002, pitch: 0.3,
                  body: [(noise.range(105, 125), 0.075, 1), (noise.range(230, 270), 0.055, 0.8),
                         (noise.range(540, 620), 0.028, 0.5)], edge: 0.3, level: 0.85)
            // Torn fibre.
            var tear = drawn(&noise, friction, seconds: 0.3, from: 7_000, to: 2_000)
            for i in tear.indices { tear[i] *= exp(-Float(i) / (0.11 * rate)) }
            lay(&clip, tear, at: 0.012, level: 0.6)
            var fibre: Float = 0.015
            while fibre < 0.27 {
                burst(&clip, &noise, at: fibre, decay: noise.range(0.0008, 0.004), low: noise.range(700, 2_000),
                      high: noise.range(4_000, 9_000), level: noise.range(0.25, 0.85) * exp(-fibre / 0.16),
                      pan: noise.range(-0.5, 0.5))
                fibre += noise.range(0.004, 0.017)
            }
            // A few chips drop and tick on the wood below.
            var fall: Float = noise.range(0.2, 0.25)
            for chip in 0 ..< 7 {
                let level = 0.36 * (1 - Float(chip) / 10) * noise.range(0.6, 1)
                let size = noise.range(900, 2_100), pan = noise.range(-0.7, 0.7)
                knock(&clip, wood[noise.index(wood.count)], at: fall, pitch: noise.range(1.6, 2.4),
                      body: [(size, 0.008, 1), (size * 2.4, 0.004, 0.4)], edge: 0.5, level: level, pan: pan)
                // Some bounce.
                if chip % 2 == 0 {
                    grain(&clip, wood[noise.index(wood.count)], at: fall + noise.range(0.03, 0.05), pitch: 2.2,
                          decay: 0.003, low: 1_200, high: 8_000, level: level * 0.5, pan: pan)
                }
                fall += noise.range(0.055, 0.095)
            }

        case .slip:
            // As long as `Slip`.
            clip = Clip(seconds: 0.9)
            top = 0.44
            var slide = drawn(&noise, friction, seconds: 0.9, from: 7_500, to: 2_600)
            for i in slide.indices {
                let t = Float(i) / rate
                slide[i] *= min(t / 0.025, 1) * min((0.9 - t) / 0.14, 1) * (1 - 0.35 * t)
            }
            lay(&clip, slide, at: 0, level: 0.8)
            // Claws catch a ridge and tear free.
            var at: Float = 0.004
            while at < 0.8 {
                let pan = noise.range(-0.45, 0.45), level = noise.range(0.25, 0.75) * (1 - 0.5 * at)
                grain(&clip, wood[noise.index(wood.count)], at: at, pitch: noise.range(1.1, 1.9),
                      decay: 0.004, low: 600, high: 7_500, level: level, pan: pan)
                burst(&clip, &noise, at: at, decay: noise.range(0.001, 0.004), low: 1_500, high: 7_000,
                      level: level * 0.6, pan: pan)
                at += noise.range(0.018, 0.075)
            }

        case .recovered:
            clip = Clip(seconds: 0.2)
            top = 0.40
            paws(&clip, &noise, wood, at: 0.001, level: 1, pan: 0)
            // The claws take the weight and bite a little further.
            burst(&clip, &noise, at: 0.022, decay: 0.012, low: 600, high: 3_500, level: 0.22)

        case .leap:
            clip = Clip(seconds: 0.45)
            top = 0.38
            var shove = drawn(&noise, friction, seconds: 0.09, from: 3_000, to: 7_000)
            for i in shove.indices { shove[i] *= sin(.pi * Float(i) / Float(shove.count)) }
            lay(&clip, shove, at: 0.001, level: 0.55)
            paws(&clip, &noise, wood, at: 0.004, level: 0.8, pan: -0.3)
            paws(&clip, &noise, wood, at: noise.range(0.018, 0.03), level: 0.7, pan: 0.3)
            for _ in 0 ..< 8 {
                burst(&clip, &noise, at: noise.range(0.07, 0.2), decay: 0.0018, low: 1_600, high: 6_500,
                      level: noise.range(0.08, 0.25), pan: noise.range(-0.7, 0.7))
            }
            var air = Band(250, 2_200)
            var rush = [Float](repeating: 0, count: Int(0.36 * rate))
            for i in rush.indices {
                let swell = sin(.pi * Float(i) / Float(rush.count))
                rush[i] = air.process(noise.next()) * swell * swell
            }
            lay(&clip, rush, at: 0.08, level: 0.32)

        case .land:
            clip = Clip(seconds: 0.8)
            top = 0.50
            // Both hands, then both feet.
            paws(&clip, &noise, wood, at: 0.001, level: 0.85, pan: -0.35)
            paws(&clip, &noise, wood, at: noise.range(0.012, 0.022), level: 0.75, pan: 0.35)
            let feet = noise.range(0.095, 0.115)
            paws(&clip, &noise, wood, at: feet, level: 1, pan: -0.25)
            paws(&clip, &noise, wood, at: feet + noise.range(0.01, 0.022), level: 0.85, pan: 0.25)
            // The branch takes the load and its twigs shiver, dying away.
            knock(&clip, wood[noise.index(wood.count)], at: feet, pitch: 0.28,
                  body: [(noise.range(130, 160), 0.085, 1), (noise.range(280, 330), 0.045, 0.45)],
                  edge: 0, level: 0.4)
            var leaf = feet + 0.03
            while leaf < 0.68 {
                let shake = 0.3 + 0.7 * abs(sin(.pi * (leaf - feet) * 7))
                burst(&clip, &noise, at: leaf, decay: noise.range(0.003, 0.012), low: noise.range(1_300, 2_800),
                      high: noise.range(4_500, 9_000), level: 0.34 * shake * exp(-(leaf - feet) / 0.19),
                      pan: noise.range(-0.8, 0.8))
                leaf += noise.range(0.003, 0.011)
            }

        case .ended:
            clip = Clip(seconds: 2.0)
            top = 0.26
            // The wood settles: one low creak, then a few last crumbs and a leaf.
            var creak = drawn(&noise, friction, seconds: 0.7, from: 1_100, to: 450)
            for i in creak.indices { creak[i] *= sin(.pi * Float(i) / Float(creak.count)) }
            lay(&clip, creak, at: 0.01, level: 0.75)
            knock(&clip, wood[noise.index(wood.count)], at: 0.16, pitch: 0.3,
                  body: [(noise.range(140, 170), 0.09, 1), (noise.range(330, 380), 0.05, 0.5)],
                  edge: 0, level: 1)
            var at: Float = 0.55
            for n in 0 ..< 6 {
                grain(&clip, wood[noise.index(wood.count)], at: at, pitch: noise.range(1.4, 2.2), decay: 0.004,
                      low: 700, high: 6_000, level: 0.45 * (1 - Float(n) / 8), pan: noise.range(-0.6, 0.6))
                at += noise.range(0.1, 0.19)
            }
            for _ in 0 ..< 60 {
                let start = noise.range(0.9, 1.75), swell = sin(.pi * (start - 0.9) / 0.85)
                burst(&clip, &noise, at: start, decay: noise.range(0.004, 0.014), low: noise.range(1_200, 2_600),
                      high: noise.range(4_000, 7_500), level: 0.16 * swell, pan: noise.range(-0.7, 0.7))
            }
        }
        if cue == .breakLimb {
            // Rounds off the tallest splinters, so the body of the break is loud at the same peak.
            let tall = max(clip.peak, 1e-6)
            clip = Clip(left: clip.left.map { tanh(2.2 * $0 / tall) }, right: clip.right.map { tanh(2.2 * $0 / tall) })
        }
        clip = clip.levelled(peak: top)
        clip.fadeEdges()
        return clip
    }

    /// Leaves moving past: a soft swell of small overlapping flutters.
    static func leaves(_ seed: Int, seconds: Float) -> Clip {
        var noise = Noise(seed: UInt64(7_000 + seed * 13))
        var clip = Clip(seconds: Double(seconds))
        var at: Float = 0.002
        while at < seconds * 0.9 {
            let swell = sin(.pi * at / seconds)
            burst(&clip, &noise, at: at, decay: noise.range(0.004, 0.018),
                  low: noise.range(1_200, 2_800), high: noise.range(4_500, 9_000),
                  level: swell * swell * noise.range(0.15, 0.6), pan: noise.range(-0.8, 0.8))
            at += noise.range(0.002, 0.009)
        }
        clip.fadeEdges()
        return clip
    }

    /// Wind through a canopy. Gusts complete whole cycles, so only the noise needs blending.
    static func forest() -> Clip {
        bed(seconds: 17, seed: 23, low: 110, high: 650, shimmer: 0.5, gusts: [(1, 0.22), (3, 0.16), (7, 0.1)])
    }

    /// Air past the ears. The lengths differ from the forest so the loops do not align.
    static func air(low: Bool) -> Clip {
        low ? bed(seconds: 7.3, seed: 61, low: 70, high: 420, shimmer: 0, gusts: [(2, 0.12), (5, 0.1)])
            : bed(seconds: 5.9, seed: 97, low: 900, high: 4_200, shimmer: 0, gusts: [(3, 0.12), (8, 0.1)])
    }

    private static func bed(seconds: Double, seed: UInt64, low: Float, high: Float, shimmer: Float,
                            gusts: [(cycles: Float, depth: Float)]) -> Clip {
        let fade = Int(SoundBank.sampleRate / 2)
        var clip = Clip(seconds: seconds + 0.5)
        let length = Float(clip.count - fade)
        var noise = Noise(seed: seed)
        var mid = Band(low, high), sideL = Band(low, high), sideR = Band(low, high)
        var leafL = Band(1_800, 6_000), leafR = Band(1_800, 6_000)
        var gustL: Float = 1, gustR: Float = 1
        for i in 0 ..< clip.count {
            // Gusts are slow, so refresh them every 64 samples.
            if i % 64 == 0 {
                let turn = 2 * Float.pi * Float(i) / length
                gustL = 1
                gustR = 1
                for gust in gusts {
                    gustL += gust.depth * sin(turn * gust.cycles + gust.cycles)
                    gustR += gust.depth * sin(turn * gust.cycles + gust.cycles + 0.7)
                }
            }
            let shared = mid.process(noise.next()) * 0.6
            let l = shared + sideL.process(noise.next()) * 0.8
            let r = shared + sideR.process(noise.next()) * 0.8
            clip.left[i] = gustL * (l + shimmer * gustL * gustL * 0.3 * leafL.process(noise.next()))
            clip.right[i] = gustR * (r + shimmer * gustR * gustR * 0.3 * leafR.process(noise.next()))
        }
        return clip.loopable(fade: fade)
    }

    // MARK: Weather and night

    /// Sounds placed round a loop. One that runs past the end carries on at the start,
    /// so there is no seam to hear.
    private static func around(_ seconds: Float, _ make: (inout Clip) -> Void) -> Clip {
        var long = Clip(seconds: Double(seconds) + 0.5)
        let length = Int(seconds * rate)
        make(&long)
        var clip = Clip(left: Array(long.left[..<length]), right: Array(long.right[..<length]))
        for i in length ..< long.count {
            clip.left[i - length] += long.left[i]
            clip.right[i - length] += long.right[i]
        }
        return clip
    }

    /// Leaves take the glassy edge off rain. Run round twice, so the filter has the loop's end
    /// in mind at its start.
    private static func muffled(_ clip: Clip, _ hertz: Float) -> Clip {
        func soft(_ x: [Float]) -> [Float] {
            var filter = LowPass(hertz)
            for value in x { _ = filter.process(value) }
            return x.map { filter.process($0) }
        }
        return Clip(left: soft(clip.left), right: soft(clip.right))
    }

    /// Takes the tall tips off dense grains, so the whole can be loud enough under full scale.
    private static func rounded(_ clip: Clip, rms: Float) -> Clip {
        let level = clip.levelled(rms: rms)
        func soft(_ x: [Float]) -> [Float] { x.map { 3.5 * rms * tanh($0 / (3.5 * rms)) } }
        return Clip(left: soft(level.left), right: soft(level.right))
    }

    /// Drops striking leaves all round: each a soft slap and the small note of its leaf.
    private static func leafDrops(_ clip: inout Clip, _ noise: inout Noise, seconds: Float, perSecond: Float) {
        for n in 0 ..< Int(seconds * perSecond) {
            // Evenly spread with a wide scatter, so that no stretch falls silent or bunches.
            let at = (Float(n) + noise.range(0, 3)) / perSecond
            let weight = noise.unit()
            let level = 0.16 + 0.6 * weight * weight, pan = noise.range(-0.85, 0.85)
            let start = at < seconds ? at : at - seconds
            burst(&clip, &noise, at: start, decay: noise.range(0.0008, 0.004), low: noise.range(700, 2_200),
                  high: noise.range(2_800, 6_500), level: level, pan: pan)
            ring(&clip, at: start, hertz: noise.range(650, 2_800), decay: noise.range(0.0015, 0.005),
                 level: level * noise.range(0.1, 0.35), pan: pan, drop: 0.2)
        }
    }

    /// Light rain: scattered leaves, and now and then one big drop on a broad leaf by an ear.
    static func patter() -> Clip {
        let seconds: Float = 23.3
        let drops = around(seconds) { clip in
            var noise = Noise(seed: 1_201)
            leafDrops(&clip, &noise, seconds: seconds, perSecond: 34)
            var at: Float = 0.2, side: Float = 1
            while at < seconds {
                let level = noise.range(0.55, 0.9), pan = side * noise.range(0.45, 0.9)
                burst(&clip, &noise, at: at, decay: noise.range(0.002, 0.005), low: noise.range(400, 900),
                      high: noise.range(3_500, 6_000), level: level, pan: pan)
                ring(&clip, at: at, hertz: noise.range(420, 1_100), decay: noise.range(0.007, 0.014),
                     level: level * 0.32, pan: pan, drop: 0.25)
                // It breaks and a bead of it lands just after.
                if noise.unit() < 0.4 {
                    burst(&clip, &noise, at: at + noise.range(0.02, 0.06), decay: 0.0012, low: 1_800, high: 6_000,
                          level: level * 0.25, pan: pan)
                }
                at += noise.range(0.25, 0.9)
                side = noise.unit() < 0.7 ? -side : side
            }
        }
        return muffled(drops, 6_500).levelled(peak: 0.8)
    }

    /// The crowd of drops that a heavier shower adds, swelling and easing as the gusts shake it.
    static func downpour() -> Clip {
        let seconds: Float = 13.7
        var clip = around(seconds) { clip in
            var noise = Noise(seed: 1_303)
            leafDrops(&clip, &noise, seconds: seconds, perSecond: 190)
        }
        swell(&clip, [(2, 0.16), (5, 0.1)])
        return rounded(muffled(clip, 5_500), rms: 0.1)
    }

    /// The rest of the crown, further off: too many drops to tell apart, muffled by the leaves.
    static func wash() -> Clip {
        let seconds: Float = 9.1
        var clip = around(seconds) { clip in
            var noise = Noise(seed: 1_409)
            for n in 0 ..< Int(seconds * 700) {
                let at = (Float(n) + noise.unit()) / 700
                burst(&clip, &noise, at: at, decay: noise.range(0.001, 0.004), low: noise.range(250, 900),
                      high: noise.range(1_500, 3_200), level: noise.range(0.1, 1), pan: noise.range(-0.9, 0.9))
            }
        }
        clip = muffled(clip, 2_600)
        swell(&clip, [(1, 0.14), (3, 0.09)])
        return rounded(clip, rms: 0.1)
    }

    /// Slow whole cycles of loudness, which meet themselves at the seam.
    private static func swell(_ clip: inout Clip, _ gusts: [(cycles: Float, depth: Float)]) {
        let length = Float(clip.count)
        var left: Float = 1, right: Float = 1
        for i in 0 ..< clip.count {
            if i % 64 == 0 {
                let turn = 2 * Float.pi * Float(i) / length
                left = 1
                right = 1
                for gust in gusts {
                    left += gust.depth * sin(turn * gust.cycles + gust.cycles)
                    right += gust.depth * sin(turn * gust.cycles + gust.cycles + 1.1)
                }
            }
            clip.left[i] *= left
            clip.right[i] *= right
        }
    }

    /// Water letting go of leaf after leaf once the rain has stopped: single, round and unhurried.
    static func drips() -> Clip {
        let seconds: Float = 29.9
        return around(seconds) { clip in
            var noise = Noise(seed: 1_511)
            var at: Float = 0.3
            while at < seconds {
                let near = noise.unit() < 0.4
                let level = near ? noise.range(0.55, 1) : noise.range(0.1, 0.35), pan = noise.range(-0.85, 0.85)
                let note = noise.range(550, 1_500)
                burst(&clip, &noise, at: at, decay: noise.range(0.0008, 0.0025), low: 900,
                      high: near ? 6_000 : 2_500, level: level * 0.7, pan: pan)
                // The note of a drop rises as it lands.
                ring(&clip, at: at + 0.001, hertz: note, decay: noise.range(0.006, 0.016), level: level * 0.45,
                     pan: pan, drop: -0.22)
                if noise.unit() < 0.25 {
                    ring(&clip, at: at + noise.range(0.07, 0.16), hertz: note * noise.range(1.2, 1.6), decay: 0.006,
                         level: level * 0.16, pan: pan, drop: -0.2)
                }
                at += noise.range(0.2, 1.3)
            }
        }.levelled(peak: 0.8)
    }

    /// The wood after dark: a slow wind in the leaves, a twig far off now and then, and a few
    /// small stridulating things a long way down. Nothing that pretends to be close.
    static func night() -> Clip {
        let seconds: Float = 37.7
        // Muffled, to leave the air above it for the small things.
        var wind = muffled(muffled(bed(seconds: Double(seconds), seed: 1_601, low: 90, high: 520, shimmer: 0.12,
                                       gusts: [(2, 0.3), (3, 0.18), (7, 0.08)]), 900), 1_800).levelled(rms: 0.1)
        let far = around(seconds) { clip in
            var noise = Noise(seed: 1_607)
            // Whole numbers of chirps to the loop, so each keeps its time across the seam.
            for (chirps, hertz, level, pan) in [(47, 2_350, 0.045, -0.6), (41, 2_720, 0.033, 0.5),
                                                (31, 2_540, 0.024, 0.1)] as [(Int, Float, Float, Float)] {
                let every = seconds / Float(chirps)
                for n in 0 ..< chirps {
                    // Each falls quiet for a spell and takes up again.
                    let spell = max(0, sin(2 * .pi * (Float(n) / Float(chirps) * 3 + pan)) + 0.6) / 1.6
                    let at = (Float(n) + 0.2 + 0.2 * noise.unit()) * every
                    for pulse in 0 ..< 4 where spell > 0 {
                        chirp(&clip, at: at + 0.031 * Float(pulse), hertz: hertz, level: level * spell, pan: pan)
                    }
                }
            }
            for twig in 0 ..< 5 {
                let at = (Float(twig) + noise.range(0.15, 0.85)) * seconds / 5
                let level = noise.range(0.12, 0.22), pan = noise.range(-0.8, 0.8)
                burst(&clip, &noise, at: at, decay: 0.003, low: 600, high: 2_200, level: level, pan: pan)
                ring(&clip, at: at, hertz: noise.range(420, 700), decay: 0.012, level: level * 0.4, pan: pan)
                if noise.unit() < 0.6 {
                    burst(&clip, &noise, at: at + noise.range(0.05, 0.2), decay: 0.002, low: 700, high: 2_000,
                          level: level * 0.45, pan: pan)
                }
            }
        }
        for i in 0 ..< wind.count {
            wind.left[i] += far.left[i]
            wind.right[i] += far.right[i]
        }
        return rounded(wind, rms: 0.1)
    }

    /// One pulse of a far stridulation, rounded at both ends so that it does not tick.
    private static func chirp(_ clip: inout Clip, at start: Float, hertz: Float, level: Float, pan: Float) {
        let first = Int(start * rate)
        let length = min(Int(0.018 * rate), clip.count - first)
        guard first >= 0, length > 0 else { return }
        for i in 0 ..< length {
            let shape = sin(.pi * Float(i) / Float(length))
            let value = sin(2 * .pi * hertz * Float(i) / rate) * shape * shape * level
            clip.left[first + i] += value * (1 - max(pan, 0))
            clip.right[first + i] += value * (1 + min(pan, 0))
        }
    }

    /// The forest recording with the birds taken out. Filtered both ways, so that nothing moves
    /// in time and the two can be crossfaded; and round the loop, so the seam stays whole.
    static func dusk(_ forest: Clip) -> Clip {
        func dull(_ x: [Float]) -> [Float] {
            var a = LowPass(450), b = LowPass(450)
            for value in x.suffix(4_800) { _ = b.process(a.process(value)) }
            var out = x.map { b.process(a.process($0)) }
            var c = LowPass(450), d = LowPass(450)
            for value in out.prefix(4_800).reversed() { _ = d.process(c.process(value)) }
            for i in out.indices.reversed() { out[i] = d.process(c.process(out[i])) }
            return out
        }
        return Clip(left: dull(forest.left), right: dull(forest.right)).levelled(rms: 0.07)
    }

    /// A bead of water squeezed out under a claw.
    static func wetTick(_ number: Int) -> [Float] {
        var noise = Noise(seed: UInt64(1_700 + number))
        var clip = Clip(seconds: 0.03)
        burst(&clip, &noise, at: 0, decay: noise.range(0.0006, 0.0012), low: 2_200, high: 7_000, level: 0.6)
        ring(&clip, at: noise.range(0.001, 0.004), hertz: noise.range(1_700, 3_200), decay: noise.range(0.0015, 0.003),
             level: 0.7, drop: -0.35)
        clip.fadeEdges(head: 8, tail: 240)
        let top = max(clip.peak, 1e-6)
        return clip.left.map { $0 / top }
    }
}
