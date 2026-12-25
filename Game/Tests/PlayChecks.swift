import Foundation

/// Records, goals and the practice of a missed branch, without a screen:
///   swiftc -O -swift-version 6 -parse-as-library Sources/{World,Climb,Ascent,Forest,AuditDriver,Tilt,RunRecord,Rehearsal,Records,Goals}.swift Tests/PlayChecks.swift -o <out> && <out>
@main
struct PlayChecks {
    nonisolated(unsafe) static var checks = 0, failures = 0
    static func expect(_ passed: Bool, _ what: @autoclosure () -> String, line: Int = #line) {
        checks += 1
        if !passed {
            failures += 1
            if failures <= 20 {print("FAIL line \(line):",what())}
        }
    }

    static func main() throws {
        // All of them, or those that are named: they do not need one another and may run side by side.
        let words = CommandLine.arguments.dropFirst()
        func wanted(_ name: String) -> Bool {words.isEmpty || words.contains(name)}
        if wanted("records") {records()}
        if wanted("goals") {goals()}
        for tempo in Tempo.allCases where wanted(tempo.rawValue) {practice(tempo)}
        if wanted("replays") {try replays()}
        print("\(checks-failures)/\(checks) play checks passed")
        exit(failures == 0 ? 0 : 1)
    }

    // MARK: - Records

    static func tally(_ tempo: Tempo = .standard, metres: Double, acorns: Int = 0, trees: Int = 1) -> RunTally {
        var tally = RunTally(tempo)
        (tally.metres,tally.acorns,tally.trees) = (metres,acorns,trees)
        return tally
    }

    static func records() {
        let name = "nutty-play-checks-\(getpid())"
        let defaults = UserDefaults(suiteName:name)!
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        let file = folder.appendingPathComponent("Records.txt"), store = RecordStore(defaults,file:file)
        defer {
            defaults.removePersistentDomain(forName:name)
            try? FileManager.default.removeItem(at:folder)
        }
        expect(store.load() == Records(),"a new player starts from nothing")

        // Saving on the way counts nothing twice.
        var all = Records(), one = tally(metres:40,acorns:6)
        expect(all.take(&one,day:20261225),"the first run is a best")
        one.metres = 90; one.acorns = 11; one.trees = 2
        all.take(&one,day:20261225)
        all.take(&one,day:20261225)
        expect(all.metres == 90 && all.acorns == 11 && all.purse == 11 && all.runs == 1 && all.days == 1 && all.mostTrees == 2,"one run, saved three times")
        var two = tally(.hard,metres:30,acorns:2)
        all.take(&two,day:20261226)
        expect(all.best(.hard) == 30 && all.best(.standard) == 90 && all.best(.easy) == 0,"each pace has its own best")
        expect(all.days == 2 && all.runs == 2 && all.metres == 120 && all.mostAcorns == 11,"totals")
        var three = tally(metres:89)
        expect(!all.take(&three,day:20261226) && all.days == 2,"less than the best is none, and a day counts once")

        // Two copies. Either may break, in any way.
        store.save(&all)
        store.wait()
        expect(store.load() == all,"both copies whole")
        let good = try! Data(contentsOf:file)
        for damage in [Data(),Data("nonsense".utf8),good.prefix(good.count/2),good.dropLast(),Data(good.map {$0 == 57 ? 56 : $0})] {
            if damage == good {continue}
            try! damage.write(to:file)
            expect(store.load() == all,"a broken file")
            try! good.write(to:file)
            defaults.set(Data(damage),forKey:"records")
            expect(store.load() == all,"broken settings")
            defaults.set(good,forKey:"records")
        }
        // An older copy never wins over a later one.
        var later = all
        var four = tally(metres:500)
        later.take(&four,day:20261227)
        store.save(&later)
        store.wait()
        try! good.write(to:file)
        expect(store.load() == later,"the later copy counts")
        defaults.set(Data("x".utf8),forKey:"records")
        try! Data("y".utf8).write(to:file)
        expect(store.load() == Records(),"with both broken the game still starts")
        // A figure that cannot be is as good as broken.
        expect(Records(Data("0\n{}".utf8)) == nil,"a wrong checksum")

        defaults.set(123.5,forKey:"bestEndlessMetres")
        defaults.set(31,forKey:"bestAcorns")
        var old = store.load()
        expect(old.best(.standard) == 123.5 && old.mostAcorns == 31 && old.purse == 31,"what the first versions kept is taken over")
        old.reached = ["climb-25"]
        store.erase(&old)
        store.wait()
        let fresh = store.load()
        expect(fresh.isEmpty && fresh.reached.isEmpty && fresh.purse == 31,"nothing comes back after a reset, and coats stay")
    }

