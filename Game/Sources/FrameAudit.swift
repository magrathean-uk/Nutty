import Foundation

/// Audits captured frames against a schedule fixed before the capture. Nothing here runs per
/// frame: record one `Submission` per committed drawable and call `report` once afterwards.
///
/// Slot `n` is due at `firstDue + n / rate` and spans half a period either side, including its
/// opening instant but not its closing one. It is met by the first new scene presented inside
/// it. Later scenes in the same slot never make up for an empty one.
///
/// All times are seconds on the mach absolute clock, as in `CACurrentMediaTime`.
struct FrameAudit: Equatable, Sendable {
    enum Rate: Int, Sendable { case sixty = 60, oneTwenty = 120 }

    /// What was drawn. It must grow with the simulation, never with the drawable count, so that
    /// drawing one pose twice gives equal scenes. A new run follows every scene of the last.
    struct Scene: Comparable, Sendable {
        var run: Int
        /// The interpolated simulation clock, in any fixed unit.
        var clock: Double

        static func < (a: Scene, b: Scene) -> Bool { (a.run, a.clock) < (b.run, b.clock) }
    }

    struct Submission: Equatable, Sendable {
        /// Counts committed drawables from zero or above, without gaps.
        var serial: Int
        var scene: Scene
        /// Taken at the start of the draw. Places frames that were never presented.
        var submitted: Double
        /// `MTLDrawable.presentedTime` as delivered: zero if dropped, nil if no callback came.
        var presented: Double?
        var cpu: Double?    // ms
        var gpu: Double?    // ms
        var nearBranch: Bool
        var thermal: ProcessInfo.ThermalState
    }

    /// Every submission placed in the schedule has exactly one of these.
    enum Outcome: Sendable {
        case counted
        /// A new scene in a slot that was already met.
        case extra
        /// No newer than a scene already presented, whether or not that was inside the schedule.
        case repeatedPose
        /// Another submission claims the same instant; the lowest serial stands for it.
        case repeatedTime
        case dropped
        case noCallback
    }

    /// Nearest-rank percentiles, in ms.
    struct Spread: Equatable, Sendable {
        var count: Int
        var p50, p95, p99, max: Double
    }

    struct Minute: Equatable, Sendable {
        var firstSlot: Int
        var missed: Int
        var missedPercent: Double
    }

    struct Phase: Equatable, Sendable {
        var slots: Int
        var missed = 0
        /// Missed slots that directly follow another missed slot.
        var adjacentMisses = 0
        var longestMissedRun = 0
        /// Earliest of the worst 60-second spans. Nil under a minute, and for near passes.
        var worstMinute: Minute?
        /// Placed by presentation, or by submission if never presented.
        var outcomes: [Outcome: Int] = [:]
        /// Between successive new scenes, placed where each interval ends.
        var intervals: Spread?
        /// Over every placed submission with a positive, finite time.
        var cpu, gpu: Spread?
        var peakThermal: ProcessInfo.ThermalState?

        var missedPercent: Double { 100 * Double(missed) / Double(slots) }
        var duplicates: Int { outcomes[.repeatedPose, default: 0] + outcomes[.repeatedTime, default: 0] }
    }

    struct Report: Equatable, Sendable {
        var all: Phase
        /// Nil if the schedule is shorter than five minutes.
        var lastFiveMinutes: Phase?
        /// Slots met by a frame near a branch, and missed slots with such a frame on either side.
        /// Nil if there are none.
        var nearPasses: Phase?
        /// Valid submissions that fell before or after the schedule.
        var outside = 0
        /// Records excluded for impossible values, such as presentation before submission.
        var malformed = 0
        /// Records excluded because their serial has contradictory copies. Exact copies are merged.
        var conflicting = 0
        /// Gaps in the serials, each a submission that was never recorded.
        var missingSerials = 0
    }

    let rate: Rate
    let firstDue: Double
    let slots: Int

    /// Nil for an empty schedule, or a time that is not positive or too large to resolve 1 µs.
    init?(rate: Rate, firstDue: Double, slots: Int) {
        guard firstDue.isFinite, firstDue > 0, 1...10_000_000 ~= slots else { return nil }
        self.rate = rate
        self.firstDue = firstDue
        self.slots = slots
        guard closes.ulp < 1e-6 else { return nil }
    }

    /// The schedule spans `opens..<closes`.
    var opens: Double { opening(of: 0) }
    var closes: Double { opening(of: slots) }

    /// The order of `submissions` does not matter.
    func report(_ submissions: [Submission]) -> Report {
        var trace = Trace(slots: slots)
        let valid = validated(submissions, &trace)

        var shown: [(time: Double, index: Int)] = []
        for (index, frame) in valid.enumerated() {
            if let time = frame.presented, time > 0 {
                shown.append((time, index))
            } else {
                trace.place(index, at: position(of: frame.submitted),
                            as: frame.presented == nil ? .noCallback : .dropped)
            }
        }
        shown.sort { $0 < $1 }     // `valid` is in serial order, which settles ties

        var newest: Scene?, lastTime: Double?
        var previous: (time: Double, slot: Int, near: Bool)?
        var next = 0    // the first slot not yet settled
        for (time, index) in shown {
            let frame = valid[index], near = frame.nearBranch
            let slot = position(of: time)
            let sameTime = time == lastTime
            let stale = newest.map { frame.scene <= $0 } ?? false
            lastTime = time
            // Even a discarded claim may have been seen, so its scene cannot count later.
            if !stale { newest = frame.scene }
            if sameTime || stale {
                trace.place(index, at: slot, as: sameTime ? .repeatedTime : .repeatedPose)
                continue
            }

            while next < slot {
                trace.near[next] = near || previous?.near == true
                next += 1
            }
            let first = next == slot && slot < slots
            if first {
                trace.met[slot] = true
                trace.near[slot] = near
                next += 1
            }
            trace.place(index, at: slot, as: first ? .counted : .extra)
            if let previous, previous.slot >= 0, slot < slots {
                trace.intervals.append((slot, near || previous.near, (time - previous.time) * 1000))
            }
            previous = (time, slot, near)
        }
        while next < slots {
            trace.near[next] = previous?.near == true
            next += 1
        }

        let tail = 300 * rate.rawValue
        var report = trace.report
        report.all = phase(0..<slots, trace, valid)
        if slots >= tail { report.lastFiveMinutes = phase(slots - tail..<slots, trace, valid) }
        if trace.near.contains(true) { report.nearPasses = phase(0..<slots, trace, valid, nearOnly: true) }
        return report
    }

