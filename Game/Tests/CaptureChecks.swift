import Foundation
import QuartzCore

/// Checks the parts of `FrameCapture` that need no display. Build with
/// Sources/{World,Climb,Ascent,Forest,SampleRun,AuditDriver,FrameAudit,FrameCapture}.swift
/// and -parse-as-library. Given the summary.txt of an endless capture, with its frames.csv on
/// stdin, it replays every run instead and compares each frame with it.
@main
struct CaptureChecks {
    static func check(_ passed: Bool, _ what: String, line: UInt = #line) {
        precondition(passed, "\(what) (line \(line))")
    }

    @MainActor static func main() throws {
        if CommandLine.arguments.count == 2 {
            try replay(CommandLine.arguments[1])
            return
        }
        settings()
        endlessDriver()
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
        check(read(["AUDIT_SECONDS":"60","AUDIT_SCENARIO":"endless"]) ==
              .init(seconds:60,rate:.sixty,folder:nil,scenario:.endless,seed:20_261_224),"endless default seed")
        check(read(["AUDIT_SECONDS":"60","AUDIT_SCENARIO":"endless","AUDIT_SEED":"7"])?.seed == 7,"chosen seed")
        for bad in [["AUDIT_SECONDS":"60","AUDIT_SCENARIO":"easy"],["AUDIT_SECONDS":"60","AUDIT_SEED":"0"],
                    ["AUDIT_SECONDS":"60","AUDIT_SEED":"oak"],["AUDIT_SECONDS":"60","AUDIT_PIXELS":"same"],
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

    /// An audit is only worth comparing if a seed repeats its run, and only covers the game if
    /// the driver gets far, is sometimes hit and always goes on to another run.
    static func endlessDriver() {
        var seed = FrameCapture.Settings.defaultSeed, trees = 0, hits = 0
        let runs = 12
        for number in 1...runs {
            var run = Ascent(.endless, seed: seed), again = run
            run.start()
            again.start()
            while run.phase == .climbing && run.ticks < 120 * 900 {
                for event in run.step(steer: AuditDriver.steer(run)) {
                    if case .hurt = event { hits += 1 }
                }
                if number == 1 {
                    _ = again.step(steer: AuditDriver.steer(again))
                    check(again == run, "a seed repeats its run")
                }
            }
            check(run.phase == .impact, "every run ends, so the next one starts")
            trees += run.tree + 1
            let next = AuditDriver.seed(after: seed)
            check(next != seed && next > 0, "a new seed")
            seed = next
        }
        check(trees >= 2 * runs, "two tall trees on average, got \(trees) in \(runs) runs")
        check(hits > runs, "the audit must measure hits and slips")
        print("Verified", runs, "endless runs:", trees, "trees,", hits, "hits")
    }

    /// The simulation behind an endless capture, tick by tick, against what each frame logged.
    static func replay(_ path: String) throws {
        struct Tick { var height: Float; var place: String; var tree: Int; var landed: Bool }
        let summary = try String(contentsOfFile: path, encoding: .utf8)
        check(summary.hasPrefix("COMPLETE\n") && summary.contains("\nscenario endless,"), "a complete endless capture")
        let lines = summary.split(separator: "\n").map { $0.split(separator: " ").map(String.init) }
        var seed = UInt32(lines.first { $0.first == "seed" }![1])!
        var runs: [[Tick]] = []
        var hits = 0, leaps = 0, finds = 0
        for line in lines where line.count == 7 && line[0] == "run" && line[2] == "seed" {
            check(Int(line[1]) == runs.count + 1 && UInt32(line[3]) == seed, "seed of run \(line[1])")
            var run = Ascent(.endless, seed: seed)
            run.start()
            var ticks = [Tick(height: 0, place: "bark", tree: 0, landed: false)]
            for _ in 0..<Int(line[5])! {
                check(run.phase == .climbing, "run \(line[1]) ended early")
                for event in run.step(steer: AuditDriver.steer(run)) {
                    switch event {
                    case .hurt: hits += 1
                    case .leapt: leaps += 1
                    case .took: finds += 1
                    default: break
                    }
                }
                ticks.append(Tick(height: run.climb.height,
                                  place: run.crossing != nil ? "air" : run.slip != nil ? "slip" : "bark", tree: run.tree,
                                  landed: run.landedAt.map { run.ticks - $0 < FrameCapture.landingTicks } ?? false))
            }
            check(line[6] == (run.phase == .climbing ? "open" : "ended"), "end of run \(line[1])")
            runs.append(ticks)
            seed = AuditDriver.seed(after: seed)
        }
        let outcome = lines.first { $0.first == "scenario" }!.joined(separator: " ")
        check(outcome.contains("hits \(hits),") && outcome.contains("leaps \(leaps),")
              && outcome.hasSuffix("finds \(finds)"), "hits, leaps and finds")
        let fields = readLine()!.split(separator: ",")
        check(fields.count == 25 && fields[5] == "tick" && fields[15] == "metres" && fields[20] == "simulation_step"
              && fields[22] == "state", "columns")
        var checked = 0
        while let record = readLine() {
            let r = record.split(separator: ",", omittingEmptySubsequences: false)
            check(r.count == 25, "row")
            let ticks = runs[Int(r[4])! - 1], step = Int(r[20])!
            let now = ticks[step], before = ticks[max(0, step - 1)], height = Float(r[15])!
            check(r[22] == now.place && Int(r[23]) == now.tree && (r[24] == "1") == now.landed,
                  "state of frame \(r[0])")
            // A landing is on another tree, with nothing to blend from.
            let from = before.tree == now.tree ? before.height : now.height
            check(height >= min(from, now.height) - 0.0001 && height <= max(from, now.height) + 0.0001,
                  "height of frame \(r[0])")
            checked += 1
        }
        check(checked > 0, "no frames")
        print("Replayed", runs.count, "endless runs and", checked, "frames with their state, tree and height")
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
        var air = row(10.625, 3.5)
        (air.place, air.tree, air.landed) = (.air, 2, true)
        let endless = FrameCapture.csv([air], endless: true).split(separator: "\n")
        check(endless[1].hasSuffix(",31,30.125,air,2,1") && Set(endless.map {
            $0.split(separator: ",", omittingEmptySubsequences: false).count }) == [25], "endless columns")
    }
}
