import Foundation

/// Move only the final release across the whole wide combined sample, including successful climbs.
@main
struct ReleaseGrid {
    static func main() throws {
        typealias Test = TiltRouteChecks
        print("case,adjustment,original_passes,release_number,offset_ms,phase,passed,scrapes,ticks")
        while let line = readLine() {
            let fields = line.split(separator:",")
            guard fields.count == 9 && fields[1] == "wide" && fields[3] == "both" else { continue }
            let i = Int(fields[0])!, mask = 3
            let trial = MotionCase(i)
            let fork = Int(fields[5])! + 1
            precondition(fork == 2 || fork == 4 || fork == 5)
            let target = 2
            for ms in [-100, -50, 0, 50, 100] {
                let input = trial.observations(mask: mask, target: target, deltaMS: ms)
                let outcome = Test.play(input, draws: MotionCase.draws[0])
                precondition(outcome == Test.play(input, draws: MotionCase.draws.last!))
                let run = outcome.run
                let wins = run.phase == .summit
                let grazes = outcome.contacts.filter { $0.1 == .scrape }.count
                precondition(wins || run.phase == .impact)
                if ms == 0 {
                    precondition(wins == (fork == 5) && run.passed + 1 == fork && grazes == Int(fields[7])!)
                    precondition(run.ticks == Int(fields[6])!)
                }
                print("\(i),\(fields[3]),\(fork-1),\(target+1),\(ms),\(wins ? "summit" : "impact"),\(run.passed),\(grazes),\(run.ticks)")
            }
        }
    }
}
