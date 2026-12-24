import Foundation
import MetalKit
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// Opt-in frame evidence for one launch, requested with `AUDIT_SECONDS`. It exists only when that
/// is set. Everything here runs on the main thread, apart from the Metal callbacks, which hop to
/// it, and the final report, which is written in the background once drawing evidence is complete.
///
/// All times are seconds on the mach absolute clock. GPU costs are differences on the GPU clock.
@MainActor
final class FrameCapture {
    struct Settings: Equatable {
        var seconds: Int
        var rate: FrameAudit.Rate
        var folder: String?
        var scenario: AuditScenario = .clean
        var phonePixels = false
        /// The seed of the first endless run.
        var seed: UInt32 = Settings.defaultSeed
        static let defaultSeed: UInt32 = 20_261_224

        /// Nil unless an audit was requested.
        static func read(_ env: [String: String]) -> Result<Settings, Problem>? {
            guard let text = env["AUDIT_SECONDS"] else { return nil }
            guard let seconds = Int(text), 1...1200 ~= seconds else {
                return .failure(Problem("AUDIT_SECONDS must be a whole number from 1 to 1200"))
            }
            guard let rate = Int(env["AUDIT_HZ"] ?? "60").flatMap(FrameAudit.Rate.init(rawValue:)) else {
                return .failure(Problem("AUDIT_HZ must be 60 or 120"))
            }
            guard let scenario = AuditScenario(rawValue: env["AUDIT_SCENARIO"] ?? "clean") else {
                return .failure(Problem("AUDIT_SCENARIO must be clean, mixed or endless"))
            }
            guard let seed = env["AUDIT_SEED"].map({ UInt32($0) }) ?? defaultSeed, seed > 0 else {
                return .failure(Problem("AUDIT_SEED must be a whole number from 1 to 4294967295"))
            }
            let pixels = env["AUDIT_PIXELS"]
            let folder = env["AUDIT_DIR"]
            #if os(macOS)
            guard pixels == nil || pixels == "1206x2622" else {
                return .failure(Problem("AUDIT_PIXELS must be 1206x2622 or unset"))
            }
            guard folder?.hasPrefix("/") ?? true else {
                return .failure(Problem("AUDIT_DIR must be an absolute path"))
            }
            #else
            guard pixels == nil else { return .failure(Problem("AUDIT_PIXELS is only supported on Mac")) }
            guard folder == nil else { return .failure(Problem("AUDIT_DIR is only supported on Mac")) }
            #endif
            return .success(Settings(seconds: seconds, rate: rate, folder: folder, scenario: scenario, phonePixels: pixels != nil, seed: seed))
        }
    }

    struct Problem: Error, Equatable {
        let text: String
        init(_ text: String) { self.text = text }
    }

    struct Record {
        var frame: FrameAudit.Submission
        /// When the presentation callback ran, as opposed to the time it reported.
        var callback: Double?
        var wait: Double
        var footprint: UInt64
        var width, height: Int
        var drawStart: Double = 0
        var metres: Float = 0
        // The link's targets are estimates. Only presentedTime fills a slot.
        var target, plannedPresentation: Double?
        var gpuStart, gpuEnd: Double?
        var simulationStep = 0
        var unadjusted = 0.0
        /// Endless runs only: where the squirrel was, on which tree, and whether it had just landed.
        var place = Place.bark
        var tree = 0
        var landed = false
    }

    enum Place: String { case bark, air, slip }

    /// What one endless run of the audit did, for the summary and its independent replay.
    struct Attempt {
        var seed: UInt32
        var ticks = 0, tree = 0
        var ended = false
        /// Heights of the limbs on each tree reached, to check the near-branch marks.
        var limbs: [[Float]] = []
    }

    struct TreeKey: Hashable { var run, number: Int }

    /// How long one next tree took and when it could be drawn, and when the leap to it began.
    struct TreeNote {
        var built, ready, leapt: Double?
    }

    /// Frames this soon after a landing are reported apart, in 120 Hz ticks.
    nonisolated static let landingTicks = 240

    /// Finds a real presentation to anchor the schedule to.
    struct Warmup {
        static let seconds = 5.0, limit = 15.0, streak = 30
        let period: Double
        private var first = 0.0, last = 0.0, steady = 0

        init(_ rate: FrameAudit.Rate) { period = 1 / Double(rate.rawValue) }

