import Foundation

/// One thing to try, shown on the result screen. All of them come of climbing well: none asks for a hit,
/// a detour into danger or a lost heart.
struct Goal: Sendable {
    let id, words: String
    /// How far a run has come with it, and how far it has to.
    let measure: @Sendable (RunTally,Records) -> (have: Int, of: Int)

    private init(_ id: String, _ words: String, _ of: Int, _ have: @escaping @Sendable (RunTally,Records) -> Int) {
        (self.id,self.words) = (id,words)
        measure = {(min(of,have($0,$1)),of)}
    }

    /// From easy to hard.
    static let all: [Goal] = [
        Goal("climb-25","Climb 25 m in one run",25) {run,_ in Int(run.metres)},
        Goal("trail-1","Take every acorn of a trail",1) {run,_ in run.trails.count},
        Goal("acorns-10","Collect 10 acorns in one run",10) {run,_ in run.acorns},
        Goal("climb-60","Climb 60 m in one run",60) {run,_ in Int(run.metres)},
        Goal("clean-50","Climb 50 m without a hit",50) {run,_ in Int(run.clean)},
        Goal("heart-1","Find a heart",1) {run,_ in run.found[.heart] ?? 0},
        Goal("trails-2","Finish two trails in one run",2) {run,_ in run.trails.count},
        Goal("climb-120","Climb 120 m in one run",120) {run,_ in Int(run.metres)},
        Goal("total-500","Climb 500 m in all",500) {_,all in Int(all.metres)},
        Goal("acorns-20","Collect 20 acorns in one run",20) {run,_ in run.acorns},
        Goal("clean-100","Climb 100 m without a hit",100) {run,_ in Int(run.clean)},
        Goal("tree-2","Reach the second tree",2) {run,_ in run.trees},
        Goal("trails-3","Finish three trails in one run",3) {run,_ in run.trails.count},
        Goal("trails-trees-2","Finish two trails on different trees in one run",2) {run,_ in Set(run.trails).count},
        Goal("speed-1","Pick up a winged seed",1) {run,_ in run.found[.speed] ?? 0},
        Goal("total-acorns-150","Collect 150 acorns in all",150) {_,all in all.acorns},
        Goal("clean-tree-1","Climb a whole tree without a hit",1) {run,_ in run.cleanTrees},
        Goal("climb-300","Climb 300 m in one run",300) {run,_ in Int(run.metres)},
        Goal("fire-1","Pick up a fireball",1) {run,_ in run.found[.fireball] ?? 0},
        Goal("burn-5","Burn through 5 branches with one fireball",5) {run,_ in run.burnt},
        Goal("acorns-40","Collect 40 acorns in one run",40) {run,_ in run.acorns},
        Goal("tree-3","Reach the third tree",3) {run,_ in run.trees},
        Goal("clean-200","Climb 200 m without a hit",200) {run,_ in Int(run.clean)},
        Goal("hearts-tree-2","Reach the second tree with every heart",1) {run,_ in run.whole > 1 ? 1 : 0},
        Goal("trails-6","Finish six trails in one run",6) {run,_ in run.trails.count},
        Goal("total-3000","Climb 3,000 m in all",3000) {_,all in Int(all.metres)},
        Goal("trails-trees-3","Finish a trail on three different trees in one run",3) {run,_ in Set(run.trails).count},
        Goal("total-burn-50","Burn through 50 branches",50) {_,all in all.broken},
        Goal("climb-600","Climb 600 m in one run",600) {run,_ in Int(run.metres)},
        Goal("clean-tree-2","Climb two whole trees without a hit on them",2) {run,_ in run.cleanTrees},
        Goal("clean-400","Climb 400 m without a hit",400) {run,_ in Int(run.clean)},
        Goal("acorns-100","Collect 100 acorns in one run",100) {run,_ in run.acorns},
        Goal("tree-6","Reach the sixth tree",6) {run,_ in run.trees},
        Goal("climb-1500","Climb 1,500 m in one run",1500) {run,_ in Int(run.metres)},
    ]
    /// After so many runs without it another one is offered. It comes back once the rest are done.
    static let patience = 6

    /// The goal for the next run. Nil when all of them have been reached.
    static func current(_ records: Records) -> Goal? {
        let left = all.filter {!records.reached.contains($0.id)}
        return left.first {$0.id == records.goal} ?? left.first
    }

    /// What the result screen says of it.
    struct News: Equatable, Sendable {
        let words: String
        let done: Bool
        let have, of: Int
        /// The one after it, once this one is done or has been put off.
        let next: String?
    }
    /// At the end of a run whose figures are in the records already.
    static func settle(_ run: RunTally, _ records: inout Records) -> News? {
        guard let goal = current(records) else {return nil}
        let (have,of) = goal.measure(run,records)
        if have >= of {
            // The one after it in the list, so that one put off waits until the end is reached.
            records.reached.append(goal.id)
            records.goal = after(goal,records)?.id
            records.tries = 0
            return News(words:goal.words,done:true,have:have,of:of,next:current(records)?.words)
        }
        records.goal = goal.id
        records.tries += 1
        guard records.tries >= patience, let other = after(goal,records), other.id != goal.id else {
            return News(words:goal.words,done:false,have:have,of:of,next:nil)
        }
        records.goal = other.id
        records.tries = 0
        return News(words:goal.words,done:false,have:have,of:of,next:other.words)
    }
    private static func after(_ goal: Goal, _ records: Records) -> Goal? {
        let from = all.firstIndex {$0.id == goal.id}!
        return (1...all.count).lazy.map {all[(from+$0)%all.count]}.first {!records.reached.contains($0.id)}
    }
}
