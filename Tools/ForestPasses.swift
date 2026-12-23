import Foundation

/// Read a validated offscreen trace on stdin. Recover each draw's height
/// from the actual route, including a graze and the final stopped pose.
@main
struct ForestPasses {
    struct Group {
        var cpu = [Double](), gpu = [Double]()
        var late = 0, missing = 0
        mutating func add(_ fields:[Substring]?, slot:Int, hz:Int) {
            guard let fields else {missing += 1;return}
            let end = Double(fields[9])!
            if end>Double(slot+1)/Double(hz) {late += 1}
            cpu.append(1000*(Double(fields[7])!-Double(fields[6])!))
            gpu.append(1000*(end-Double(fields[8])!))
        }
        func fields(_ id:String) -> String {
            func values(_ raw:[Double]) -> String {
                if raw.isEmpty {return ",,,"}
                let v = raw.sorted()
                return [50,95,99,100].map {String(format:"%.5f",v[(v.count*$0-1)/100])}.joined(separator:",")
            }
            return "\(id),\(gpu.count),\(late),\(missing),\(values(cpu)),\(values(gpu))"
        }
    }

    static func main() {
        guard let header = readLine(),header=="hz,seconds,slot,run,route,tick,wake_s,encoded_s,gpu_start_s,gpu_end_s,complete_s,thermal",
              let first = readLine() else {preconditionFailure("Expected a verified trace")}
        var row = first.split(separator:",")
        let hz = Int(row[0])!, seconds = Int(row[1])!
        precondition([60,120].contains(hz) && seconds>0)
        var run = Climb(), sequence = 0, grazes = 0
        var summaries = [String:Group]()
        for slot in 0..<(hz*seconds) {
            if run.phase != .climbing {run.start();sequence += 1;grazes = 0}
            let path = AuditScenario.mixed.path(sequence)
            for _ in 0..<(120/hz) {
                if run.step(steer:path.steer(run.ticks)).contains(.scrape) {grazes += 1}
            }
            if run.phase != .climbing {
                precondition(path.matches(tick:run.ticks,grazes:grazes,phase:run.phase))
            }
            var fields: [Substring]?
            if !row.isEmpty && Int(row[2])==slot {
                precondition(row.count==12 && Int(row[3])==sequence && row[4]==path.rawValue && Int(row[5])==run.ticks)
                fields = row
                row = readLine()?.split(separator:",") ?? []
            }
            var groups = ["all",path.rawValue]
            if seconds>=300 && slot>=(seconds-300)*hz {groups.append("last_300s")}
            if let gate = Course.limbs.firstIndex(where:{abs(run.height-$0.height)<=0.60}) {
                groups += ["near","gate_\(gate+1)",String(format:"run_%03d_gate_%d",sequence,gate+1)]
            } else {
                groups.append("away")
            }
            for id in groups {summaries[id,default:Group()].add(fields,slot:slot,hz:hz)}
        }
        precondition(row.isEmpty)
        print("group,draws,gpu_late,skipped,cpu_p50,cpu_p95,cpu_p99,cpu_max,gpu_p50,gpu_p95,gpu_p99,gpu_max")
        for name in summaries.keys.sorted() { print(summaries[name]!.fields(name)) }
    }
}
