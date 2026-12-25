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
/// `claws.wav`, `leaves.wav` and `creak.wav` are close studies of claws, of leaves and of a bough.
/// `birds.wav` holds single far calls, five seconds each. Without it no bird calls by itself.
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
    /// `tick` is the run's own clock. With it two paws reported by one frame keep their distance.
    func play(_ contact: Contact, surface: ContactSurface = ContactSurface(), tick: Int? = nil) {
        let now = ProcessInfo.processInfo.systemUptime
        conductor.queue.async { [conductor] in conductor.play(contact, surface, at: now, tick: tick) }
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
    /// How far the paw stands on the raised edge of a dry plate, from 0 to 1. Grips only.
    let loose: Float

    init(moss: Float = 0, side: Float = 0, strength: Float = 1, loose: Float = 0) {
        self.moss = moss.isFinite ? min(max(moss, 0), 1) : 0
        self.side = side.isFinite ? min(max(side, -1), 1) : 0
        self.strength = strength.isFinite ? min(max(strength,0),1) : 0
        self.loose = loose.isFinite ? min(max(loose,0),1) : 0
    }

    /// Reads the surface from the run, straight after the `step` that reported `contact`.
    /// `growth` and `relief` take a hold's angle and height. The angle is continuous and may pass
    /// ±π. `relief` is the radius of the bark in metres. A place that stands proud of the bark
    /// around it is the edge of a plate.
    init(_ contact: Contact, in run: Climb, growth: (_ angle: Float, _ height: Float) -> Float,
         relief: ((_ angle: Float, _ height: Float) -> Float)? = nil) {
        func bark(_ hold: Climb.Hold) -> ContactSurface {
            let moss = growth(hold.angle, hold.height)
            guard let relief else { return ContactSurface(moss: moss) }
            let across: Float = 0.035 / Course.radius, along: Float = 0.05
            let around = relief(hold.angle - across, hold.height) + relief(hold.angle + across, hold.height)
                + relief(hold.angle, hold.height - along) + relief(hold.angle, hold.height + along)
            let proud = relief(hold.angle, hold.height) - around / 4
            return ContactSurface(moss: moss, loose: (proud - 0.0008) / 0.004 * (1 - moss))
        }
        switch contact {
        case .left: self = bark(run.leftHold)
        case .right: self = bark(run.rightHold)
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
        case .hind: self = run.steps.map {bark($0.leftFoot.hold)} ?? ContactSurface()
        case .finish: self.init()
        }
    }
}

// MARK: - Shared decisions

/// Chooses the buffer and level for each contact. The live conductor and the offline replay
/// both ask this, so they differ only in the seed.
struct ContactCues {
    enum Voice {
        case grips, scrapes, impacts, finds, moments, calls
        /// Players taken in turn, each cutting off its own previous sound.
        var players: Int {
            switch self {
            // Three sounds to a bound and six bounds a second, some with a crumb that falls after.
            case .grips: return 10
            case .scrapes: return 2
            case .impacts: return 3
            case .finds: return 6
            case .moments: return 3
            case .calls: return 2
            }
        }
    }

    struct Cue {
        let buffer: AVAudioPCMBuffer
        let volume: Float
        let voice: Voice
        /// Turns a sound rendered in the middle towards one ear, from -1 to 1.
        var side: Float = 0
        /// A limb that breaks takes with it whatever was dragging on it, and the steps before it.
        var endsScrape = false
        /// The take in the bank that a step was made from. The step itself is never the same twice.
        var source: AVAudioPCMBuffer?
        var seconds: TimeInterval { Double(buffer.frameLength) / SoundBank.sampleRate }
    }

    /// Takes of one paw that must pass before any of them can be heard again.
    static let memory = 5

    private var random: Noise
    private var recent: [[Int]] = [[], [], []]
    private var lastGrip: TimeInterval = -1
    private var lastHind: TimeInterval = -1
    private var lastScrape: TimeInterval = -1
    private var lastImpact: TimeInterval = -1
    private var lastClear: TimeInterval = -1

    init(seed: UInt64) { random = Noise(seed: seed) }

    /// The most that a hand and the hind feet are ever turned up to, at full speed.
    static let loudestHand: Float = 0.41 * (1 + handSpread), loudestFeet: Float = 0.33 * (1 + feetSpread)
    /// After a scrape, a blow or a break the steps give way for a moment, so that nothing covers it.
    static let bracing: TimeInterval = 0.25, held: Float = 0.35
    private var braced: TimeInterval = -1
    mutating func brace(at now: TimeInterval) { braced = now }
    private func give(_ now: TimeInterval) -> Float { now >= braced && now - braced < Self.bracing && braced >= 0 ? Self.held : 1 }

    private static let handSpread: Float = 0.09, feetSpread: Float = 0.12

    /// `now` only needs to increase. `speed` is the smoothed `MixLevels.speed` and `rush` how fast
    /// the endless run feels. `boosted` picks the quicker, brighter take of a step, and `wet`
    /// softens it. Nil when the contact follows its own kind too closely.
    mutating func cue(_ contact: Contact, _ surface: ContactSurface, at now: TimeInterval, speed: Float,
                      rush: Float = 0, boosted: Bool = false, wet: Float = 0, from bank: SoundBank) -> Cue? {
        switch contact {
        case .left, .right:
            let gap = now - lastGrip
            // In a bound the second hand follows a tenth of a stride after the first.
            guard gap > 0.004 else { return nil }
            lastGrip = now
            let right = contact == .right
            let source = bank.grip(right: right, take: take(right ? 1 : 0, of: SoundBank.gripTakes),
                                   growth: growth(surface.moss), boosted: boosted)
            // The second hand comes down on a weight that the first has already caught.
            let density = gap < 0.12 ? Float(0.6 + 0.4 * gap / 0.12) : 1
            let volume = (0.22 + 0.085 * speed + 0.105 * min(rush, 1)) * density * jitter(Self.handSpread) * give(now)
            var touch = varied(surface, rush: rush, wet: wet)
            touch.under = under(bank.grip(right: right, take: random.index(SoundBank.gripTakes),
                                          growth: growth(surface.moss), boosted: boosted))
            let buffer = bank.touched(source, touch, right: right)
            return Cue(buffer: buffer, volume: volume, voice: .grips, source: source)
        case .hind:
            guard now - lastHind > 0.05 else { return nil }
            lastHind = now
            // Both feet at once push off with the weight of the body, softer than claws that catch.
            let source = bank.foot(take: take(2, of: SoundBank.footTakes), growth: growth(surface.moss))
            var touch = varied(surface, rush: rush, wet: wet)
            touch.under = under(bank.foot(take: random.index(SoundBank.footTakes), growth: growth(surface.moss)))
            // Either foot may be the first.
            touch.mirrored = random.unit() < 0.5
            return Cue(buffer: bank.touched(source, touch, right: touch.mirrored),
                       volume: (0.20 + 0.06 * speed + 0.07 * min(rush, 1)) * jitter(Self.feetSpread) * give(now), voice: .grips, source: source)
        case .scrape:
            guard now - lastScrape > 0.12 else { return nil }
            lastScrape = now
            brace(at: now)
            let options = surface.side < -0.33 ? bank.scrapesLeft
                : surface.side > 0.33 ? bank.scrapesRight : bank.scrapesCentre
            var buffer = pick(options)
            if wet > 0 {buffer = bank.damped(buffer,wet:wet)}
            return Cue(buffer:buffer,volume:(0.17 + 0.29*surface.strength)*jitter(0.15),voice:.scrapes)
        case .collision:
            guard now - lastImpact > 0.3 else { return nil }
            lastImpact = now
            brace(at: now)
            return Cue(buffer:directional(bank.collisions,side:surface.side),
                       volume:0.72*(0.25+0.75*surface.strength),voice:.impacts)
        case .clear:
            guard now - lastClear > 0.2 else { return nil }
            lastClear = now
            return Cue(buffer:directional(bank.clears,side:surface.side),
                       volume:0.29*surface.strength*jitter(0.15),voice:.impacts)
        case .finish:
            return Cue(buffer: bank.finish, volume: 0.42, voice: .impacts)
        }
    }

