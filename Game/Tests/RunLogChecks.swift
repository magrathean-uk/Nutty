import Foundation

/// The account that a phone keeps of its own runs: what it counts, what it calls late, and that only the
/// last twenty stay. Built with Sources/RunLog.swift alone.
@main
struct RunLogChecks {
    static func main() throws {
        let files = FileManager.default
        let folder = files.temporaryDirectory.appendingPathComponent("nutty-runlog-"+UUID().uuidString)
        defer {try? files.removeItem(at:folder)}
        let log = RunLog(folder)
        func save(_ how: String, _ ends: Bool) {
            let done = DispatchSemaphore(value:0)
            log.save(how,ends:ends) {done.signal()}
            precondition(done.wait(timeout:.now()+5) == .success,"The file never came")
        }
        func names() throws -> [String] {try files.contentsOfDirectory(atPath:folder.path).sorted()}
        func read(_ name: String) throws -> RunLog.Account {
            try JSONDecoder().decode(RunLog.Account.self,from:Data(contentsOf:folder.appendingPathComponent(name)))
        }
        // Without a run nothing is counted or written.
        precondition(log.submitted(at:1,main:0.001,rate:60,samples:4,width:10,height:20) == nil)
        save("ended",true)
        precondition(!files.fileExists(atPath:folder.path))

        log.begin(at:100,driver:"test",display:120,thermal:"nominal")
        var shown = 100.0
        func frame(_ gap: Double, rate: Int = 60, samples: Int = 4, never: Bool = false) {
            shown += gap
            let ticket = log.submitted(at:shown-0.02,main:0.002,rate:rate,samples:samples,width:1206,height:2622)!
            log.drawn(ticket,seconds:0.0061)
            log.shown(ticket,at:never ? 0 : shown)
        }
        for _ in 0..<61 {frame(1/60.0)}
        log.note("landing",at:shown)
        frame(3/60.0)
        frame(1/60.0,never:true)
        for _ in 0..<80 {frame(1/80.0,rate:80,samples:2)}
        log.condition(thermal:"fair",at:shown)
        // It goes on after a pause of ten seconds, which is nobody's late frame.
        log.gap()
        shown += 10
        for _ in 0..<11 {frame(1/80.0,rate:80,samples:2)}
        save("left the screen",false)
        var a = try read("run-000001.json")
        precondition(a.state == "left the screen" && a.dropped == 1 && a.width == 1206)
        // The gap over the frame that was never shown counts at the new rate, so it is late as well.
        precondition(a.frames == 60+1+80+10 && a.late_frames == 2,"\(a.frames) \(a.late_frames)")
        precondition(a.late[0].after == ["landing"] && abs(a.late[0].interval_ms-50) < 0.01 && a.late[0].gpu_ms == 6.1 && a.late[0].main_ms == 2)
        precondition(a.rate.map(\.value) == [60,80] && a.samples.map(\.value) == [4,2] && a.thermal.map(\.value) == ["nominal","fair"])
        precondition(a.interval_ms.values.reduce(0,+) == a.frames && a.gpu_ms["6.0"] == 61+1+1+80+11 && a.memory_peak_mb > 1)
        // The same run goes on in the same file.
        frame(1/80.0,rate:80,samples:2)
        save("ended",true)
        a = try read("run-000001.json")
        let only = try names()
        precondition(only == ["run-000001.json"] && a.state == "ended" && a.frames == 152)
        // Frames of an old run that report late do not count in the next one.
        let old = log.submitted(at:shown,main:0,rate:60,samples:4,width:1,height:1)!
        log.begin(at:200,driver:"test",display:120,thermal:"nominal")
        log.shown(old,at:shown+5)
        try Data("mine".utf8).write(to:folder.appendingPathComponent("notes.txt"))
        for i in 0..<24 {
            if i > 0 {log.begin(at:200+Double(i),driver:"test",display:120,thermal:"nominal")}
            shown = 200+Double(i)
            for _ in 0..<3 {frame(1/60.0)}
            save("ended",false)
        }
        let left = try names()
        precondition(left.count == 21 && left[0] == "notes.txt" && left[1] == "run-000006.json" && left.last == "run-000025.json","\(left)")
        let final = try read("run-000025.json")
        precondition(final.frames == 2)
        // Many threads at once, as Metal does it.
        log.begin(at:0,driver:"",display:60,thermal:"nominal")
        let tickets = (0..<20_000).map {_ in log.submitted(at:0,main:0,rate:60,samples:4,width:1,height:1)!}
        DispatchQueue.concurrentPerform(iterations:tickets.count) { i in
            log.drawn(tickets[i],seconds:0.001)
            log.shown(tickets[i],at:1+Double(i)/60)
        }
        print("Passed the account of runs: late frames, pauses, rates, threads and the last twenty")
    }
}
