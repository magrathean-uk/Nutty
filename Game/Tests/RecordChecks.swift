import Foundation

@main
struct RecordChecks {
    static func main() throws {
        if CommandLine.arguments.count > 1 {
            for file in CommandLine.arguments.dropFirst() {
                let values = try RunRecord.replay(String(contentsOfFile:file,encoding:.utf8))
                print("Reproduced",values.count,"physics ticks and all contacts in",URL(fileURLWithPath:file).lastPathComponent)
            }
            return
        }
        precondition(RunRecord.configured(at:0,environment:[:]) == nil)
        precondition(RunRecord.configured(at:0,environment:["NUTTY_RECORD":"1","AUDIT_SECONDS":"600"]) == nil)
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("Record-"+UUID().uuidString)
        defer {try? FileManager.default.removeItem(at:tmp)}
        let traces: [(String,(Int)->Float)] = [("neutral",{ _ in 0 }),("clean",traceSteer),("graze",grazeSteer),("tilt",traceSteer)]
        for (name,demand) in traces {
            let tape = RunRecord(1,folder:tmp)
            var run = Climb(), motion = MotionSteering()
            run.start()
            tape.resume() // paused before the first physics tick
            var readings = [Float](), brushes = 0, sampleIndex = 100
            var low: Float = 2
            if name == "tilt" {
                for index in 0..<100 {
                    let t = Double(index)/100
                    motion.receive(x:0,y:-1,measured:t,received:t+0.003)
                }
                motion.begin(at:1)
            }
            for tick in 0..<2400 where run.phase == .climbing {
                let pause = name=="clean" && tick>=270
                let due = 1+Double(tick+1)/120+(pause ? 1.875 : 0)
                if pause && tick==270 {
                    run.pause()
                    precondition(run.step(steer:1).isEmpty)
                    run.resume()
                    tape.resume()
                }
                var value = demand(tick)
                var reading: MotionSteering.Reading?
                if name == "tilt" {
                    while true {
                        let t = Double(sampleIndex)/100
                        let delivery = t+0.002+Double(sampleIndex%6)/1000
                        if delivery>due {break}
                        let control = demand(Int((t-1)*120))
                        let angle = control == 0 ? 0 : Double(control*13+(control>0 ? 2 : -2))*Double.pi/180
                        motion.receive(x:sin(angle),y:-cos(angle),measured:t,received:delivery)
                        sampleIndex += 1
                    }
                    precondition(!motion.silent(at:due))
                    reading = motion.reading(at:due)
                    value = reading!.demand
                }
                let events = run.step(steer:value)
                if events.contains(.scrape) { brushes += 1;low = min(low,run.speed) }
                readings.append(value)
                tape.append(run,events:events,due:due,input:value,source:name == "tilt" ? .tilt : .keys,
                            sample:reading?.measured,delivered:reading?.received)
            }
            print(name,readings.count,run.phase,"height",run.height,"cleared",run.passed,"brushes",brushes)
            precondition(name == "neutral" ? run.phase == .impact : run.phase == .summit)
            precondition(name == "graze" ? (brushes==1 && low<0.69) : brushes==0)
            let url = try tape.save()
            let text = try String(contentsOf:url,encoding:.utf8)
            let result = try RunRecord.replay(text)
            precondition(result == readings && text == tape.csv())
            func rejected(_ data: String) {
                do {_ = try RunRecord.replay(data); fatalError("Accepted a broken recording")} catch {}
            }
            let lines = text.components(separatedBy:"\n")
            rejected(lines.dropLast(2).joined(separator:"\n"))
            rejected(text+lines[1])
            rejected(text.replacingOccurrences(of:"tick,segment",with:"tick_count,segment"))
            for column in [0,2,3,4,5,6,7,8,9,10,11,12,13] {
                var damaged = lines
                var fields = damaged[10].components(separatedBy:",")
                fields[column] = "nan"
                damaged[10] = fields.joined(separator:",")
                rejected(damaged.joined(separator:"\n"))
            }
        }
        let saved = try FileManager.default.contentsOfDirectory(atPath:tmp.path)
        precondition(saved.count==4)
        try endless(tmp)
        try endless(tmp,weather:true)
        try longRun(tmp)
        print("Passed recording opt-in, pause, contacts, exact replay and rejection of corrupt data")
    }