    /// What makes this step differ from the last one made from the same take.
    private mutating func varied(_ surface: ContactSurface, rush: Float, wet: Float) -> Touch {
        var touch = Touch()
        touch.pitch = 1 + 0.09 * random.next() + 0.03 * min(rush, 1)
        // At a walk the soft pad carries the step, and the claws come out with the pace.
        touch.tilt = 0.50 * random.next() + 0.50 * min(rush, 1) - 0.35 - 0.5 * surface.moss
        touch.lean = random.next()
        touch.press += 0.9 * (1 - min(rush, 1))
        let dry = (1 - surface.moss) * (1 - 0.8 * wet)
        // A thin plate answers, more often where the paw is on the edge of one.
        if random.unit() < dry * (0.06 + 0.6 * surface.loose) {
            touch.rattle = (random.index(SoundBank.rattles), random.range(0.14, 0.24 + 0.22 * surface.loose))
        }
        // Now and then a crumb comes away.
        if random.unit() < dry * (0.05 + 0.13 * surface.loose + 0.04 * min(rush, 1)) {
            touch.crumb = (random.index(SoundBank.crumbs), random.range(0.10, 0.30))
        }
        if wet > 0 {
            touch.wet = wet
            touch.tick = random.index(SoundBank.wetTicks)
        }
        return touch
    }

    private mutating func under(_ source: AVAudioPCMBuffer) -> (source: AVAudioPCMBuffer, level: Float, late: Int) {
        (source, random.range(0.25, 0.6), random.index(200))
    }