    // MARK: - Goals

    static func goals() {
        expect(Set(Goal.all.map(\.id)).count == Goal.all.count && Set(Goal.all.map(\.words)).count == Goal.all.count,"each goal once")
        expect((28...36).contains(Goal.all.count),"about thirty goals, \(Goal.all.count)")
        // Nothing done reaches nothing.
        for goal in Goal.all {
            let (have,of) = goal.measure(RunTally(),Records())
            expect(have < of,"\(goal.id) is given away")
        }
        // A long clean run by a good driver, in a few woods, reaches every one of them in the end, one a run.
        var all = Records(), told: [String] = [], runs = 0
        while Goal.current(all) != nil && runs < 80 {
            runs += 1
            let seed = UInt32(runs*977)
            var run = Ascent(.endless,seed:seed), tally = RunTally()
            run.start()
            while run.phase == .climbing && run.metres < 1520 {
                let news = run.step(steer:AuditDriver.steer(run,lapses:false))
                if !news.isEmpty {tally.note(news,in:run)}
            }
            tally.measure(run)
            all.take(&tally,day:runs)
            let before = Goal.current(all)!
            let news = Goal.settle(tally,&all)!
            expect(news.words == before.words && (all.reached.last == before.id) == news.done,"what is said is what is kept")
            if news.done {told.append(before.id)}
            if runs == 1 {
                print("A clean run:",tally.metres,"m,",tally.acorns,"acorns,",tally.trails.count,"trails,",tally.hits,"hits, longest clean",tally.clean)
                expect(tally.hits > 0 || tally.clean == tally.metres,"without a hit all of it is clean")
            }
        }
        print("Goals reached:",told.count,"in",runs,"runs")
        expect(told.count == Goal.all.count && Goal.current(all) == nil && Goal.settle(RunTally(),&all) == nil,"every goal can be reached, left: \(Goal.all.map(\.id).filter {!told.contains($0)})")

        // Too hard for now: another one is offered, and the first comes back.
        all = Records()
        var seen: [String] = []
        for _ in 0..<Goal.patience*Goal.all.count {
            seen.append(Goal.current(all)!.id)
            _ = Goal.settle(RunTally(),&all)
        }
        expect(Set(seen).count == Goal.all.count && seen[0] == Goal.current(all)!.id,"none stands in the way for good")

        // A hit parts the clean stretches.
        let limb = Limb(height:20,angle:0,halfWidth:0.5,radius:0.15)
        var run = Ascent(.endless,seed:1,first:Course(length:200,limbs:[limb],sideLimbs:[])), tally = RunTally()
        run.start()
        while run.metres < 60 {tally.note(run.step(steer:0),in:run)}
        expect(tally.hits == 1 && tally.clean > 35 && tally.clean < 42,"clean from the hit on, \(tally.clean)")
    }

    // MARK: - Practice

