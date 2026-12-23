import Foundation

/// This offline sweep uses the existing motion tests and the production simulation.
/// Every case has its own seed. The four variants share the same base observations.
@main
struct TiltSweep {
    static func main() {
        typealias Test = TiltRouteChecks
        let args = CommandLine.arguments
        precondition(args.count == 3)
        let lo = Int(args[1])!, hi = Int(args[2])!
        precondition(0 <= lo && lo < hi && hi <= 32768)
        print("case,band,hz,adjustment,phase,passed,ticks,scrapes,max_age_ms")
        for i in lo..<hi {
            let trial = MotionCase(i)
            let hz = trial.hz, wide = trial.wide, draws = MotionCase.draws
            for mask in 0..<4 {
                let input = trial.observations(mask: mask)
                let exemplar = Test.play(input, draws: draws[0])
                for (index, schedule) in draws.enumerated().dropFirst() {
                    let next = Test.play(input, draws: schedule)
                    precondition(exemplar == next, "Replay mismatch at case \(i), variant \(mask), schedule \(index)")
                }
                let run = exemplar.run
                let events = exemplar.contacts.map { $0.1 }
                let scrapes = events.filter { $0 == .scrape }.count
                let win = run.phase == .summit
                precondition(win || run.phase == .impact)
                precondition((win && run.height == Course.length && run.passed == 4) ||
                             (!win && run.height < Course.length && (0...3).contains(run.passed)))
                precondition(events.filter { $0 == .clear }.count == run.passed)
                precondition(events.filter { $0 == .finish || $0 == .collision }.count == 1)
                precondition(events.last == (win ? .finish : .collision))
                precondition(run.ticks == exemplar.input.count && exemplar.oldest <= 0.100)
                precondition(!win || scrapes > 0 || run.ticks == 1500)
                let label = ["control", "angle", "release", "both"][mask]
                print("\(i),\(wide ? "wide" : "small"),\(hz),\(label),\(win ? "summit" : "impact"),\(run.passed),\(run.ticks),\(scrapes),\(exemplar.oldest * 1000)")
            }
            if (i+1) % 1024 == 0 {
                FileHandle.standardError.write(Data("Finished cases \(lo) through \(i).\n".utf8))
            }
        }
    }
}