    /// A whole endless run, over several trees with hits, as the audit's driver climbs it.
    /// With weather the recording says so, and replays only in it.
    static func endless(_ tmp: URL, weather: Bool = false) throws {
        let folder = tmp.appendingPathComponent(weather ? "weather" : "endless")
        let seed: UInt32 = 20_261_224
        precondition(RunRecord.configured(at:0,seed:seed,environment:[:]) == nil)
        let tape = RunRecord(1,folder:folder,seed:seed,weather:weather)
        var run = Ascent(.endless,seed:seed,weather:weather), readings = [Float](), leaps = 0, hits = 0
        run.start()
        var open = ""
        while run.phase == .climbing {
            let value = AuditDriver.steer(run)
            let due = 1+Double(run.ticks+1)/120+(run.ticks >= 600 ? 2.5 : 0)
            if run.ticks == 600 {tape.resume()}
            let events = run.step(steer:value)
            for event in events {
                if event == .leapt {leaps += 1}
                if case .hurt = event {hits += 1}
            }
            readings.append(value)
            tape.append(run,events:events,due:due,input:value,source:.drag)
            if run.ticks == 3000 {open = tape.csv()}
        }
        precondition(leaps >= 1 && hits >= 1)
        let text = try String(contentsOf:tape.save(),encoding:.utf8)
        let inputs = try RunRecord.replay(text), stopped = try RunRecord.replay(open)
        precondition(text == tape.csv() && inputs == readings && stopped == Array(readings.prefix(3000)))
        precondition(RunRecord.seed(of:text) == seed)
        let lines = text.components(separatedBy:"\n")
        func rejected(_ data: String) {
            do {_ = try RunRecord.replay(data); fatalError("Accepted a broken endless recording")} catch {}
        }
        func changed(_ row: Int, _ column: Int, _ value: String) -> String {
            var damaged = lines
            var fields = damaged[row].components(separatedBy:",")
            fields[column] = value
            damaged[row] = fields.joined(separator:",")
            return damaged.joined(separator:"\n")
        }
        for column in [0,1,2,3,4,5,6,7,8] {rejected(changed(10,column,"nan"))}
        rejected(changed(121,8,"0"))                           // the checksum of tick 120
        rejected(changed(0,2,String(seed+1)))                  // another wood
        let mark = ",weather\n"                                // the other choice of weather
        rejected(weather ? text.replacingOccurrences(of:mark,with:"\n")
                 : lines[0]+mark+lines.dropFirst().joined(separator:"\n"))
        rejected(lines.dropLast(2).joined(separator:"\n")+"\n") // cut short
        rejected(text+lines[2]+"\n")
        // Steering that no longer leads where it did, on every row from the start.
        var turned = lines
        for row in 2..<600 {
            var fields = turned[row].components(separatedBy:",")
            fields[6] = "1.0"
            turned[row] = fields.joined(separator:",")
        }
        rejected(turned.joined(separator:"\n"))
        let files = try FileManager.default.contentsOfDirectory(atPath:folder.path)
        precondition(files.count == 1,"no partial file is left")
        print("Passed an endless recording of",readings.count,"ticks,",leaps,"leaps and",hits,"hits")
    }

    /// Half an hour with sensor times, the largest rows, kept and saved within 60 MB.
    static func longRun(_ tmp: URL) throws {
        let folder = tmp.appendingPathComponent("long")
        let before = footprint()
        let peak = Peak()
        let watch = DispatchSource.makeTimerSource(queue:.global(qos:.userInteractive))
        watch.schedule(deadline:.now(),repeating:.milliseconds(2))
        watch.setEventHandler {peak.add(footprint())}
        watch.resume()
        defer {watch.cancel()}
        let seed: UInt32 = 20_261_224, ticks = 216_000
        // At the easy pace: at the others the driver does not last that long.
        let tape = RunRecord(1,folder:folder,seed:seed,tempo:.easy)
        var run = Ascent(.endless,seed:seed,tempo:.easy)
        run.start()
        while run.ticks < ticks {
            precondition(run.phase == .climbing,"The driver must last half an hour")
            let value = AuditDriver.steer(run,lapses:false), due = 1+Double(run.ticks+1)/120
            let events = run.step(steer:value)
            tape.append(run,events:events,due:due,input:value,source:.tilt,sample:due-0.012,delivered:due-0.006)
        }
        let kept = footprint()
        let url = try tape.save()
        watch.cancel()
        let grown = Double(max(peak.value,kept)-before)/1_048_576
        let size = try url.resourceValues(forKeys:[.fileSizeKey]).fileSize!
        print("Half an hour,",run.tree+1,"trees: memory grew",grown,"MB while saving, file",size/1_048_576,"MB")
        precondition(grown < 60)
    }

    /// The most the process has held, sampled while saving.
    private final class Peak: @unchecked Sendable {
        private let lock = NSLock()
        private var most: UInt64 = 0
        var value: UInt64 {lock.withLock {most}}
        func add(_ bytes: UInt64) {lock.withLock {most = max(most,bytes)}}
    }
    private static func footprint() -> UInt64 {
        var info = task_vm_info_data_t()
        var length = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        _ = withUnsafeMutablePointer(to:&info) { pointer in
            pointer.withMemoryRebound(to:integer_t.self,capacity:Int(length)) {
                task_info(mach_task_self_,task_flavor_t(TASK_VM_INFO),$0,&length)
            }
        }
        return info.phys_footprint
    }

}
