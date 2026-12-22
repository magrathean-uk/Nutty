import AVFoundation
import Foundation
import os

/// Close bark contacts over a quiet woodland bed. Call every method on the main thread.
///
/// All sound is rendered or loaded once, in the background, into immutable PCM buffers.
/// Playback uses only AVAudioPlayerNode, so no code of ours runs on the render thread.
/// Calls return at once: the session, engine and graph live on one private serial queue.
///
/// Optional bundle clips (missing or unreadable ones are synthesised):
/// `forest.wav` (seamless loop), `crack.wav`, `friction.wav`, `grip1.wav` ... `grip4.wav`.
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

    /// Climbing speed in metres per second. Cheap enough to call every frame.
    func setSpeed(_ speed: Float) { conductor.setSpeed(speed) }

    /// Fades out. A collision or summit sound that is already playing finishes first.
    func pause() {
        conductor.queue.async { [conductor] in conductor.pause() }
    }

    /// Fades out quickly and releases the audio engine. `start()` works again afterwards.
    func stop() {
        conductor.setSpeed(0)
        conductor.queue.async { [conductor] in conductor.stop() }
    }

    func play(_ contact: Contact) {
        let now = ProcessInfo.processInfo.systemUptime
        conductor.queue.async { [conductor] in conductor.play(contact, at: now) }
    }
}

// MARK: - Playback control

/// Sole owner of the audio session, engine and mix. Apart from `init` and `setSpeed`,
/// everything here runs on `queue`, which is what makes the unchecked conformance sound.
private final class Conductor: @unchecked Sendable {
    private enum State { case stopped, running, pausing, paused, stopping }
    private typealias Action = @Sendable (Conductor) -> Void

    /// Automatic climbing speed, in metres per second, at which the air rush is full.
    private static let fullSpeed: Float = 1.5
    private static let tick: TimeInterval = 1.0 / 50.0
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
    private let targetSpeed = OSAllocatedUnfairLock(initialState: Float(0))
    private var speed: Float = 0
    private var ambience: Float = 0
    private var contacts: Float = 0
    private var duckUntil: TimeInterval = 0
    private var tailUntil: TimeInterval = 0