        /// Non-nil once `time` can serve as the anchor; false if the display never settled.
        mutating func add(_ time: Double) -> Bool? {
            guard time > last else { return nil }
            if first == 0 { first = time }
            steady = abs(time - last - period) < period / 4 ? steady + 1 : 0
            last = time
            if time - first < Self.seconds { return nil }
            if steady >= Self.streak { return true }
            return time - first >= Self.limit ? false : nil
        }
    }

    private enum State { case waiting, warming, measuring, stopped }

    let settings: Settings
    var rate: FrameAudit.Rate { settings.rate }
    var waiting: Bool { state == .waiting }
    var running: Bool { state == .warming || state == .measuring }
    /// Counts climbs started, so that every retry is a later scene.
    private(set) var run = 0
    private var grazes = 0, cleanFinishes = 0, recoveries = 0, impacts = 0
    var path: AuditScenario.Path { settings.scenario.path(run) }

    /// The kind of run the audit climbs.
    var kind: Ascent.Kind { settings.scenario == .endless ? .endless : .practice }
    /// The seed for the next climb. Read it to build the run, before `started()`.
    private(set) var nextSeed: UInt32
    private var attempts: [Attempt] = []
    private var trees: [TreeKey: TreeNote] = [:]
    private var place = Place.bark, tree = 0, landed = false
    private var hits = 0, leaps = 0, finds = 0

    func started() {
        run += 1
        grazes = 0
        guard kind == .endless else { return }
        attempts.append(Attempt(seed: nextSeed))
        nextSeed = AuditDriver.seed(after: nextSeed)
        (place, tree, landed) = (.bark, 0, false)
    }
    /// The steering for the next tick.
    func steer(_ run: Ascent) -> Float {
        kind == .endless ? AuditDriver.steer(run) : path.steer(run.ticks)
    }
    /// Call after every `run.step` with what it returned.
    func check(_ news: [RunEvent], in ascent: Ascent) {
        guard kind == .endless else {
            check(news.compactMap { if case .contact(let contact) = $0 { contact } else { nil } }, in: ascent.climb)
            return
        }
        guard running, !attempts.isEmpty else { return }
        let now = attempts.count - 1
        tree = ascent.tree
        place = ascent.crossing != nil ? .air : ascent.slip != nil ? .slip : .bark
        landed = ascent.landedAt.map { ascent.ticks - $0 < Self.landingTicks } ?? false
        attempts[now].ticks = ascent.ticks
        attempts[now].tree = ascent.tree
        while attempts[now].limbs.count <= ascent.tree {
            attempts[now].limbs.append(ascent.climb.course.limbs.map(\.height))
        }
        for event in news {
            switch event {
            case .hurt: hits += 1
            case .took: finds += 1
            case .leapt:
                leaps += 1
                trees[TreeKey(run: run, number: ascent.tree + 1), default: TreeNote()].leapt = CACurrentMediaTime()
            case .ended: attempts[now].ended = true
            default: break
            }
        }
    }
    /// The next tree is ready to draw: `built` seconds of work, finished at `ready` on the
    /// `CACurrentMediaTime` clock.
    func noteTree(number: Int, built: Double, ready: Double) {
        guard state != .stopped, run > 0 else { return }
        trees[TreeKey(run: run, number: number), default: TreeNote()].built = built
        trees[TreeKey(run: run, number: number)]?.ready = ready
    }
    func check(_ events: [Contact], in climb: Climb) {
        guard running else {return}
        if events.contains(.scrape) {grazes += 1}
        let tick = Int((climb.elapsed * Climb.Tuning.ticksPerSecond).rounded())
        guard climb.phase != .climbing || tick >= path.terminalTick else {return}
        guard path.matches(tick:tick, grazes:grazes, phase:climb.phase) else {
            fail("Climb \(run) diverged from the \(path.rawValue) trace at tick \(tick)")
            return
        }
        switch path {
        case .clean: cleanFinishes += 1
        case .graze: recoveries += 1
        case .impact: impacts += 1
        }
    }
    var onStop: (() -> Void)?
    var onNotice: ((String) -> Void)?
    private(set) var notice: String? { didSet { if let notice { onNotice?(notice) } } }

