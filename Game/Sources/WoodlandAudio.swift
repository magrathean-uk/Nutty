import AVFoundation
import Foundation
import os

/// Close bark contacts over a quiet woodland bed. Call every method on the main thread.
///
/// Each source is rendered or loaded once into an immutable PCM buffer.
/// Playback uses AVAudioPlayerNode. Contact mixing happens before scheduling.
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

    /// Fades out. A collision or summit sound that is already playing finishes first.
    func pause() {
        conductor.queue.async { [conductor] in conductor.pause() }
    }

    /// Fades the woodland quickly, lets a collision or summit sound finish, then releases
    /// the audio engine. `start()` works again afterwards.
    func stop() {
        conductor.move(.still)
        conductor.queue.async { [conductor] in conductor.stop() }
    }

    /// `surface` describes what was touched. Without it the bark is bare and a scrape is central.
    func play(_ contact: Contact, surface: ContactSurface = ContactSurface()) {
        let now = ProcessInfo.processInfo.systemUptime
        conductor.queue.async { [conductor] in conductor.play(contact, surface, at: now) }
    }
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
            self.init(side:run.contactSide,strength:speed/Climb.Tuning.climbSpeed)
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
        case .finish: self.init()
        }
    }
}

// MARK: - Shared decisions

/// Chooses the buffer and level for each contact. The live conductor and the offline replay
/// both ask this, so they differ only in the seed.
struct ContactCues {
    enum Voice {
        case grips, scrapes, impacts
        /// Players taken in turn, each cutting off its own previous sound.
        var players: Int {
            switch self {
            case .grips: return 6
            case .scrapes: return 2
            case .impacts: return 3
            }
        }
    }

    struct Cue {
        let buffer: AVAudioPCMBuffer
        let volume: Float
        let voice: Voice
        var seconds: TimeInterval { Double(buffer.frameLength) / SoundBank.sampleRate }
    }

    /// Takes of one paw that must pass before any of them can be heard again.
    static let memory = 5

    private var random: Noise
    private var recent: [[Int]] = [[], []]
    private var lastGrip: TimeInterval = -1
    private var lastScrape: TimeInterval = -1
    private var lastImpact: TimeInterval = -1
    private var lastClear: TimeInterval = -1

    init(seed: UInt64) { random = Noise(seed: seed) }

