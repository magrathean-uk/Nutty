import Foundation
import QuartzCore

/// Checks the parts of `FrameCapture` that need no display. Build with
/// Sources/{World,Climb,SampleRun,FrameAudit,FrameCapture}.swift and -parse-as-library.
@main
struct CaptureChecks {
    static func check(_ passed: Bool, _ what: String, line: UInt = #line) {
        precondition(passed, "\(what) (line \(line))")
    }

    @MainActor static func main() throws {
        settings()
        try interruptedAudit()
        traceChecks()
        for rate in [FrameAudit.Rate.sixty, .oneTwenty] {
            warmup(rate)
            schedule(rate)
        }
        refresh()
        csv()
        print("Passed audit settings, warm-up, schedule, refresh rate and CSV checks")
    }

    @MainActor static func interruptedAudit() throws {
        let files = FileManager.default
        let folder = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try files.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? files.removeItem(at: folder) }
        weak var recording: FrameCapture?
        do {
            let owner = FrameCapture.fromEnvironment(["AUDIT_SECONDS": "1", "AUDIT_DIR": folder.path])
            recording = owner
        }
        check(recording?.waiting == true, "dropping the owner must preserve the audit")
        let runs = try files.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        check(runs.count == 1, "one audit directory")
        let summary = runs[0].appendingPathComponent("summary.txt")
        recording?.watch(at: CACurrentMediaTime() + 61)
        let deadline = Date().addingTimeInterval(5)
        while recording != nil && Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.01))
        }
        check(recording == nil, "the watchdog must release a stopped audit")
        let text = try String(contentsOf: summary, encoding: .utf8)
        check(text.hasPrefix("INVALID The game did not become visible"), "report the interruption")
        check(files.fileExists(atPath: runs[0].appendingPathComponent("frames.csv").path), "save partial trace")
        print("Released an interrupted audit after writing its reason and trace")
    }

    static func settings() {
        func read(_ env: [String: String]) -> FrameCapture.Settings? { try? FrameCapture.Settings.read(env)?.get() }
        check(FrameCapture.Settings.read([:]) == nil, "off by default")
        check(FrameCapture.Settings.read(["AUDIT_HZ": "120", "NUTTY_AUDIT_MUTE": "1"]) == nil, "seconds opt in")
        check(read(["AUDIT_SECONDS": "1200"]) == .init(seconds: 1200, rate: .sixty, folder: nil), "defaults")
        check(read(["AUDIT_SECONDS": "20", "AUDIT_HZ": "120", "AUDIT_DIR": "/tmp/a"])
            == .init(seconds: 20, rate: .oneTwenty, folder: "/tmp/a"), "all")
        check(read(["AUDIT_SECONDS":"60","AUDIT_SCENARIO":"mixed","AUDIT_PIXELS":"1206x2622"]) ==
              .init(seconds:60,rate:.sixty,folder:nil,scenario:.mixed,phonePixels:true),"mixed at phone pixels")
        for bad in [["AUDIT_SECONDS":"60","AUDIT_SCENARIO":"easy"],["AUDIT_SECONDS":"60","AUDIT_PIXELS":"same"],
                    ["AUDIT_SECONDS": ""], ["AUDIT_SECONDS": "0"], ["AUDIT_SECONDS": "1201"], ["AUDIT_SECONDS": "5.5"],
                    ["AUDIT_SECONDS": "5", "AUDIT_HZ": "90"], ["AUDIT_SECONDS": "5", "AUDIT_DIR": "here"]] {
            guard case .failure? = FrameCapture.Settings.read(bad) else { preconditionFailure("accepted \(bad)") }
        }
    }

    static func traceChecks() {
        let expected: [AuditScenario.Path] = [.clean,.graze,.impact,.clean]
        for run in 1...9 {
            check(AuditScenario.clean.path(run) == .clean, "default")
            let path = AuditScenario.mixed.path(run)
            check(path == expected[(run-1)%4],"mixed order")
            var climb = Climb(), grazes = 0
            climb.start()
            for tick in 0..<path.terminalTick {
                check(climb.phase == .climbing, "early end")
                if climb.step(steer:path.steer(tick)).contains(.scrape) {grazes += 1}
            }
            check(path.matches(tick:path.terminalTick,grazes:grazes,phase:climb.phase), "terminal state")
            check(!path.matches(tick:path.terminalTick-1,grazes:grazes,phase:climb.phase), "wrong tick")
            check(!path.matches(tick:path.terminalTick,grazes:grazes+1,phase:climb.phase), "extra contact")
            check(!path.matches(tick:path.terminalTick,grazes:grazes,phase:.climbing), "unfinished")
        }
        print("Verified clean, graze and recovery, impact, immediate retry and the next cycle")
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
                  callback: presented.map { _ in 10.75 }, wait: 0.5, footprint: 99, width: 1206, height: 2622, drawStart: 10.25,
                  metres: 3.5, simulationStep: 31, unadjusted: 30.125)
        }
        var first = row(10.625, 3.5)
        first.target = 10.58
        first.plannedPresentation = 10.61
        first.gpuStart = 10.51
        first.gpuEnd = 10.5135
        let lines = FrameCapture.csv([first, row(0, nil), row(nil, nil)]).split(separator: "\n")
        check(lines[1] == "7,10.5,10.625,10.75,2,30.25,1.5,0.5,3.5,1,1,99,1206,2622,10.25,3.5,10.58,10.61,10.51,10.5135,31,30.125", "presented")
        check(lines[2] == "7,10.5,0.0,10.75,2,30.25,1.5,0.5,,1,1,99,1206,2622,10.25,3.5,,,,,31,30.125", "dropped")
        check(lines[3] == "7,10.5,,,2,30.25,1.5,0.5,,1,1,99,1206,2622,10.25,3.5,,,,,31,30.125", "no callback")
        let columns = lines.map { $0.split(separator: ",", omittingEmptySubsequences: false).count }
        check(Set(columns) == [22], "columns")
    }
}
