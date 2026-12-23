import Foundation

/// Replay a failed case with only one release time changed. Both directions use the same grid.
@main
struct Retime {
    static func main() throws {
        typealias Test = TiltRouteChecks
        print("case,adjustment,original_fork,release_number,offset_ms,phase,passed,scrapes,ticks")
        while let line = readLine() {
            let fields = line.split(separator:",")
            guard fields.count == 9 && fields[4] == "impact" else { continue }
            let i = Int(fields[0])!, mask = fields[3] == "both" ? 3 : 2
            precondition(fields[1] == "wide" && (fields[3] == "both" || fields[3] == "release"))
            let trial = MotionCase(i)
            let fork = Int(fields[5])! + 1
            precondition(fork == 2 || fork == 4)
            let target = fork == 2 ? 1 : 2
            for ms in stride(from: -200, through: 200, by: 5) {
                let input = trial.observations(mask: mask, target: target, deltaMS: ms)
                let outcome = Test.play(input, draws: MotionCase.draws[0])
                precondition(outcome == Test.play(input, draws: MotionCase.draws.last!))
                let run = outcome.run
                let wins = run.phase == .summit
                let grazes = outcome.contacts.filter { $0.1 == .scrape }.count
                precondition(wins || run.phase == .impact)
                if ms == 0 {
                    precondition(!wins && run.passed + 1 == fork && grazes == Int(fields[7])!)
                    precondition(run.ticks == Int(fields[6])!)
                }
                print("\(i),\(fields[3]),\(fork),\(target+1),\(ms),\(wins ? "summit" : "impact"),\(run.passed),\(grazes),\(run.ticks)")
            }
        }
    }
}
