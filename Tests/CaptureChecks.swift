import Foundation

/// Checks the parts of `FrameCapture` that need no display. Build with
/// Sources/{World,FrameAudit,FrameCapture}.swift and -parse-as-library.
@main
struct CaptureChecks {
    static func check(_ passed: Bool, _ what: String, line: UInt = #line) {
        precondition(passed, "\(what) (line \(line))")
    }

    static func main() {
        settings()
        for rate in [FrameAudit.Rate.sixty, .oneTwenty] {
            warmup(rate)
            schedule(rate)
        }
        refresh()
        csv()
        print("Passed audit settings, warm-up, schedule, refresh rate and CSV checks")
    }

    static func settings() {
        func read(_ env: [String: String]) -> FrameCapture.Settings? { try? FrameCapture.Settings.read(env)?.get() }
        check(FrameCapture.Settings.read([:]) == nil, "off by default")
        check(FrameCapture.Settings.read(["AUDIT_HZ": "120", "NUTTY_AUDIT_MUTE": "1"]) == nil, "seconds opt in")
        check(read(["AUDIT_SECONDS": "1200"]) == .init(seconds: 1200, rate: .sixty, folder: nil), "defaults")
        check(read(["AUDIT_SECONDS": "20", "AUDIT_HZ": "120", "AUDIT_DIR": "/tmp/a"])
            == .init(seconds: 20, rate: .oneTwenty, folder: "/tmp/a"), "all")
        for bad in [["AUDIT_SECONDS": ""], ["AUDIT_SECONDS": "0"], ["AUDIT_SECONDS": "1201"], ["AUDIT_SECONDS": "5.5"],
                    ["AUDIT_SECONDS": "5", "AUDIT_HZ": "90"], ["AUDIT_SECONDS": "5", "AUDIT_DIR": "here"]] {
            guard case .failure? = FrameCapture.Settings.read(bad) else { preconditionFailure("accepted \(bad)") }
        }
    }

    static func warmup(_ rate: FrameAudit.Rate) {
        let hz = Double(rate.rawValue)
        /// Seconds from the first frame to the anchor, and whether it was steady.
        func settle(_ time: (Int) -> Double) -> (Double, Bool)? {
            var warmup = FrameCapture.Warmup(rate)
            for n in 0..<20 * rate.rawValue {
                if let steady = warmup.add(time(n)) { return (time(n) - time(0), steady) }
            }
            return nil
        }
        let clean = settle { 100 + Double($0) / hz }
        check(clean!.1 && abs(clean!.0 - 5) < 2 / hz, "steady")
        // One late frame just before five seconds restarts the streak.
        let late = settle { 100 + Double($0 < 5 * rate.rawValue - 3 ? $0 : $0 + 1) / hz }
        check(late!.1 && late!.0 > 5 + 20 / hz, "late frame")
        let rough = settle { 100 + (Double($0) + ($0 % 2 == 0 ? 0 : 0.5)) / hz }
        check(!rough!.1 && rough!.0 >= 15, "never steady")
        var dropped = FrameCapture.Warmup(rate)
        check(dropped.add(0) == nil, "a dropped frame is no anchor")
    }

    static func schedule(_ rate: FrameAudit.Rate) {
        let hz = Double(rate.rawValue), anchor = 1_000_003.123456789, now = anchor + 0.0371
        let audit = FrameCapture.schedule(.init(seconds: 1200, rate: rate, folder: nil), anchor: anchor, now: now)!
        check(audit.slots == (rate == .sixty ? 72_000 : 144_000), "expected slots")
        check(audit.firstDue >= now + 0.5 && audit.firstDue < now + 0.5 + 1.01 / hz, "ahead of the capture")
        let periods = (audit.firstDue - anchor) * hz
        check(abs(periods - periods.rounded()) < 1e-6, "in phase with the anchor")
    }

    static func refresh() {
        // 59.94 Hz with every seventh frame missing.
        let times = (0..<6000).filter { $0 % 7 != 3 }.map { 50 + Double($0) / 59.94 }
        check(abs(FrameCapture.refreshRate(times.reversed(), nominal: 60)! - 59.94) < 1e-6, "refresh rate")
        check(FrameCapture.refreshRate([1], nominal: 60) == nil, "one frame")
    }

    static func csv() {
        func row(_ presented: Double?, _ gpu: Double?) -> FrameCapture.Record {
            .init(frame: .init(serial: 7, scene: .init(run: 2, clock: 30.25), submitted: 10.5, presented: presented,
                               cpu: 1.5, gpu: gpu, nearBranch: true, thermal: .fair),
                  callback: presented.map { _ in 10.75 }, wait: 0.5, footprint: 99, width: 1206, height: 2622, drawStart: 10.25, metres: 3.5)
        }
        let lines = FrameCapture.csv([row(10.625, 3.5), row(0, nil), row(nil, nil)]).split(separator: "\n")
        check(lines[1] == "7,10.5,10.625,10.75,2,30.25,1.5,0.5,3.5,1,1,99,1206,2622,10.25,3.5", "presented")
        check(lines[2] == "7,10.5,0.0,10.75,2,30.25,1.5,0.5,,1,1,99,1206,2622,10.25,3.5", "dropped")
        check(lines[3] == "7,10.5,,,2,30.25,1.5,0.5,,1,1,99,1206,2622,10.25,3.5", "no callback")
        let columns = lines.map { $0.split(separator: ",", omittingEmptySubsequences: false).count }
        check(Set(columns) == [16], "columns")
    }
}