    /// `now` only needs to increase. `speed` is the smoothed `MixLevels.speed`.
    /// Nil when the contact follows its own kind too closely.
    mutating func cue(_ contact: Contact, _ surface: ContactSurface, at now: TimeInterval,
                      speed: Float, from bank: SoundBank) -> Cue? {
        switch contact {
        case .left, .right:
            let gap = now - lastGrip
            guard gap > 0.035 else { return nil }
            lastGrip = now
            let right = contact == .right
            let buffer = bank.grip(right: right, take: take(right ? 1 : 0), growth: growth(surface.moss))
            let density = gap < 0.12 ? Float(0.6 + 0.4 * gap / 0.12) : 1
            return Cue(buffer: buffer, volume: (0.20 + 0.08 * speed) * density * jitter(0.18), voice: .grips)
        case .scrape:
            guard now - lastScrape > 0.12 else { return nil }
            lastScrape = now
            let options = surface.side < -0.33 ? bank.scrapesLeft
                : surface.side > 0.33 ? bank.scrapesRight : bank.scrapesCentre
            return Cue(buffer:pick(options),volume:(0.17 + 0.29*surface.strength)*jitter(0.15),voice:.scrapes)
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

/// A soft wash at the ears as we pass the side of a bough. Distances
/// are on the unrolled trunk. The centre of a straight-on hit sounds
/// in front. Neighbouring limbs contribute continuously across the seam.
struct Passage: Sendable, Equatable {
    let pace, proximity, side: Float
    private(set) var rustle:Float = 0
    static let still = Passage(pace:0, proximity:0, side:0)

    private init(pace:Float, proximity:Float, side:Float) {
        self.pace = pace
        self.proximity = proximity
        self.side = side
    }

    init(_ run:Climb, forestTime:Float? = nil) {
        self.init(speed:run.speed, height:run.height, angle:run.angle, limbs:run.boughs)
        rustle = OakBreeze.rustle(time:forestTime ?? run.elapsed,height:run.height,angle:run.angle)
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
    var forest: Float { 0.50 - 0.12 * speed + 0.045 * rustle }
    var lowAir: Float { 0.05 + 0.30 * speed + 0.066 * rustle }
    // Move only the high part of the air. Leave the broad canopy bed
    // and the lower wind in place so the whole wood never swings about.
    var highAir: Float { 0.22 * speed * speed * (1+0.55*proximity) * (1+0.21*rustle) }
    var balance: Float { 0.38 * direction }
    func airLevel(_ channel:Int) -> Float {
        // Stereo AVAudioPlayerNode.pan attenuates the far ear linearly.
        highAir * (1-max(0,channel==0 ? balance : -balance))
    }

    static func pace(_ metresPerSecond: Float) -> Float {
        metresPerSecond.isFinite ? min(max(metresPerSecond / fullSpeed, 0), 1) : 0
    }

    mutating func advance(_ dt: Float, running: Bool, ducked: Bool, contactsOpen: Bool, air: Passage) {
        let bed: Float = running ? (ducked ? 0.45 : 1) : 0
        approach(&ambience, bed, dt, tau: bed > ambience ? 0.4 : 0.05)
        approach(&contacts, contactsOpen ? 1 : 0, dt, tau: 0.03)
        approach(&speed, air.pace, dt, tau: 0.15)
        approach(&proximity,air.proximity,dt,tau:0.045)
        approach(&direction,air.side,dt,tau:0.045)
        approach(&rustle,air.rustle,dt,tau:0.10)
    }

    private func approach(_ value: inout Float, _ target: Float, _ dt: Float, tau: Float) {
        value += (target - value) * (1 - exp(-dt / tau))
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

    /// Set every frame and read once a tick, so frames never pile up work on the queue.
    private let passage = OSAllocatedUnfairLock(initialState: Passage.still)
    private var levels = MixLevels()
    private var duckUntil: TimeInterval = 0
    private var tailUntil: TimeInterval = 0

    private var cues = ContactCues(seed: UInt64.random(in: 1 ... UInt64.max))

    init() {
        observeSystem()
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let loaded = SoundBank.load()
            guard let self else { return }
            self.queue.async {
                self.bank = loaded
                self.resume()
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
        interrupted = false
        state = .running
        levels.contacts = 1
        tailUntil = 0
        resetRetries()
        resume()
    }

    /// Called from the main thread. Only the three floats are copied under the lock.
    func move(_ air:Passage) { passage.withLock { $0 = air } }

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

        guard let cue = cues.cue(contact, surface, at: now, speed: levels.speed, from: bank) else { return }
        if contact == .collision { duckUntil = now + MixLevels.duck }
        if ending { tailUntil = now + cue.seconds }
        graph.play(cue)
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
              let bank, let fresh = AudioGraph(bank:bank,ambientFrame:clock) else { return }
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
        levels.advance(dt, running: running, ducked: now < duckUntil,
                       contactsOpen: running || holdingTail, air: passage.withLock { $0 })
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

        func play(_ buffer: AVAudioPCMBuffer, volume: Float) {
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
                for i in 0..<Int(n) {y[i] = x[i]*volume}
            }
            player.scheduleBuffer(copy,at:nil,options:.interrupts,completionHandler:nil)
        }
    }

    let engine = AVAudioEngine()
    private let grips = Voices(ContactCues.Voice.grips.players)
    private let scrapes = Voices(ContactCues.Voice.scrapes.players)
    private let impacts = Voices(ContactCues.Voice.impacts.players)
    private let forest = AVAudioPlayerNode()
    private let lowAir = AVAudioPlayerNode()
    private let highAir = AVAudioPlayerNode()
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

    init?(bank: SoundBank, ambientFrame:UInt64 = 0) {
        players = [forest, lowAir, highAir] + grips.players + scrapes.players + impacts.players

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
                try connect(player, to: index < 3 ? ambienceBus : contactBus, format: bank.format)
            }
        } catch {
            return nil
        }
        for (player, loop) in [(forest, bank.forest), (lowAir, bank.lowAir), (highAir, bank.highAir)] {
            // Queue the remainder once, then the full loop on the next
            // sample. Each layer has its own period. Both channels agree.
            if let tail = Self.remainder(of:loop,at:ambientFrame) {
                player.scheduleBuffer(tail,at:nil,options:[],completionHandler:nil)
            }
            player.scheduleBuffer(loop, at: nil, options: .loops, completionHandler: nil)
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
            for player in players where !player.isPlaying {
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
        switch cue.voice {
        case .grips: grips.play(cue.buffer, volume: cue.volume)
        case .scrapes: scrapes.play(cue.buffer, volume: cue.volume)
        case .impacts: impacts.play(cue.buffer, volume: cue.volume)
        }
    }

    func setLevels(_ levels: MixLevels) {
        ambienceBus.outputVolume = levels.ambience
        contactBus.outputVolume = levels.contacts
        forest.volume = levels.forest
        lowAir.volume = levels.lowAir
        highAir.volume = levels.highAir
        highAir.pan = levels.balance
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
    /// Ordered by take, then by growth.
    private let gripsLeft: [AVAudioPCMBuffer]
    private let gripsRight: [AVAudioPCMBuffer]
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

    func grip(right: Bool, take: Int, growth: Int) -> AVAudioPCMBuffer {
        (right ? gripsRight : gripsLeft)[take * Self.growthLevels.count + growth]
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
        let crack = Synth.collision(Clip.bundled("crack",in:bundle,limit:3))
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
        /// each take, so that a light step is also a different sound.
        func paws(right: Bool) -> [Clip] {
            (0 ..< Self.gripTakes).flatMap { take -> [Clip] in
                let seed = UInt64(3_000 + take * 2 + (right ? 1 : 0))
                let place = Float(take) * 0.618 + (right ? 0.31 : 0)
                let strength = 0.52 + 0.38 * (place - place.rounded(.down))
                let clips = Self.growthLevels.map { Synth.paw(seed, moss: $0, wood: wood) }
                let gain = strength / max(clips[0].peak, 1e-6)
                return clips.map { $0.scaled(gain).heard(right: right) }
            }
        }
        // The recording is nearly all rumble, which would otherwise set the level.
        let drags = [0.9, 1.0, 1.12].enumerated().map { number, rate in
            Synth.drag(number, over: friction.resampled(rate).highPassed(350).levelled(peak: 0.7)).levelled(peak: 0.9)
        }

        guard let forest = buffer(bed.levelled(rms: 0.1)),
              let lowAir = buffer(Synth.air(low: true).levelled(rms: 0.1)),
              let highAir = buffer(Synth.air(low: false).levelled(rms: 0.1)),
              let gripsLeft = buffers(paws(right: false)),
              let gripsRight = buffers(paws(right: true)),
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
        self.gripsLeft = gripsLeft
        self.gripsRight = gripsRight
        self.scrapesLeft = scrapesLeft
        self.scrapesCentre = scrapesCentre
        self.scrapesRight = scrapesRight
        self.collisions = collisions
        self.clears = clears
        self.finish = finish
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
    private let k: Float
    private var y: Float = 0
    init(_ hertz: Float) { k = 1 - exp(-2 * .pi * hertz / Float(SoundBank.sampleRate)) }
    mutating func process(_ x: Float) -> Float {
        y += k * (x - y)
        return y
    }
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
}