    private var state = State.waiting
    private let born = CACurrentMediaTime()
    private let folder: URL?
    private weak var view: MTKView?
    private var display: Display?
    private weak var watchdog: Timer?
    private var began = 0.0, lastDraw = 0.0
    private var warmup: Warmup
    private var steadyAnchor = false, anchor = 0.0
    private var audit: FrameAudit?
    private var records: [Record] = []
    private var count = 0, scaledFrames = 0
    private var size = (width: 0, height: 0)
    var driver = "MTKView"
    private var thermal = ProcessInfo.processInfo.thermalState
    private var footprint = FrameCapture.footprint()
    #if os(macOS)
    // The local measurement tool starts a new visible process without taking
    // keyboard focus. A hidden or occluded window still invalidates the run.
    let unfocusedTrial = ProcessInfo.processInfo.environment["NUTTY_AUDIT_WINDOW"] == "1"
    private var activity: NSObjectProtocol?
    #else
    private var idleTimerWasDisabled = false
    #endif

    // MARK: - Lifetime

    static func fromEnvironment(_ environment: [String: String] = ProcessInfo.processInfo.environment) -> FrameCapture? {
        switch Settings.read(environment) {
        case nil: return nil
        case .success(let settings)?: return FrameCapture(settings, problem: nil)
        case .failure(let problem)?:
            return FrameCapture(Settings(seconds: 1, rate: .sixty, folder: nil), problem: problem)
        }
    }

    private init(_ settings: Settings, problem: Problem?) {
        self.settings = settings
        nextSeed = settings.seed
        warmup = Warmup(settings.rate)
        var problem = problem
        #if targetEnvironment(simulator)
        problem = Problem("The simulator has no presentation times. Use a real device")
        #endif
        var made: URL?
        if problem == nil {
            // Before any drawing, so that an unwritable folder or a permission prompt cannot spoil a capture.
            do { made = try Self.freshFolder(settings) } catch {
                problem = Problem("Could not create the evidence folder. \(error.localizedDescription)")
            }
        }
        folder = made
        if let problem {
            state = .stopped
            conclude("INVALID " + problem.text)
            return
        }
        // Allocated and touched now, so that recording neither allocates nor looks like a leak.
        let blank = Record(frame: .init(serial: 0, scene: .init(run: 0, clock: 0), submitted: 0, presented: nil,
                                        cpu: nil, gpu: nil, nearBranch: false, thermal: .nominal),
                           callback: nil, wait: 0, footprint: 0, width: 0, height: 0)
        records = Array(repeating: blank, count: (settings.seconds + 5) * settings.rate.rawValue * 11 / 10)
        // The run loop keeps the audit alive until stop() invalidates the
        // timer. Closing a window can otherwise release its last owner before
        // the partial trace and the reason for stopping reach disk.
        let timer = Timer(timeInterval: 1, repeats: true) { [self] _ in
            MainActor.assumeIsolated { self.watch(at: CACurrentMediaTime()) }
        }
        RunLoop.main.add(timer, forMode: .common)
        watchdog = timer
    }