    // MARK: - Schedule

    /// One rounding from the exact boundary, however long the schedule.
    private func opening(of slot: Int) -> Double {
        firstDue + Double(2 * slot - 1) / Double(2 * rate.rawValue)
    }

    /// The slot holding `time`, or -1 before the schedule and `slots` after it.
    private func position(of time: Double) -> Int {
        if time < opens { return -1 }
        if time >= closes { return slots }
        // The estimate can round across a boundary, so the boundaries themselves decide.
        var slot = min(slots - 1, max(0, Int((time - firstDue) * Double(rate.rawValue) + 0.5)))
        while time < opening(of: slot) { slot -= 1 }
        while time >= opening(of: slot + 1) { slot += 1 }
        return slot
    }

    // MARK: - Evidence

    private struct Trace {
        var report: Report
        var met: [Bool]
        var near: [Bool]
        var placed: [(slot: Int, outcome: Outcome, index: Int)] = []
        var intervals: [(slot: Int, near: Bool, ms: Double)] = []

        init(slots: Int) {
            report = Report(all: Phase(slots: slots))
            met = Array(repeating: false, count: slots)
            near = met
        }

        mutating func place(_ index: Int, at slot: Int, as outcome: Outcome) {
            if met.indices.contains(slot) { placed.append((slot, outcome, index)) } else { report.outside += 1 }
        }
    }

    private func validated(_ submissions: [Submission], _ trace: inout Trace) -> [Submission] {
        let sorted = submissions.filter { $0.serial >= 0 }.sorted { $0.serial < $1.serial }
        trace.report.malformed = submissions.count - sorted.count
        var valid: [Submission] = []
        valid.reserveCapacity(sorted.count)
        var start = 0
        while start < sorted.count {
            let frame = sorted[start]
            var end = start + 1
            var agrees = true
            while end < sorted.count, sorted[end].serial == frame.serial {
                agrees = agrees && sorted[end] == frame
                end += 1
            }
            if start > 0 { trace.report.missingSerials += frame.serial - sorted[start - 1].serial - 1 }
            if !agrees {
                trace.report.conflicting += end - start
            } else if isPossible(frame) {
                valid.append(frame)
            } else {
                trace.report.malformed += end - start
            }
            start = end
        }
        return valid
    }

    private func isPossible(_ frame: Submission) -> Bool {
        guard frame.scene.clock.isFinite, frame.submitted.isFinite, frame.submitted > 0 else { return false }
        guard let time = frame.presented, time != 0 else { return true }
        return time.isFinite && time >= frame.submitted
    }

    // MARK: - Summary

    private func phase(_ range: Range<Int>, _ trace: Trace, _ valid: [Submission], nearOnly: Bool = false) -> Phase {
        var phase = Phase(slots: 0)
        let minute = 60 * rate.rawValue
        var run = 0, recent = 0
        for slot in range {
            let missed = !trace.met[slot]
            if nearOnly && !trace.near[slot] {
                run = 0
                continue
            }
            phase.slots += 1
            run = missed ? run + 1 : 0
            if missed { phase.missed += 1 }
            if run > 1 { phase.adjacentMisses += 1 }
            phase.longestMissedRun = max(phase.longestMissedRun, run)

            guard !nearOnly else { continue }
            if missed { recent += 1 }
            let first = slot - minute + 1
            if first > range.lowerBound && !trace.met[first - 1] { recent -= 1 }
            if first >= range.lowerBound && recent > phase.worstMinute?.missed ?? -1 {
                phase.worstMinute = Minute(firstSlot: first, missed: recent,
                                           missedPercent: 100 * Double(recent) / Double(minute))
            }
        }

        var cpu: [Double] = [], gpu: [Double] = []
        for (slot, outcome, index) in trace.placed where range.contains(slot) {
            let frame = valid[index]
            guard !nearOnly || frame.nearBranch else { continue }
            phase.outcomes[outcome, default: 0] += 1
            if let ms = frame.cpu, ms.isFinite, ms > 0 { cpu.append(ms) }
            if let ms = frame.gpu, ms.isFinite, ms > 0 { gpu.append(ms) }
            if frame.thermal.rawValue > phase.peakThermal?.rawValue ?? -1 { phase.peakThermal = frame.thermal }
        }
        phase.cpu = spread(cpu)
        phase.gpu = spread(gpu)
        phase.intervals = spread(trace.intervals.filter {
            range.contains($0.slot) && (!nearOnly || $0.near)
        }.map(\.ms))
        return phase
    }

    private func spread(_ values: [Double]) -> Spread? {
        guard !values.isEmpty else { return nil }
        let sorted = values.sorted()
        func rank(_ percent: Int) -> Double { sorted[(sorted.count * percent + 99) / 100 - 1] }
        return Spread(count: sorted.count, p50: rank(50), p95: rank(95), p99: rank(99), max: rank(100))
    }
}
