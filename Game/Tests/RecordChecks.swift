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
                precondition(motion.begin(at:1))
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
                    precondition(motion.problem(at:due) == nil)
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
        print("Passed recording opt-in, pause, contacts, exact replay and rejection of corrupt data")
    }
}