    private var random = Noise(seed: UInt64.random(in: 1 ... UInt64.max))
    private var recentGrips: [Int] = []
    private var lastGripRate = -1
    private var lastGrip: TimeInterval = -1
    private var lastScrape: TimeInterval = -1
    private var lastImpact: TimeInterval = -1
    private var lastClear: TimeInterval = -1
    private var scrapeSide = false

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
        contacts = 1
        tailUntil = 0
        resetRetries()
        resume()
    }

    /// Called from the main thread. The lock is only ever held to copy one number.
    func setSpeed(_ speed: Float) {
        let target = speed.isFinite ? min(max(speed / Self.fullSpeed, 0), 1) : 0
        targetSpeed.withLock { $0 = target }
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
    func play(_ contact: Contact, at now: TimeInterval) {
        // A contact held up behind an engine launch is dropped, not heard late.
        guard ProcessInfo.processInfo.systemUptime - now < 0.1 else { return }
        // Impact and summit are often reported in the same frame as the pause.
        let ending = contact == .collision || contact == .finish
        guard state == .running || (state == .pausing && ending),
              let bank, let graph, graph.engine.isRunning else { return }

        switch contact {
        case .left: playGrip(right: false, now, bank, graph)
        case .right: playGrip(right: true, now, bank, graph)
        case .scrape:
            guard now - lastScrape > 0.12 else { return }
            lastScrape = now
            scrapeSide.toggle()
            let options = scrapeSide ? bank.scrapesRight : bank.scrapesLeft
            graph.scrapes.play(pick(options), volume: 0.42 * jitter(0.15))
        case .collision:
            guard now - lastImpact > 0.3 else { return }
            lastImpact = now
            let buffer = pick(bank.collisions)
            duckUntil = now + 0.8
            tailUntil = now + seconds(buffer)
            graph.impacts.play(buffer, volume: 0.85)
        case .clear:
            guard now - lastClear > 0.2 else { return }
            lastClear = now
            graph.impacts.play(pick(bank.clears), volume: 0.24 * jitter(0.15))
        case .finish:
            tailUntil = now + seconds(bank.finish)
            graph.impacts.play(bank.finish, volume: 0.42)
        }
    }

    // MARK: Contact variation

    private func playGrip(right: Bool, _ now: TimeInterval, _ bank: SoundBank, _ graph: AudioGraph) {
        let gap = now - lastGrip
        guard gap > 0.035 else { return }
        lastGrip = now

        // Never repeat either of the last two recordings, nor the last pitch.
        var source = random.index(bank.gripSources)
        while recentGrips.contains(source) { source = (source + 1) % bank.gripSources }
        recentGrips.append(source)
        if recentGrips.count > 2 { recentGrips.removeFirst() }
        var rate = random.index(SoundBank.gripRates.count)
        if rate == lastGripRate { rate = (rate + 1) % SoundBank.gripRates.count }
        lastGripRate = rate

        let side = right ? bank.gripsRight : bank.gripsLeft
        let density = gap < 0.12 ? Float(0.6 + 0.4 * gap / 0.12) : 1
        let effort = 0.30 + 0.12 * speed
        graph.grips.play(side[source * SoundBank.gripRates.count + rate],
                         volume: effort * density * jitter(0.22))
    }

    private func pick(_ options: [AVAudioPCMBuffer]) -> AVAudioPCMBuffer {
        options[random.index(options.count)]
    }

    private func jitter(_ amount: Float) -> Float { 1 + amount * random.next() }

    private func seconds(_ buffer: AVAudioPCMBuffer) -> TimeInterval {
        Double(buffer.frameLength) / SoundBank.sampleRate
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
        guard activated, state == .running, !interrupted,
              let bank, let fresh = AudioGraph(bank: bank) else { return }
        ambience = 0
        fresh.setLevels(ambience: 0, contacts: contacts, speed: speed)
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
        timer.schedule(deadline: .now() + Self.tick, repeating: Self.tick, leeway: .milliseconds(2))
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
        let holdingTail = state == .pausing && now < tailUntil
        let bed: Float = running ? (now < duckUntil ? 0.45 : 1) : 0
        approach(&ambience, bed, dt, tau: bed > ambience ? 0.4 : 0.05)
        approach(&contacts, running || holdingTail ? 1 : 0, dt, tau: 0.03)
        approach(&speed, targetSpeed.withLock { $0 }, dt, tau: 0.15)
        graph?.setLevels(ambience: ambience, contacts: contacts, speed: speed)

        guard !running else { return }
        let audible = graph?.engine.isRunning == true && (ambience > 0.004 || contacts > 0.004)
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

    private func approach(_ value: inout Float, _ target: Float, _ dt: Float, tau: Float) {
        value += (target - value) * (1 - exp(-dt / tau))
    }
}

// MARK: - Playback graph

/// Fixed set of players feeding two buses. Rebuilt whole when the output route changes.
/// Built, used and released only on the conductor's queue.
private final class AudioGraph: @unchecked Sendable {
    /// Round-robin players that stay started, so a contact only has to schedule a buffer.
    final class Voices {
        let players: [AVAudioPlayerNode]
        private var next = 0
        init(_ count: Int) { players = (0 ..< count).map { _ in AVAudioPlayerNode() } }

        func play(_ buffer: AVAudioPCMBuffer, volume: Float) {
            let player = players[next]
            next = (next + 1) % players.count
            player.volume = volume
            player.scheduleBuffer(buffer, at: nil, options: .interrupts, completionHandler: nil)
        }
    }

    let engine = AVAudioEngine()
    let grips = Voices(6)
    let scrapes = Voices(2)
    let impacts = Voices(3)
    private let forest = AVAudioPlayerNode()
    private let lowAir = AVAudioPlayerNode()
    private let highAir = AVAudioPlayerNode()
    private let ambienceBus = AVAudioMixerNode()
    private let contactBus = AVAudioMixerNode()
    private let players: [AVAudioPlayerNode]

    init?(bank: SoundBank) {
        players = [forest, lowAir, highAir] + grips.players + scrapes.players + impacts.players

        // With no output device this format is empty, and connecting would raise an exception.
        let output = engine.outputNode.outputFormat(forBus: 0)
        guard output.sampleRate > 0, output.channelCount > 0 else { return nil }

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
            player.scheduleBuffer(loop, at: nil, options: .loops, completionHandler: nil)
        }
        #if PRESENTATION_TEST
        engine.mainMixerNode.outputVolume = 0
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

    func setLevels(ambience: Float, contacts: Float, speed: Float) {
        ambienceBus.outputVolume = ambience
        contactBus.outputVolume = contacts
        forest.volume = 0.50 - 0.12 * speed
        lowAir.volume = 0.05 + 0.30 * speed
        highAir.volume = 0.22 * speed * speed
    }

    func shutDown() { engine.stop() }
}

// MARK: - Sound bank

/// Every buffer the game can play. Never modified after loading.
final class SoundBank: @unchecked Sendable {
    static let sampleRate: Double = 48_000
    static let gripRates: [Double] = [0.91, 1.0, 1.1]

    let format: AVAudioFormat
    let forest: AVAudioPCMBuffer
    let lowAir: AVAudioPCMBuffer
    let highAir: AVAudioPCMBuffer
    /// Ordered by source, then by pitch.
    let gripsLeft: [AVAudioPCMBuffer]
    let gripsRight: [AVAudioPCMBuffer]
    let gripSources: Int
    let scrapesLeft: [AVAudioPCMBuffer]
    let scrapesRight: [AVAudioPCMBuffer]
    let collisions: [AVAudioPCMBuffer]
    let clears: [AVAudioPCMBuffer]
    let finish: AVAudioPCMBuffer

    static func load() -> SoundBank? {
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2) else { return nil }
        return SoundBank(format: format)
    }

    private init?(format: AVAudioFormat) {
        func buffer(_ clip: Clip) -> AVAudioPCMBuffer? { clip.buffer(format) }
        func buffers(_ clips: [Clip]) -> [AVAudioPCMBuffer]? {
            let made = clips.compactMap(buffer)
            return made.count == clips.count && !made.isEmpty ? made : nil
        }

        let bed = Clip.bundled("forest", limit: 90, loop: true) ?? Synth.forest()
        let grips = (1 ... 4).map { number in
            (Clip.bundled("grip\(number)", limit: 0.35) ?? Synth.grip(number)).levelled(peak: 0.9)
        }
        let scrape = (Clip.bundled("friction", limit: 1.2) ?? Synth.scrape()).levelled(peak: 0.9)
        let crack = (Clip.bundled("crack", limit: 3) ?? Synth.collision()).levelled(peak: 0.9)
        let rates = Self.gripRates
        let scrapeRates = [0.9, 1.0, 1.12]

        guard let forest = buffer(bed.levelled(rms: 0.1)),
              let lowAir = buffer(Synth.air(low: true).levelled(rms: 0.1)),
              let highAir = buffer(Synth.air(low: false).levelled(rms: 0.1)),
              let gripsLeft = buffers(grips.flatMap { grip in rates.map { grip.resampled($0).placed(right: false) } }),
              let gripsRight = buffers(grips.flatMap { grip in rates.map { grip.resampled($0).placed(right: true) } }),
              let scrapesLeft = buffers(scrapeRates.map { scrape.resampled($0).balanced(-0.4) }),
              let scrapesRight = buffers(scrapeRates.map { scrape.resampled($0).balanced(0.4) }),
              let collisions = buffers([(0.94, -0.12), (1.0, 0), (1.05, 0.12)].map {
                  crack.resampled($0.0).balanced(Float($0.1))
              }),
              let clears = buffers((1 ... 3).map { Synth.leaves($0, seconds: 0.55).levelled(peak: 0.9) }),
              let finish = buffer(Synth.leaves(9, seconds: 2.4).levelled(peak: 0.9))
        else { return nil }

        self.format = format
        self.forest = forest
        self.lowAir = lowAir
        self.highAir = highAir
        self.gripsLeft = gripsLeft
        self.gripsRight = gripsRight
        gripSources = grips.count
        self.scrapesLeft = scrapesLeft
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
    static func bundled(_ name: String, limit: Double, loop: Bool = false) -> Clip? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "wav"),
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

    /// Places one paw beside the head: the far ear is quieter, duller and 0.27 ms late.
    func placed(right side: Bool) -> Clip {
        // Use the stronger channel, since summing a spaced recording can cancel.
        let leftEnergy = left.reduce(0) { $0 + $1 * $1 }
        let rightEnergy = right.reduce(0) { $0 + $1 * $1 }
        let mono = leftEnergy >= rightEnergy ? left : right
        let delay = 13
        var near = [Float](repeating: 0, count: count + delay)
        var far = near
        var shade = LowPass(4_200)
        for i in 0 ..< count {
            near[i] = mono[i]
            far[i + delay] = 0.5 * shade.process(mono[i])
        }
        return side ? Clip(left: far, right: near) : Clip(left: near, right: far)
    }

    /// Negative leans left. Only ever attenuates, so the peak level holds.
    func balanced(_ amount: Float) -> Clip {
        Clip(left: left.map { $0 * min(1, 1 - amount) }, right: right.map { $0 * min(1, 1 + amount) })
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
    static func collision() -> Clip {
        var noise = Noise(seed: 4_057)
        var clip = Clip(seconds: 1.3)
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
            let start = noise.range(0.25, 1.1)
            burst(&clip, &noise, at: start, decay: 0.002, low: 1_800, high: 7_000,
                  level: 0.22 * exp(-(start - 0.25) / 0.4), pan: noise.range(-0.9, 0.9))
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