    /// Ends many runs on a branch, in the ways in which they do end, and tries each branch again.
    static func practice(_ tempo: Tempo) {
        var tried = 0, least = Float.infinity, longest: Float = 0, sides = [0,0,0], again = 0
        for seed in 1...40 {
            var run = Ascent(.endless,seed:UInt32(seed*71),tempo:tempo), track = Track()
            run.start()
            // The driver, now and then with its hands off or turning the wrong way.
            let lazy = seed%5
            while run.phase == .climbing && run.ticks < 120*150 {
                let steady = AuditDriver.steer(run,lapses:true), late = (run.ticks/300+seed)%4 == 0
                _ = run.step(steer:lazy == 0 ? 0 : late ? (lazy == 1 ? -steady : lazy == 2 ? 0 : steady*0.5) : steady)
                track.note(run)
            }
            guard run.phase == .impact else {continue}
            guard let mishap = Mishap(run,track:track) else {expect(false,"no account of the hit");continue}
            tried += 1
            sides[abs(mishap.side) < 0.4 ? 1 : mishap.side < 0 ? 0 : 2] += 1
            let climb = run.climb, course = climb.course, start = mishap.start, row = course.limbs[start.row]
            expect(mishap.struck == course.boughs[climb.hit!] && row.height == mishap.struck.height,"the limb that was hit")
            expect(mishap.limbs.contains(mishap.struck) && mishap.way.count > 3 && mishap.way.last == mishap.place,"the picture shows it")
            // What it advises would have been enough, and no less would.
            if let gap = mishap.gap {
                func clear(_ metres: Float) -> Bool {
                    climb.boughs.filter {$0.height == row.height}.allSatisfy {
                        abs(Climb.wrap(climb.angle+metres/Course.radius-$0.angle)) >= $0.halfWidth+Climb.Tuning.bodyHalfWidth-0.001}
                }
                expect(clear(gap) && !clear(gap*0.9),"the gap is where it is said to be")
            } else {expect(false,"a row without a gap")}

            // On clear bark, with nothing else between there and the row but what was there before.
            expect(climb.boughs.allSatisfy {abs(Climb.wrap(start.place.angle-$0.angle)) >= $0.halfWidth+Climb.Tuning.bodyHalfWidth
                || abs(start.place.height-$0.height) >= $0.radius+Climb.Tuning.bodyHalfLength},"it starts inside a limb")
            let ended = run
            var once = run
            once.rehearse(from:start.place,speed:start.speed,warm:start.warm)
            expect(run == ended && once.phase == .climbing && once.climb.course == course && once.hearts == 1 && once.burning == 0,"the run itself stays as it ended")
            expect(once.climb.broken == run.climb.broken && once.taken.isSuperset(of:run.taken)
                && once.taken.subtracting(run.taken).allSatisfy {id in course.finds.contains {$0.id == id && $0.kind == .fireball}},"what broke and was taken stays so, and there is no fire")
            expect(once.metres <= run.metres && once.climb.speed <= climb.course.drive.speed*Climb.Pace.full,"no higher and no faster")

            // The whole warning: a turn left as late as the pace allows still clears it.
            var driver = Forest.Driver(reaction:course.drive.patience), seen: Int?, ticks = 0, clean = true
            while once.phase == .climbing && once.climb.height < start.done && ticks < 1200 {
                if seen == nil && once.climb.height >= row.height-course.sight(start.row) {seen = ticks}
                let news = once.step(steer:driver.steer(once.climb))
                if news.contains(.contact(.scrape)) || news.contains(.contact(.collision)) {clean = false}
                ticks += 1
            }
            expect(clean && once.phase == .climbing && once.climb.height >= start.done,"\(tempo) seed \(seed): the late driver fails in practice")
            expect((seen ?? 0) >= 18,"\(tempo) seed \(seed): the row is in sight \(seen ?? 0) ticks after the start")
            least = min(least,Float(seen ?? 0)/120)
            longest = max(longest,Float(ticks)/120)

            // The first hit ends it, however often.
            once = run
            once.rehearse(from:start.place,speed:start.speed,warm:start.warm)
            while once.phase == .climbing && once.climb.height < start.done {_ = once.step(steer:0)}
            if once.phase == .impact {
                again += 1
                expect(once.hearts == 0,"one hit ends a try")
            }
        }
        print("Practice, \(tempo): \(tried) misses, left, middle, right \(sides), at least \(least) s before the row is in sight, at most \(longest) s in all, \(again) hit again without steering")
        expect(tried >= 25,"enough misses to judge by")
    }

    // MARK: - Recordings of the other paces

    static func replays() throws {
        for tempo in [Tempo.easy,.hard] {
            let tape = RunRecord(0,folder:FileManager.default.temporaryDirectory,seed:5,tempo:tempo)
            var run = Ascent(.endless,seed:5,tempo:tempo)
            run.start()
            for i in 0..<3000 where run.phase == .climbing {
                let steer = AuditDriver.steer(run)
                let news = run.step(steer:steer)
                tape.append(run,events:news,due:Double(i+1)/120,input:steer,source:.drag)
            }
            let text = tape.csv()
            expect(text.hasPrefix("nutty-run,endless,5,\(tempo)\n") && RunRecord.seed(of:text) == 5,"the pace is written down")
            expect((try? RunRecord.replay(text).count) == run.ticks,"\(tempo) replays")
            expect((try? RunRecord.replay(text.replacingOccurrences(of:",\(tempo)\n",with:"\n"))) == nil,"and only at its own pace")
        }
    }
}
