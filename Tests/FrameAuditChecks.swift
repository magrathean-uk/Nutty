import Foundation

@main
struct FrameAuditChecks {
    typealias Frame = FrameAudit.Submission

    /// Over eleven days of uptime, and not a whole number of periods.
    static let origin = 1_000_003.123456789

    struct Random: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return (state ^ (state >> 29)) &* 0xBF58476D1CE4E5B9
        }
    }

    static func check(_ passed: Bool, _ what: String, line: UInt = #line) {
        precondition(passed, "\(what) (line \(line))")
    }

    static func audit(_ rate: FrameAudit.Rate, _ slots: Int, from first: Double = origin) -> FrameAudit {
        FrameAudit(rate: rate, firstDue: first, slots: slots)!
    }

    static func frame(_ serial: Int, at time: Double?, scene: Double? = nil, run: Int = 0,
                      submitted: Double? = nil, near: Bool = false) -> Frame {
        Frame(serial: serial, scene: .init(run: run, clock: scene ?? Double(serial)),
              submitted: submitted ?? (time ?? origin) - 0.02, presented: time,
              cpu: 1, gpu: 2, nearBranch: near, thermal: .nominal)
    }

    /// One new scene exactly at every due time.
    static func steady(_ audit: FrameAudit) -> [Frame] {
        let hz = Double(audit.rate.rawValue)
        return (0..<audit.slots).map { frame($0, at: audit.firstDue + Double($0) / hz) }
    }

    static func boundary(_ audit: FrameAudit, _ slot: Int) -> Double {
        audit.firstDue + (Double(slot) - 0.5) / Double(audit.rate.rawValue)
    }

    static func main() {
        for rate in [FrameAudit.Rate.sixty, .oneTwenty] {
            boundaries(rate)
            evidence(rate)
            malformed(rate)
            phases(rate)
            random(rate)
            long(rate)
            print("Passed boundaries, evidence, phases and long captures at", rate.rawValue, "Hz")
        }
        configuration()
        capacity()
    }

    static func configuration() {
        for first in [0, -1, .nan, .infinity, 1e12] {
            check(FrameAudit(rate: .sixty, firstDue: first, slots: 1) == nil, "bad first due time")
        }
        for slots in [0, -1, Int.max] {
            check(FrameAudit(rate: .sixty, firstDue: 1, slots: slots) == nil, "bad slot count")
        }
    }

    static func boundaries(_ rate: FrameAudit.Rate) {
        // Many origins, because each rounds its boundaries differently.
        var random = Random(state: 3)
        let origins = (0..<60).map { _ in Double.random(in: 0.01...2_000_000, using: &random) }
        for first in [0.1, 1.0, origin, 100_000_000.7] + origins {
            let audit = audit(rate, 40, from: first)
            for slot in 0...40 {
                // A frame on a boundary belongs to the slot it opens; one step earlier does not.
                let edge = boundary(audit, slot)
                for (time, expected) in [(edge, slot), (edge.nextDown, slot - 1)] {
                    let report = audit.report([frame(0, at: time)])
                    let inside = (0..<40).contains(expected)
                    check(report.all.missed == (inside ? 39 : 40) && report.outside == (inside ? 0 : 1), "edge")
                    // Neighbours either side then leave no slot met twice.
                    guard inside else { continue }
                    var others = steady(audit)
                    others[expected].presented = nil
                    others.append(frame(40, at: time, scene: Double(expected)))
                    check(audit.report(others).all.missed == 0, "edge in slot \(expected)")
                }
            }
            let hz = Double(rate.rawValue)
            let jittered = (0..<40).map { n in
                frame(n, at: first + (Double(n) + (n % 2 == 0 ? 0.49 : -0.49)) / hz)
            }
            check(audit.report(jittered).all.missed == 0, "jitter within half a period")
        }
    }

    static func evidence(_ rate: FrameAudit.Rate) {
        let audit = audit(rate, 10), hz = Double(rate.rawValue)
        let good = steady(audit)
        var report = audit.report(good)
        check(report.all.missed == 0 && report.all.outcomes == [.counted: 10], "steady")
        check(report.all.intervals!.count == 9 && abs(report.all.intervals!.max - 1000 / hz) < 1e-6, "intervals")
        check(report.all.worstMinute == nil && report.lastFiveMinutes == nil && report.nearPasses == nil, "absent")
        check(audit.report(good.reversed()) == report, "order")

        var frames = good
        frames[4].scene = frames[3].scene
        report = audit.report(frames)
        check(report.all.missed == 1 && report.all.duplicates == 1, "repeated pose")
        check(abs(report.all.intervals!.max - 2000 / hz) < 1e-6, "a repeat does not end an interval")

        frames[4].scene.clock = 1.5
        check(audit.report(frames).all.outcomes[.repeatedPose] == 1, "backward pose")

        // A new run restarts the clock but is still a new scene.
        frames = good
        for n in 5..<10 { frames[n].scene = .init(run: 1, clock: Double(n - 5)) }
        check(audit.report(frames).all.missed == 0, "retry")

        frames = good
        frames[4].presented = frames[3].presented
        frames[5].scene = frames[4].scene
        report = audit.report(frames)
        check(report.all.missed == 2 && report.all.outcomes[.repeatedTime] == 1
            && report.all.outcomes[.repeatedPose] == 1, "repeated time")

        // Two scenes in one slot do not make up for the empty one after it.
        frames = good
        frames[4].presented! -= 0.75 / hz
        report = audit.report(frames)
        check(report.all.missed == 1 && report.all.outcomes[.extra] == 1, "no credit")

        frames = good
        frames[2].presented = nil
        frames[5].presented = 0
        frames[6].presented = 0
        report = audit.report(frames)
        check(report.all.missed == 3 && report.all.outcomes == [.counted: 7, .noCallback: 1, .dropped: 2], "lost")
        check(report.all.adjacentMisses == 1 && report.all.longestMissedRun == 2, "adjacent")
        check(report.all.cpu!.count == 10, "lost frames keep their cost")

        // A scene already seen before the schedule is not new inside it.
        let early = frame(10, at: audit.opens - 0.001, scene: 0)
        let late = frame(11, at: audit.closes, scene: 99)
        report = audit.report(good + [early, late])
        check(report.all.missed == 1 && report.outside == 2 && report.all.intervals!.count == 8, "outside")

        report = audit.report([])
        check(report.all.missed == 10 && report.all.missedPercent == 100 && report.all.intervals == nil
            && report.all.cpu == nil && report.all.longestMissedRun == 10, "empty")
    }

    static func malformed(_ rate: FrameAudit.Rate) {
        let audit = audit(rate, 10), good = steady(audit)
        let faults: [(inout Frame) -> Void] = [
            { $0.presented = .nan }, { $0.presented = .infinity }, { $0.presented = -1 },
            { $0.presented = $0.submitted.nextDown }, { $0.submitted = .nan }, { $0.submitted = 0 },
            { $0.scene.clock = .nan }, { $0.scene.clock = .infinity },
        ]
        for fault in faults {
            var frames = good
            fault(&frames[4])
            let report = audit.report(frames)
            check(report.malformed == 1 && report.all.missed == 1 && report.missingSerials == 0, "malformed")
        }
        var frames = good
        frames[4].serial = -1
        check(audit.report(frames).malformed == 1, "negative serial")

        frames = good
        frames.remove(at: 4)
        check(audit.report(frames).missingSerials == 1, "missing serial")
        frames.append(frame(.max, at: audit.closes))
        check(audit.report(frames).missingSerials > 1, "extreme serial")

        check(audit.report(good + [good[4]]) == audit.report(good), "exact copy")
        var copy = good[4]
        copy.presented = nil
        for frames in [good + [copy], [copy] + good] {
            let report = audit.report(frames)
            check(report.conflicting == 2 && report.all.missed == 1, "conflicting copies")
        }

        frames = good
        frames[0].cpu = .nan
        frames[1].cpu = -1
        frames[2].gpu = 0
        frames[3].gpu = nil
        let report = audit.report(frames)
        check(report.all.missed == 0 && report.all.cpu!.count == 8 && report.all.gpu!.count == 8, "bad costs")
    }

    static func phases(_ rate: FrameAudit.Rate) {
        // Percentiles of 1...200.
        var audit = audit(rate, 200)
        var frames = steady(audit)
        for n in 0..<200 {
            frames[n].cpu = Double(200 - n)
            frames[n].thermal = n == 90 ? .serious : .fair
            frames[n].nearBranch = (50..<60).contains(n)
        }
        frames[60].presented = nil      // between a near frame and a far one
        frames[62].presented = nil      // between two far ones
        frames[55].presented = nil
        var report = audit.report(frames)
        check(report.all.cpu == .init(count: 200, p50: 100, p95: 190, p99: 198, max: 200), "percentiles")
        check(report.all.peakThermal == .serious && report.nearPasses!.peakThermal == .fair, "thermal")
        let near = report.nearPasses!
        check(near.slots == 11 && near.missed == 2 && near.adjacentMisses == 0 && near.cpu!.count == 10
            && near.worstMinute == nil, "near passes")

        // One slot short of a minute has no worst minute; a full one has exactly one.
        let minute = 60 * rate.rawValue
        audit = Self.audit(rate, minute - 1)
        check(audit.report(steady(audit)).all.worstMinute == nil, "short minute")
        audit = Self.audit(rate, minute)
        check(audit.report([]).all.worstMinute == .init(firstSlot: 0, missed: minute, missedPercent: 100), "minute")
        audit = Self.audit(rate, 5 * minute - 1)
        check(audit.report([]).lastFiveMinutes == nil, "short tail")
        audit = Self.audit(rate, 5 * minute)
        report = audit.report(steady(audit))
        check(report.lastFiveMinutes == report.all, "whole tail")
    }

    /// Compares small disordered captures with a direct reading of the rules.
    static func random(_ rate: FrameAudit.Rate) {
        var random = Random(state: UInt64(rate.rawValue))
        let hz = Double(rate.rawValue)
        for _ in 0..<400 {
            let audit = audit(rate, 30)
            var scene = 0
            let frames: [Frame] = (0..<40).map { n in
                scene += Int.random(in: 0...3, using: &random) == 0 ? 0 : 1
                var time: Double? = origin + (Double(n - 5) + Double(Int.random(in: -4...4, using: &random)) / 4) / hz
                switch Int.random(in: 0..<12, using: &random) {
                case 0: time = nil
                case 1: time = 0
                default: break
                }
                return frame(n, at: time, scene: Double(scene), submitted: origin - 1)
            }
            let shown = frames.filter { $0.presented ?? 0 > 0 }
            func isNew(_ f: Frame) -> Bool {
                !shown.contains { g in
                    guard g.serial != f.serial else { return false }
                    let earlier = (g.presented!, g.serial) < (f.presented!, f.serial)
                    return earlier && (g.presented == f.presented || g.scene >= f.scene)
                }
            }
            let fresh = shown.filter(isNew)
            let empty = (0..<30).filter { slot in
                !fresh.contains { boundary(audit, slot) <= $0.presented! && $0.presented! < boundary(audit, slot + 1) }
            }
            let report = audit.report(frames.shuffled(using: &random))
            check(report.all.missed == empty.count, "missed against direct count")
            check(report.all.adjacentMisses == empty.filter { empty.contains($0 - 1) }.count, "adjacent against direct count")
            check(report.all.outcomes[.counted, default: 0] == 30 - empty.count, "counted plus missed")
            check(report.all.outcomes.values.reduce(0, +) + report.outside == 40, "every submission accounted for")
        }
    }

    /// Twenty minutes: 72,000 slots at 60 Hz and 144,000 at 120 Hz.
    static func long(_ rate: FrameAudit.Rate) {
        let hz = rate.rawValue, slots = 1200 * hz
        let audit = audit(rate, slots)
        let clean = steady(audit)
        check(audit.report(clean).all.missed == 0, "no drift")

        // Ten misses 6 s apart, a burst of 20 across a 60 s grid line, then a late repeated pose.
        var frames = clean
        for n in 0..<10 { frames[(100 + 6 * n) * hz].presented = 0 }
        for n in 0..<20 { frames[660 * hz - 10 + n].presented = nil }
        frames[1000 * hz].scene = frames[1000 * hz - 1].scene
        for n in 899 * hz..<901 * hz { frames[n].nearBranch = true }
        frames[900 * hz].presented = 0
        var random = Random(state: 7)
        let report = audit.report(frames.shuffled(using: &random))
        check(report.all.missed == 32 && report.all.duplicates == 1, "long total")
        check(report.all.missedPercent == 100 * 32 / Double(slots), "long percent")
        check(report.all.longestMissedRun == 20 && report.all.adjacentMisses == 19, "long burst")
        check(report.all.worstMinute == .init(firstSlot: 660 * hz + 10 - 60 * hz, missed: 20,
                                              missedPercent: 100 * 20 / Double(60 * hz)), "worst minute")
        let tail = report.lastFiveMinutes!
        check(tail.slots == 300 * hz && tail.missed == 2 && tail.duplicates == 1, "tail")
        check(tail.worstMinute!.missed == 1 && tail.worstMinute!.firstSlot == 900 * hz, "tail minute")
        check(tail.intervals!.count == 300 * hz - 2, "tail intervals")
        let near = report.nearPasses!
        check(near.slots == 2 * hz && near.missed == 1, "long near passes")
        check(abs(report.all.intervals!.max - 21_000 / Double(hz)) < 1e-6
            && abs(report.all.intervals!.p99 - 1000 / Double(hz)) < 1e-6, "long intervals")
    }

    static func capacity() {
        let audit = audit(.oneTwenty, 216_000)
        var random = Random(state: 1)
        let frames = steady(audit).shuffled(using: &random)
        let start = Date()
        let report = audit.report(frames)
        let ms = Date().timeIntervalSince(start) * 1000
        check(report.all.missed == 0 && report.all.worstMinute!.missed == 0, "capacity")
        print("Audited 216,000 shuffled submissions in", Int(ms.rounded()), "ms at",
              MemoryLayout<Frame>.stride, "bytes each")
    }
}