    private mutating func take(_ paw: Int, of takes: Int) -> Int {
        var take = random.index(takes)
        while recent[paw].contains(take) { take = random.index(takes) }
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

/// The small differences of one step: a little higher or lower, duller or brighter, nearer one ear,
/// and what the bark lets go.
struct Touch {
    var pitch: Float = 1
    /// -1 is dull and 1 bright. Neither is louder.
    var tilt: Float = 0
    /// From -1 to 1, up to 1.5 dB towards the left or the right.
    var lean: Float = 0
    var mirrored = false
    /// How hard the step leans on its own peaks, which makes it fuller. See `Clip.soft`.
    var press: Float = 2.6
    /// Another gesture of the same paw under this one, a moment later and weaker.
    var under: (source: AVAudioPCMBuffer, level: Float, late: Int)?
    var wet: Float = 0
    var tick: Int?
    /// A take and its level against the step.
    var rattle: (take: Int, level: Float)?
    var crumb: (take: Int, level: Float)?
}

/// The run's own clock laid over the system's. One frame reports the contacts of several ticks at
/// once. They are played as far apart as they happened, and never held back longer than `most`.
struct ContactClock {
    static let most: TimeInterval = 0.020
    private var tick: Int?
    private var due: TimeInterval = 0

    /// Seconds to wait before playing a contact that arrived at `now`.
    mutating func wait(_ next: Int, now: TimeInterval) -> TimeInterval {
        // Creeps back to the frame it arrives in, so that one late frame does not delay the rest.
        let expected = tick.map { due + Double(next - $0) / 120 - 0.0005 } ?? now
        tick = next
        due = expected > now && expected <= now + Self.most ? expected : now
        return due - now
    }
}

/// A bird far off, now and then. By day only, not in the rain, and never the same one twice running.
struct FarCalls {
    private var random: Noise
    private var wait: Float
    private var last = -1

    init(seed: UInt64) {
        random = Noise(seed: seed)
        wait = random.range(5, 14)
    }

    mutating func cue(_ dt: Float, _ levels: MixLevels, from bank: SoundBank) -> ContactCues.Cue? {
        guard !bank.calls.isEmpty else { return nil }
        wait -= dt
        guard wait <= 0 else { return nil }
        let around = levels.around
        guard around.night < 0.6, around.rain < 0.2, levels.ambience > 0.8, levels.aloft == 0 else {
            wait = random.range(3, 8)
            return nil
        }
        // More of them at first and last light, when the sky is neither day nor night.
        let twilight = min(1, around.night * 4)
        wait = random.range(14, 38) * (1 - 0.4 * twilight)
        var call = random.index(bank.calls.count)
        if call == last { call = (call + 1) % bank.calls.count }
        last = call
        return ContactCues.Cue(buffer: bank.calls[call], volume: random.range(0.05, 0.13), voice: .calls,
                               side: random.range(-0.9, 0.9))
    }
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
    /// How fast the head turns, from -1 to the left to 1 to the right.
    private(set) var turn:Float = 0
    /// The gust that is still on its way, heard in the far crowns before the leaves here move.
    private(set) var coming:Float = 0
    /// Wood close overhead, from 0 to 1, and how open the air is near a broken top.
    private(set) var cover:Float = 0, open:Float = 0
    /// Seconds by which a gust is heard before it arrives.
    static let ahead:Float = 2.2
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
        coming = OakBreeze.rustle(time:(forestTime ?? run.elapsed)+Self.ahead,height:run.height+4,angle:run.angle)
        guard run.speed > 0 else {return}
        turn = min(max(run.angularVelocity/(Climb.Tuning.turnSpeed*run.legs.turn),-1),1)
        for limb in run.boughs {
            let up = limb.height-run.height
            guard up > -0.1 && up < 0.9 else {continue}
            let past = max(0,abs(Climb.wrap(limb.angle-run.angle))-limb.halfWidth)*Course.radius
            let near = max(0,1-past/0.35)*(up < 0.15 ? (up+0.1)/0.25 : 1-(up-0.15)/0.75)
            cover = max(cover,near)
        }
        if run.course.top == .broken {
            let left = min(max((run.course.length-run.height)/4,0),1)
            open = 1-left*left*(3-2*left)
        }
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
    /// How fast the endless run feels beyond that.
    var haste: Float { rush }
    private(set) var proximity: Float = 0
    private var direction: Float = 0

    private var rustle:Float = 0
    /// The wind of the run itself, beyond the pace of the old climb.
    private var rush:Float = 0
    /// Seconds to leave the wood behind in a leap, and for it to come back on landing.
    private static let takeOff: Float = 0.3, landing: Float = 0.4
    private(set) var aloft: Float = 0
    private var swell: Float = 0
    private var surge: Float = 0
    private var turn: Float = 0, coming: Float = 0, cover: Float = 0, open: Float = 0
    /// Rain as the leaves near by let it through. It reaches them after the crown has taken its share.
    private var through: Float = 0
    /// How far the mix has gone from bark to open air, eased at both ends.
    private var lift: Float { aloft * aloft * (3 - 2 * aloft) }
    /// Weather and hour, following what the frames say.
    private(set) var around = Surroundings()
    // The claws carry the run, so the wood and the air stay under them at every pace.
    /// Birds fall silent at night, and most of them in rain.
    private var hush: Float { max(around.night, 0.80 * around.rain) }
    private var wood: Float { (0.47 - 0.21 * speed - 0.11 * rush + 0.045 * rustle) * (1 - 0.35 * cover) * (1 - lift) }
    var forest: Float { wood * (1 - hush) }
    /// The same wood without its birds, taking the forest's place so that no hole opens.
    var dusk: Float { wood * hush * (1 - 0.3 * around.night) }
    /// Rain drowns most of the small sounds of the night.
    var nightBed: Float { 0.24 * around.night * (1 - 0.6 * around.rain) * (1 - lift) }
    /// Drops close to the ears. They follow the rain on the crown, and a few linger on after it.
    var patter: Float { max(0.35 * Self.ease(through / 0.3), 0.07 * dripping * around.wet) * (1 - lift) }
    /// Heavier rain is many more drops before it is louder ones.
    var downpour: Float { 0.57 * Self.ease((around.rain - 0.1) / 0.8) * (1 - lift) }
    /// The crown overhead. It is heard as soon as the rain begins, before a drop comes through.
    var wash: Float {
        let first = max(0, Self.ease(around.rain / 0.25) - Self.ease(through / 0.25))
        return (0.48 * around.rain * around.rain + 0.17 * first) * (1 - lift)
    }
    /// Leaves within reach, with the gust that is here.
    var leaves: Float { (0.13 + 0.86 * rustle * rustle) * rustleShare * (1 - 0.72 * min(rush, 1)) * (1 - lift) }
    /// The crowns of the wood around, with the gust that is still coming. In a leap they are all
    /// that is left of the wood, far below.
    var crowns: Float {
        (0.125 + 0.42 * max(coming, 0.6 * rustle)) * rustleShare * (1 - 0.64 * min(rush, 1)) * (1 - 0.4 * cover) * (1 + 0.5 * open) * (1 - lift) + 0.09 * lift
    }
    /// Silent until something of the wind is known.
    private var rustleShare: Float { min(1, 6 * max(rustle, coming)) * (1 - 0.35 * around.rain) }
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
    var gains: [Float] { [forest, lowAir, highAir, dusk, nightBed, patter, downpour, wash, drips, leaves, crowns] }
    var lowAir: Float {
        (0.05 + 0.05 * speed + 0.10 * rush + 0.066 * rustle + 0.05 * cover * speed) * (1 + 0.25 * open) * (1 - lift)
            + (0.205 + 0.17 * swell) * lift
    }
    // Move only the high part of the air. Leave the broad canopy bed
    // and the lower wind in place so the whole wood never swings about.
    var highAir: Float {
        0.035 * speed * speed * (1+2.4*rush) * (1+0.55*proximity) * (1+0.21*rustle) * (1+0.45*surge) * (1+0.3*open)
            * (1-0.25*cover) * (1 - lift) + (0.115 + 0.17 * swell) * lift
    }
    /// Towards a limb that passes, and towards the ear that a turn puts into the wind.
    var balance: Float { 0.38 * min(max(direction + 0.7 * turn, -1), 1) * (1 - lift) }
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
            through = surroundings.rain
        } else {
            // Slow to come through the leaves, as quick as the rain itself to stop.
            follow(&through, around.rain, dt, tau: around.rain > through ? 1.6 : 0.3)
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
        approach(&coming,air.coming,dt,tau:0.4)
        approach(&turn,air.turn,dt,tau:0.09)
        approach(&cover,air.cover,dt,tau:0.06)
        approach(&open,air.open,dt,tau:0.3)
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
    private var calls = FarCalls(seed: UInt64.random(in: 1 ... UInt64.max))
    private var clock = ContactClock()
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
    func play(_ contact: Contact, _ surface: ContactSurface, at now: TimeInterval, tick: Int?) {
        // A contact held up behind an engine launch is dropped, not heard late.
        guard ProcessInfo.processInfo.systemUptime - now < 0.1 else { return }
        // Impact and summit are often reported in the same frame as the pause.
        let ending = contact == .collision || contact == .finish
        guard state == .running || (state == .pausing && ending),
              let bank, let graph, graph.engine.isRunning else { return }

        let boosted = sky.withLock { $0.boost }
        let wait = tick.map { clock.wait($0, now: now) } ?? 0
        guard let cue = cues.cue(contact, surface, at: now + wait, speed: levels.speed, rush: levels.haste,
                                 boosted: boosted, wet: levels.around.wet, from: bank) else { return }
        if contact == .collision { duckUntil = now + MixLevels.duck }
        if ending { tailUntil = now + cue.seconds }
        graph.play(cue, after: wait)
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
        if cue == .breakLimb {
            duckUntil = now + MixLevels.duck
            cues.brace(at: now)
        }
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
        if running, let bank, let graph, graph.engine.isRunning, let call = calls.cue(dt, levels, from: bank) {
            graph.play(call)
        }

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

        func play(_ buffer: AVAudioPCMBuffer, volume: Float, side: Float = 0, after wait: TimeInterval = 0) {
            let player = players[next]
            next = (next + 1) % players.count
            // A gain change on a reused player may ramp in after the
            // claws strike. Apply it to this sound on the mixing queue,
            // before scheduling. Never write into a buffer still playing.
            // A wait is silence at its head, exact to the sample.
            let lead = AVAudioFrameCount(max(0,wait)*buffer.format.sampleRate), n = buffer.frameLength+lead
            guard let copy = AVAudioPCMBuffer(pcmFormat:buffer.format,frameCapacity:n),
                  let source = buffer.floatChannelData, let dest = copy.floatChannelData else {return}
            copy.frameLength = n
            for ch in 0..<Int(buffer.format.channelCount) {
                let x = source[ch], y = dest[ch]
                let gain = volume * Self.ear(ch, side)
                for i in 0..<Int(lead) {y[i] = 0}
                for i in 0..<Int(buffer.frameLength) {y[Int(lead)+i] = x[i]*gain}
            }
            player.scheduleBuffer(copy,at:nil,options:.interrupts,completionHandler:nil)
        }

        /// The far ear is turned down, never the near one up.
        static func ear(_ channel: Int, _ side: Float) -> Float { 1 - 0.6 * max(0, channel == 0 ? side : -side) }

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
    private let calls = Voices(ContactCues.Voice.calls.players)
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
        beds = (0 ..< bank.beds.count + WeatherLoops.count).map { _ in AVAudioPlayerNode() }
        // Weather and night are silent until the first levels say otherwise.
        for bed in beds.dropFirst(bank.beds.count) {bed.volume = 0}
        waiting = Array(beds.dropFirst(bank.beds.count))
        self.ambientFrame = ambientFrame
        players = beds + grips.players + scrapes.players + impacts.players
            + finds.players + moments.players + calls.players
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

    func play(_ cue: ContactCues.Cue, after wait: TimeInterval = 0) {
        if cue.endsScrape {
            scrapes.hush(format)
            grips.hush(format)
        }
        switch cue.voice {
        case .grips: grips.play(cue.buffer, volume: cue.volume, after: wait)
        case .calls: calls.play(cue.buffer, volume: cue.volume, side: cue.side)
        case .scrapes: scrapes.play(cue.buffer, volume: cue.volume)
        case .impacts: impacts.play(cue.buffer, volume: cue.volume)
        case .finds: finds.play(cue.buffer, volume: cue.volume, side: cue.side)
        case .moments: moments.play(cue.buffer, volume: cue.volume, side: cue.side)
        }
    }

    /// Silences the run cues and the birds. Contacts are too short to need it.
    func hush() {
        finds.hush(format)
        moments.hush(format)
        calls.hush(format)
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
    static let gripTakes = 12
    /// Level of the wood itself, which has the start screen and a walk almost to itself.
    static let woodLevel: Float = 0.24
    /// Level of every steady loop, before the mix. Loud enough for a phone in a train.
    static let bedLevel: Float = 0.19
    /// Gestures of the two hind feet together.
    static let footTakes = 8
    /// Answers of a thin plate, and small falls of bark.
    static let rattles = 8, crumbs = 12
    /// Different sprays brushed past.
    static let swishes = 3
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
    /// Both hind feet, ordered by take, then by growth.
    private let feet: [AVAudioPCMBuffer]
    private let plates, falls: [[Float]]
    /// Single birds far off, from the recordings. Empty when there are none.
    let calls: [AVAudioPCMBuffer]
    /// Leaves rustling close by, for the loop that moves with the gusts.
    fileprivate let rustling: [Float]?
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

    func foot(take: Int, growth: Int) -> AVAudioPCMBuffer { feet[take * Self.growthLevels.count + growth] }

    /// One step as it is heard this once: the take a little higher or duller than last time, with
    /// whatever the bark lets go. No louder at its peak than the take. Never touches the bank.
    func touched(_ dry: AVAudioPCMBuffer, _ touch: Touch, right: Bool = false) -> AVAudioPCMBuffer {
        let n = Int(dry.frameLength), step = Int(Float(n - 2) / touch.pitch)
        let plate = touch.rattle.map { plates[$0.take] }, fall = touch.crumb.map { falls[$0.take] }
        let first = 480, length = max(step, plate.map { $0.count + first } ?? 0, fall?.count ?? 0)
        guard step > 192, let copy = AVAudioPCMBuffer(pcmFormat: dry.format, frameCapacity: AVAudioFrameCount(length)),
              let source = dry.floatChannelData, let dest = copy.floatChannelData else { return dry }
        copy.frameLength = AVAudioFrameCount(length)
        var before: Float = 0, after: Float = 0
        for ch in 0 ..< 2 {
            let x = source[touch.mirrored ? 1 - ch : ch], y = dest[ch]
            let second = touch.under?.source.floatChannelData.map { $0[touch.mirrored ? 1 - ch : ch] }
            let late = touch.under?.late ?? 0, share = touch.under?.level ?? 0, reach = Int(touch.under?.source.frameLength ?? 0)
            var body = LowPass(1_900)
            for i in 0 ..< step {
                let place = Float(i) * touch.pitch
                let j = Int(place)
                var value = x[j] + (x[j + 1] - x[j]) * (place - Float(j))
                before = max(before, abs(value))
                if let second, i >= late, i - late < reach { value += second[i - late] * share }
                let edge = value - body.process(value)
                y[i] = value + edge * touch.tilt * (touch.tilt > 0 ? 0.9 : 0.7)
                after = max(after, abs(y[i]))
            }
            for i in 0 ..< 96 { y[step - 1 - i] *= Float(i) / 96 }
            for i in step ..< length { y[i] = 0 }
        }
        for ch in 0 ..< 2 {
            let y = dest[ch], lean = powf(10, 0.075 * touch.lean * (ch == 0 ? -1 : 1) - 0.075 * abs(touch.lean))
            // The tallest claws are rounded off, so that the step is fuller at the same peak.
            for i in 0 ..< step { y[i] = before * lean * Clip.soft(y[i] * touch.press / max(after, 1e-6)) }
            let near: Float = ch == (right ? 1 : 0) ? 1 : 0.6
            if let plate, let level = touch.rattle?.level {
                for i in plate.indices { y[first + i] += plate[i] * level * before * near }
            }
            // It falls away behind, so it is nearer the middle.
            if let fall, let level = touch.crumb?.level {
                for i in fall.indices { y[i] += fall[i] * level * before * (0.4 + 0.6 * near) }
            }
        }
        return touch.wet > 0 ? damped(copy, wet: touch.wet, tick: touch.tick, right: right) : copy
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
        let scraped = Clip.bundled("friction", in: bundle, limit: 1.2), friction = scraped ?? Synth.scrape()
        let claws = Synth.ticks(Clip.bundled("claws", in: bundle, limit: 4))
        let rustling = Clip.bundled("leaves", in: bundle, limit: 12)?.levelled(peak: 0.9).strongest
        let bough = Clip.bundled("creak", in: bundle, limit: 3)?.levelled(peak: 0.9).strongest
        let calls = Synth.calls(Clip.bundled("birds", in: bundle, limit: 60, whole: true))
        let split = Clip.bundled("crack",in:bundle,limit:3)
        // The run's sounds are made alongside the rest, so that loading takes little longer.
        let rendering = DispatchGroup()
        let rendered = OSAllocatedUnfairLock(initialState:
            [Clip?](repeating: nil, count: RunCue.all.count * RunCue.takes))
        let drag = friction.highPassed(350).strongest, snap = split?.strongest
        for cue in RunCue.all {
            for take in 0 ..< RunCue.takes {
                DispatchQueue.global(qos: .userInitiated).async(group: rendering) {
                    let clip = Synth.cue(cue, take: take, wood: wood, friction: drag, crack: snap, claws: claws, creak: bough)
                    rendered.withLock { $0[cue.slot * RunCue.takes + take] = clip }
                }
            }
        }
        let blow = Synth.collision(wood, friction: drag, claws: claws)
        // Choose pitch independently of direction. Bake the far ear once,
        // so the real-time graph and offline film play identical samples.
        func spatial(_ sounds:[Clip],far:Float,press:Float) -> [Clip] {
            let centre = sounds.map { value -> Clip in
                let mono = zip(value.left,value.right).map {($0+$1)*0.5}
                return Clip(left:mono,right:mono).firm(press).levelled(peak:0.69)
            }
            return centre.map {$0.heard(right:false,far:far)} + centre
                 + centre.map {$0.heard(right:true,far:far)}
        }
        let blows = spatial([0.973,1.039].map {blow.resampled($0)},far:0.68,press:2.8)
        let swishes = spatial((1...Self.swishes).map {Synth.brush($0,rustling)},far:0.59,press:2.8)

        /// One gain for all growth levels of a take, so moss softens it, and one strength for
        /// each take, so that a light step is also a different sound. A take and its boosted
        /// form are rendered together, away from the rest.
        func paws(right: Bool) -> (plain: [Clip], quick: [Clip]) {
            let made = OSAllocatedUnfairLock(initialState:
                [(plain: [Clip], quick: [Clip])?](repeating: nil, count: Self.gripTakes))
            DispatchQueue.concurrentPerform(iterations: Self.gripTakes) { take in
                let seed = UInt64(3_000 + take * 2 + (right ? 1 : 0))
                let place = Float(take) * 0.618 + (right ? 0.31 : 0)
                let strength = 0.52 + 0.25 * (place - place.rounded(.down))
                let clips = Self.growthLevels.map { Synth.paw(seed, moss: $0, wood: wood, claws: claws).firm(2.6) }
                let gain = strength / max(clips[0].peak, 1e-6)
                let plain = clips.map { $0.scaled(gain).heard(right: right, far: 0.86) }
                let quick = plain.map { $0.quickened() }
                made.withLock { $0[take] = (plain, quick) }
            }
            let takes = made.withLock { $0 }.compactMap { $0 }
            return (takes.flatMap { $0.plain }, takes.flatMap { $0.quick })
        }
        let stepsLeft = paws(right: false), stepsRight = paws(right: true)
        let hind = OSAllocatedUnfairLock(initialState: [[Clip]](repeating: [], count: Self.footTakes))
        DispatchQueue.concurrentPerform(iterations: Self.footTakes) { take in
            let place = Float(take) * 0.618, strength = 0.50 + 0.24 * (place - place.rounded(.down))
            let clips = Self.growthLevels.map { Synth.feet(UInt64(5_000 + take), moss: $0, wood: wood, claws: claws).firm(2.6) }
            let gain = strength / max(clips[0].peak, 1e-6)
            hind.withLock { $0[take] = clips.map { $0.scaled(gain) } }
        }
        // The recording is nearly all rumble, which would otherwise set the level.
        let drags = [0.9, 1.0, 1.12].enumerated().map { number, rate in
            Synth.drag(number, over: friction.resampled(rate).highPassed(350).levelled(peak: 0.7)).firm(3)
                // The one that is made up has less grain and more note, and needs less.
                .levelled(peak: scraped == nil ? 0.60 : 0.72)
        }

        rendering.wait()

        guard let quickLeft = buffers(stepsLeft.quick), let quickRight = buffers(stepsRight.quick),
              let runTakes = buffers(rendered.withLock { $0 }.compactMap { $0 }),
              runTakes.count == RunCue.all.count * RunCue.takes,
              let forest = buffer(bed.levelled(rms: Self.woodLevel)),
              let lowAir = buffer(Synth.air(low: true).levelled(rms: Self.bedLevel)),
              let highAir = buffer(Synth.air(low: false).levelled(rms: Self.bedLevel)),
              let feet = buffers(hind.withLock { $0 }.flatMap { $0 }),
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
        plates = (0 ..< Self.rattles).map { Synth.rattle($0, wood: wood, claws: claws) }
        falls = (0 ..< Self.crumbs).map { Synth.fall($0, wood: wood, claws: claws) }
        self.calls = calls.compactMap(buffer)
        self.rustling = rustling
        self.feet = feet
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

/// Every loop of the weather, the wind and the night. Never modified after loading.
final class WeatherLoops: @unchecked Sendable {
    /// The forest with its birds filtered away, sample for sample in step with it.
    let dusk: AVAudioPCMBuffer
    let night: AVAudioPCMBuffer
    /// Single drops near the ears, then the many of a heavy shower, the wash behind and the drips after.
    let patter: AVAudioPCMBuffer
    let downpour: AVAudioPCMBuffer
    let wash: AVAudioPCMBuffer
    let drips: AVAudioPCMBuffer
    /// Leaves within reach, and the crowns of the wood around. The wind moves their levels.
    let leaves: AVAudioPCMBuffer
    let crowns: AVAudioPCMBuffer
    static let count = 8
    var beds: [AVAudioPCMBuffer] { [dusk, night, patter, downpour, wash, drips, leaves, crowns] }

    fileprivate init?(_ bank: SoundBank) {
        guard let data = bank.forest.floatChannelData else { return nil }
        let count = Int(bank.forest.frameLength)
        let forest = Clip(left: Array(UnsafeBufferPointer(start: data[0], count: count)),
                          right: Array(UnsafeBufferPointer(start: data[1], count: count)))
        let makers: [@Sendable () -> Clip] = [
            { Synth.dusk(forest) }, { Synth.night() }, { Synth.patter() },
            { Synth.downpour() }, { Synth.wash() }, { Synth.drips() },
            { [rustling = bank.rustling] in Synth.nearLeaves(rustling) }, { Synth.farCrowns() }]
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
        leaves = loops[6]
        crowns = loops[7]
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
    static func bundled(_ name: String, in bundle: Bundle, limit: Double, loop: Bool = false, whole: Bool = false) -> Clip? {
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
        if !loop && !whole { clip = clip.trimmedOnset() }
        if rate != SoundBank.sampleRate { clip = clip.resampled(rate / SoundBank.sampleRate, loop: loop && !truncated) }
        if loop { return truncated ? clip.loopable(fade: Int(SoundBank.sampleRate)) : clip }
        clip.fadeEdges()
        return clip
    }

    var peak: Float {
        max(left.reduce(0) { max($0, abs($1)) }, right.reduce(0) { max($0, abs($1)) })
    }

    /// Straight for small values, and bending gently to 1 at 3 and beyond. Nothing is cut flat.
    static func soft(_ x: Float) -> Float {
        let t = min(max(x, -3), 3), square = t * t
        return t * (27 + square) / (27 + 9 * square)
    }

    /// Fuller at the same peak: the tall tips give way and the body under them comes up.
    func firm(_ press: Float) -> Clip {
        let top = max(peak, 1e-6), whole = Clip.soft(press)
        func bend(_ x: [Float]) -> [Float] { x.map { top / whole * Clip.soft($0 / top * press) } }
        return Clip(left: bend(left), right: bend(right))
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
            var body = LowPass(14_000)
            return x.map { $0 + 5 * ($0 - body.process($0)) }
        }
        var quick = resampled(1.1)
        let top = peak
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
                              low: Float, high: Float, level: Float, pan: Float = 0, rise: Float = 0.0002) {
        let first = Int(start * rate)
        let length = min(Int(decay * 7 * rate), clip.count - first)
        guard first >= 0, length > 0 else { return }
        var band = Band(low, high)
        for i in 0 ..< length {
            let t = Float(i) / rate
            let value = band.process(noise.next()) * level * min(t / rise, 1) * exp(-t / decay)
            clip.left[first + i] += value * (1 - max(pan, 0))
            clip.right[first + i] += value * (1 + min(pan, 0))
        }
    }

    /// The first few milliseconds of a recorded wood contact, played faster for a smaller body.
    private static func grain(_ clip: inout Clip, _ wood: [Float], at start: Float, pitch: Float, decay: Float,
                              low: Float, high: Float, level: Float, pan: Float, rise: Float = 0.0002) {
        let first = Int(start * rate)
        let length = min(Int(decay * 7 * rate), clip.count - first, Int(Float(wood.count - 2) / pitch))
        guard first >= 0, length > 0 else { return }
        var band = Band(low, high)
        for i in 0 ..< length {
            let place = Float(i) * pitch
            let j = Int(place)
            let sample = wood[j] + (wood[j + 1] - wood[j]) * (place - Float(j))
            let t = Float(i) / rate
            let value = band.process(sample) * level * min(t / rise, 1) * exp(-t / decay)
            clip.left[first + i] += value * (1 - max(pan, 0))
            clip.right[first + i] += value * (1 + min(pan, 0))
        }
    }

    /// The hard first moment of every contact in a recording: a few claws on wood, each cut out
    /// with its own short tail and all equally loud. Made up when there is no recording.
    static func ticks(_ recording: Clip?) -> [[Float]] {
        var found = [[Float]]()
        if let recording {
            let x = Clip(left: recording.strongest, right: recording.strongest).highPassed(900).left
            let hop = 48
            let level = stride(from: 0, to: x.count - hop, by: hop).map { start in
                x[start ..< start + hop].reduce(Float(0)) { max($0, abs($1)) }
            }
            let floor = 0.06 * (level.max() ?? 0)
            var k = 6
            while k < level.count - 20 {
                let before = level[(k - 6) ..< (k - 1)].reduce(0, +) / 5
                if level[k] > floor && level[k] > 3.5 * before {
                    let first = max(0, k * hop - 24)
                    var tick = Array(x[first ..< min(x.count, first + 960)])
                    let top = tick.prefix(240).reduce(Float(0)) { max($0, abs($1)) }
                    for i in tick.indices { tick[i] *= min(Float(i) / 8, 1) / max(top, 1e-6) }
                    found.append(tick)
                    k += 12
                } else {
                    k += 1
                }
            }
        }
        guard found.count < 6 else { return found }
        return (0 ..< 12).map { number in
            var noise = Noise(seed: UInt64(2_300 + number))
            var clip = Clip(seconds: 0.02)
            burst(&clip, &noise, at: 0, decay: noise.range(0.0006, 0.002), low: noise.range(1_200, 2_600), high: 11_000, level: 1)
            ring(&clip, at: 0, hertz: noise.range(2_400, 5_200), decay: noise.range(0.0006, 0.0016), level: 0.2)
            return clip.levelled(peak: 1).left
        }
    }

    /// The tip of one claw: a recorded tick cut short and thinned out, with the grit it breaks. It
    /// takes most of a millisecond to bite, which costs a tall spike and no sharpness that is heard.
    private static func claw(_ clip: inout Clip, _ gesture: inout Noise, _ noise: inout Noise, _ claws: [[Float]],
                             at: Float, level: Float, moss: Float, pan: Float) {
        grain(&clip, claws[gesture.index(claws.count)], at: at, pitch: gesture.range(0.85, 1.45),
              decay: gesture.range(0.0014, 0.0034), low: gesture.range(1_700, 3_000), high: 12_000 - 9_300 * moss,
              level: level * 1.25, pan: pan, rise: 0.0007)
        burst(&clip, &noise, at: at, decay: gesture.range(0.0008, 0.0018), low: gesture.range(2_600, 4_200),
              high: 10_500 - 7_800 * moss, level: level * 0.8, pan: pan, rise: 0.0008)
    }

    /// The soft weight of one paw on bark and the short, dull answer of the wood under it.
    private static func pad(_ clip: inout Clip, _ gesture: inout Noise, _ noise: inout Noise, _ wood: [[Float]],
                            at: Float, hertz: Float, level: Float, moss: Float, pan: Float) {
        // Mostly breath and little note, or it would drum.
        burst(&clip, &noise, at: at, decay: gesture.range(0.0065, 0.0105), low: 170, high: 760 - 260 * moss,
              level: level * 2.4 * (1 - 0.30 * moss), pan: pan)
        knock(&clip, wood[gesture.index(wood.count)], at: at, pitch: gesture.range(0.5, 0.8),
              body: [(hertz, gesture.range(0.006, 0.010), 1),
                     (hertz * gesture.range(1.52, 1.95), gesture.range(0.004, 0.007), 0.5)],
              edge: 0.12 * (1 - moss), level: level * 0.62 * (1 - 0.7 * moss), pan: pan)
    }

    /// Four claws of a light forepaw catching almost together on a soft pad, sometimes with a short
    /// drag, then the claws unhooking about 50 ms later. Moss swallows the claws and leaves a dull
    /// touch with a few soft fibres. Left is the near ear, right the far.
    static func paw(_ seed: UInt64, moss: Float, wood: [[Float]], claws: [[Float]]) -> Clip {
        // Drawn apart from the noise, so that every growth level keeps the same gesture.
        var gesture = Noise(seed: seed), noise = Noise(seed: seed + 9_001)
        var clip = Clip(seconds: 0.11)
        let edge = 1 - 0.92 * moss
        let lead = gesture.index(3), place = Float(seed % 97) * 0.618
        pad(&clip, &gesture, &noise, wood, at: 0.0012, hertz: 330 + 300 * (place - place.rounded(.down)),
            level: gesture.range(0.15, 0.29), moss: moss, pan: -0.25)

        var at: Float = 0.0006
        for number in 0 ..< 4 + gesture.index(2) {
            let weight = number == lead ? 1 : gesture.range(0.18, 0.7)
            claw(&clip, &gesture, &noise, claws, at: at, level: weight * edge, moss: moss, pan: gesture.range(-0.58, -0.34))
            at += gesture.range(0.0008, 0.0052)
        }
        // A claw that slides a few millimetres before it holds.
        if gesture.unit() < 0.4 {
            var slide = at
            for _ in 0 ..< 7 {
                claw(&clip, &gesture, &noise, claws, at: slide, level: gesture.range(0.05, 0.16) * edge, moss: moss, pan: -0.42)
                slide += gesture.range(0.0009, 0.0022)
            }
        }

        var off = gesture.range(0.044, 0.060)
        burst(&clip, &noise, at: off, decay: 0.004, low: 900, high: 3_500, level: 0.03 + 0.03 * moss, pan: -0.4)
        for _ in 0 ..< 2 + gesture.index(3) {
            claw(&clip, &gesture, &noise, claws, at: off, level: gesture.range(0.045, 0.125) * edge, moss: moss,
                 pan: gesture.range(-0.58, -0.34))
            off += gesture.range(0.002, 0.0075)
        }

        if moss > 0 {
            for _ in 0 ..< 14 {
                let start = gesture.range(0.001, 0.055)
                burst(&clip, &noise, at: start, decay: gesture.range(0.002, 0.006),
                      low: gesture.range(400, 1_000), high: gesture.range(1_500, 2_800),
                      level: gesture.range(0.05, 0.18) * moss * (1 - 12 * start), pan: gesture.range(-0.6, -0.3))
            }
            var softL = LowPass(11_000 - 8_600 * moss), softR = softL
            for i in 0 ..< clip.count {
                clip.left[i] = softL.process(clip.left[i])
                clip.right[i] = softR.process(clip.right[i])
            }
        }
        clip.fadeEdges()
        return clip
    }

    /// Both hind feet pushing off a few milliseconds apart: broader and lower than a hand, with
    /// blunt claws that scratch a little as they shove. Left is the first foot's ear.
    static func feet(_ seed: UInt64, moss: Float, wood: [[Float]], claws: [[Float]]) -> Clip {
        var gesture = Noise(seed: seed), noise = Noise(seed: seed + 9_001)
        var clip = Clip(seconds: 0.11)
        let edge = 1 - 0.92 * moss, place = Float(seed % 97) * 0.618
        var at: Float = 0.001
        for foot in 0 ..< 2 {
            let pan: Float = foot == 0 ? -0.42 : 0.42, weight = foot == 0 ? 1 : gesture.range(0.6, 0.95)
            let hertz = 215 + 170 * (place + 0.37 * Float(foot)).truncatingRemainder(dividingBy: 1)
            pad(&clip, &gesture, &noise, wood, at: at, hertz: hertz, level: 0.46 * weight, moss: moss, pan: pan * 0.6)
            var hook = at
            for _ in 0 ..< 2 + gesture.index(2) {
                claw(&clip, &gesture, &noise, claws, at: hook, level: gesture.range(0.18, 0.5) * weight * edge,
                     moss: moss, pan: pan)
                hook += gesture.range(0.0015, 0.007)
            }
            // The shove, as the feet leave.
            var shove = at + gesture.range(0.022, 0.034)
            for _ in 0 ..< 3 + gesture.index(4) {
                claw(&clip, &gesture, &noise, claws, at: shove, level: gesture.range(0.04, 0.17) * weight * edge,
                     moss: moss, pan: pan)
                shove += gesture.range(0.0015, 0.006)
            }
            at += gesture.range(0.004, 0.015)
        }
        var softL = LowPass(8_500 - 6_300 * moss), softR = softL
        for i in 0 ..< clip.count {
            clip.left[i] = softL.process(clip.left[i])
            clip.right[i] = softR.process(clip.right[i])
        }
        clip.fadeEdges()
        return clip
    }

    /// A thin dry plate of bark set trembling by a claw: a few quick taps, each weaker.
    static func rattle(_ number: Int, wood: [[Float]], claws: [[Float]]) -> [Float] {
        var gesture = Noise(seed: UInt64(6_100 + number)), noise = Noise(seed: UInt64(6_200 + number))
        var clip = Clip(seconds: 0.09)
        let size = gesture.range(1_050, 2_100)
        var at: Float = 0.0005, level: Float = 1, gap = gesture.range(0.007, 0.013)
        for _ in 0 ..< 3 + gesture.index(3) {
            knock(&clip, wood[gesture.index(wood.count)], at: at, pitch: gesture.range(1.5, 2.2),
                  body: [(size * gesture.range(0.94, 1.06), 0.0028, 1), (size * 2.3, 0.0016, 0.5)], edge: 0.5, level: level * 0.6)
            claw(&clip, &gesture, &noise, claws, at: at, level: level * 0.5, moss: 0, pan: 0)
            at += gap
            gap *= gesture.range(0.7, 0.95)
            level *= gesture.range(0.45, 0.75)
        }
        clip.fadeEdges()
        return clip.levelled(peak: 1).left
    }

    /// Crumbs of bark coming down: a moment of nothing, then one to four tiny taps on the way.
    static func fall(_ number: Int, wood: [[Float]], claws: [[Float]]) -> [Float] {
        var gesture = Noise(seed: UInt64(6_300 + number)), noise = Noise(seed: UInt64(6_400 + number))
        var clip = Clip(seconds: 0.36)
        var at = gesture.range(0.05, 0.13), level: Float = 1
        for _ in 0 ..< 1 + gesture.index(4) {
            claw(&clip, &gesture, &noise, claws, at: at, level: level * 0.8, moss: 0.25, pan: 0)
            let size = gesture.range(1_300, 2_900)
            knock(&clip, wood[gesture.index(wood.count)], at: at, pitch: gesture.range(1.8, 2.6),
                  body: [(size, 0.0022, 1)], edge: 0.4, level: level * 0.35)
            at += gesture.range(0.03, 0.085)
            level *= gesture.range(0.35, 0.8)
        }
        clip.fadeEdges()
        return clip.levelled(peak: 1).left
    }

    /// Single far calls, five seconds each, softened by the leaves between.
    static func calls(_ recording: Clip?) -> [Clip] {
        guard let recording else { return [] }
        let length = Int(5 * rate)
        return (0 ..< recording.count / length).map { number in
            let part = Array(recording.strongest[number * length ..< (number + 1) * length])
            var clip = muffled(Clip(left: part, right: part), 5_000).levelled(peak: 0.9)
            clip.fadeEdges(head: 4_800, tail: 14_400)
            return clip
        }
    }

    /// Pieces of a recording laid over one another at random, each as loud as the next, so that
    /// a few seconds of it last as long as they are wanted.
    private static func woven(_ noise: inout Noise, _ source: [Float], seconds: Float, piece length: Float) -> [Float] {
        var out = [Float](repeating: 0, count: Int(seconds * rate))
        let piece = min(Int(length * rate), source.count / 2)
        guard piece > 8 else { return out }
        // Taken after the other, never twice from the same place running.
        var start = 0, last = -1
        while start < out.count {
            var from = 0, energy: Float = 0
            for _ in 0 ..< 12 {
                from = noise.index(source.count - piece)
                energy = 0
                for i in stride(from: from, to: from + piece, by: 4) { energy += source[i] * source[i] }
                // Leave out the silences between the gusts, which would only bring up their hiss.
                if energy * 4 / Float(piece) > 0.0004 && abs(from - last) > piece { break }
            }
            last = from
            let gain = 0.1 / max((energy * 4 / Float(piece)).squareRoot(), 0.015)
            for i in 0 ..< min(piece, out.count - start) {
                out[start + i] += source[from + i] * gain * sin(.pi * Float(i) / Float(piece))
            }
            start += piece / 2
        }
        return out
    }

    /// A spray brushing past an ear: recorded leaves under a quick swell, and a few blades that
    /// flick against the fur one by one.
    static func brush(_ number: Int, _ leaves: [Float]?) -> Clip {
        guard let leaves else { return Synth.leaves(number, seconds: 0.38) }
        var noise = Noise(seed: UInt64(7_400 + number * 13))
        let seconds = noise.range(0.34, 0.42), crest = noise.range(0.32, 0.45)
        var clip = Clip(seconds: Double(seconds))
        var rush = woven(&noise, leaves, seconds: seconds, piece: 0.07)
        for i in rush.indices {
            let t = Float(i) / Float(rush.count)
            let swell = t < crest ? sin(.pi / 2 * t / crest) : cos(.pi / 2 * (t - crest) / (1 - crest))
            rush[i] *= swell * swell
        }
        lay(&clip, rush, at: 0, level: 0.8)
        for _ in 0 ..< 9 {
            let t = noise.unit() * noise.unit(), at = seconds * (crest + (noise.unit() < 0.5 ? -crest : 1 - crest) * t * 0.8)
            burst(&clip, &noise, at: at, decay: noise.range(0.002, 0.006), low: noise.range(500, 1_600),
                  high: noise.range(3_000, 6_500), level: noise.range(0.3, 1.0), pan: noise.range(-0.5, 0.5))
        }
        clip.fadeEdges()
        return clip
    }

    /// Leaves within reach, always moving a little. The mix gives the gusts.
    static func nearLeaves(_ recording: [Float]?) -> Clip {
        let seconds: Float = 19.7
        let clip = around(seconds) { clip in
            var noise = Noise(seed: 1_801)
            if let recording {
                for (pan, level) in [(-0.7, 1), (0.7, 1), (0, 0.6)] as [(Float, Float)] {
                    let part = woven(&noise, recording, seconds: seconds + 0.6, piece: 0.5)
                    let round = Clip(left: part, right: part).loopable(fade: Int(0.6 * rate)).levelled(peak: 0.8 * level)
                    for i in 0 ..< round.count {
                        clip.left[i] += round.left[i] * (1 - max(pan, 0))
                        clip.right[i] += round.right[i] * (1 + min(pan, 0))
                    }
                }
            }
            // Single blades tap one another.
            for _ in 0 ..< Int(seconds * (recording == nil ? 160 : 26)) {
                burst(&clip, &noise, at: noise.range(0, seconds), decay: noise.range(0.002, 0.012), low: noise.range(600, 1_900),
                      high: noise.range(2_600, 6_000), level: noise.range(0.1, 0.6), pan: noise.range(-0.9, 0.9))
            }
        }
        return rounded(muffled(clip, 6_000), rms: SoundBank.bedLevel)
    }

    /// The crowns of the wood around: a broad, soft roar with no single leaf in it.
    static func farCrowns() -> Clip {
        var clip = muffled(bed(seconds: 25.3, seed: 1_907, low: 240, high: 1_150, shimmer: 0.10,
                               gusts: [(2, 0.10), (5, 0.08)]), 2_100)
        swell(&clip, [(3, 0.08), (11, 0.05)])
        return rounded(clip, rms: SoundBank.bedLevel)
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
        var clip = Clip(seconds: 0.36)
        var at: Float = 0.001
        while at < 0.31 {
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

    /// The body runs into a limb: a blunt thud felt through the chest, the dull answer of thick
    /// wood, then claws and fur dragging down it and a few crumbs. Nothing splits, for it holds.
    static func collision(_ wood: [[Float]], friction: [Float], claws: [[Float]]) -> Clip {
        var noise = Noise(seed: 4_057), gesture = Noise(seed: 4_058)
        var clip = Clip(seconds: 0.58)
        ring(&clip, at: 0.001, hertz: 78, decay: 0.050, level: 0.26, drop: 0.7)
        // Low enough to be a body, and high enough to be heard from a phone.
        burst(&clip, &noise, at: 0.0008, decay: 0.020, low: 170, high: 1_100, level: 4.2)
        burst(&clip, &noise, at: 0.0005, decay: 0.004, low: 600, high: 4_500, level: 0.8)
        knock(&clip, wood[1 % wood.count], at: 0.001, pitch: 0.42,
              body: [(172, 0.036, 0.6), (318, 0.032, 1), (547, 0.024, 0.9), (905, 0.013, 0.5)], edge: 0.4, level: 0.95)
        for _ in 0 ..< 7 {
            claw(&clip, &gesture, &noise, claws, at: gesture.range(0.002, 0.03), level: gesture.range(0.15, 0.5),
                 moss: 0.1, pan: gesture.range(-0.4, 0.4))
        }
        // It ends with the clip, so that the scrape thins out and never stops dead.
        var slide = drawn(&noise, friction, seconds: 0.54, from: 5_500, to: 1_700)
        for i in slide.indices {
            let t = Float(i) / rate
            slide[i] *= min(t / 0.03, 1) * exp(-t / 0.13)
        }
        lay(&clip, slide, at: 0.03, level: 0.5)
        for _ in 0 ..< 9 {
            let start = gesture.range(0.16, 0.52)
            claw(&clip, &gesture, &noise, claws, at: start, level: 0.30 * exp(-(start - 0.16) / 0.22), moss: 0.3,
                 pan: gesture.range(-0.9, 0.9))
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
              body: [(hollow, 0.015, 1), (hollow * 2.23, 0.009, 0.5), (hollow * 3.9, 0.004, 0.2)],
              edge: 0.3, level: level, pan: pan)
        burst(&clip, &noise, at: at, decay: 0.0006, low: 2_400 * lift, high: 8_500, level: level * 0.25, pan: pan)
    }

    /// Puts one step into a longer sound, on the side of `pan`. `level` is for its loudest sample.
    private static func set(_ clip: inout Clip, _ step: Clip, at: Float, level: Float, pan: Float) {
        let first = Int(at * rate), gain = level / max(step.peak, 1e-6)
        for i in 0 ..< max(0, min(step.count, clip.count - first)) {
            clip.left[first + i] += (pan > 0 ? step.right[i] : step.left[i]) * gain
            clip.right[first + i] += (pan > 0 ? step.left[i] : step.right[i]) * gain
        }
    }

    /// Crumbs of bark trickling down the trunk, further below with every tap.
    private static func trickle(_ clip: inout Clip, _ noise: inout Noise, _ wood: [[Float]], _ claws: [[Float]],
                                from: Float, to: Float, taps: Int, level: Float) {
        var gesture = Noise(seed: UInt64(noise.index(1 << 20)))
        for _ in 0 ..< taps {
            // Many at first, then one by one.
            let t = gesture.unit(), at = from + (to - from) * t * t
            let fade = level * (1 - 0.8 * (at - from) / (to - from)) * gesture.range(0.3, 1)
            let pan = gesture.range(-0.6, 0.6), size = gesture.range(1_200, 2_700)
            claw(&clip, &gesture, &noise, claws, at: at, level: fade * 0.8, moss: 0.15 + 0.35 * t, pan: pan)
            knock(&clip, wood[gesture.index(wood.count)], at: at, pitch: gesture.range(1.7, 2.5),
                  body: [(size, 0.0025, 1), (size * 2.2, 0.0014, 0.4)], edge: 0.4, level: fade * 0.4, pan: pan)
        }
    }

    /// A sound of the run at its playing level. Takes differ in gesture, not in loudness.
    static func cue(_ cue: RunCue, take: Int, wood: [[Float]], friction: [Float], crack: [Float]?,
                    claws: [[Float]], creak bough: [Float]?) -> Clip {
        // The steps of one take share a seed, so that only their height changes.
        let slot = cue.slot < RunCue.acornSteps ? 0 : cue.slot
        var noise = Noise(seed: UInt64(11_000 + slot * 31 + take * 977))
        var clip: Clip
        let top: Float
        switch cue {
        case .acorn:
            clip = Clip(seconds: 0.14)
            top = 0.225
            shell(&clip, &noise, wood, at: 0.001, step: cue.slot, level: 1, pan: noise.range(-0.15, 0.15))
            // The cup rocks once on the bark.
            shell(&clip, &noise, wood, at: noise.range(0.026, 0.038), step: cue.slot, level: 0.2,
                  pan: noise.range(-0.2, 0.2))

        case .trail:
            clip = Clip(seconds: 0.55)
            top = 0.31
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
            top = 0.38
            for (at, level) in [(0.004, 1.0), (noise.range(0.235, 0.27), 0.72)] as [(Float, Float)] {
                knock(&clip, wood[noise.index(wood.count)], at: at, pitch: noise.range(0.32, 0.4),
                      body: [(noise.range(165, 185), 0.042, 1), (noise.range(390, 430), 0.028, 0.65),
                             (noise.range(760, 840), 0.012, 0.2)], edge: 0.1, level: level)
                burst(&clip, &noise, at: at, decay: 0.014, low: 180, high: 900, level: level * 0.55)
            }

        case .speed:
            clip = Clip(seconds: 1.5)
            top = 0.34
            // A quick breath in through the nose and out again.
            for (start, seconds, low, high, level) in [(0.004, 0.17, 900, 3_400, 0.55), (0.21, 0.26, 420, 2_000, 0.50)]
                as [(Float, Float, Float, Float, Float)] {
                var throat = Band(low * noise.range(0.9, 1.1), high), breath = [Float](repeating: 0, count: Int(seconds * rate))
                for i in breath.indices {
                    let t = Float(i) / Float(breath.count)
                    breath[i] = throat.process(noise.next()) * powf(sin(.pi * powf(t, 0.7)), 1.5)
                }
                lay(&clip, breath, at: start, level: level)
            }
            // The wind takes hold as the pace goes up.
            var air = Band(260, 1_500), rush = [Float](repeating: 0, count: Int(1.3 * rate))
            var gustiness: Float = 1, aim: Float = 1
            for i in rush.indices {
                if i % 1_200 == 0 { aim = noise.range(0.55, 1) }
                gustiness += (aim - gustiness) * 0.0012
                let t = Float(i) / Float(rush.count)
                rush[i] = air.process(noise.next()) * gustiness * min(t / 0.35, 1) * (t < 0.35 ? 1 : cos(.pi / 2 * (t - 0.35) / 0.65))
            }
            lay(&clip, rush, at: 0.15, level: 0.42)
            // The heart, quicker than when it finds a rest.
            var beat = noise.range(0.10, 0.13), strength: Float = 1
            while beat < 1.25 {
                for (gap, level) in [(0, 1), (0.085, 0.6)] as [(Float, Float)] {
                    knock(&clip, wood[noise.index(wood.count)], at: beat + gap, pitch: noise.range(0.32, 0.4),
                          body: [(noise.range(150, 175), 0.026, 1), (noise.range(330, 380), 0.018, 0.7)],
                          edge: 0.05, level: 0.9 * strength * level)
                    burst(&clip, &noise, at: beat + gap, decay: 0.010, low: 160, high: 700, level: strength * level)
                }
                beat += noise.range(0.205, 0.225)
                strength *= 0.84
            }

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
            top = 0.57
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
            top = 0.47
            var slide = drawn(&noise, friction, seconds: 0.9, from: 7_500, to: 2_600)
            for i in slide.indices {
                let t = Float(i) / rate
                slide[i] *= min(0.12 + t / 0.11, 1) * min((0.9 - t) / 0.14, 1) * (1 - 0.35 * t)
            }
            // It swells in behind the thud of the blow that caused it, and does not cover it.
            lay(&clip, slide, at: 0, level: 0.8)
            // Claws catch a ridge and tear free.
            var at: Float = 0.07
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
            top = 0.52
            set(&clip, paw(UInt64(12_001 + take), moss: 0.1, wood: wood, claws: claws), at: 0.001, level: 1, pan: -1)
            set(&clip, paw(UInt64(12_011 + take), moss: 0.1, wood: wood, claws: claws), at: noise.range(0.012, 0.022), level: 0.8, pan: 1)
            // The claws take the weight and bite a little further.
            burst(&clip, &noise, at: 0.022, decay: 0.012, low: 600, high: 3_500, level: 0.22)

        case .leap:
            clip = Clip(seconds: 0.45)
            top = 0.42
            // Hands and feet scrabble for the edge, closer and closer, and the last shove is the
            // hardest. Then nothing: the air of the leap is the mix's to bring.
            var step: Float = 0.001, gap = noise.range(0.034, 0.042)
            for n in 0 ..< 4 {
                let side: Float = n % 2 == 0 ? -1 : 1, level = 0.45 + 0.1 * Float(n)
                set(&clip, paw(UInt64(12_101 + take * 11 + n), moss: 0, wood: wood, claws: claws), at: step, level: level, pan: side)
                step += gap
                gap *= 0.78
            }
            set(&clip, feet(UInt64(12_201 + take), moss: 0, wood: wood, claws: claws), at: step, level: 1, pan: -1)
            var shove = drawn(&noise, friction, seconds: 0.075, from: 3_000, to: 6_500)
            for i in shove.indices { shove[i] *= sin(.pi * Float(i) / Float(shove.count)) }
            lay(&clip, shove, at: step - 0.02, level: 0.38)
            trickle(&clip, &noise, wood, claws, from: step + 0.05, to: 0.42, taps: 5, level: 0.20)

        case .land:
            clip = Clip(seconds: 1.4)
            top = 0.52
            // Both hands, then both feet with the weight of the leap behind them.
            set(&clip, paw(UInt64(12_301 + take), moss: 0, wood: wood, claws: claws), at: 0.001, level: 0.85, pan: -1)
            set(&clip, paw(UInt64(12_311 + take), moss: 0, wood: wood, claws: claws), at: noise.range(0.012, 0.022),
                level: 0.75, pan: 1)
            let down = noise.range(0.095, 0.115)
            set(&clip, feet(UInt64(12_321 + take), moss: 0, wood: wood, claws: claws), at: down, level: 1, pan: -1)
            // The trunk takes the load, and the wood in it complains a little.
            knock(&clip, wood[noise.index(wood.count)], at: down, pitch: 0.3,
                  body: [(noise.range(130, 160), 0.055, 1), (noise.range(280, 330), 0.035, 0.8),
                         (noise.range(480, 560), 0.018, 0.4)], edge: 0.05, level: 0.55)
            burst(&clip, &noise, at: down, decay: 0.018, low: 160, high: 750, level: 1.6)
            var slide = drawn(&noise, friction, seconds: 0.16, from: 6_000, to: 2_200)
            for i in slide.indices { slide[i] *= 1 - Float(i) / Float(slide.count) }
            lay(&clip, slide, at: down + 0.004, level: 0.26)
            trickle(&clip, &noise, wood, claws, from: down + 0.09, to: 1.3, taps: 17, level: 0.34)

        case .ended:
            clip = Clip(seconds: 2.0)
            top = 0.34
            // The wood settles: one low creak, then a few last crumbs and a leaf.
            var creak = drawn(&noise, friction, seconds: 0.7, from: 1_100, to: 450)
            for i in creak.indices { creak[i] *= sin(.pi * Float(i) / Float(creak.count)) }
            lay(&clip, creak, at: 0.01, level: bough == nil ? 0.75 : 0.4)
            if let bough {
                let first = noise.index(max(1, bough.count - Int(0.8 * rate)))
                var strain = Array(bough[first ..< min(bough.count, first + Int(0.8 * rate))]), dull = LowPass(1_900)
                for i in strain.indices { strain[i] = dull.process(strain[i]) * sin(.pi * Float(i) / Float(strain.count)) }
                lay(&clip, strain, at: 0.02, level: 0.7)
            }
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
        // Rounds off the tallest splinters, so the body of a sound is loud at the same peak. A break
        // most of all.
        clip = clip.firm(cue == .breakLimb ? 3.6 : 3).levelled(peak: top)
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

    /// Air past the ears: a low push, and above it the rush that grows with the pace. Neither is
    /// even, for the head breaks the stream. The lengths differ so that the loops do not align.
    static func air(low: Bool) -> Clip {
        let seconds = low ? 14.3 : 11.9
        var noise = Noise(seed: low ? 61 : 97)
        let fade = Int(rate / 2)
        var clip = Clip(seconds: seconds + 0.5)
        var bands = (0 ..< 3).map { _ in low ? Band(95, 520) : Band(520, 2_300) }
        // Takes the hiss off, so that it stays air on a small speaker.
        var tops = (0 ..< 2).map { _ in LowPass(low ? 1_100 : 3_400) }
        var push: [Float] = [1, 1], aim: [Float] = [1, 1], hold = [0, 0]
        for i in 0 ..< clip.count {
            let shared = bands[2].process(noise.next()) * 0.7
            for ear in 0 ..< 2 {
                if hold[ear] == 0 {
                    aim[ear] = noise.range(0.62, 1.38)
                    hold[ear] = Int(noise.range(0.05, 0.30) * rate)
                }
                hold[ear] -= 1
                push[ear] += (aim[ear] - push[ear]) * 0.0007
                let value = tops[ear].process(shared + bands[ear].process(noise.next()) * 0.75) * push[ear]
                if ear == 0 { clip.left[i] = value } else { clip.right[i] = value }
            }
        }
        return clip.loopable(fade: fade)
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
        func soft(_ x: [Float]) -> [Float] { x.map { 2.8 * rms * tanh($0 / (2.8 * rms)) } }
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
        return muffled(drops, 6_500).firm(2.6).levelled(peak: 0.74)
    }

    /// The crowd of drops that a heavier shower adds, swelling and easing as the gusts shake it.
    static func downpour() -> Clip {
        let seconds: Float = 13.7
        var clip = around(seconds) { clip in
            var noise = Noise(seed: 1_303)
            leafDrops(&clip, &noise, seconds: seconds, perSecond: 190)
        }
        swell(&clip, [(2, 0.16), (5, 0.1)])
        return rounded(muffled(clip, 5_500), rms: SoundBank.bedLevel)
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
        return rounded(clip, rms: SoundBank.bedLevel)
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
        }.firm(2.0).levelled(peak: 0.85)
    }

    /// The wood after dark: a slow wind in the leaves and a twig far off now and then. The
    /// recordings hold no owl, and none is made up.
    static func night() -> Clip {
        let seconds: Float = 37.7
        var wind = muffled(muffled(bed(seconds: Double(seconds), seed: 1_601, low: 90, high: 520, shimmer: 0.12,
                                       gusts: [(2, 0.3), (3, 0.18), (7, 0.08)]), 900), 1_800).levelled(rms: 0.1)
        let far = around(seconds) { clip in
            var noise = Noise(seed: 1_607)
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
        return rounded(wind, rms: SoundBank.bedLevel)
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
        return Clip(left: dull(forest.left), right: dull(forest.right)).levelled(rms: 0.7 * SoundBank.woodLevel)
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