    /// False if the window is not visible yet, or the display or device state rules the audit out.
    func begin(_ view: MTKView, fast: Bool) -> Bool {
        guard state == .waiting, let display = Display(view) else { return false }
        self.view = view
        self.display = display
        began = CACurrentMediaTime()
        lastDraw = began
        state = .warming
        thermal = ProcessInfo.processInfo.thermalState
        guard display.hz >= rate.rawValue, display.hz % rate.rawValue == 0, rate == .sixty || fast else {
            fail("This \(display.hz) Hz display cannot show an even \(rate.rawValue) Hz")
            return false
        }
        checkConditions()
        guard running else { return false }
        #if os(macOS)
        activity = ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .idleDisplaySleepDisabled],
                                                         reason: "Frame audit")
        #else
        idleTimerWasDisabled = UIApplication.shared.isIdleTimerDisabled
        UIApplication.shared.isIdleTimerDisabled = true
        #endif
        say("START \(settings.seconds) s at \(rate.rawValue) Hz on a \(display.hz) Hz display, \(folder?.path ?? "")")
        return true
    }

    /// Ends the audit without scores. The frames so far are still saved.
    func fail(_ reason: String) {
        guard state != .stopped else { return }
        stop(invalid: reason)
    }

    /// The game was paused, by a person or by leaving the foreground.
    func interrupted() {
        if running { fail("The game was paused or left the foreground") }
    }

    /// Call at the start of each draw.
    func beat(at now: Double) {
        lastDraw = now
        // Late callbacks still have over a second to arrive after the last recorded frame.
        if state == .measuring, let audit, now >= audit.closes + 1.5 { stop(invalid: nil) }
    }

    func watch(at now: Double) {
        guard running else {
            if state == .waiting && now - born > 60 { fail("The game did not become visible, active and loaded in 60 s") }
            return
        }
        guard let view else { fail("The rendering view was released"); return }
        footprint = Self.footprint()
        checkConditions()
        if now - lastDraw > 2 { fail("Drawing stopped for over 2 s") }
        if state == .warming && now - began > 30 { fail("No usable presentation times in 30 s") }
        if Display(view) != display { fail("The window was hidden or its display changed") }
    }

    private func checkConditions() {
        thermal = ProcessInfo.processInfo.thermalState
        if thermal.rawValue >= ProcessInfo.ThermalState.serious.rawValue { fail("Thermal state became \(thermal.name)") }
        if ProcessInfo.processInfo.isLowPowerModeEnabled { fail("Low Power Mode is on") }
    }

    // MARK: - Frames

    /// Watches one drawable. Returns its serial if it should be recorded once committed.
    func observe(_ drawable: CAMetalDrawable, at now: Double) -> Int? {
        let recording = state == .measuring && now < (audit?.closes ?? 0) + 0.25
        let serial = recording ? count : nil
        #if !targetEnvironment(simulator)
        guard state == .warming || serial != nil else { return nil }
        size = (drawable.texture.width, drawable.texture.height)
        drawable.addPresentedHandler { [weak self] frame in
            let time = frame.presentedTime, called = CACurrentMediaTime()
            DispatchQueue.main.async { self?.presented(serial, at: time, called: called) }
        }
        #endif
        return serial
    }

    /// Call straight after the commit, in the same draw as `observe`.
    func record(_ serial: Int, clock: Double, step: Int, unadjusted: Double,
                height: Float, start: Double, submitted: Double,
                waited: Double, update: CAMetalDisplayLink.Update?) {
        guard state == .measuring else { return }
        let near: Bool
        if kind == .practice {
            near = Course.limbs.contains { abs($0.height - height) <= 0.6 }
        } else {
            // Heights in the air belong to neither tree.
            let limbs = attempts.last.flatMap { $0.limbs.indices.contains(tree) ? $0.limbs[tree] : nil } ?? []
            near = place != .air && limbs.contains { abs($0 - height) <= 0.6 }
        }
        let record = Record(
            frame: .init(serial: serial, scene: .init(run: run, clock: clock), submitted: submitted, presented: nil,
                         cpu: (CACurrentMediaTime() - start - waited) * 1000, gpu: nil,
                         nearBranch: near, thermal: thermal),
            callback: nil, wait: waited * 1000, footprint: footprint, width: size.width, height: size.height,
            drawStart:start, metres:height, target:update?.targetTimestamp,
            plannedPresentation:update?.targetPresentationTimestamp,simulationStep:step,unadjusted:unadjusted,
            place:place,tree:tree,landed:landed)
        if count < records.count { records[count] = record } else { records.append(record) }
        count += 1
        if settings.phonePixels && (size.width != 1206 || size.height != 2622) {
            fail("The requested 1206 x 2622 drawable was not available")
        } else if size.width != records[0].width || size.height != records[0].height {
            fail("The drawable was resized to \(size.width) x \(size.height)")
        }
    }

    private func presented(_ serial: Int?, at time: Double, called: Double) {
        if let serial {
            guard state == .measuring, serial < count else { return }
            records[serial].frame.presented = time
            records[serial].callback = called
        } else if state == .warming, let steady = warmup.add(time) {
            guard let audit = Self.schedule(settings, anchor: time, now: CACurrentMediaTime()) else {
                fail("Could not fix a schedule")
                return
            }
            self.audit = audit
            anchor = time
            steadyAnchor = steady
            state = .measuring
        }
    }

    func completed(_ serial: Int, _ ok: Bool, start: Double, end: Double, scaled: Bool) {
        guard state == .measuring, serial < count else { return }
        guard ok else {fail("A GPU command failed");return}
        if scaled { scaledFrames += 1 }
        // Unsupported or unavailable timings remain blank, never zero work.
        guard start.isFinite && end.isFinite && start > 0 && end > start else {return}
        records[serial].gpuStart = start
        records[serial].gpuEnd = end
        records[serial].frame.gpu = (end-start)*1000
    }

    /// Whole periods from a real presentation, starting half a second ahead of any measured frame.
    nonisolated static func schedule(_ settings: Settings, anchor: Double, now: Double) -> FrameAudit? {
        let hz = Double(settings.rate.rawValue)
        return FrameAudit(rate: settings.rate, firstDue: anchor + ((now + 0.5 - anchor) * hz).rounded(.up) / hz,
                          slots: settings.seconds * settings.rate.rawValue)
    }

    // MARK: - Evidence

    private func stop(invalid reason: String?) {
        state = .stopped
        watchdog?.invalidate()
        watchdog = nil
        #if os(macOS)
        if let activity { ProcessInfo.processInfo.endActivity(activity) }
        activity = nil
        #else
        if began > 0 { UIApplication.shared.isIdleTimerDisabled = idleTimerWasDisabled }
        #endif
        onStop?()
        notice = reason.map { "Audit invalid. " + $0 } ?? "Audit finished. Saving the evidence."

        let frames = Array(records.prefix(count))
        records = []
        guard let folder else { return conclude("INVALID " + (reason ?? "No evidence folder")) }
        let facts = facts(frames), audit = audit, hz = display?.hz ?? 0, endless = kind == .endless
        DispatchQueue.global(qos: .userInitiated).async {
            var verdict = reason.map { "INVALID " + $0 } ?? "COMPLETE"
            var text = facts
            if reason == nil, let audit {
                let report = audit.report(frames.map(\.frame))
                if report.malformed + report.conflicting + report.missingSerials > 0 || frames.isEmpty {
                    verdict = "INVALID The records are damaged or missing"
                }
                text += Self.summary(report, places: endless ? Self.places(frames, audit) : []) + Self.drift(frames, audit, hz)
            }
            do {
                try Self.csv(frames, endless: endless).write(to: folder.appendingPathComponent("frames.csv"), atomically: true, encoding: .utf8)
                try (verdict + "\n" + text).write(to: folder.appendingPathComponent("summary.txt"),
                                                  atomically: true, encoding: .utf8)
            } catch {
                verdict = "INVALID Could not save the evidence. \(error.localizedDescription)"
            }
            let ending = verdict + " " + folder.path, details = text
            DispatchQueue.main.async {
                print(details, terminator: "")
                self.conclude(ending)
            }
        }
    }

    /// The last line of every audit is this marker.
    private func conclude(_ verdict: String) {
        say(verdict)
        notice = "Audit " + verdict
    }

    private func say(_ line: String) {
        print("NUTTY_AUDIT", line)
        fflush(stdout)
    }

    private func facts(_ frames: [Record]) -> String {
        var debug = false
        assert({ debug = true; return true }())
        let memory = frames.map(\.footprint)
        let allocated = view?.device?.currentAllocatedSize ?? 0
        let muted = ProcessInfo.processInfo.environment["NUTTY_AUDIT_MUTE"] == "1"
        let mode = ProcessInfo.processInfo.environment["NUTTY_AUDIT_WINDOW"] == "1" ? "non-activating" : "foreground"
        return """
        requested \(settings.seconds) s at \(rate.rawValue) Hz\(settings.seconds < 1200 ? ", smoke only" : "")
        build \(debug ? "debug, not representative" : "optimised"), mute \(muted ? "requested" : "not requested")
        system \(ProcessInfo.processInfo.operatingSystemVersionString), GPU \(view?.device?.name ?? "unknown"), display \(display?.hz ?? 0) Hz
        drawable \(frames.first?.width ?? 0) x \(frames.first?.height ?? 0), \(mode)
        timing \(driver), Metal allocated bytes at end \(allocated)
        MetalFX scaled frames \(scaledFrames)
        \(outcomes())
        branch_heights_m \(Course.limbs.map { String($0.height) }.joined(separator:","))
        first_due_s \(audit.map { "\($0.firstDue)" } ?? "none"), anchor_s \(anchor), anchor \(steadyAnchor ? "steady" : "UNSTEADY")
        submissions \(frames.count), climbs started \(run)
        footprint_bytes first \(memory.first ?? 0), max \(memory.max() ?? 0), last \(memory.last ?? 0)

        """
    }

    private func outcomes() -> String {
        guard kind == .endless else {
            return "scenario \(settings.scenario.rawValue), completed clean \(cleanFinishes), recovered \(recoveries), impacts \(impacts)"
        }
        var lines = ["scenario endless, runs ended \(attempts.filter(\.ended).count), hits \(hits), "
            + "trees \(attempts.reduce(0) { $0 + $1.tree + 1 }), leaps \(leaps), finds \(finds)",
            "seed \(settings.seed)"]
        for (i, a) in attempts.enumerated() {
            lines.append("run \(i + 1) seed \(a.seed) ticks \(a.ticks) \(a.ended ? "ended" : "open")")
            for (number, limbs) in a.limbs.enumerated() {
                lines.append("limbs run \(i + 1) tree \(number) m " + limbs.map { String($0) }.joined(separator: ","))
            }
        }
        // Spare is the time from ready to the leap that needed it. Negative means it came too late.
        for (key, note) in trees.sorted(by: { ($0.key.run, $0.key.number) < ($1.key.run, $1.key.number) }) {
            let built = note.built.map { String(format: "%.3f", $0 * 1000) } ?? "-"
            let spare = note.leapt.flatMap { leapt in note.ready.map { String(format: "%.3f", leapt - $0) } }
            lines.append("tree run \(key.run) number \(key.number) built_ms \(built) spare_s "
                + (spare ?? (note.leapt == nil ? "unneeded" : "missing")))
        }
        return lines.joined(separator: "\n")
    }

    /// The same slot accounting as for near passes, over the frames in the air and just after it.
    nonisolated static func places(_ frames: [Record], _ audit: FrameAudit) -> [(String, FrameAudit.Phase?)] {
        func only(_ test: (Record) -> Bool) -> FrameAudit.Phase? {
            audit.report(frames.map { record in
                var frame = record.frame
                frame.nearBranch = test(record)
                return frame
            }).nearPasses
        }
        return [("AIR", only { $0.place == .air }), ("AFTER_LANDING", only(\.landed))]
    }

    nonisolated static func summary(_ report: FrameAudit.Report, places: [(String, FrameAudit.Phase?)] = []) -> String {
        func spread(_ name: String, _ s: FrameAudit.Spread?) -> String {
            guard let s else { return "  \(name) none\n" }
            return "  \(name) " + String(format: "n %ld p50 %.3f p95 %.3f p99 %.3f max %.3f\n", s.count, s.p50, s.p95, s.p99, s.max)
        }
        func phase(_ name: String, _ p: FrameAudit.Phase?) -> String {
            guard let p else { return "\(name) none\n" }
            func n(_ outcome: FrameAudit.Outcome) -> Int { p.outcomes[outcome, default: 0] }
            var text = "\(name) slots \(p.slots) missed \(p.missed) (" + String(format: "%.4f%%", p.missedPercent)
                + ") adjacent \(p.adjacentMisses) longest \(p.longestMissedRun)\n"
            text += "  counted \(n(.counted)) extra \(n(.extra)) repeated pose \(n(.repeatedPose)) repeated time "
                + "\(n(.repeatedTime)) dropped \(n(.dropped)) no callback \(n(.noCallback))\n"
            if let w = p.worstMinute { text += "  worst minute from slot \(w.firstSlot) missed \(w.missed)\n" }
            text += spread("gap_ms", p.intervals) + spread("draw_cpu_ms", p.cpu) + spread("gpu_ms", p.gpu)
            return text + "  peak thermal \(p.peakThermal?.name ?? "none")\n"
        }
        return phase("ALL", report.all) + phase("LAST_5_MIN", report.lastFiveMinutes)
            + phase("NEAR_BRANCH", report.nearPasses) + places.map { phase($0.0, $0.1) }.joined()
            + "outside \(report.outside) malformed \(report.malformed) conflicting \(report.conflicting)"
            + " missing serials \(report.missingSerials)\n"
    }

    /// A panel that is not exactly at its nominal rate slides against the schedule. That is reported, never corrected.
    private nonisolated static func drift(_ frames: [Record], _ audit: FrameAudit, _ hz: Int) -> String {
        guard let actual = refreshRate(frames.compactMap(\.frame.presented).filter { $0 > 0 }, nominal: Double(hz)) else {
            return "display rate unknown\n"
        }
        let slots = (actual / Double(hz) - 1) * Double(audit.slots)
        return String(format: "display measured %.5f Hz, schedule drift %.2f slots", actual, slots)
            + (abs(slots) >= 0.25 ? " WARNING misses include clock drift\n" : "\n")
    }

    /// Counts whole refreshes between presentations, so missed frames do not change the answer.
    nonisolated static func refreshRate(_ times: [Double], nominal: Double) -> Double? {
        let times = times.sorted()
        guard let first = times.first, let last = times.last, last > first else { return nil }
        let refreshes = zip(times, times.dropFirst()).reduce(0.0) { $0 + (($1.1 - $1.0) * nominal).rounded() }
        return refreshes / (last - first)
    }

    /// An empty presented time means no callback came. Zero means Metal reported a dropped frame.
    /// Endless captures add where the squirrel was. Practice captures keep their columns.
    nonisolated static func csv(_ records: [Record], endless: Bool = false) -> String {
        var text = "serial,submitted_s,presented_s,callback_s,run,tick,draw_cpu_ms,drawable_wait_ms,gpu_ms,"
            + "near_branch,thermal,footprint_bytes,width,height,draw_start_s,metres,"
            + "link_target_s,link_presentation_s,gpu_start_s,gpu_end_s,simulation_step,unadjusted_tick"
            + (endless ? ",state,tree,after_landing\n" : "\n")
        func cell(_ value: Double?) -> String { value.map { "\($0)" } ?? "" }
        for r in records {
            let f = r.frame
            text += "\(f.serial),\(f.submitted),\(cell(f.presented)),\(cell(r.callback)),\(f.scene.run),\(f.scene.clock),"
            text += "\(cell(f.cpu)),\(r.wait),\(cell(f.gpu)),\(f.nearBranch ? 1 : 0),\(f.thermal.rawValue),"
            text += "\(r.footprint),\(r.width),\(r.height),\(r.drawStart),\(r.metres),"
            text += "\(cell(r.target)),\(cell(r.plannedPresentation)),\(cell(r.gpuStart)),\(cell(r.gpuEnd)),\(r.simulationStep),\(r.unadjusted)"
            text += endless ? ",\(r.place.rawValue),\(r.tree),\(r.landed ? 1 : 0)\n" : "\n"
        }
        return text
    }

    private nonisolated static func freshFolder(_ settings: Settings) throws -> URL {
        let files = FileManager.default
        let parent: URL
        if let path = settings.folder {
            parent = URL(fileURLWithPath: path, isDirectory: true)
        } else {
            #if os(tvOS)
            let place = FileManager.SearchPathDirectory.cachesDirectory
            #else
            let place = FileManager.SearchPathDirectory.documentDirectory
            #endif
            parent = try files.url(for: place, in: .userDomainMask, appropriateFor: nil, create: true)
        }
        try files.createDirectory(at: parent, withIntermediateDirectories: true)
        let stamp = DateFormatter()
        stamp.locale = Locale(identifier: "en_US_POSIX")
        stamp.dateFormat = "yyyyMMdd-HHmmss"
        let name = "Nutty-audit-\(stamp.string(from: Date()))-\(settings.rate.rawValue)hz-\(settings.seconds)s"
        let folder = parent.appendingPathComponent(name, isDirectory: true)
        // Throws if it exists, so earlier evidence is never overwritten.
        try files.createDirectory(at: folder, withIntermediateDirectories: false)
        try "INCOMPLETE The audit did not end\n".write(to: folder.appendingPathComponent("summary.txt"),
                                                       atomically: true, encoding: .utf8)
        return folder
    }

    /// The figure Xcode's memory gauge shows. Zero if unavailable.
    private nonisolated static func footprint() -> UInt64 {
        var info = task_vm_info_data_t()
        var length = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let status = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(length)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &length)
            }
        }
        return status == KERN_SUCCESS ? UInt64(info.phys_footprint) : 0
    }
}

/// The display a visible view is on.
private struct Display: Equatable {
    let id: UInt32
    let hz: Int

    @MainActor init?(_ view: MTKView) {
        #if os(macOS)
        guard let window = view.window, window.occlusionState.contains(.visible), let screen = window.screen else { return nil }
        id = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
        #else
        guard let screen = view.window?.screen else { return nil }
        id = 0
        #endif
        hz = screen.maximumFramesPerSecond
    }
}

private extension ProcessInfo.ThermalState {
    var name: String {
        switch self {
        case .nominal: return "nominal"
        case .fair: return "fair"
        case .serious: return "serious"
        case .critical: return "critical"
        @unknown default: return "unknown"
        }
    }
}
