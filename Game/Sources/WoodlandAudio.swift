import AVFoundation
#if canImport(CoreHaptics)
import CoreHaptics
#endif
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
/// `needles.wav` and `dawn.wav` are loops, `robin.wav`, `bee.wav` and `snow.wav` single sounds.
/// `birds.wav` holds single far calls, five seconds each. Without it no bird calls by itself.
/// Any of them may also be an `.m4a`, which is a sixth of the size. It is unpacked once, while loading.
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
    func surroundings(_ around: Surroundings) { conductor.surroundings(around) }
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

    /// Set every frame: where the squirrel's head is. Near sounds are placed round it.
    func listen(_ ear: Ear) { conductor.listen(ear) }

    /// A robin sings one phrase from its perch, in metres from the foot of the tree being climbed.
    /// `RobinSong.phrase` tells how long it lasts and how long the bird then waits. A bird that opens its
    /// beak by a clock of its own says how long, and the song is chosen and trimmed to fit.
    func sing(at place: SIMD3<Float>, phrase: Int, lasting: Float? = nil) {
        conductor.queue.async { [conductor] in conductor.sing(at: place, phrase: phrase, lasting: lasting) }
    }
    /// The robin has noticed something and breaks off.
    func hush() { conductor.queue.async { [conductor] in conductor.hushSong() } }
    /// Its wings as it leaves. The song stops with them. `towards` is its speed in metres per second.
    func takeOff(at place: SIMD3<Float>, towards: SIMD3<Float> = .zero) {
        conductor.queue.async { [conductor] in conductor.takeOff(at: place, towards: towards) }
    }
    /// Set every frame while a bee is about, and once to nil when it has gone. `speed` is in metres per second.
    /// A bee that sits still is silent.
    func bee(at place: SIMD3<Float>?, speed: Float = 0) { conductor.bee(at: place, speed: speed) }
    /// Another squirrel is cross and barks once. `number` counts its barks, so that each is another one.
    func bark(at place: SIMD3<Float>, number: Int) {
        conductor.queue.async { [conductor] in conductor.bark(at: place, number: number) }
    }
    /// The squirrel has seen a marten and scolds.
    func scold() { conductor.queue.async { [conductor] in conductor.scold() } }
    /// A limb strains, or a clump of snow slides off one. Strength and amount run from 0 to 1.
    func creak(at place: SIMD3<Float>, strength: Float = 1) {
        conductor.queue.async { [conductor] in conductor.creak(at: place, strength: strength) }
    }
    func snowfall(at place: SIMD3<Float>, amount: Float = 1) {
        conductor.queue.async { [conductor] in conductor.snowfall(at: place, amount: amount) }
    }

    /// Whether the phone answers the large moments, and whether it also answers each paw. Leave
    /// `paws` off while the phone is steered by tilting it.
    func feel(_ moments: Bool, paws: Bool) {
        conductor.queue.async { [conductor] in conductor.feel(moments, paws: paws) }
    }
    /// True where `feel` does anything. Elsewhere the game keeps its own simpler tap.
    static var canFeel: Bool { PawTouch.supported }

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
    /// How strongly the phone answers, or nil where it stays still. Steering is off or has just begun at
    /// each of these, so that nothing here can spoil a turn by tilt.
    var touch: Float? {
        switch self {
        case .breakLimb: return 0.95
        case .land: return 0.55
        case .recovered: return 0.40
        case .slip: return 0.34
        default: return nil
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
    /// Snow under this paw where the game knows it, beyond what the surroundings say.
    let snow: Float
    /// Ice, water and wet leaves under this paw, or under the body where the claws tore loose.
    private(set) var ice: Float = 0, wet: Float = 0, leaves: Float = 0
    /// The game has looked at this very place, so what the surroundings say of the bark in general does not count.
    private(set) var known = false
    /// What the claws tore loose on, and nil for any other contact.
    enum Slippery: Int, CaseIterable, Sendable { case ice, moss, leaves, snow }
    private(set) var slippery: Slippery?

    init(moss: Float = 0, side: Float = 0, strength: Float = 1, loose: Float = 0, snow: Float = 0) {
        self.snow = snow.isFinite ? min(max(snow, 0), 1) : 0
        self.moss = moss.isFinite ? min(max(moss, 0), 1) : 0
        self.side = side.isFinite ? min(max(side, -1), 1) : 0
        self.strength = strength.isFinite ? min(max(strength,0),1) : 0
        self.loose = loose.isFinite ? min(max(loose,0),1) : 0
    }

    /// The same place with the year on it: what `Patch` and `Season` have there, as the picture shows it.
    /// `skid` is the patch on which the claws have just let go.
    func lying(_ patches: [Patch], _ season: Season, at hold: Climb.Hold, skid: Patch? = nil) -> ContactSurface {
        // Snow clings to the side the weather comes from, and most of the bark is bare even then.
        var snow = 0.35 * season.snow * Season.weathered(hold.angle, from: season.windFrom, lee: 0.15)
        var ice = 0.12 * season.frost * (1 - season.snow), leaves: Float = 0, wet = season.wet(at: hold.angle), moss = self.moss
        for patch in patches where abs(hold.height - patch.height) < patch.halfLength {
            let here = patch.cover(hold.height, hold.angle) * patch.shown(season)
            switch patch.kind {
            case .moss: (moss, wet) = (max(moss, 0.9 * patch.cover(hold.height, hold.angle)), max(wet, here * season.wet))
            case .seep: (ice, wet) = (max(ice, here * season.frost * (1 - season.thaw)), max(wet, here * max(season.wet, season.thaw)))
            case .drift: snow = max(snow, here)
            case .leaves: leaves = max(leaves, here)
            }
        }
        // It has no blow behind it, so its strength is that of the turn.
        var out = ContactSurface(moss: moss, side: side, strength: skid == nil ? strength : 0.8, loose: loose, snow: snow)
        if let skid {
            switch skid.kind {
            case .moss: out.slippery = .moss
            case .seep: out.slippery = season.frost > season.wet ? .ice : .moss
            case .drift: out.slippery = .snow
            case .leaves: out.slippery = .leaves
            }
        }
        (out.ice, out.wet, out.leaves, out.known) = (min(1, ice), min(1, wet), min(1, leaves), true)
        return out
    }
    /// The same in a whole run, which also knows its year and the patches of its tree.
    init(_ contact: Contact, in run: Ascent, growth: (_ angle: Float, _ height: Float) -> Float,
         relief: ((_ angle: Float, _ height: Float) -> Float)? = nil, season: Season? = nil) {
        let plain = ContactSurface(contact, in: run.climb, growth: growth, relief: relief)
        guard run.kind == .endless, contact != .finish, contact != .clear, contact != .collision else { self = plain; return }
        let loose = contact == .scrape ? run.skid.flatMap { $0.tick == run.ticks ? $0 : nil } : nil
        self = plain.lying(run.patches, season ?? Season(metres: Float(run.metres), seed: run.seed), at: Self.hold(contact, run.climb), skid: loose?.patch)
    }
    /// Where a contact is felt: under the paw that lands, and under the body when it drags.
    static func hold(_ contact: Contact, _ run: Climb) -> Climb.Hold {
        switch contact {
        case .left: run.leftHold
        case .right: run.rightHold
        case .hind: run.steps?.leftFoot.hold ?? .init(height: run.height, angle: run.angle)
        default: .init(height: run.height, angle: run.angle)
        }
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
        /// Limbs that burst in the fire, beside the crack itself.
        case embers
        /// Players taken in turn, each cutting off its own previous sound.
        var players: Int {
            switch self {
            // Three sounds to a bound and six bounds a second, some with a crumb that falls after.
            case .grips: return 10
            case .scrapes: return 2
            case .impacts: return 3
            case .finds: return 6
            case .moments: return 3
            case .calls, .embers: return 2
            }
        }
    }

    struct Cue {
        let buffer: AVAudioPCMBuffer
        var volume: Float
        let voice: Voice
        /// Turns a sound rendered in the middle towards one ear, from -1 to 1.
        var side: Float = 0
        /// A limb that breaks takes with it whatever was dragging on it, and the steps before it.
        var endsScrape = false
        /// The take in the bank that a step was made from. The step itself is never the same twice.
        var source: AVAudioPCMBuffer?
        /// Whether more than bark is heard under the paw.
        var dressed = false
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
                      rush: Float = 0, boosted: Bool = false, wet: Float = 0, ground: Surroundings = Surroundings(),
                      from bank: SoundBank) -> Cue? {
        var cue = chosen(contact, surface, at: now, speed: speed, rush: rush, boosted: boosted, wet: wet, ground: ground, from: bank)
        // The bark draws back from a fire. A blow does not.
        if contact != .collision && contact != .finish { cue?.volume *= ground.aside }
        return cue
    }
    private mutating func chosen(_ contact: Contact, _ surface: ContactSurface, at now: TimeInterval, speed: Float,
                                 rush: Float, boosted: Bool, wet: Float, ground: Surroundings, from bank: SoundBank) -> Cue? {
        let wet = surface.known ? surface.wet : wet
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
            var touch = varied(surface, rush: rush, wet: wet, ground: ground)
            touch.under = under(bank.grip(right: right, take: random.index(SoundBank.gripTakes),
                                          growth: growth(surface.moss), boosted: boosted))
            let buffer = bank.touched(source, touch, right: right)
            return Cue(buffer: buffer, volume: volume, voice: .grips, source: source, dressed: !touch.layers.isEmpty)
        case .hind:
            guard now - lastHind > 0.05 else { return nil }
            lastHind = now
            // Both feet at once push off with the weight of the body, softer than claws that catch.
            let source = bank.foot(take: take(2, of: SoundBank.footTakes), growth: growth(surface.moss))
            var touch = varied(surface, rush: rush, wet: wet, ground: ground)
            touch.under = under(bank.foot(take: random.index(SoundBank.footTakes), growth: growth(surface.moss)))
            // Either foot may be the first.
            touch.mirrored = random.unit() < 0.5
            return Cue(buffer: bank.touched(source, touch, right: touch.mirrored),
                       volume: (0.20 + 0.06 * speed + 0.07 * min(rush, 1)) * jitter(Self.feetSpread) * give(now), voice: .grips, source: source,
                       dressed: !touch.layers.isEmpty)
        case .scrape:
            guard now - lastScrape > 0.12 else { return nil }
            lastScrape = now
            brace(at: now)
            // Claws that find no hold on ice, snow, moss or wet leaves do not sound of bark.
            if let ground = surface.slippery {
                return Cue(buffer: bank.skid(ground, take: random.index(SoundBank.skidTakes)),
                           volume: (0.20 + 0.26 * surface.strength) * jitter(0.12), voice: .scrapes, side: 0.6 * surface.side)
            }
            let options = surface.side < -0.33 ? bank.scrapesLeft
                : surface.side > 0.33 ? bank.scrapesRight : bank.scrapesCentre
            var buffer = pick(options)
            let dull = max(wet, 0.8 * ground.snow)
            if dull > 0 {buffer = bank.damped(buffer,wet:dull)}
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
    private mutating func varied(_ surface: ContactSurface, rush: Float, wet: Float, ground: Surroundings) -> Touch {
        var touch = Touch()
        touch.pitch = 1 + 0.09 * random.next() + 0.03 * min(rush, 1)
        // At a walk the soft pad carries the step, and the claws come out with the pace.
        touch.tilt = 0.50 * random.next() + 0.50 * min(rush, 1) - 0.35 - 0.5 * surface.moss
        touch.lean = random.next()
        touch.press += 0.9 * (1 - min(rush, 1))
        // A smooth bark has no plates that could tremble or crumble.
        let dry = (1 - surface.moss) * (1 - 0.8 * wet) * (1 - 0.92 * ground.smooth)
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
        dress(&touch, surface, dry: dry, rush: rush, ground: ground)
        if ground.near > 0 {
            // Two trunks at three to seven metres, others at every step. Snow and fog send next to nothing back.
            let share = ground.near * (1 - 0.7 * ground.snow) * (1 - 0.5 * ground.fog)
            for side in [Float(-1), 1] {
                let metres = random.range(3, 7), level = share * 0.30 / metres
                touch.echo.append((Int(metres * 2 / 343 * Float(SoundBank.sampleRate)), level * (1 - 0.35 * side), level * (1 + 0.35 * side)))
            }
        }
        return touch
    }

    /// What another bark, snow or ice adds to a step. Draws nothing on a bare oak.
    private mutating func dress(_ touch: inout Touch, _ surface: ContactSurface, dry: Float, rush: Float, ground: Surroundings) {
        if ground.pine > 0 {
            // Thin orange scales lift under the claws, and some of them come off.
            touch.pitch *= 1 - 0.05 * ground.pine
            touch.tilt -= 0.12 * ground.pine
            if random.unit() < ground.pine * dry * 0.62 {
                touch.layers.append(.init(kind: .flake, take: random.index(StepLayer.takes), level: random.range(0.22, 0.52), late: random.index(700)))
            }
            if touch.crumb == nil, random.unit() < ground.pine * dry * 0.12 {
                touch.crumb = (random.index(SoundBank.crumbs), random.range(0.12, 0.30))
            }
        }
        if ground.birch > 0 {
            // Smooth and tight like paper on a drum: little pad, small bright claws.
            touch.pitch *= 1 + 0.13 * ground.birch
            touch.tilt += 0.45 * ground.birch
            touch.press -= 0.5 * ground.birch
        }
        if ground.smooth > 0 {
            // Cherry and beech are a hard skin over hard wood: a short dry tick, and a slide before the hold.
            touch.pitch *= 1 + 0.07 * ground.smooth
            touch.tilt += 0.30 * ground.smooth
            touch.press -= 0.7 * ground.smooth
            if random.unit() < 0.5 * ground.smooth * (1 - surface.moss) {
                touch.layers.append(.init(kind: .skin, take: random.index(StepLayer.takes), level: random.range(0.14, 0.34), late: random.index(300)))
            }
        }
        if touch.wet > 0.25, random.unit() < surface.moss * touch.wet {
            touch.layers.append(.init(kind: .squelch, take: random.index(StepLayer.takes), level: random.range(0.35, 0.7), late: 60 + random.index(500)))
        }
        if surface.leaves > 0, random.unit() < surface.leaves {
            touch.muffle = 0.35
            touch.layers.append(.init(kind: .leaf, take: random.index(StepLayer.takes), level: random.range(0.4, 0.75), late: random.index(300)))
        }
        // Snow lies in patches, so a paw is on it or not.
        let cover = surface.known ? surface.snow : max(ground.snow, surface.snow)
        if cover > 0, random.unit() < cover {
            let kind: StepLayer.Kind = ground.thaw > 0 && random.unit() < ground.thaw ? .slush : random.unit() < ground.crust ? .crust : random.unit() < ground.packed ? .packed : .powder
            touch.muffle = kind == .powder ? 0.85 : 0.6
            touch.layers.append(.init(kind: kind, take: random.index(StepLayer.takes), level: random.range(0.55, 0.9), late: random.index(160)))
        }
        let ice = surface.known ? surface.ice : ground.ice
        if ice > 0, random.unit() < ice {
            touch.tilt += 0.25 * ice
            touch.layers.append(.init(kind: .ice, take: random.index(StepLayer.takes), level: random.range(0.25, 0.5), late: random.index(240)))
            // On a clear sheet the claws scratch before they bite.
            if surface.known, ice > 0.4, random.unit() < 0.7 {
                touch.layers.append(.init(kind: .scratch, take: random.index(StepLayer.takes), level: random.range(0.3, 0.6), late: 40 + random.index(300)))
            }
        }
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
    /// What lies on the bark or comes off it.
    var layers: [StepLayer] = []
    /// How far snow swallows the claws.
    var muffle: Float = 0
    /// What the nearest trunks send back: samples of delay and the share that returns to each ear.
    var echo: [(late: Int, left: Float, right: Float)] = []
}

/// Something under a paw besides the bark: a take, its level against the step and samples of delay.
struct StepLayer: Equatable, Sendable {
    enum Kind: Int, CaseIterable, Sendable {
        case flake, powder, crust, packed, ice
        /// A hard scratch over ice, water pressed out of moss, wet leaves, slush, and claws that slide on smooth bark.
        case scratch, squelch, leaf, slush, skin
    }
    static let takes = 12
    let kind: Kind
    let take: Int
    let level: Float
    let late: Int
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
    /// When each call was last heard. None comes back within a minute.
    private var heard = [Int: Float](), clock: Float = 0

    init(seed: UInt64) {
        random = Noise(seed: seed)
        wait = random.range(5, 14)
    }

    mutating func cue(_ dt: Float, _ levels: MixLevels, from bank: SoundBank) -> ContactCues.Cue? {
        guard !bank.calls.isEmpty else { return nil }
        wait -= dt
        clock += dt
        guard wait <= 0 else { return nil }
        let around = levels.around
        guard around.night < 0.6, around.rain < 0.2, levels.ambience > 0.8, levels.aloft == 0, around.winter < 0.5, around.snow < 0.5 else {
            wait = random.range(3, 8)
            return nil
        }
        // More of them at first and last light, when the sky is neither day nor night.
        let twilight = min(1, around.night * 4)
        wait = random.range(14, 38) * (1 - 0.4 * twilight) * (1 + 0.8 * around.autumn)
        let first = random.index(bank.calls.count)
        guard let call = (0 ..< bank.calls.count).map({ (first + $0) % bank.calls.count }).first(where: { clock - heard[$0, default: -99] > 60 }) else { return nil }
        heard[call] = clock
        return ContactCues.Cue(buffer: bank.calls[call], volume: random.range(0.05, 0.13) * (1 - 0.6 * around.fog) * around.aside, voice: .calls,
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
    /// The weather, the year, the hour and the kind of tree as they are drawn. The voice of a kind goes over into
    /// that of the next tree in a leap.
    init(_ pose: ViewPose) {
        let endless = pose.course.top == .broken, metres = pose.climbed * 3
        self.init(pose.season, hour: endless ? Daylight.hour(metres: pose.climbed) : 12, night: pose.light.skylight.w,
                  rainAhead: endless ? Season(metres: metres + Season.herald, seed: pose.wood).rain : 0)
        let here = pose.course.kind, there = pose.next?.course.kind ?? here
        let u = pose.crossing?.progress ?? 0, over = u * u * (3 - 2 * u)
        func share(_ kind: TreeKind) -> Float { (here == kind ? 1 - over : 0) + (there == kind ? over : 0) }
        (pine, birch, cherry, beech) = (share(.pine), share(.birch), share(.cherry), share(.beech))
        height = pose.course.ground + pose.height
        // One hears it again once the new trunk is there.
        if pose.crossing != nil { near = abs(1 - 2 * over) }
        burn(pose.blaze, finds: pose.crossing == nil && pose.menu <= 0 ? pose.finds : [], height: pose.height, angle: pose.angle)
    }

    /// What the year sounds like where the squirrel is. `rainAhead` is the shower that has reached the next crowns.
    init(_ now: Season, hour: Float, night: Float, rainAhead: Float = 0) {
        self.init()
        let ease = Season.ease, year = now.year
        (rain, wet, snow, snowing, thaw, fog) = (now.rain, now.wet, now.snow, now.snowing, now.thaw, now.fog)
        (wind, gust, crown) = (now.wind, now.gust, now.crown)
        self.night = min(1, max(0, night))
        self.rainAhead = max(now.rain, rainAhead)
        // Frost makes a crust on old snow, and ice where there is none. What still falls is powder.
        (crust, ice) = (now.frost * (1 - now.snowing) * (1 - now.thaw), now.frost * (1 - now.snow))
        packed = 0.5 * now.snow * (1 - now.snowing) * (1 - now.frost)
        naked = 1 - now.leaf
        autumn = ease(1.95, 2.45, year) * (1 - ease(2.85, 3.1, year))
        winter = ease(2.8, 3.1, year) * (1 - ease(3.65, 3.95, year))
        spring = year > 3 ? ease(3.8, 4, year) * 0.5 : (0.5 + 0.5 * ease(0, 0.3, year)) * (1 - ease(1.2, 1.55, year))
        dawn = year == Season.still.year && hour == 12 ? 0 : ease(3.6, 4.8, hour) * (1 - ease(7.5, 9.5, hour))
        (self.year, self.hour) = (year, hour)
        near = 1
    }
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
                    let step = place(inString:find) ?? climb.course.finds.filter {
                        $0.kind == .acorn && $0.trail == find.trail && taken.contains($0.id)}.count-1
                    return (.acorn(step:step),side(find.angle))
                case .heart: return (.heart,side(find.angle))
                case .speed: return (.speed,side(find.angle))
                // Its sound is that of the fire, which comes with it.
                case .fireball: return nil
                }
            case .trail: return (.trail,0)
            case .hurt(let left): return left > 0 ? (.slip,climb.contactSide) : nil
            case .recovered: return (.recovered,0)
            case .broke(let limb): return (.breakLimb,side(climb.course.boughs[limb].angle))
            case .leapt: return (.leap,0)
            case .landed: return (.land,0)
            case .ended: return (.ended,0)
            case .fire(let on): return on ? (.charge,0) : nil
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
    /// Where the nearest limb overhead leaves the trunk, in metres from the foot of the tree.
    private(set) var limb:SIMD3<Float>?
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
            if near > cover {self.limb = Course.radial(limb.angle)*(Course.radius+0.4)+SIMD3(0,limb.height,0)}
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
    /// How far the tree is a pine or a birch. Neither is an oak. Let both glide over a leap.
    var pine, birch: Float
    /// Snow on the bark and all round, how far it has a crust that breaks, how far paws have packed
    /// it, bare ice, and how far all of it is melting.
    var snow, crust, packed, ice, thaw: Float
    /// The seasons. All 0 is a summer's day. In winter the oak and the birch are bare.
    var spring, autumn, winter: Float
    /// 1 from first light until the sun is well up.
    var dawn: Float
    /// Two kinds that count as oaks but have a smooth bark. A beech keeps its dead leaves over winter as an oak does.
    var cherry: Float = 0, beech: Float = 0
    var smooth: Float { cherry + beech }
    /// How far the crowns are without leaves. Trees are bare long after the birds of spring have begun.
    var naked: Float = 0
    /// Mist, snow in the air, and the rain that already falls on the crowns ahead.
    var fog: Float = 0, snowing: Float = 0, rainAhead: Float = 0
    /// The steady breeze, the gust that pushes here, and the one in the crowns ahead, as `Season` has them.
    var wind: Float = 0.2, gust: Float = 0, crown: Float = 0
    /// Trunks near enough to answer. 0 where nothing is known of them.
    var near: Float = 0
    /// Metres above the floor of the wood.
    var height: Float = 40
    /// Where the year is and what the clock says, as `Season` and `Daylight` count. They choose the birds.
    var year: Float = 1.7, hour: Float = 12
    /// The fire on the squirrel as `Blaze` has it: how hot, seconds until the last flame is out, and embers in the hair.
    var heat: Float = 0, flames: Float = 0, embers: Float = 0
    /// A clot of burning resin on the bark close by, in metres from the foot of the tree.
    var clot: SIMD3<Float>?

    init(rain: Float = 0, wet: Float = 0, night: Float = 0, pine: Float = 0, birch: Float = 0,
         snow: Float = 0, crust: Float = 0, packed: Float = 0, ice: Float = 0, thaw: Float = 0,
         autumn: Float = 0, winter: Float = 0, spring: Float = 0, dawn: Float = 0) {
        func unit(_ value: Float) -> Float { value.isFinite ? min(max(value, 0), 1) : 0 }
        self.rain = unit(rain)
        self.wet = unit(wet)
        self.night = unit(night)
        self.pine = unit(pine)
        self.birch = min(unit(birch), 1 - unit(pine))
        self.snow = unit(snow)
        self.crust = unit(crust)
        self.packed = unit(packed)
        self.ice = unit(ice)
        self.thaw = unit(thaw)
        self.autumn = unit(autumn)
        self.winter = unit(winter)
        self.spring = unit(spring)
        self.dawn = unit(dawn)
    }

    var oak: Float { max(0, 1 - pine - birch) }
    /// How far the oak and the birch are without leaves that could stir.
    var bare: Float { max(max(winter, naked), snow) }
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
    /// Seconds for which the mix has been held down.
    private var held: Float = 0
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
    private var hush: Float {
        max(around.night, 0.80 * around.rain, max(0.92 * around.winter, 0.80 * around.snow), 0.45 * around.autumn)
    }
    /// Snow swallows what comes from far off, and so do mist and flakes in the air.
    private var muffled: Float { (1 - 0.45 * around.snow) * (1 - 0.40 * around.fog) * (1 - 0.15 * around.snowing) }
    private var wood: Float { (0.47 - 0.21 * speed - 0.11 * rush + 0.045 * rustle) * (1 - 0.35 * cover) * (1 - lift) * muffled }
    var forest: Float { wood * (1 - hush) }
    /// The same wood without its birds, taking the forest's place so that no hole opens.
    var dusk: Float { wood * hush * (1 - 0.3 * around.night) }
    /// Rain drowns most of the small sounds of the night.
    var nightBed: Float { 0.24 * around.night * (1 - 0.45 * around.snow) * (1 - 0.6 * around.rain) * (1 - lift) }
    /// It rains on between the trees, but there are no leaves about the head for it to drum on.
    private var inAir: Float { 1 - 0.5 * lift }
    /// Drops close to the ears. They follow the rain on the crown, and a few linger on after it.
    var patter: Float { max(0.35 * Self.ease(through / 0.3), 0.07 * dripping * around.wet) * inAir }
    /// Heavier rain is many more drops before it is louder ones.
    var downpour: Float { 0.57 * Self.ease((around.rain - 0.1) / 0.8) * inAir }
    /// The crown overhead. It is heard as soon as the rain begins, before a drop comes through.
    var wash: Float {
        let first = max(0, Self.ease(max(around.rain, around.rainAhead) / 0.25) - Self.ease(through / 0.25))
        return (0.48 * around.rain * around.rain + 0.17 * first) * inAir
    }
    /// Leaves within reach, with the gust that is here.
    var leaves: Float { stir * (around.oak + 0.12 * (1 - around.oak)) * (1 - around.bare) * (1 - 0.4 * around.autumn) }
    private var stir: Float { (0.13 + 0.86 * rustle * rustle) * rustleShare * (1 - 0.72 * min(rush, 1) * (1 - 0.6 * storm)) * (1 - lift) }
    /// Needles hiss as soon as there is any air, long before a leaf turns over.
    var needles: Float {
        (0.26 + 0.52 * max(rustle, 0.6 * coming)) * (1 - 0.35 * around.rain) * (1 - 0.48 * min(rush, 1)) * (1 - 0.3 * cover)
            * (1 - lift) * around.pine * (1 - 0.5 * around.snow)
    }
    /// The small dry leaves of a birch patter in a breath of wind.
    var patterLeaves: Float { (0.15 + 0.62 * rustle) * rustleShare * (1 - 0.70 * min(rush, 1)) * (1 - lift) * around.birch * (1 - around.bare) }
    /// Dead leaves that still hang, or skitter over the bark. Rain takes the crackle out of them. An oak and a beech
    /// keep some all winter, and those rattle.
    var dryLeaves: Float {
        let hanging = around.autumn * (1 - around.pine) * (1 - around.bare)
        let kept = 0.42 * around.bare * max(around.winter, 0.5 * around.autumn) * max(0, around.oak - around.cherry) * (1 - 0.4 * around.snow)
        return (0.06 + 0.60 * rustle) * rustleShare * (1 - 0.70 * min(rush, 1) * (1 - 0.6 * storm)) * (1 - lift) * max(hanging, kept) * (1 - 0.85 * around.wet)
    }
    /// The full chorus of a spring morning, over the birds that the forest always has.
    var chorus: Float {
        0.30 * around.dawn * around.spring * (1 - 0.8 * around.rain) * (1 - 0.35 * min(rush, 1)) * (1 - max(around.winter, around.snow)) * (1 - 0.5 * around.fog) * (1 - lift)
    }
    /// The floor of the wood, far below: litter that stirs, and nothing at all from under snow.
    var floor: Float {
        0.16 * exp(-max(0, around.height) / 22) * (0.5 + 0.5 * max(rustle, coming)) * (1 - 0.9 * around.snow) * (1 - 0.6 * around.rain)
            * (1 - 0.5 * min(rush, 1)) * (1 - 0.5 * lift)
    }
    /// The crowns of the wood around, with the gust that is still coming. In a leap they are all
    /// that is left of the wood, far below.
    var crowns: Float {
        (0.125 + 0.42 * max(coming, 0.6 * rustle) + 0.22 * storm) * rustleShare * (1 - 0.64 * min(rush, 1) * (1 - 0.85 * storm)) * (1 - 0.4 * cover) * (1 + 0.5 * open) * (1 - lift)
            * (1 - 0.5 * around.pine) * (1 - 0.5 * around.bare * (1 - around.pine)) * muffled + 0.09 * lift
    }
    /// The wind in whatever stands here, leaves or none.
    var stirring: Float { rustle * (1 - lift) }
    /// A gust of the season, here or in the next crowns, by how hard the season blows. The pace takes the small
    /// sounds of the wind away, but not this.
    var storm: Float { min(1, max(around.gust, around.crown) * (0.45 + around.wind)) }
    /// Silent until something of the wind is known.
    private var rustleShare: Float { min(1, 6 * max(rustle, coming)) * (1 - 0.35 * around.rain) }
    /// How far the rain has stopped, leaving the drips to be heard.
    private var dripping: Float { 1 - Self.ease(around.rain / 0.3) }
    var drips: Float { 0.26 * min(1, 1.4 * max(around.wet, 0.8 * around.thaw)) * dripping * (1 - lift) }
    private static func ease(_ x: Float) -> Float {
        let t = min(max(x, 0), 1)
        return t * t * (3 - 2 * t)
    }

    /// Every loop with its level in one ear, in the order the graph plays them.
    func beds(_ bank: SoundBank, _ weather: WeatherLoops, channel: Int) -> [(loop: AVAudioPCMBuffer, level: Float)] {
        var levels = gains
        // The same share of what the graph plays there, which has given way like all the others.
        levels[2] *= ear(channel)
        return zip(bank.beds + weather.beds, levels).map { ($0, $1) }
    }
    /// The first three of them, which every climb has.
    func dry(_ channel: Int) -> [Float] {
        let levels = gains
        return [levels[0], levels[1], levels[2] * ear(channel)]
    }
    /// One for each of `SoundBank.beds`, then one for each of `WeatherLoops.beds`.
    var gains: [Float] {
        let wood = [forest, lowAir, highAir, dusk, nightBed, patter, downpour, wash, drips, leaves, crowns,
                    needles, patterLeaves, dryLeaves, chorus, floor]
        let fire = [roar, flare], all = wood.map { $0 * around.aside } + fire
        // Where a gale, rain and birds crowd they give way to each other, all alike, so that a break and the claws keep
        // their room under full scale. A calm wood is left as it is.
        let sum = zip(all, Self.weights).reduce(Float(0)) { $0 + $1.0 * $1.1 }
        // Flames are louder than the wood that they push aside, and get some room of their own.
        let crowd = Self.crowd + 0.07 * around.heat
        guard sum > crowd else { return all }
        let room = (crowd + 0.15 * (sum - crowd)) / sum
        // What has drawn back from the fire already has made that room.
        return wood.map { $0 * min(room, around.aside) } + fire.map { $0 * room }
    }
    /// How loud each loop is by itself, in the same order.
    private static let weights: [Float] = [0.15, 0.17, 0.15, 0.18, 0.14, 0.06, 0.06, 0.11, 0.03, 0.05, 0.15, 0.13, 0.06, 0.06, 0.13, 0.07, 0.17, 0.17]
    private static let crowd: Float = 0.16
    /// The flames about the body. They stand up when it is slow, and the pace and a leap tear at them.
    var roar: Float { around.heat * (0.62 + 0.14 * min(rush, 1)) * (1 - 0.3 * lift) }
    var flare: Float { around.heat * ((0.10 + 0.40 * min(rush, 1) + 0.10 * abs(turn)) * (1 - lift) + (0.42 + 0.30 * swell) * lift) }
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
    func airLevel(_ channel:Int) -> Float { highAir * ear(channel) }
    /// Stereo AVAudioPlayerNode.pan attenuates the far ear linearly.
    private func ear(_ channel:Int) -> Float { 1-max(0,channel==0 ? balance : -balance) }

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
            // The game lets the kind of tree glide by itself. This only takes off the steps between frames.
            (around.year, around.hour) = (surroundings.year, surroundings.hour)
            (around.flames, around.embers, around.clot) = (surroundings.flames, surroundings.embers, surroundings.clot)
            for (path, tau) in Self.slow { follow(&around[keyPath: path], surroundings[keyPath: path], dt, tau: tau) }
        }
        // A straight run of fixed length, so that the bed is wholly back when it says.
        aloft = flight == nil ? max(0, aloft - dt / Self.landing) : min(1, aloft + dt / Self.takeOff)
        // The air is loudest half way across.
        let across = flight.map { $0.isFinite ? sin(.pi * min(max($0, 0), 1)) : 0 } ?? 0
        approach(&swell, across, dt, tau: 0.1)
        approach(&surge, boosted ? 1 : 0, dt, tau: 0.2)
        // Between limbs that burst one after the other the fire must not go out: it bows to each and flares up again.
        held = ducked ? held + dt : 0
        let hot = around.heat > 0.5, bowed = ducked && !(hot && held > 0.24)
        let bed: Float = running ? (bowed ? 0.45 : 1) : 0
        approach(&ambience, bed, dt, tau: bed > ambience ? (hot ? 0.13 : 0.4) : 0.05)
        approach(&contacts, contactsOpen ? 1 : 0, dt, tau: 0.03)
        approach(&speed, air.pace, dt, tau: 0.15)
        approach(&proximity,air.proximity,dt,tau:0.045)
        approach(&direction,air.side,dt,tau:0.045)
        // Leaves never rest, so their own breeze goes on under the gusts that push. The harder the season blows, the
        // more of both there is.
        let blow = 1 + 0.6 * (around.wind - 0.2)
        approach(&rustle,1 - (1 - min(1, air.rustle * blow)) * (1 - 0.9 * around.gust),dt,tau:0.10)
        approach(&coming,1 - (1 - min(1, air.coming * blow)) * (1 - 0.9 * around.crown),dt,tau:0.25)
        approach(&turn,air.turn,dt,tau:0.09)
        approach(&cover,air.cover,dt,tau:0.06)
        approach(&open,air.open,dt,tau:0.3)
        approach(&rush,air.rush.isFinite ? min(max(air.rush,0),1.4) : 0,dt,tau:0.15)
    }

    private static var slow: [(WritableKeyPath<Surroundings, Float>, Float)] {
        [(\.pine, 0.3), (\.birch, 0.3), (\.snow, 0.6), (\.crust, 0.3), (\.packed, 0.3), (\.ice, 0.3), (\.thaw, 1),
         (\.autumn, 0.5), (\.winter, 0.5), (\.spring, 0.8), (\.dawn, 1.5), (\.cherry, 0.3), (\.beech, 0.3), (\.naked, 0.5),
         (\.fog, 1), (\.snowing, 1), (\.rainAhead, 0.5), (\.wind, 1), (\.gust, 0.12), (\.crown, 0.12), (\.near, 0.15), (\.height, 0.3), (\.heat, 0.04)]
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

// MARK: - Sounds with a place

/// The squirrel's head in the wood, in metres from the foot of the tree being climbed. It follows the
/// animal and never the camera, so a change of view leaves every sound where it was.
struct Ear: Equatable, Sendable {
    typealias V = SIMD3<Float>
    var place: V
    /// Where the player looks: up the trunk and into it at once, in both views. `right` is the right of the picture.
    var ahead, up, right: V
    /// Which tree everything is measured from, and its foot as seen from the one before.
    var tree = 0
    var foot = V.zero

    init(angle: Float, height: Float, out: Float = Course.radius + 0.12) {
        let radial = Course.radial(angle), axis = V(0,1,0)
        place = radial * out + axis * height
        ahead = simd_normalize(axis - radial)
        up = simd_normalize(axis + radial)
        right = Course.tangent(angle)
    }

    init(_ run: Ascent) {
        guard let leap = run.crossing else {
            self.init(angle: run.climb.angle, height: run.climb.height)
            tree = run.tree
            return
        }
        // A plain arc is near enough for the ear.
        let u = min(1, max(0, leap.progress)), t = u * u * (3 - 2 * u), out = Course.radius + 0.12
        self.init(angle: leap.goal.angle + Climb.wrap(leap.launch.angle - leap.goal.angle) * (1 - t), height: 0)
        let foot = Flight.offset(top: leap.launch.height, angle: leap.landing.angle), axis = V(0,1,0)
        let start = Course.radial(leap.launch.angle) * out + axis * leap.launch.height
        let end = foot + Course.radial(leap.goal.angle) * out + axis * leap.goal.height
        place = start + (end - start) * t + axis * (2.4 * u * (1 - u))
        tree = run.tree
        if u >= Flight.rebase {
            place -= foot
            tree += 1
            self.foot = foot
        }
    }

    /// Right, up and behind, as the environment node counts them.
    func local(_ point: V) -> V {
        let way = point - place
        return V(simd_dot(way, right), simd_dot(way, up), -simd_dot(way, ahead))
    }
    /// The way back: a point right of, above and behind the head.
    func point(_ beside: V) -> V { place + right * beside.x + up * beside.y - ahead * beside.z }
    func distance(_ point: V) -> Float { simd_length(point - place) }
    /// From -1 to 1, softer close to the head.
    func side(_ point: V) -> Float {
        let way = local(point)
        return way.x / (simd_length_squared(way) + 0.05).squareRoot()
    }
    /// How far the trunk stands between, from 0 to 1.
    func shelter(_ point: V) -> Float {
        let a = SIMD2(place.x, place.z), b = SIMD2(point.x, point.z), way = b - a
        let length = simd_length_squared(way)
        guard length > 0.01 else { return 0 }
        let t = min(1, max(0, -simd_dot(a, way) / length)), near = simd_length(a + way * t)
        let deep = min(1, max(0, (Course.radius * 1.15 - near) / (Course.radius * 0.6)))
        return deep * deep * (3 - 2 * deep)
    }
    /// Quieter with distance beyond the first two metres, but less than in open air: a wood carries
    /// sound along its trunks, and the ear leans towards what it wants to hear.
    static func fall(_ distance: Float) -> Float { powf(2 / max(2, distance), 0.7) }
}

/// One sound on its way to a player.
struct Placed {
    enum Voice: CaseIterable {
        case song, bee, wood, gust, drop
        /// Birds well out in the wood, the many small things of a wood, and the squirrel's own breath and voice.
        case call, small, own
        /// Pops and ticks of the fire, and its longer breaths.
        case spark, flame
        var players: Int {
            switch self {
            case .bee, .gust, .own: 1
            case .small, .spark: 3
            case .song, .wood, .drop, .call, .flame: 2
            }
        }
        /// What burns, and the squirrel itself, does not draw back from the fire.
        var ofFire: Bool { self == .spark || self == .flame || self == .own }
    }
    let voice: Voice
    let sound: [Float]
    var place: SIMD3<Float>
    /// Metres per second, for wings and for a gust that passes.
    var drift = SIMD3<Float>.zero
    var level: Float
    var loops = false
    /// The squirrel makes it, so it goes with the head.
    var own = false
    /// Where such a sound is, right of, above and behind the head. The mouth, if nothing is said.
    var beside = SIMD3<Float>(0, 0.04, -0.05)
    var seconds: Float { Float(sound.count) / Float(SoundBank.sampleRate) }
}

/// The song of one robin: which half of which recorded phrase follows which, a little higher or
/// lower, louder or softer, and how long the bird then listens. The same seed sings the same song.
struct RobinSong {
    struct Phrase: Equatable, Sendable {
        let head, tail: Int
        let pitch, level: Float
        /// How long it sounds, and the silence after it.
        let seconds, pause: Float
    }
    static let takes = 7
    /// Seconds from the start of each recording to its cut, and from there to its end. The clips are
    /// cut where the bird draws breath. A check compares these with the clips.
    static let heads: [Float] = [0.83, 0.82, 1.63, 1.25, 1.14, 1.01, 0.91]
    static let tails: [Float] = [1.14, 1.33, 1.12, 1.47, 0.71, 0.49, 1.09]

    static func phrase(_ number: Int, seed: UInt32 = 1) -> Phrase {
        var random = Noise(seed: UInt64(seed) &* 7_919 &+ 11), head = 0, tail = 0, last = [Int](), ends = [Int]()
        func other(_ last: inout [Int]) -> Int {
            var take = random.index(takes)
            while last.contains(take) { take = random.index(takes) }
            last = Array((last + [take]).suffix(3))
            return take
        }
        // From the first phrase on, so that none ever follows itself, whichever one is asked for.
        for _ in 0 ... max(0, number) { (head, tail) = (other(&last), other(&ends)) }
        random = Noise(seed: UInt64(seed) &* 104_729 &+ UInt64(max(0, number)) &* 31 &+ 5)
        let pitch = random.range(0.965, 1.035), rest = random.unit()
        return Phrase(head: head, tail: tail, pitch: pitch, level: random.range(0.62, 1),
                      seconds: (heads[head] + tails[tail]) / pitch, pause: 1.6 + 4.6 * rest * rest)
    }
}

extension RobinSong {
    /// A phrase of a given length: one of the six that come nearest, a little faster or slower to fit.
    static func phrase(_ number: Int, lasting: Float) -> Phrase {
        let plain = phrase(max(0, number % 256)), wanted = lasting.isFinite ? min(max(lasting, 1.2), 3) : 2
        let all = (0 ..< takes * takes).map { ($0 / takes, $0 % takes) }
            .sorted { abs(heads[$0.0] + tails[$0.1] - wanted) < abs(heads[$1.0] + tails[$1.1] - wanted) }
        let (head, tail) = all[(plain.head * 2 + plain.tail) % 6], own = heads[head] + tails[tail]
        let pitch = min(1.07, max(0.94, own / wanted))
        return Phrase(head: head, tail: tail, pitch: pitch, level: plain.level, seconds: own / pitch, pause: plain.pause)
    }
}

/// Chooses what sounds near by and where, apart from what the game itself places. The live conductor
/// and the listening film both ask this, so they differ only in the seed.
struct Nearby {
    typealias V = SIMD3<Float>
    /// Of the loudest phrase, before the way to the ear takes its share.
    static let songLevel: Float = 0.55
    /// The wind carries some of a song away. The loops do not know of it when they give way, so it leaves the room for
    /// a break in a windy dawn by itself.
    static func windShare(_ storm: Float) -> Float { 1 - 0.4 * min(1, storm) }
    private var storm: Float = 0
    /// Closer than this a song grows no louder. On top of a gust and a breaking limb it would not fit.
    static func songFall(_ distance: Float) -> Float { Ear.fall(max(6, distance)) }
    private var random: Noise
    private let seed: UInt32
    private var tree: Int?
    /// A robin somewhere in the wood while the game shows none.
    private var perch: V?
    private var phrase = 0, songWait: Float = 6
    /// The storm in which a robin falls silent, and whether it blows.
    static let shaking: Float = 0.7
    private var stormy = false
    /// Seconds since the game's own robin was last heard of.
    private var guest: Float = 60
    private var guestPlace: V?
    private var creakWait: Float = 5, gustWait: Float = 0, dropWait: Float = 1, snowWait: Float = 9
    private var coming: Float = 0, crown: Float = 0
    private var buzzing = false
    /// The mist of this moment, for whatever begins to sound in it.
    private var haze: Float = 0
    private var year = YearLife()
    private(set) var fire = FireLife()
    /// Of its own, so that a fire does not change which bird sings after it.
    private var sparks: Noise

    init(seed: UInt64) {
        random = Noise(seed: seed)
        sparks = Noise(seed: seed ^ 0xF12E)
        self.seed = UInt32(truncatingIfNeeded: seed)
    }

    /// A new run: nothing of the last one goes on.
    mutating func forget() {
        (tree, perch, guestPlace) = (nil, nil, nil)
        (songWait, guest) = (random.range(4, 9), 60)
        year.forget()
        fire = FireLife()
        buzzing = false
    }

    mutating func sing(at place: V, phrase: Int, lasting: Float? = nil, ear: Ear, from near: NearSounds) -> [Placed] {
        (guest, guestPlace) = (0, place)
        let next = lasting.map { RobinSong.phrase(phrase, lasting: $0) } ?? RobinSong.phrase(phrase)
        year.taken(next.seconds)
        return song(next, at: place, ear: ear, from: near)
    }
    private func song(_ phrase: RobinSong.Phrase, at place: V, ear: Ear, from near: NearSounds) -> [Placed] {
        guard let sound = near.song(phrase, distance: ear.distance(place)) else { return [] }
        return [Placed(voice: .song, sound: YearSynth.hazy(sound, haze), place: place, level: Self.songLevel * phrase.level * Self.windShare(storm) * (1 - 0.55 * haze))]
    }
    mutating func takeOff(at place: V, towards: V, from near: NearSounds) -> [Placed] {
        guest = 0
        return [Placed(voice: .wood, sound: near.wings[random.index(near.wings.count)], place: place, drift: towards, level: 0.45)]
    }
    mutating func bark(at place: V, number: Int) -> [Placed] {
        var one = Noise(seed: UInt64(truncatingIfNeeded: number) &* 131 &+ 7)
        return [Placed(voice: .small, sound: YearSynth.hazy(YearSynth.chuk(&one, cross: true), haze), place: place, level: 0.42)]
    }
    mutating func scold(_ ear: Ear, from near: NearSounds) -> [Placed] { year.scold(ear, near.year, &random) }
    mutating func creak(at place: V, strength: Float, from near: NearSounds) -> [Placed] {
        guard let take = year.take(.creak, of: near.creaks.count, &random) else { return [] }
        return [Placed(voice: .wood, sound: YearSynth.turned(near.creaks[take], random.range(0.9, 1.12)), place: place,
                level: 0.34 * (strength.isFinite ? min(max(strength, 0), 1) : 0))]
    }
    mutating func snowfall(at place: V, amount: Float, from near: NearSounds) -> [Placed] {
        guard let take = year.take(.slide, of: near.slides.count, &random) else { return [] }
        return [Placed(voice: .wood, sound: YearSynth.turned(near.slides[take], random.range(0.85, 1.15)), place: place, drift: V(0, -4.5, 0),
                level: 0.42 * (amount.isFinite ? min(max(amount, 0), 1) : 0))]
    }

    /// A limb bursts into embers as the burning squirrel goes through it.
    mutating func burst(side: Float, from bank: SoundBank) -> ContactCues.Cue? {
        fire.burst(side: side, wood: bank.wood, format: bank.format, &sparks)
    }

    /// A place `distance` away on the side `round` from where the squirrel looks.
    private func about(_ ear: Ear, distance: Float, round: Float, higher: Float) -> V {
        let flat = simd_normalize(simd_cross(V(0,1,0), ear.right))
        return ear.place + (ear.right * sin(round) + flat * cos(round)) * distance + V(0, higher, 0)
    }

    struct Step {
        var sounds = [Placed]()
        var moved = V.zero
        var hush = false
        var bee: (place: V, speed: Float)?
    }

    mutating func advance(_ dt: Float, _ levels: MixLevels, ear: Ear, air: Passage,
                          bee: (place: V, speed: Float)? = nil, from near: NearSounds) -> Step {
        var step = Step()
        let around = levels.around
        (haze, storm) = (around.fog, levels.storm)
        if let tree, ear.tree == tree + 1 {
            step.moved = ear.foot
            perch = perch.map { $0 - ear.foot }
            guestPlace = guestPlace.map { $0 - ear.foot }
        } else if let tree, ear.tree != tree {
            perch = nil
        }
        tree = ear.tree

        // The bee is a loop that runs while the game says where it is.
        step.bee = bee
        if bee != nil, !buzzing, let hum = near.bee, let place = bee?.place {
            step.sounds.append(Placed(voice: .bee, sound: hum, place: place, level: 0.42, loops: true))
        }
        buzzing = bee != nil

        guest += dt
        // Too close: the bird falls silent whether or not the game has noticed.
        if let place = guestPlace, ear.distance(place) < 1.3 {
            step.hush = true
            guestPlace = nil
        }
        songWait -= dt
        // While a hit or a break is heard out the wood holds its breath, and never do two of these speak at once.
        let calm = levels.aloft == 0 && levels.ambience > 0.85, quiet = calm && year.free
        if let place = perch, ear.distance(place) < 6 {
            // It leaves before one can see where it sat.
            perch = nil
            step.hush = true
            songWait = random.range(9, 20)
        }
        // A gust that shakes the perch ends the song, and none begins in it.
        let shaken = levels.storm > Self.shaking
        if shaken && !stormy {
            step.hush = true
            songWait = max(songWait, random.range(5, 12))
        }
        stormy = shaken
        if songWait <= 0 {
            // A robin sings through autumn and winter as well, alone then. At dawn it hardly stops.
            if near.sings && !shaken && guest > 20 && quiet && around.night < 0.75 && around.rain < 0.25 {
                if perch.map({ ear.distance($0) > 34 }) == true { perch = nil }
                let place = perch ?? about(ear, distance: random.range(11, 21), round: random.range(-2.4, 2.4), higher: random.range(1, 6))
                perch = place
                let next = RobinSong.phrase(phrase, seed: seed)
                phrase += 1
                step.sounds += song(next, at: place, ear: ear, from: near)
                year.taken(next.seconds)
                let eager = max(around.dawn, min(1, 4 * around.night * (1 - around.night)))
                songWait = next.seconds + next.pause * (2.4 - 1.5 * eager + 0.8 * around.bare)
                // After some phrases it changes its perch or listens for a while.
                if random.unit() < 0.16 { (perch, songWait) = (nil, songWait + random.range(8, 20)) }
            } else {
                songWait = random.range(3, 7)
            }
        }

        // A limb close by strains as a gust takes it.
        creakWait -= dt
        if creakWait <= 0, quiet, let limb = air.limb, air.cover > 0.35, air.rustle + air.coming > 0.4 {
            step.sounds += creak(at: limb, strength: 0.45 + 0.55 * air.rustle, from: near)
            creakWait = random.range(9, 24)
        }

        // A gust is heard on its way: it comes up the wind, goes through this crown and on.
        gustWait -= dt
        // The gust that pushes is always announced. A breath of the leaves' own wind waits for its turn.
        let herald = around.crown > 0.12 && crown <= 0.12
        crown = around.crown
        if (herald && levels.ambience > 0.5) || (gustWait <= 0 && quiet && air.coming > 0.40 && coming <= 0.40) {
            let wind = OakBreeze.bearing, kind = random.unit()
            let sound = near.gust(kind < around.pine ? 1 : kind < around.pine + around.birch && around.bare < 0.5 ? 2 : around.bare > 0.5 ? 3 : 0, &random)
            // It is overhead when the leaves here begin to move.
            let start = ear.place - wind * (3.2 * Passage.ahead + 2) + V(0, 3.5, 0)
            step.sounds.append(Placed(voice: .gust, sound: sound, place: start, drift: wind * 3.2,
                                      level: 0.62 * (1 - 0.25 * around.bare * (1 - around.pine)) * (1 - (herald ? 0.25 : 0.5) * min(1, levels.haste))))
            gustWait = 7
        }
        coming = air.coming

        // Single drops about the head, after rain or in a thaw.
        dropWait -= dt
        let water = max(around.wet * (1 - around.bare), around.thaw)
        if dropWait <= 0 {
            if calm && water > 0.15 && around.rain < 0.15 {
                // Each is another drop, some by the ear and some well out in the wood.
                let far = random.unit() < 0.45
                step.sounds.append(Placed(voice: .drop, sound: YearSynth.drop(&random, far: far),
                                          place: about(ear, distance: far ? random.range(3, 9) : random.range(0.4, 3), round: random.range(-2.6, 2.6), higher: random.range(-1.6, 0.5)),
                                          level: random.range(0.14, 0.36)))
            }
            dropWait = random.range(0.35, 2.2) / max(0.25, water)
        }

        // Wind and thaw bring the snow down from other limbs.
        snowWait -= dt
        if snowWait <= 0 {
            if quiet && around.snow > 0.3 {
                year.taken(1.2)
                step.sounds += snowfall(at: about(ear, distance: random.range(2.5, 9), round: random.range(-2.2, 2.2), higher: random.range(1, 5)),
                                        amount: random.range(0.5, 1), from: near)
            }
            snowWait = random.range(11, 30) * (1 - 0.6 * around.thaw)
        }
        step.sounds += fire.advance(dt, levels, ear: ear, wood: near.wood, &sparks)
        if fire.busy { year.hold() }
        step.sounds += year.advance(dt, levels, ear: ear, wood: near.year, random: &random)
        return step
    }
}

/// How a sound feels in the hand, read from the sound itself: a tap for each of its blows and a tremor
/// that swells and dies as it does.
struct TouchShape: Equatable, Sendable {
    struct Beat: Equatable, Sendable { let time, strength, edge: Float }
    struct Point: Equatable, Sendable { let time, level: Float }
    private(set) var beats: [Beat] = []
    private(set) var curve: [Point] = []
    private(set) var edge: Float = 0

    init(_ buffer: AVAudioPCMBuffer) {
        guard let data = buffer.floatChannelData, buffer.format.channelCount > 1 else { return }
        let hop = 480, count = Int(buffer.frameLength) / hop, rate = Float(buffer.format.sampleRate)
        var tops = [Float](), power = [Float](), steep: Float = 0, sum: Float = 0
        var edges = [Float]()
        for k in 0 ..< count {
            var top: Float = 0, energy: Float = 0, slope: Float = 0, last: Float = 0
            for i in k * hop ..< (k + 1) * hop {
                let x = (data[0][i] + data[1][i]) / 2
                top = max(top, abs(x))
                energy += x * x
                if i > k * hop { slope += (x - last) * (x - last) }
                last = x
            }
            tops.append(top)
            power.append((energy / Float(hop)).squareRoot())
            edges.append(Self.edge(slope, energy))
            steep += slope
            sum += energy
        }
        guard let loudest = tops.max(), let fullest = power.max(), loudest > 0.001, fullest > 0 else { return }
        edge = Self.edge(steep, sum)
        // A blow stands clear of what came just before it.
        var before: Float = 0, wait = 0
        for k in 0 ..< count {
            wait -= 1
            if tops[k] > 0.28 * loudest && tops[k] > 1.7 * before && wait <= 0 && beats.count < 10 {
                beats.append(Beat(time: Float(k * hop) / rate, strength: tops[k] / loudest, edge: edges[k]))
                wait = 4
            }
            before = max(tops[k], before * 0.72)
        }
        // At most sixteen points: that is all one curve takes.
        let sounding = (power.lastIndex { $0 > 0.05 * fullest } ?? 0) + 1, step = max(1, (sounding + 14) / 15)
        for start in stride(from: 0, to: sounding, by: step) {
            let level = power[start ..< min(count, start + step)].max() ?? 0
            curve.append(Point(time: Float(start * hop) / rate, level: level / fullest))
        }
        curve.append(Point(time: Float(sounding * hop) / rate, level: 0))
    }

    /// 0 for a thud and 1 for a click.
    private static func edge(_ slope: Float, _ energy: Float) -> Float {
        min(1, max(0, ((slope / max(energy, 1e-9)).squareRoot() - 0.04) / 0.7))
    }
}

/// Plays those shapes on a phone. Used only on the conductor's queue.
final class PawTouch {
    #if os(iOS)
    static let supported = CHHapticEngine.capabilitiesForHardware().supportsHaptics
    private var engine: CHHapticEngine?
    private var running = false
    /// The engine stops by itself for calls and for the system. The next touch starts it again.
    func wake() {
        guard Self.supported else { return }
        if engine == nil {
            engine = try? CHHapticEngine()
            engine?.playsHapticsOnly = true
        }
        engine?.start(completionHandler: nil)
        running = engine != nil
    }
    func rest() {
        guard running else { return }
        running = false
        engine?.stop(completionHandler: nil)
    }
    func play(_ shape: TouchShape, strength: Float, after wait: TimeInterval = 0) {
        guard let pattern = try? Self.pattern(shape, strength: strength) else { return }
        send(pattern, after: wait)
    }
    func step(_ strength: Float, after wait: TimeInterval) {
        guard strength > 0.03, let pattern = try? Self.tick(strength) else { return }
        send(pattern, after: wait)
    }
    private func send(_ pattern: CHHapticPattern, after wait: TimeInterval) {
        guard Self.supported, let engine else { return }
        do {
            try engine.makePlayer(with: pattern).start(atTime: wait > 0 ? engine.currentTime + wait : CHHapticTimeImmediate)
        } catch {
            // Too late for this one. A paw that is felt late is worse than none.
            engine.start(completionHandler: nil)
        }
    }
    #else
    static let supported = false
    func wake() {}
    func rest() {}
    func play(_ shape: TouchShape, strength: Float, after wait: TimeInterval = 0) {}
    func step(_ strength: Float, after wait: TimeInterval) {}
    #endif

    #if canImport(CoreHaptics)
    static func tick(_ strength: Float) throws -> CHHapticPattern {
        try CHHapticPattern(events: [.init(eventType: .hapticTransient, parameters: [
            .init(parameterID: .hapticIntensity, value: min(1, strength)), .init(parameterID: .hapticSharpness, value: 0.75)],
            relativeTime: 0)], parameters: [])
    }
    static func pattern(_ shape: TouchShape, strength: Float) throws -> CHHapticPattern {
        var events = shape.beats.map { beat in
            CHHapticEvent(eventType: .hapticTransient, parameters: [
                .init(parameterID: .hapticIntensity, value: min(1, strength * beat.strength)),
                .init(parameterID: .hapticSharpness, value: beat.edge)], relativeTime: TimeInterval(beat.time))
        }
        var curves = [CHHapticParameterCurve]()
        if let end = shape.curve.last?.time, end > 0.03 {
            events.append(CHHapticEvent(eventType: .hapticContinuous, parameters: [
                .init(parameterID: .hapticIntensity, value: min(1, 0.55 * strength)),
                .init(parameterID: .hapticSharpness, value: shape.edge)], relativeTime: 0, duration: TimeInterval(end)))
            curves.append(CHHapticParameterCurve(parameterID: .hapticIntensityControl, controlPoints: shape.curve.map {
                .init(relativeTime: TimeInterval($0.time), value: $0.level) }, relativeTime: 0))
        }
        return try CHHapticPattern(events: events, parameterCurves: curves)
    }
    #endif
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
        var ear: Ear?
        var bee: (place: SIMD3<Float>, speed: Float)?
    }
    /// Set every frame and read once a tick, so frames never pile up work on the queue.
    private let sky = OSAllocatedUnfairLock(initialState: Sky())
    private var levels = MixLevels()
    private var duckUntil: TimeInterval = 0
    private var tailUntil: TimeInterval = 0

    private var cues = ContactCues(seed: UInt64.random(in: 1 ... UInt64.max))
    private var runCues = RunCues(seed: UInt64.random(in: 1 ... UInt64.max))
    private var calls = FarCalls(seed: UInt64.random(in: 1 ... UInt64.max))
    private var nearby = Nearby(seed: UInt64.random(in: 1 ... UInt64.max))
    private var clock = ContactClock()
    private let touch = PawTouch()
    private var moments = false, paws = false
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
        if moments { touch.wake() }
    }

    private func hush() {
        levels.contacts = 0
        graph?.setLevels(levels)
        graph?.hush()
        nearby.forget()
        sky.withLock { $0.bee = nil }
    }

    /// Called from the main thread, like the two below. Only a few values are copied under the lock.
    func move(_ air:Passage) { sky.withLock { $0.passage = air } }
    func flight(_ progress:Float?) { sky.withLock { $0.flight = progress } }
    func boost(_ on:Bool) { sky.withLock { $0.boost = on } }
    func surroundings(_ around:Surroundings) { sky.withLock { $0.surroundings = around } }
    func listen(_ ear:Ear) { sky.withLock { $0.ear = ear } }
    func bee(at place:SIMD3<Float>?, speed:Float) { sky.withLock { $0.bee = place.map { ($0,speed) } } }

    // MARK: Sounds with a place

    private func placed(_ make: (inout Nearby, NearSounds, Ear) -> [Placed]) {
        guard state == .running, let near = weather?.near, let graph, graph.engine.isRunning,
              let ear = sky.withLock({ $0.ear }) else { return }
        for sound in make(&nearby, near, ear) { graph.place(sound, ear: ear) }
    }
    func sing(at place: SIMD3<Float>, phrase: Int, lasting: Float?) {
        placed { $0.sing(at: place, phrase: phrase, lasting: lasting, ear: $2, from: $1) }
    }
    func takeOff(at place: SIMD3<Float>, towards: SIMD3<Float>) {
        hushSong()
        placed { wood, near, _ in wood.takeOff(at: place, towards: towards, from: near) }
    }
    func creak(at place: SIMD3<Float>, strength: Float) { placed { wood, near, _ in wood.creak(at: place, strength: strength, from: near) } }
    func snowfall(at place: SIMD3<Float>, amount: Float) { placed { wood, near, _ in wood.snowfall(at: place, amount: amount, from: near) } }
    func bark(at place: SIMD3<Float>, number: Int) { placed { wood, near, _ in wood.bark(at: place, number: number) } }
    func scold() { placed { wood, near, ear in wood.scold(ear, from: near) } }
    func hushSong() { graph?.fade(.song) }

    func feel(_ moments: Bool, paws: Bool) {
        self.moments = moments
        self.paws = moments && paws
        if moments && state == .running { touch.wake() }
        if !moments { touch.rest() }
    }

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
                                 boosted: boosted, wet: levels.around.wet, ground: levels.around, from: bank) else { return }
        if contact == .collision { duckUntil = now + MixLevels.duck }
        if ending { tailUntil = now + cue.seconds }
        graph.play(cue, after: wait)
        if moments, contact == .collision {
            touch.play(TouchShape(cue.buffer), strength: 0.45 + 0.35 * surface.strength, after: wait)
        } else if paws, contact == .scrape {
            touch.play(TouchShape(cue.buffer), strength: 0.30, after: wait)
        } else if paws, cue.voice == .grips {
            // A tremor under the finger and no more. Moss and snow take it away.
            touch.step(0.16 * cue.volume / ContactCues.loudestHand * (1 - 0.7 * surface.moss) * (1 - 0.5 * levels.around.snow), after: wait)
        }
    }

    func play(_ cue: RunCue, side: Float, at now: TimeInterval) {
        let ending = cue == .ended
        if ending {
            over = true
            boost(false)
        }
        // As for a contact: late is dropped, and the last sound may arrive with the pause.
        guard ProcessInfo.processInfo.systemUptime - now < 0.1,
              state == .running || (state == .pausing && ending), let bank else { return }

        let made = runCues.cue(cue, side:side, from: bank)
        // The phone answers even where nothing can be heard.
        defer { if moments, let strength = cue.touch { touch.play(TouchShape(made.buffer), strength: strength) } }
        guard let graph, graph.engine.isRunning else { return }
        if cue == .breakLimb {
            duckUntil = now + MixLevels.duck
            cues.brace(at: now)
            if let burst = nearby.burst(side: side, from: bank) { graph.play(burst) }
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
              let bank, let fresh = AudioGraph(bank:bank,weather:weather,ambientFrame:clock,headphones:Self.headphones) else { return }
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

    /// Sounds are placed round the head only where each ear hears its own side.
    private static var headphones: Bool {
        #if os(macOS)
        false
        #else
        AVAudioSession.sharedInstance().currentRoute.outputs.contains {
            [.headphones, .bluetoothA2DP, .bluetoothLE].contains($0.portType)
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
        observe(AVAudioSession.routeChangeNotification) { _ -> Action? in
            return { if let graph = $0.graph, graph.headphones != Self.headphones { $0.engineStopped() } }
        }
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
        if running, let bank, let graph, graph.engine.isRunning {
            if let call = calls.cue(dt, levels, from: bank) { graph.play(call) }
            if let ear = air.ear, let near = weather?.near {
                let step = nearby.advance(dt, levels, ear: ear, air: air.passage, bee: air.bee, from: near)
                graph.follow(ear, dt: dt, moved: step.moved, bee: step.bee)
                if step.hush { graph.fade(.song) }
                for sound in step.sounds { graph.place(sound, ear: ear) }
            }
        }

        guard !running else { return }
        let audible = graph?.engine.isRunning == true && (levels.ambience > 0.004 || levels.contacts > 0.004)
        guard !audible else { return }
        touch.rest()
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
    private let embers = Voices(ContactCues.Voice.embers.players)
    /// What the fire leaves of the sounds that are not its own.
    private var aside: Float = 1
    /// Players of sounds that have a place, ordered by `Placed.Voice`.
    private let spots: [Spot]
    let headphones: Bool
    private let world: AVAudioEnvironmentNode?
    private let one: AVAudioFormat?
    /// Seconds each loop has been silent. A silent one is stopped after a while and costs nothing.
    private var idle: [Float]
    private let format: AVAudioFormat
    /// The forest and the two airs, then one player for each of `WeatherLoops.beds`.
    private let beds: [AVAudioPlayerNode]
    /// With headphones the crowns, the rain on them, the chorus and the floor stand round the head where they
    /// belong. Each is two players then, one for each channel: that of `beds` and its fellow here.
    private let fellows: [Int: AVAudioPlayerNode]
    /// Right, up and behind for the left channel, seen from a squirrel that looks up the trunk, and the level
    /// that makes it as loud as the plain loop. The right channel is its mirror.
    private static let around: [Int: (place: V3, level: Float)] = {
        // Up the trunk is half ahead and half above, and the floor is behind and below.
        let high = V3(-0.62, 0.62, -0.48), low = V3(-0.45, -0.62, 0.64), wide = V3(-0.86, 0.30, -0.41)
        return [7: (high, 0.46), 10: (high, 0.63), 14: (wide, 0.37), 15: (low, 1.30)]
    }()
    private typealias V3 = SIMD3<Float>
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

    init?(bank: SoundBank, weather: WeatherLoops? = nil, ambientFrame:UInt64 = 0, headphones: Bool = false) {
        self.headphones = headphones
        world = headphones ? AVAudioEnvironmentNode() : nil
        one = headphones ? AVAudioFormat(standardFormatWithSampleRate: bank.format.sampleRate, channels: 1) : nil
        spots = Placed.Voice.allCases.flatMap { voice in (0 ..< voice.players).map { _ in Spot(voice) } }
        beds = (0 ..< bank.beds.count + WeatherLoops.count).map { _ in AVAudioPlayerNode() }
        // Weather and night are silent until the first levels say otherwise.
        for bed in beds.dropFirst(bank.beds.count) {bed.volume = 0}
        waiting = Array(beds.dropFirst(bank.beds.count))
        idle = [Float](repeating: 0, count: beds.count)
        fellows = headphones ? Self.around.mapValues { _ in AVAudioPlayerNode() } : [:]
        self.ambientFrame = ambientFrame
        for fellow in fellows.values { fellow.volume = 0 }
        players = beds + grips.players + scrapes.players + impacts.players
            + finds.players + moments.players + calls.players + embers.players + spots.map(\.player)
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
            if let world {
                engine.attach(world)
                world.outputType = .headphones
                // The distance is in the level already, by one law for headphones and speaker.
                world.distanceAttenuationParameters.referenceDistance = 1
                try connect(world, to: ambienceBus, format: bank.format)
            }
            let placed = players.count - spots.count
            for (index, player) in players.enumerated() {
                engine.attach(player)
                if let world, let one, fellows[index] != nil {
                    try connect(player, to: world, format: one)
                } else if index >= placed, let world, let one {
                    try connect(player, to: world, format: one)
                    player.sourceMode = .spatializeIfMono
                    player.renderingAlgorithm = .HRTFHQ
                } else {
                    try connect(player, to: index < beds.count || index >= placed ? ambienceBus : contactBus, format: bank.format)
                }
            }
            for (index, fellow) in fellows {
                guard let world, let one, let where_ = Self.around[index]?.place else { continue }
                engine.attach(fellow)
                try connect(fellow, to: world, format: one)
                for (player, side) in [(beds[index], Float(1)), (fellow, -1)] {
                    player.sourceMode = .spatializeIfMono
                    // A broad bed needs no more than the plain way of doing it.
                    player.renderingAlgorithm = .HRTF
                    player.position = AVAudio3DPoint(x: where_.x * side, y: where_.y, z: where_.z)
                }
            }
        } catch {
            return nil
        }
        for (player, loop) in zip(beds, bank.beds) {
            Self.schedule(loop, on: player, at: ambientFrame)
        }
        if let weather {
            for (index, loop) in zip(bank.beds.count..., weather.beds) { queue(loop, on: index, at: ambientFrame) }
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

    /// One channel of a loop, without copying it.
    private static func channel(_ number: Int, of loop: AVAudioPCMBuffer, _ format: AVAudioFormat) -> AVAudioPCMBuffer? {
        guard let data = loop.floatChannelData else { return nil }
        let list = AudioBufferList.allocate(maximumBuffers: 1)
        list[0] = AudioBuffer(mNumberChannels: 1, mDataByteSize: loop.frameLength * 4, mData: UnsafeMutableRawPointer(data[number]))
        let keeper = ChannelStorage(loop, list), part = AVAudioPCMBuffer(pcmFormat: format, bufferListNoCopy: list.unsafePointer) { [keeper] _ in withExtendedLifetime(keeper) {} }
        part?.frameLength = loop.frameLength
        return part
    }
    private final class ChannelStorage: @unchecked Sendable {
        let source: AVAudioPCMBuffer, list: UnsafeMutableAudioBufferListPointer
        init(_ source: AVAudioPCMBuffer, _ list: UnsafeMutableAudioBufferListPointer) { (self.source, self.list) = (source, list) }
        deinit { list.unsafeMutablePointer.deallocate() }
    }
    private func queue(_ loop: AVAudioPCMBuffer, on index: Int, at frame: UInt64) {
        guard let fellow = fellows[index], let one, let left = Self.channel(0, of: loop, one), let right = Self.channel(1, of: loop, one) else {
            return Self.schedule(loop, on: beds[index], at: frame)
        }
        Self.schedule(left, on: beds[index], at: frame)
        Self.schedule(right, on: fellow, at: frame)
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
            let first = beds.count - waiting.count
            for (index, loop) in zip(first..., weather.beds) {
                queue(loop, on: index, at: frame)
                for player in [beds[index], fellows[index]].compactMap({ $0 }) {
                    if #available(iOS 27.0, macOS 27.0, tvOS 27.0, *) {
                        try player.playAudio(at: start)
                    } else {
                        player.play(at: start)
                    }
                }
            }
        } catch {
            return false
        }
        waiting = []
        return true
    }

    /// Before the 27 systems a bad connection raises an exception that Swift cannot catch.
    private func connect(_ node: AVAudioNode, to mixer: AVAudioNode, format: AVAudioFormat) throws {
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
            for player in players + (waiting.isEmpty ? Array(fellows.values) : []) where !player.isPlaying && !waiting.contains(player) {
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
        case .scrapes: scrapes.play(cue.buffer, volume: cue.volume, side: cue.side)
        case .impacts: impacts.play(cue.buffer, volume: cue.volume)
        case .finds: finds.play(cue.buffer, volume: cue.volume, side: cue.side)
        case .moments: moments.play(cue.buffer, volume: cue.volume, side: cue.side)
        case .embers: embers.play(cue.buffer, volume: cue.volume, side: cue.side)
        }
    }

    /// Silences the run cues and the birds. Contacts are too short to need it.
    func hush() {
        finds.hush(format)
        moments.hush(format)
        calls.hush(format)
        embers.hush(format)
        for spot in spots { spot.silence(one ?? format) }
    }

    /// Starts a sound where it is. The delay is the way through the air.
    func place(_ sound: Placed, ear: Ear) {
        let ready = spots.filter { $0.voice == sound.voice }
        guard let spot = ready.min(by: { $0.left < $1.left }) else { return }
        spot.start(sound, ear: ear, format: one ?? format, world: headphones, aside: aside)
    }
    /// Keeps every sound in its place while the head moves. `moved` is the foot of the new tree seen
    /// from the old one, in the tick in which everything begins to be measured from there.
    func follow(_ ear: Ear, dt: Float, moved: SIMD3<Float> = .zero, bee: (place: SIMD3<Float>, speed: Float)? = nil) {
        for spot in spots { spot.follow(ear, dt: dt, moved: moved, bee: bee, world: headphones, aside: aside) }
    }
    func fade(_ voice: Placed.Voice) { for spot in spots where spot.voice == voice { spot.fading = true } }

    /// Dusk has to keep step with the forest, so those two are never stopped.
    private func rest(_ gains: [Float]) {
        for (k, gain) in gains.enumerated() where k >= 4 && !waiting.contains(beds[k]) {
            if gain > 0 {
                idle[k] = 0
                for player in [beds[k], fellows[k]].compactMap({ $0 }) where !player.isPlaying && engine.isRunning {
                    if #available(iOS 27.0, macOS 27.0, tvOS 27.0, *) { try? player.playAudio() } else { player.play() }
                }
            } else {
                idle[k] += Float(MixLevels.tick)
                if idle[k] > 2 && beds[k].isPlaying { beds[k].pause();fellows[k]?.pause() }
            }
        }
    }

    #if AUDIO_PROOF
    var quietBeds: [AVAudioPlayerNode] { beds + fellows.values }
    func mute(allBut one: Int) {
        for (k, bed) in beds.enumerated() where k != one { bed.volume = 0;fellows[k]?.volume = 0 }
    }
    var restingBeds: Int { beds.filter { !$0.isPlaying }.count }
    #endif

    func setLevels(_ levels: MixLevels) {
        ambienceBus.outputVolume = levels.ambience
        contactBus.outputVolume = levels.contacts
        aside = levels.around.aside
        let gains = levels.gains
        for (k, gain) in gains.enumerated() {
            let share = fellows[k] == nil ? 1 : Self.around[k]?.level ?? 1
            beds[k].volume = gain * share
            fellows[k]?.volume = gain * share
        }
        rest(gains)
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
    /// Ordered by `StepLayer.Kind`, then by take.
    private let layers: [[[Float]]]
    private let skids: [AVAudioPCMBuffer]
    /// The recorded wood and claws, for whoever makes more of them.
    let wood, claws: [[Float]]
    fileprivate let bundle: Bundle
    fileprivate let bough: [Float]?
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
        let bare = touch.wet > 0 ? damped(copy, wet: touch.wet, tick: touch.tick, right: right) : copy
        return returned(touch.layers.isEmpty ? bare : layered(bare, touch, top: before, right: right), touch.echo)
    }

    /// A step with its short answer from the trunks round about: late, dull and from both sides.
    private func returned(_ step: AVAudioPCMBuffer, _ echo: [(late: Int, left: Float, right: Float)]) -> AVAudioPCMBuffer {
        guard let last = echo.map(\.late).max(), let source = step.floatChannelData else { return step }
        // The first tenth of a second is all of a step that is loud enough to come back.
        let n = Int(step.frameLength), heard = min(n, 4_800), length = max(n, heard + last)
        guard let copy = AVAudioPCMBuffer(pcmFormat: step.format, frameCapacity: AVAudioFrameCount(length)), let dest = copy.floatChannelData else { return step }
        copy.frameLength = AVAudioFrameCount(length)
        var dull = LowPass(2_600)
        let back = (0 ..< heard).map { i in
            dull.process((source[0][i] + source[1][i]) * min(1, Float(heard - 1 - i) / 480))
        }
        for ch in 0 ..< 2 {
            let y = dest[ch]
            for i in 0 ..< n { y[i] = source[ch][i] }
            for i in n ..< length { y[i] = 0 }
            for tap in echo {
                let gain = ch == 0 ? tap.left : tap.right
                for i in 0 ..< heard { y[tap.late + i] += back[i] * gain }
            }
            for i in 0 ..< min(48, length) { y[length - 1 - i] *= Float(i) / 48 }
        }
        return copy
    }

    /// Takes of the sound of claws that find no hold, ordered by `ContactSurface.Slippery`.
    static let skidTakes = 4
    func skid(_ ground: ContactSurface.Slippery, take: Int) -> AVAudioPCMBuffer { skids[ground.rawValue * Self.skidTakes + take] }

    /// A step with what lies on the bark. `top` is the peak of the take, which it hardly passes.
    private func layered(_ step: AVAudioPCMBuffer, _ touch: Touch, top: Float, right: Bool) -> AVAudioPCMBuffer {
        let parts = touch.layers.map { (layers[$0.kind.rawValue][$0.take], $0.level, $0.late) }
        let n = Int(step.frameLength), length = parts.reduce(n) { max($0, $1.0.count + $1.2) }
        guard let copy = AVAudioPCMBuffer(pcmFormat: step.format, frameCapacity: AVAudioFrameCount(length)),
              let source = step.floatChannelData, let dest = copy.floatChannelData else { return step }
        copy.frameLength = AVAudioFrameCount(length)
        var most: Float = 0
        for ch in 0 ..< 2 {
            let x = source[ch], y = dest[ch], near: Float = ch == (right ? 1 : 0) ? 1 : 0.62
            var shade = LowPass(1_500)
            for i in 0 ..< length {
                let value = i < n ? x[i] : 0
                y[i] = value + touch.muffle * (0.8 * shade.process(value) - value)
            }
            for (sound, level, late) in parts {
                for i in sound.indices { y[late + i] += sound[i] * level * top * near }
            }
            for i in 0 ..< 96 { y[length - 1 - i] *= Float(i) / 96 }
            for i in 0 ..< length { most = max(most, abs(y[i])) }
        }
        if most > 1.1 * top {
            let gain = 1.1 * top / most
            for ch in 0 ..< 2 { for i in 0 ..< length { dest[ch][i] *= gain } }
        }
        return copy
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
              let finish = buffer(Synth.leaves(9, seconds: 2.4).levelled(peak: 0.9)),
              let skids = buffers(ContactSurface.Slippery.allCases.flatMap { ground in
                  (0 ..< Self.skidTakes).map { YearSynth.skid(ground, $0, claws: claws, friction: drag) } })
        else { return nil }

        self.format = format
        self.bundle = bundle
        self.bough = bough
        layers = Synth.layers(Clip.bundled("snow", in: bundle, limit: 10, whole: true)?.strongest, wood: wood, claws: claws)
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
        self.skids = skids
        (self.wood, self.claws) = (wood, claws)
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
    /// Wind in a pine, in a birch and in the dead leaves of autumn, and the chorus at dawn.
    let needles: AVAudioPCMBuffer
    let birch: AVAudioPCMBuffer
    let dry: AVAudioPCMBuffer
    let dawn: AVAudioPCMBuffer
    /// The litter of the floor, from high above.
    let floor: AVAudioPCMBuffer
    /// Flames that stand, and flames torn by the air of the run.
    let roar: AVAudioPCMBuffer
    let flare: AVAudioPCMBuffer
    static let count = 15
    var beds: [AVAudioPCMBuffer] { [dusk, night, patter, downpour, wash, drips, leaves, crowns, needles, birch, dry, dawn, floor, roar, flare] }
    /// The sounds that have a place.
    let near: NearSounds

    fileprivate init?(_ bank: SoundBank) {
        guard let data = bank.forest.floatChannelData else { return nil }
        let count = Int(bank.forest.frameLength)
        let forest = Clip(left: Array(UnsafeBufferPointer(start: data[0], count: count)),
                          right: Array(UnsafeBufferPointer(start: data[1], count: count)))
        let makers: [@Sendable () -> Clip] = [
            { Synth.dusk(forest) }, { Synth.night() }, { Synth.patter() },
            { Synth.downpour() }, { Synth.wash() }, { Synth.drips() },
            { [rustling = bank.rustling] in Synth.nearLeaves(rustling) }, { Synth.farCrowns() },
            { [bundle = bank.bundle] in Synth.needles(Clip.bundled("needles", in: bundle, limit: 40, loop: true)) },
            { [rustling = bank.rustling] in Synth.birch(rustling) }, { [rustling = bank.rustling] in Synth.dryLeaves(rustling) },
            { [bundle = bank.bundle] in Synth.chorus(Clip.bundled("dawn", in: bundle, limit: 70, loop: true)) },
            { [rustling = bank.rustling] in YearSynth.floor(rustling) },
            { EmberSynth.roar() }, { EmberSynth.flare() }]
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
        needles = loops[8]
        birch = loops[9]
        dry = loops[10]
        dawn = loops[11]
        floor = loops[12]
        roar = loops[13]
        flare = loops[14]
        near = NearSounds(bank, crowns: loops[7], leaves: loops[6], needles: loops[8], birch: loops[9])
    }
}

/// The sounds that have a place, in one channel each. Never modified after loading.
final class NearSounds: @unchecked Sendable {
    /// Both halves of every phrase of the robin, cut where it draws breath. Empty without a recording:
    /// a real bird or none.
    let heads, tails: [[Float]]
    var sings: Bool { !heads.isEmpty }
    let bee: [Float]?
    let wings, creaks, drops, slides: [[Float]]
    /// A gust that passes, through an oak, a pine, a birch and a bare crown.
    let gusts: [[Float]]
    private let winds: [[AVAudioPCMBuffer]]
    let year: YearSounds
    /// The recorded wood, whose hard edge is that of a pop in the fire.
    let wood: [[Float]]
    /// Another piece of that tree's wind each time.
    func gust(_ kind: Int, _ random: inout Noise) -> [Float] { Synth.gust(winds[kind], random.index(48_000 * 8)) }

    fileprivate init(_ bank: SoundBank, crowns: AVAudioPCMBuffer, leaves: AVAudioPCMBuffer,
                     needles: AVAudioPCMBuffer, birch: AVAudioPCMBuffer) {
        (heads, tails) = Synth.phrases(Clip.bundled("robin", in: bank.bundle, limit: 30, whole: true)?.strongest)
        bee = Clip.bundled("bee", in: bank.bundle, limit: 20, loop: true)?.levelled(rms: 0.22).left
        wings = (0 ..< 3).map(Synth.wings)
        creaks = Synth.creaks(bank.bough)
        drops = (0 ..< 8).map(Synth.drop)
        slides = (0 ..< 9).map(Synth.slide)
        winds = [[crowns, leaves], [needles], [birch, crowns], [crowns]]
        gusts = winds.enumerated().map { Synth.gust($1, 48_000 * (3 + $0)) }
        wood = bank.wood
        year = YearSounds(wood: wood)
    }

    /// One phrase as it arrives over that distance. Leaves and air take the top off it.
    func song(_ phrase: RobinSong.Phrase, distance: Float) -> [Float]? {
        guard sings else { return nil }
        let head = heads[phrase.head], tail = tails[phrase.tail], fold = Synth.breath
        var x = head + [Float](repeating: 0, count: tail.count - fold)
        for i in tail.indices { x[head.count - fold + i] += tail[i] }
        x = Clip(left: x, right: x).resampled(Double(phrase.pitch)).left
        var one = LowPass(max(3_800, 17_000 - 700 * distance)), two = one
        for i in x.indices { x[i] = two.process(one.process(x[i])) }
        // A song is all short tips. Rounded a little it carries over the paws at the same peak.
        return Clip(left: x, right: x).firm(2).left
    }
}

/// One player of a placed sound, and what it is playing.
private final class Spot {
    typealias V = SIMD3<Float>
    let voice: Placed.Voice
    let player = AVAudioPlayerNode()
    /// Seconds until it is free.
    private(set) var left: Float = 0
    var fading = false
    private var place = V.zero, drift = V.zero, level: Float = 0, gain: Float = 0, own = false, beside = V.zero, aside: Float = 1

    init(_ voice: Placed.Voice) {
        self.voice = voice
        player.volume = 0
    }

    func start(_ sound: Placed, ear: Ear, format: AVAudioFormat, world: Bool, aside: Float) {
        // Sound needs 3 ms for a metre. A loop is simply there.
        let wait = sound.loops ? 0 : Int(min(0.2, ear.distance(sound.place) / 343) * Float(format.sampleRate))
        let sounding = sound.loops || sound.own ? sound.sound : YearSynth.answered(sound.sound, at: sound.place)
        let count = sounding.count
        guard count > 0, let pcm = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count + wait)),
              let data = pcm.floatChannelData else { return }
        pcm.frameLength = AVAudioFrameCount(count + wait)
        // On the speaker a single sound carries its side in itself, from where it starts to where it ends.
        // A player that is turned while it plays costs the engine as much as all the loops together.
        let baked = !world && !sound.loops
        let from = baked ? ear.side(sound.place) : 0, to = baked ? ear.side(sound.place + sound.drift * sound.seconds) : 0
        for ch in 0 ..< Int(format.channelCount) {
            for i in 0 ..< wait { data[ch][i] = 0 }
            sounding.withUnsafeBufferPointer { (data[ch] + wait).update(from: $0.baseAddress!, count: count) }
            guard baked else { continue }
            let first = AudioGraph.Voices.ear(ch, from), slope = (AudioGraph.Voices.ear(ch, to) - first) / Float(count)
            for i in 0 ..< count { data[ch][wait + i] *= first + slope * Float(i) }
        }
        (place, drift, level, gain, fading) = (sound.place, sound.drift, sound.level, sound.loops ? 0 : 1, false)
        (own, beside) = (sound.own, sound.beside)
        self.aside = aside
        left = sound.loops ? .infinity : Float(count) / Float(format.sampleRate) + Float(wait) / Float(format.sampleRate)
        aim(ear, world: world)
        player.scheduleBuffer(pcm, at: nil, options: sound.loops ? [.interrupts, .loops] : .interrupts, completionHandler: nil)
    }

    func follow(_ ear: Ear, dt: Float, moved: V, bee: (place: V, speed: Float)?, world: Bool, aside: Float) {
        guard left > 0 else { return }
        self.aside = aside
        left -= dt
        place += drift * dt - moved
        if own { place = ear.point(beside) }
        if voice == .bee {
            if let bee {
                // Wings beat faster as it flies faster, and the pitch falls as it goes by.
                let old = ear.distance(place)
                place = bee.place
                let away = min(12, max(-12, (ear.distance(place) - old) / max(dt, 0.001)))
                if world {
                    let rate = (0.96 + 0.05 * min(4, max(0, bee.speed))) * (1 - away / 343)
                    player.rate += (min(1.4, max(0.7, rate)) - player.rate) * 0.2
                }
            } else {
                fading = true
            }
        }
        // One that sits on a flower folds its wings.
        if voice == .bee, !fading, let bee, bee.speed < 0.03 {
            gain = max(0, gain - dt / 0.15)
        } else if fading {
            gain = max(0, gain - dt / 0.06)
        } else if gain < 1 {
            gain = min(1, gain + dt / 0.25)
        }
        aim(ear, world: world)
        // Silent already, so stopping it here cannot click.
        if fading && gain == 0 && left > 0.06 { left = 0.06 }
        if left <= 0 {
            player.volume = 0
            if !world { player.pan = 0 }
            if voice == .bee || fading { player.stop();restart() }
            fading = false
        }
    }

    private func restart() {
        guard player.engine?.isRunning == true else { return }
        if #available(iOS 27.0, macOS 27.0, tvOS 27.0, *) { try? player.playAudio() } else { player.play() }
    }

    private func aim(_ ear: Ear, world: Bool) {
        let distance = ear.distance(place), shade = ear.shelter(place)
        let loud = level * gain * (voice.ofFire ? 1 : aside) * (voice == .song ? Nearby.songFall(distance) : Ear.fall(distance))
        if world {
            // Only the direction, a metre away: the level already has the distance in it.
            var way = ear.local(place)
            way = distance > 0.05 ? way / distance : V(0,0,-1)
            player.position = AVAudio3DPoint(x: way.x, y: way.y, z: way.z)
            player.obstruction = -14 * shade
            player.volume = loud * 1.35
        } else {
            if voice == .bee { player.pan = gain > 0 ? 0.6 * ear.side(place) : 0 }
            player.volume = loud * (1 - 0.55 * shade)
        }
    }

    func silence(_ format: AVAudioFormat) {
        guard left > 0 else { return }
        player.volume = 0
        left = 0
        player.stop()
        restart()
    }
}

// MARK: - Offline clips

/// Stereo samples at 48 kHz while they are being prepared.
struct Clip {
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
        guard let url = ["m4a", "wav"].lazy.compactMap({ bundle.url(forResource: name, withExtension: $0) }).first,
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
struct Noise {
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

struct LowPass {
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

struct Band {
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

enum Synth {
    static let rate = Float(SoundBank.sampleRate)

    /// A damped wood resonance.
    static func ring(_ clip: inout Clip, at start: Float, hertz: Float, decay: Float,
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
    static func burst(_ clip: inout Clip, _ noise: inout Noise, at start: Float, decay: Float,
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
    static func grain(_ clip: inout Clip, _ wood: [Float], at start: Float, pitch: Float, decay: Float,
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
    static func woven(_ noise: inout Noise, _ source: [Float], seconds: Float, piece length: Float) -> [Float] {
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
            // The first limb often bursts while the rush is at its height, so it leaves room for that.
            top = 0.30
            // The resin takes with a soft thump: gas that catches all at once.
            burst(&clip, &noise, at: 0.001, decay: 0.045, low: 90, high: 480, level: 2.4, rise: 0.012)
            ring(&clip, at: 0.002, hertz: noise.range(76, 92), decay: 0.06, level: 0.7, drop: 0.7)
            ring(&clip, at: 0.002, hertz: noise.range(190, 225), decay: 0.035, level: 0.35, drop: 0.4)
            // Then the flames draw in air and run over the whole coat, within the 0.35 s in which they are seen to.
            var low = Band(170, 900), high = Band(700, 3_600), rush = [Float](repeating: 0, count: Int(1.02 * rate))
            var gust: Float = 1, target: Float = 1
            for i in rush.indices {
                if i % 1_500 == 0 { target = noise.range(0.55, 1.15) }
                gust += (target - gust) * 0.003
                let t = Float(i) / rate, rise = min(1, t / 0.27), swell = rise * rise * (t < 0.27 ? 1 : exp(-(t - 0.27) / 0.20)) * min(1, (1.02 - t) / 0.1)
                let value = noise.next()
                rush[i] = (low.process(value) * 1.5 + high.process(value) * 0.75 * rise) * swell * gust
            }
            lay(&clip, rush, at: 0.012, level: 1.15)
            // Hair by hair it begins to crackle.
            var at: Float = 0.07
            while at < 0.95 {
                let heat = min(1, at / 0.25) * exp(-max(0, at - 0.3) / 0.35), pan = noise.range(-0.6, 0.6)
                burst(&clip, &noise, at: at, decay: noise.range(0.0003, 0.0018), low: noise.range(1_100, 3_500),
                      high: noise.range(5_000, 10_000), level: heat * noise.unit() * noise.range(0.3, 1.1), pan: pan)
                if noise.unit() < 0.14 * heat {
                    grain(&clip, wood[noise.index(wood.count)], at: at, pitch: noise.range(2, 2.8), decay: 0.003,
                          low: 900, high: 7_000, level: heat * 0.7, pan: pan)
                }
                at += noise.range(0.004, 0.026)
            }

        case .breakLimb:
            clip = Clip(seconds: 0.9)
            top = 0.54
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
        clip = clip.firm(cue == .breakLimb ? 4.4 : 3)
        if cue == .breakLimb {
            // Splinters at the very top of hearing overshoot between two samples and would crackle.
            var left = LowPass(11_000), right = left
            for i in 0 ..< clip.count {
                clip.left[i] = left.process(clip.left[i])
                clip.right[i] = right.process(clip.right[i])
            }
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
    static func around(_ seconds: Float, _ make: (inout Clip) -> Void) -> Clip {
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
    static func muffled(_ clip: Clip, _ hertz: Float) -> Clip {
        func soft(_ x: [Float]) -> [Float] {
            var filter = LowPass(hertz)
            for value in x { _ = filter.process(value) }
            return x.map { filter.process($0) }
        }
        return Clip(left: soft(clip.left), right: soft(clip.right))
    }

    /// Takes the tall tips off dense grains, so the whole can be loud enough under full scale.
    static func rounded(_ clip: Clip, rms: Float) -> Clip {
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
                // Those by the ear have a place of their own. These are all round and too many to know again.
                let near = noise.unit() < 0.12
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
                at += noise.range(0.08, 0.62)
            }
        }.firm(2.0).levelled(peak: 0.85)
    }

    /// The wood after dark: a slow wind in the leaves. The twigs and the owl have a place of their own, see
    /// YearSounds.swift, so that none of them comes round with the loop.
    static func night() -> Clip {
        rounded(muffled(muffled(bed(seconds: 37.7, seed: 1_601, low: 90, high: 520, shimmer: 0.12,
                                    gusts: [(2, 0.3), (3, 0.18), (7, 0.08)]), 900), 1_800), rms: SoundBank.bedLevel)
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

    // MARK: Other trees, snow and what is near

    /// Wind in a pine: one long soft hiss without a single leaf in it.
    static func needles(_ recording: Clip?) -> Clip {
        let clip = recording ?? bed(seconds: 16.3, seed: 2_003, low: 900, high: 4_200, shimmer: 0.4, gusts: [(1, 0.12), (4, 0.08)])
        return rounded(clip, rms: SoundBank.bedLevel)
    }

    /// Small stiff leaves on long stalks: light, dry and quick, and never quite together.
    static func birch(_ recording: [Float]?) -> Clip {
        let seconds: Float = 11.3
        let clip = around(seconds) { clip in
            var noise = Noise(seed: 2_111)
            if let recording {
                let small = Clip(left: recording, right: recording).highPassed(900).resampled(1.7).left
                for (pan, level) in [(-0.8, 1), (0.8, 1), (0, 0.5)] as [(Float, Float)] {
                    let part = woven(&noise, small, seconds: seconds + 0.6, piece: 0.11)
                    let round = Clip(left: part, right: part).loopable(fade: Int(0.6 * rate)).levelled(peak: 0.5 * level)
                    for i in 0 ..< round.count {
                        clip.left[i] += round.left[i] * (1 - max(pan, 0))
                        clip.right[i] += round.right[i] * (1 + min(pan, 0))
                    }
                }
            }
            // Leaf on leaf. A twig sets a few of them going in turn.
            for _ in 0 ..< Int(seconds * (recording == nil ? 190 : 34)) {
                var at = noise.range(0, seconds)
                let pan = noise.range(-0.9, 0.9), level = noise.range(0.12, 0.5)
                for _ in 0 ..< 2 + noise.index(5) {
                    burst(&clip, &noise, at: at, decay: noise.range(0.0008, 0.0028), low: noise.range(1_700, 3_200),
                          high: noise.range(5_000, 8_500), level: level * noise.range(0.5, 1), pan: pan)
                    at += noise.range(0.008, 0.026)
                }
            }
        }
        return rounded(muffled(clip, 8_500), rms: SoundBank.bedLevel)
    }

    /// Dead leaves: curled, hard and brittle. They scrape along the bark and tick against each other.
    static func dryLeaves(_ recording: [Float]?) -> Clip {
        let seconds: Float = 13.1
        let clip = around(seconds) { clip in
            var noise = Noise(seed: 2_203)
            if let recording {
                let crisp = Clip(left: recording, right: recording).highPassed(1_300).resampled(1.2).left
                for pan in [Float(-0.7), 0.7] {
                    let part = woven(&noise, crisp, seconds: seconds + 0.6, piece: 0.17)
                    let round = Clip(left: part, right: part).loopable(fade: Int(0.6 * rate)).levelled(peak: 0.45)
                    for i in 0 ..< round.count {
                        clip.left[i] += round.left[i] * (1 - max(pan, 0))
                        clip.right[i] += round.right[i] * (1 + min(pan, 0))
                    }
                }
            }
            for _ in 0 ..< Int(seconds * (recording == nil ? 90 : 9)) {
                // One leaf that turns over: a run of crackles, close together and uneven.
                var at = noise.range(0, seconds)
                let pan = noise.range(-0.9, 0.9), level = noise.range(0.15, 0.7)
                for _ in 0 ..< 4 + noise.index(12) {
                    burst(&clip, &noise, at: at, decay: noise.range(0.0004, 0.0022), low: noise.range(1_100, 2_600),
                          high: noise.range(4_500, 9_500), level: level * noise.range(0.2, 1), pan: pan)
                    at += noise.range(0.002, 0.022)
                }
            }
        }
        return rounded(muffled(clip, 8_000), rms: SoundBank.bedLevel)
    }

    /// The recorded chorus. Without it only a soft stir of leaves, since no bird is ever made up.
    static func chorus(_ recording: Clip?) -> Clip {
        rounded(recording ?? bed(seconds: 20.2, seed: 2_309, low: 300, high: 1_500, shimmer: 0.3, gusts: [(3, 0.1)]), rms: SoundBank.bedLevel)
    }

    /// What lies on bark, ordered as `StepLayer.Kind`.
    static func layers(_ snow: [Float]?, wood: [[Float]], claws: [[Float]]) -> [[[Float]]] {
        let takes = StepLayer.takes, slot = 9_600
        return StepLayer.Kind.allCases.map { kind in
            (0 ..< takes).map { take in
                var noise = Noise(seed: UInt64(6_000 + kind.rawValue * 100 + take))
                var clip = Clip(seconds: 0.2)
                switch kind {
                case .flake:
                    // A scale thinner than paper bends, lets go and flicks back.
                    var at = noise.range(0.001, 0.006)
                    for _ in 0 ..< 3 + noise.index(6) {
                        burst(&clip, &noise, at: at, decay: noise.range(0.0005, 0.0018), low: noise.range(1_800, 3_400),
                              high: noise.range(6_000, 10_000), level: noise.range(0.25, 1), pan: 0)
                        at += noise.range(0.003, 0.019)
                    }
                    ring(&clip, at: noise.range(0.001, 0.01), hertz: noise.range(1_300, 2_300), decay: 0.003, level: 0.14)
                case .powder, .crust, .packed:
                    let first = ((kind.rawValue - 1) * takes + take) * slot
                    if let snow, snow.count >= first + slot {
                        clip.left = Array(snow[first ..< first + slot])
                    } else {
                        let hard: Float = kind == .crust ? 1 : kind == .packed ? 0.5 : 0
                        for _ in 0 ..< Int(60 - 44 * hard) {
                            let at = noise.unit() * noise.unit() * (0.07 - 0.03 * hard)
                            burst(&clip, &noise, at: at, decay: noise.range(0.0006, 0.004), low: noise.range(400, 1_500 + 900 * hard),
                                  high: noise.range(2_800, 7_500), level: noise.range(0.1, 0.6) * exp(-at / 0.03))
                        }
                    }
                case .scratch, .squelch, .leaf, .slush, .skin:
                    YearSynth.layer(kind, &clip, &noise, claws: claws)
                case .ice:
                    // Glass under a needle: a hard tick, and thin notes that share no key.
                    grain(&clip, claws[noise.index(claws.count)], at: 0.0006, pitch: noise.range(1.3, 1.8), decay: 0.0012,
                          low: 2_800, high: 14_000, level: 1, pan: 0, rise: 0.0004)
                    let note = noise.range(2_900, 4_300)
                    for part in [1, 1.62, 2.31] as [Float] {
                        ring(&clip, at: 0.0006, hertz: note * part * noise.range(0.97, 1.03), decay: noise.range(0.002, 0.006) / part, level: 0.22 / part)
                    }
                    if noise.unit() < 0.5 {
                        for n in 0 ..< 5 { burst(&clip, &noise, at: 0.004 + Float(n) * noise.range(0.002, 0.004), decay: 0.0007, low: 3_200, high: 9_000, level: 0.16) }
                    }
                }
                clip.right = clip.left
                clip.fadeEdges(head: 8, tail: 480)
                let x = clip.levelled(peak: 1).left
                // Silence at its end would only be added up for nothing.
                let end = min(x.count, (x.lastIndex { abs($0) > 0.012 } ?? x.count - 1) + 240)
                return (0 ..< end).map { x[$0] * min(1, Float(end - 1 - $0) / 240) }
            }
        }
    }

    /// Samples in which one half of a phrase gives way to the other.
    static let breath = 960

    /// Every phrase in a slot of 3.3 seconds, cut at its quietest moment near the middle.
    static func phrases(_ recording: [Float]?) -> (heads: [[Float]], tails: [[Float]]) {
        let slot = 158_400, hop = 480
        guard let recording, recording.count >= slot * RobinSong.takes else { return ([], []) }
        var heads = [[Float]](), tails = [[Float]]()
        for take in 0 ..< RobinSong.takes {
            let x = Array(recording[take * slot ..< (take + 1) * slot])
            let level = stride(from: 0, to: slot, by: hop).map { start in
                x[start ..< start + hop].reduce(Float(0)) { $0 + $1 * $1 }.squareRoot()
            }
            let floor = 0.03 * (level.max() ?? 0)
            let first = level.firstIndex { $0 > floor } ?? 0, last = level.lastIndex { $0 > floor } ?? level.count - 1
            let cut = (first + (last - first) * 3 / 10 ... first + (last - first) * 7 / 10).min { a, b in
                level[a - 1] + level[a] + level[a + 1] < level[b - 1] + level[b] + level[b + 1] }! * hop
            var head = Array(x[max(0, first - 1) * hop ..< cut + breath]), tail = Array(x[cut ..< min(slot, (last + 1) * hop + 2_400)])
            for i in 0 ..< breath {
                let t = Float(i) / Float(breath)
                head[head.count - 1 - i] *= t
                tail[i] *= t
            }
            for i in 0 ..< 240 { head[i] *= Float(i) / 240 }
            for i in 0 ..< 2_400 { tail[tail.count - 1 - i] *= Float(i) / 2_400 }
            heads.append(head)
            tails.append(tail)
        }
        return (heads, tails)
    }

    /// A robin goes: a quick whirr of short soft wings, each beat weaker, after a flick of the twig.
    static func wings(_ number: Int) -> [Float] {
        var noise = Noise(seed: UInt64(6_700 + number)), clip = Clip(seconds: 0.75)
        burst(&clip, &noise, at: 0.002, decay: 0.002, low: 1_400, high: 5_000, level: 0.35)
        var at: Float = 0.018
        for beat in 0 ..< 11 {
            let level = 0.9 * exp(-Float(beat) / 5)
            burst(&clip, &noise, at: at, decay: noise.range(0.006, 0.010), low: 380, high: noise.range(2_300, 3_600), level: level * 1.6, rise: 0.007)
            burst(&clip, &noise, at: at + 0.012, decay: 0.004, low: 900, high: 5_000, level: level * 0.4, rise: 0.003)
            at += noise.range(0.040, 0.050)
        }
        clip.fadeEdges()
        return clip.levelled(peak: 0.9).left
    }

    /// A living limb that takes the wind: cut from the recorded bough, or a slow stick and slip.
    static func creaks(_ bough: [Float]?) -> [[Float]] {
        guard let bough, bough.count > 60_000 else {
            return (0 ..< 4).map { number in
                var noise = Noise(seed: UInt64(6_800 + number)), clip = Clip(seconds: 0.8), at: Float = 0.02
                let note = noise.range(260, 420)
                while at < 0.6 {
                    ring(&clip, at: at, hertz: note * (1 + 0.2 * at), decay: 0.007, level: sin(at / 0.62 * .pi) * noise.range(0.4, 1))
                    at += noise.range(0.008, 0.02) * (1.6 - at)
                }
                clip.fadeEdges()
                return clip.levelled(peak: 0.9).left
            }
        }
        let split = min(bough.count - 100, Int(1.15 * rate))
        return [Array(bough[..<split]), Array(bough[split...])].flatMap { part in
            [0.86, 1.0, 1.17].map { pitch in
                var clip = Clip(left: part, right: part).resampled(pitch)
                clip.fadeEdges(head: 960, tail: 4_800)
                return clip.levelled(peak: 0.9).left
            }
        }
    }

    /// One round drop on a leaf or on bark.
    static func drop(_ number: Int) -> [Float] {
        var noise = Noise(seed: UInt64(6_900 + number)), clip = Clip(seconds: 0.16)
        let note = noise.range(600, 1_450)
        burst(&clip, &noise, at: 0.001, decay: noise.range(0.0008, 0.002), low: 900, high: 6_000, level: 0.6)
        ring(&clip, at: 0.002, hertz: note, decay: noise.range(0.006, 0.015), level: 0.5, drop: -0.22)
        if noise.unit() < 0.4 { ring(&clip, at: noise.range(0.05, 0.1), hertz: note * noise.range(1.2, 1.6), decay: 0.005, level: 0.2, drop: -0.2) }
        clip.fadeEdges()
        return clip.levelled(peak: 0.9).left
    }

    /// A load of snow leaves a limb: a hush that gathers, a soft heap on the limb below, and dust.
    static func slide(_ number: Int) -> [Float] {
        var noise = Noise(seed: UInt64(7_000 + number)), clip = Clip(seconds: 1.5)
        let land = noise.range(0.42, 0.6)
        for _ in 0 ..< 260 {
            let at = land * noise.unit().squareRoot()
            burst(&clip, &noise, at: at, decay: noise.range(0.003, 0.012), low: noise.range(250, 900), high: noise.range(1_800, 4_200),
                  level: noise.range(0.03, 0.14) * at / land, rise: 0.003)
        }
        burst(&clip, &noise, at: land, decay: 0.030, low: 110, high: 620, level: 1.9, rise: 0.004)
        for _ in 0 ..< 90 {
            let late = noise.unit() * noise.unit() * 0.75
            burst(&clip, &noise, at: land + late, decay: noise.range(0.002, 0.009), low: noise.range(400, 1_400), high: noise.range(2_200, 5_500),
                  level: noise.range(0.05, 0.3) * exp(-late / 0.22), rise: 0.001)
        }
        clip.fadeEdges()
        return clip.levelled(peak: 0.9).left
    }

    /// A gust on its way through one crown: a swell of that tree's own wind.
    static func gust(_ loops: [AVAudioPCMBuffer], _ number: Int) -> [Float] {
        // `number` is the sample from which the piece is cut.
        let count = Int(5.6 * rate), first = number
        return (0 ..< count).map { i in
            let t = Float(i) / Float(count), rise = min(1, t / 0.42), fall = min(1, (1 - t) / 0.58)
            let swell = rise * rise * (3 - 2 * rise) * fall * fall * (3 - 2 * fall)
            return swell * loops.reduce(Float(0)) { $0 + $1.floatChannelData![0][(first + i) % Int($1.frameLength)] } / Float(loops.count).squareRoot()
        }
    }
}
