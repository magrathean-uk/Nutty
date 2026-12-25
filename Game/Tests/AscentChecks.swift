import Foundation

/// Standalone checks of the rules of a whole run:
///   swiftc -O -swift-version 6 -parse-as-library Sources/{World,Climb,Ascent,Forest,SampleRun}.swift Tests/AscentChecks.swift -o <out> && <out>
@main
struct AscentChecks {
    nonisolated(unsafe) static var checks = 0, failures = 0

    static func expect(_ condition: Bool, _ message: @autoclosure () -> String, line: Int = #line) {
        checks += 1
        if !condition {
            failures += 1
            if failures <= 20 {print("FAIL line \(line): \(message())")}
        }
    }

    /// "bold" as the first word looks at the choice of leaps alone, in so many woods and trees of each, from wood number so and so on.
    static func main() {
        let words = CommandLine.arguments.dropFirst(), numbers = words.compactMap {Int($0)}
        if words.first == "bold" {
            bold(woods: numbers.first ?? 24, trees: numbers.count > 1 ? numbers[1] : 9, from: numbers.count > 2 ? numbers[2] : 0)
            print("\(checks - failures)/\(checks) checks passed")
            exit(failures == 0 ? 0 : 1)
        }
        // All of them, or those that are named: they do not need one another and may run side by side.
        let parts: [(String, () -> Void)] = [("leaps", {bold(woods: 12, trees: 9)}), ("practice", practice), ("replay", replay),
            ("hearts", hearts), ("boost", boost), ("fireball", fireball), ("rare", rare), ("finds", finds), ("crossings", crossings), ("cost", cost)]
        for (name, part) in parts where words.isEmpty || words.contains(name) {part()}
        print("\(checks - failures)/\(checks) checks passed")
        exit(failures == 0 ? 0 : 1)
    }

    // MARK: - Helpers

    struct Random {
        var state: UInt64
        mutating func next() -> Float {
            state ^= state << 13; state ^= state >> 7; state ^= state << 17
            return Float(state >> 40) / Float(1 << 24)
        }
        /// A new tilt each second, often none.
        mutating func plan() -> [Float] {(0..<64).map {_ in next() < 0.4 ? 0 : next() * 2 - 1}}
    }

    static func started(_ kind: Ascent.Kind, seed: UInt32 = 0, limbs: [Limb]? = nil, finds: [Find] = [],
                        sides: [Limb] = [], length: Float = 17.2, weather: Bool = false) -> Ascent {
        var run: Ascent
        if let limbs {
            var course = Course(length: length, limbs: limbs, sideLimbs: sides)
            course.finds = finds
            course.top = .broken
            run = Ascent(kind, seed: seed, first: course)
        } else {
            run = Ascent(kind, seed: seed, weather: weather)
        }
        run.start()
        return run
    }

    /// Steers for open bark below the next row, as a careful player would.
    static func pilot(_ run: Ascent) -> Float {
        let climb = run.climb
        let above = climb.boughs.filter {$0.height + $0.radius + Climb.Tuning.bodyHalfLength > climb.height}
        guard let height = above.map(\.height).min() else {return 0}
        let row = above.filter {$0.height < height + 0.6}
        for step in 0..<64 {
            for side: Float in [1, -1] {
                let angle = climb.angle + side * Float(step) * 0.05
                if row.allSatisfy({abs(Climb.wrap(angle - $0.angle)) > $0.halfWidth + Climb.Tuning.bodyHalfWidth + 0.12}) {
                    return min(max((angle - climb.angle) * 6, -1), 1)
                }
            }
        }
        return 0
    }

    static func find(_ id: Int, _ kind: Find.Kind, _ height: Float, angle: Float = 0, trail: Int = -1) -> Find {
        Find(id: id, kind: kind, height: height, angle: angle, trail: trail)
    }
    static let ahead = Limb(height: 6, angle: 0, halfWidth: 0.5, radius: 0.15)

    // MARK: - Checks

    static func practice() {
        var random = Random(state: 0x9E3779B97F4A7C15)
        var traces: [(Int) -> Float] = [traceSteer, grazeSteer, {_ in 0}]
        for _ in 0..<200 {
            let plan = random.plan()
            traces.append {plan[min($0 / 120, 63)]}
        }
        var same = true, ends = true
        for steer in traces {
            var bare = Climb(), run = Ascent(.practice)
            bare.start()
            run.start()
            var tick = 0
            while bare.phase == .climbing && tick < 24000 {
                let contacts = bare.step(steer: steer(tick))
                let events = run.step(steer: steer(tick))
                let expected = contacts.map {RunEvent.contact($0)} + (bare.phase == .climbing ? [] : [.ended])
                same = same && run.climb == bare && events == expected
                tick += 1
            }
            ends = ends && run.phase == bare.phase && run.hearts == 3 && run.metres == Double(bare.height)
                && run.next == nil && run.crossingAngle == nil && run.step(steer: 1).isEmpty
        }
        expect(same, "practice climbs exactly as a bare climb")
        expect(ends, "practice ends at the first hit or at 18 m, with nothing extra")
    }

    static func replay() {
        var random = Random(state: 77)
        var slips = 0, crossed = 0
        for seed: UInt32 in 0..<40 {
            let plan = random.plan()
            // In every weather too: half of the runs feel it.
            var first = started(.endless, seed: seed, weather: seed % 4 > 1), second = first
            var tick = 0, same = true, score = 0.0, sum = 0.0, high: Float = 0, entry: Float = 0, rising = true
            while first.phase == .climbing && tick < 12000 {
                // The pilot, upset by chance, so that runs both cross and fall.
                let steer = seed % 2 == 0 ? plan[tick / 120 % 64] : (tick / 120 % 7 == 3 ? plan[tick / 840 % 64] : pilot(first))
                if tick % 97 == 0 {
                    second.pause()
                    let frozen = second
                    same = same && second.step(steer: 1).isEmpty && second == frozen && second.phase == .paused
                    second.resume()
                }
                let hearts = first.hearts
                let events = first.step(steer: steer)
                same = same && events == second.step(steer: steer) && first == second
                let hits = events.filter {$0 == .contact(.collision)}.count
                let lost = hearts - first.hearts
                if hits > 0 {
                    expect(hits == 1 && lost == 1 && events.contains(.hurt(heartsLeft: first.hearts)),
                           "one hit costs one heart, seed \(seed) tick \(tick)")
                    slips += 1
                } else {
                    expect(lost <= 0, "a heart lost without a hit")
                }
                if events.contains(.landed) {
                    sum += Double(high) - Double(entry)
                    entry = Crossing.landingHeight
                    high = entry
                    crossed += 1
                } else {
                    high = max(high, first.climb.height)
                }
                rising = rising && first.metres >= score && abs(first.metres - (sum + Double(high) - Double(entry))) < 0.001
                score = first.metres
                tick += 1
            }
            expect(same, "same seed and steering, same run, pauses or not (seed \(seed))")
            expect(rising, "score never falls and counts each metre once (seed \(seed))")
        }
        print("replay: \(slips) hits, \(crossed) crossings")
        expect(slips > 20 && crossed > 5, "the runs met both hits and crossings")
    }

    static func hearts() {
        // Meet one bough square on, from many places across it and with neighbours either side.
        let neighbours: [[Limb]] = [[], [.init(height: 6, angle: 1.7, halfWidth: 0.5, radius: 0.15)],
                                    [.init(height: 6, angle: 1.25, halfWidth: 0.5, radius: 0.15),
                                     .init(height: 6, angle: -1.25, halfWidth: 0.5, radius: 0.15)]]
        for (crowd, sides) in neighbours.enumerated() {
            for target: Float in [-0.4, -0.2, 0, 0.2, 0.4] {
                var run = started(.endless, limbs: [ahead], sides: sides)
                var events: [RunEvent] = []
                while run.slip == nil && run.phase == .climbing {
                    events = run.step(steer: min(max((target - run.climb.angle) * 6, -1), 1))
                }
                expect(events.suffix(2) == [.contact(.collision), .hurt(heartsLeft: 2)] && run.phase == .climbing,
                       "a hit costs a heart and starts a slip")
                let top = run.metres, from = run.climb.height
                var quiet = true, smooth = true, last = (run.climb.height, run.climb.angle), ticks = 0
                while run.slip != nil {
                    if ticks == 40 {
                        run.pause()
                        let frozen = run
                        expect(run.step(steer: 1).isEmpty && run == frozen, "a slip can be paused")
                        run.resume()
                    }
                    let got = run.step(steer: ticks % 2 == 0 ? 1 : -1)
                    quiet = quiet && got == (run.slip == nil ? [.recovered] : [])
                    let rise = abs(run.climb.height - last.0), turn = abs(run.climb.angle - last.1)
                    smooth = smooth && rise < 0.02 && turn < 0.06 && (ticks > 0 && run.slip != nil || rise + turn < 0.001)
                    last = (run.climb.height, run.climb.angle)
                    ticks += 1
                }
                expect(ticks == Slip.ticks && quiet, "a slip ignores steering and hurts nothing")
                expect(smooth, "a slip eases in and out, crowd \(crowd) from \(target)")
                expect(from - run.climb.height > 0.45 && run.metres == top, "slips down and adds nothing")
                let gap = 6 - 0.15 - Climb.Tuning.bodyHalfLength - run.climb.height
                var again = run
                var touched = false, clear = 0
                while again.climb.height < run.climb.height + gap {_ = again.step(steer: 0); clear += 1}
                expect(clear >= 72, "0.6 s of clear bark after a slip, \(Float(clear) / 120)")
                again = run
                while again.climb.height < 6.4 && again.phase == .climbing {
                    let got = again.step(steer: 0)
                    touched = touched || got.contains(.contact(.collision)) || got.contains(.contact(.scrape))
                    expect(again.metres >= top && (again.climb.height > from || again.metres == top), "regained bark adds nothing")
                }
                expect(!touched && again.climb.height >= 6.4, "straight up is clear after a slip, crowd \(crowd) from \(target)")
            }
        }
        // Three boughs in a row take all three hearts.
        var run = started(.endless, limbs: [ahead])
        var hurt: [RunEvent] = [], tick = 0
        while run.phase == .climbing && tick < 6000 {
            let steer = run.slip == nil ? min(max(-run.climb.angle * 6, -1), 1) : 0
            hurt += run.step(steer: steer).filter {if case .hurt = $0 {true} else {$0 == .ended}}
            tick += 1
        }
        expect(hurt == [.hurt(heartsLeft: 2), .hurt(heartsLeft: 1), .hurt(heartsLeft: 0), .ended]
               && run.phase == .impact && run.hearts == 0, "the third hit ends the run")
    }

    static func boost() {
        // At full speed, after the ramp.
        var run = started(.endless, limbs: [], finds: [find(0, .speed, 62), find(1, .speed, 68)], length: 120)
        var last = run.climb.speed, fastest: Float = 0, smooth = true, events: [RunEvent] = [], lasted = 0
        while run.climb.height < 100 {
            events += run.step(steer: 0)
            smooth = smooth && abs(run.climb.speed - last) <= Climb.Pace.gain / 120 + 1e-5
            last = run.climb.speed
            fastest = max(fastest, last)
            if run.boostLeft > 0 {lasted += 1}
        }
        expect(smooth, "speed never jumps")
        expect(fastest <= 6.25 && fastest > 6.24, "boost reaches 1.25 times and no more: \(fastest)")
        expect(events.filter {$0 == .boost(true)}.count == 1 && events.filter {$0 == .boost(false)}.count == 1,
               "a second pickup refreshes the one boost")
        expect(lasted > Tempo.standard.boostTicks(.usual) && lasted < 2 * Tempo.standard.boostTicks(.usual) && run.climb.speed == 5, "and then it ends")

        var hit = started(.endless, limbs: [ahead], finds: [find(0, .speed, 4)])
        var got: [RunEvent] = []
        while hit.slip == nil {got = hit.step(steer: 0)}
        expect(got.contains(.boost(false)) && hit.boostLeft == 0 && hit.hearts == Ascent.fullHearts, "a hit cancels the boost and costs no heart")
    }

    static func fireball() {
        let burns = Ascent.burnTicks
        // Straight through a wall of limbs, for six seconds, a little faster than usual.
        let row = (1...12).map {Limb(height: Float($0) * 4, angle: 0, halfWidth: 0.5, radius: 0.15)}
        var run = started(.endless, limbs: row, finds: [find(0, .fireball, 2)], length: 200)
        var events: [RunEvent] = [], caught = 0, out = 0, fastest: Float = 0, last = 0, smooth = true, seen = Blaze()
        var acorns = 0, streak = 0
        while run.climb.height < 60 && run.phase == .climbing && run.slip == nil {
            let before = run, got = run.step(steer: 0)
            events += got
            if got.contains(.fire(true)) {caught = run.ticks}
            if got.contains(.fire(false)) {out = run.ticks; last = run.breaks.count}
            for event in got {if case .broke = event {streak += 1; acorns += streak}}
            if run.burning > 0 {fastest = max(fastest, run.climb.speed / run.climb.fullPace)}
            let now = run.blaze()
            smooth = smooth && abs(now.heat - seen.heat) < 0.05 && abs(now.singe - seen.singe) < 0.01 && abs(now.embers - seen.embers) < 0.02
            seen = now
            expect(before.hearts == run.hearts || run.slip != nil, "a heart lost in the fire")
        }
        expect(out - caught == burns, "it burns for six seconds, \(out - caught) ticks")
        expect(smooth, "the fire comes and goes without a jump")
        expect(fastest > 1.08 && fastest <= Ascent.burnPace + 0.001, "a little faster than usual, \(fastest)")
        expect(!events.contains(.contact(.scrape)) && streak == run.breaks.count && run.acorns == acorns && streak >= 5, "\(streak) limbs burnt, \(run.acorns) acorns")
        expect(run.breaks.count >= last && run.hearts == 2, "after it a limb is a limb again")
        expect(events.filter {$0 == .fire(true)}.count == 1 && events.filter {$0 == .fire(false)}.count == 1, "it says when it begins and ends")

        // A graze burns too, and so does what the flames reach beside the shoulders. Further off nothing does.
        for (gap, burnt) in [(-0.06 as Float, true), (0.2, true), (0.5, false)] {
            let aside = Limb(height: 6, angle: 0.5 + Climb.Tuning.bodyHalfWidth + gap, halfWidth: 0.5, radius: 0.15)
            var by = started(.endless, limbs: [aside], finds: [find(0, .fireball, 2)])
            var touched = false
            while by.climb.height < 7 {touched = by.step(steer: 0).contains(.contact(.scrape)) || touched}
            expect(!touched && (by.breaks.count == 1) == burnt, "a limb \(gap) rad beside the shoulder")
        }

        // Another one while it burns starts the time again. The boost waits until the fire is out.
        var twice = started(.endless, limbs: [], finds: [find(0, .fireball, 4), find(1, .speed, 6), find(2, .fireball, 12)], length: 200)
        var fires: [(Int, Bool)] = [], boost: [Int] = []
        while twice.climb.height < 90 {
            for event in twice.step(steer: 0) {
                if case .fire(let on) = event {fires.append((twice.ticks, on))}
                if event == .boost(false) {boost.append(twice.ticks)}
            }
        }
        expect(fires.map(\.1) == [true, false] && fires[1].0 - fires[0].0 > burns + 100, "a second one starts the six seconds again")
        expect(boost.count == 1 && abs(boost[0] - fires[1].0 - Tempo.standard.boostTicks(.usual)) <= 1, "the boost waits for the fire to end")

        // A fire that comes while the coat still heals leaves it as burnt as it was.
        var again = started(.endless, limbs: [], finds: [find(0, .fireball, 4), find(1, .fireball, 62)], length: 200)
        var coat: [Float] = [], relit = 0
        while again.climb.height < 90 {
            if again.step(steer: 0).contains(.fire(true)) {relit = coat.count}
            coat.append(again.blaze().singe)
        }
        expect(relit > burns && coat[relit - 1] > 0.05 && coat[relit - 1] < 0.95, "the second fire comes while the coat heals, \(coat[max(1, relit) - 1])")
        expect(zip(coat, coat.dropFirst()).allSatisfy {abs($0 - $1) < 0.01} && coat[relit...].prefix(burns).min()! >= coat[relit - 1] - 0.01, "the coat does not jump back")

        // Ice, water and wind have no hold on it while it burns. Some woods begin in the frost.
        let frosty = (1...4000 as ClosedRange<UInt32>).first {Season.counting(metres: 20, seed: $0).frost > 0.6} ?? 1
        var icy = Course(length: 200, limbs: [], sideLimbs: [])
        (icy.finds, icy.top) = ([find(0, .fireball, 40)], .broken)
        var cold = Ascent(.endless, seed: frosty, first: icy, weather: true), firm = true, slid = false
        cold.start()
        while cold.climb.height < 150 && cold.phase == .climbing {
            _ = cold.step(steer: cold.ticks / 60 % 2 == 0 ? 1 : -1)
            if cold.burning > 0 {firm = firm && cold.climb.footing == .firm} else {slid = slid || cold.climb.footing != .firm}
        }
        expect(firm && slid, "frozen bark is firm in the fire, and only then")

        // Over the edge it burns on, and on the next tree.
        var over = started(.endless, seed: 5, limbs: [Limb(height: 6, angle: 3, halfWidth: 0.4, radius: 0.15)], finds: [find(0, .fireball, 13)])
        var air = 0, ground = 0, started = 0, ended = 0
        while ended == 0 && over.ticks < 5000 {
            let got = over.step(steer: 0)
            if got.contains(.fire(true)) {started = over.ticks}
            if got.contains(.fire(false)) {ended = over.ticks}
            if over.burning > 0 {if over.crossing != nil {air += 1} else if over.tree == 1 {ground += 1}}
        }
        expect(air >= Crossing.ticks - 1 && ground > 60 && ended - started == burns, "the fire goes on through a leap, \(air) and \(ground) ticks")

        // Pauses do not count, and practice puts it out.
        var paused = started2(over: ahead)
        let left = paused.burning, look = paused.blaze()
        paused.pause()
        for _ in 0..<50 {_ = paused.step(steer: 0)}
        expect(paused.burning == left && paused.blaze() == look, "a pause stops the fire")
        paused.resume()
        paused.rehearse(from: .init(height: 1, angle: 0), speed: 2, warm: 0)
        expect(paused.burning == 0 && paused.blaze().heat == 0 && paused.blaze().singe == 1, "no fire in practice, but a coat that heals")
        let burnt = paused.blaze().singe
        for _ in 0..<500 {_ = paused.step(steer: 0)}
        expect(paused.blaze().singe < burnt, "and it does heal")
        // One that was missed on the way up lies there no more in practice: the branch is to be dodged, not burnt.
        var missed = Self.started(.endless, limbs: [], finds: [find(0, .fireball, 4)], length: 200)
        missed.rehearse(from: .init(height: 1, angle: 0), speed: 2, warm: 0)
        for _ in 0..<500 {_ = missed.step(steer: 0)}
        expect(missed.climb.height > 5 && missed.burning == 0 && missed.blaze().heat == 0, "a fireball that was missed lights nobody in practice")
        mercy()
    }
    static func started2(over limb: Limb) -> Ascent {
        var run = started(.endless, limbs: [limb], finds: [find(0, .fireball, 2)])
        while run.climb.height < 5 {_ = run.step(steer: 0)}
        return run
    }
    /// The end of the fire. Whoever pays no heed to any limb until the last second of it, and is then as late as the
    /// pace allows, comes through with nothing touched, wherever in the wood it goes out.
    static func mercy() {
        var ends = 0, spared = 0
        nonisolated(unsafe) var grown = [Course?](repeating: nil, count: 18)
        let lock = NSLock()
        DispatchQueue.concurrentPerform(iterations: 18) { job in
            let tree = Forest(seed: UInt32(job / 3 * 7919 + 3), tempo: Tempo.allCases[job % 3]).tree(job / 3 % 3 + 4)
            lock.withLock {grown[job] = tree}
        }
        for (job, tempo) in Tempo.allCases.enumerated() {
            for seed in 0..<6 {
                let wood = UInt32(seed * 7919 + 3), course = grown[seed * 3 + job]!
                for start in stride(from: 6 as Float, to: 90, by: 1.7) {
                    var lit = course
                    lit.finds = [find(0, .fireball, start)]
                    var run = Ascent(.endless, seed: wood, first: lit)
                    run.start()
                    // It starts below the fire, at full pace, and holds the side on which it lies.
                    run.rehearse(from: .init(height: start - 1, angle: 0), speed: Climb.Pace.full * course.drive.speed, warm: Climb.Pace.ramp, fires: true)
                    while run.burning == 0 && run.phase == .climbing && run.climb.height < start + 1 {_ = run.step(steer: 0)}
                    guard run.burning > 0, start + 1 + 7 * run.climb.fullPace < course.limbs.last!.height else {continue}
                    var driver = Forest.Driver(reaction: course.drive.patience), clean = true, out = 0
                    ends += 1
                    while run.phase == .climbing && out < 360 && run.crossing == nil {
                        if run.burning == 0 {out += 1}
                        let count = run.breaks.count
                        for event in run.step(steer: run.burning > 120 ? 0 : driver.steer(run.climb)) {
                            if event == .contact(.scrape) || event == .contact(.collision) {clean = false}
                        }
                        if run.burning == 0 && run.breaks.count > count {spared += 1}
                    }
                    expect(clean, "\(tempo) wood \(wood): touched \(Float(out) / 120) s after a fire from \(start) m")
                }
            }
        }
        print("ends of a fire: \(ends), limbs burnt just after it: \(spared)")
        expect(ends > 200 && spared > 10, "enough ends to judge by")
    }

    /// How often fire lies in the woods, and where.
    static func rare() {
        var gaps: [Int] = [], firsts: [Tempo: Set<Int>] = [:]
        for seed in 0..<400 {
            for tempo in Tempo.allCases {
                let forest = Forest(seed: UInt32(seed * 104_729 + 1), tempo: tempo)
                let trees = (0..<100 * Forest.stretches).filter {forest.special($0) == .fireball}.map {$0 / Forest.stretches}
                firsts[tempo, default: []].insert(trees[0])
                gaps += zip(trees, trees.dropFirst()).map {$1 - $0}
            }
        }
        expect(firsts == [.easy: [2, 3], .standard: [2, 3], .hard: [1]], "the first fire is on the third or fourth tree, at hard on the second, \(firsts)")
        expect(Set(gaps) == [6, 7, 8], "then one in six to eight trees, \(Set(gaps))")
    }

    static func finds() {
        let turn = 2 * Float.pi
        var run = started(.endless, limbs: [], finds: [
            find(0, .acorn, 2, trail: 4), find(1, .acorn, 2.5, angle: turn, trail: 4), find(2, .acorn, 3, trail: 4),
            find(3, .heart, 4), find(4, .acorn, 5, angle: 1.5)])
        var events: [RunEvent] = []
        while run.climb.height < 8 {events += run.step(steer: 0)}
        expect(run.taken == [0, 1, 2, 3], "finds on the line are taken, round the seam, and others are not")
        expect(run.acorns == 5 && events.filter {$0 == .trail(4)}.count == 1, "a whole trail and a spare heart each earn one")
        expect(events.filter {if case .took = $0 {true} else {false}}.count == 4, "each find is taken once")

        // Hit a bough dead ahead, then climb on past a heart on the line the slip leaves.
        let open = -(ahead.halfWidth + Climb.Tuning.bodyHalfWidth + 0.15)
        var hurt = started(.endless, limbs: [ahead], finds: [find(0, .heart, 8, angle: open)])
        while hurt.slip == nil {_ = hurt.step(steer: 0)}
        expect(hurt.hearts == 2, "one heart down")
        while hurt.climb.height < 9 && hurt.phase == .climbing {_ = hurt.step(steer: 0)}
        expect(hurt.hearts == 3 && hurt.acorns == 0, "a heart restores one")
    }

    static func crossings() {
        // Grown side by side first, and handed over when the last row is passed, as the run itself would grow them.
        nonisolated(unsafe) var wood = [Course?](repeating: nil, count: 251)
        let lock = NSLock()
        DispatchQueue.concurrentPerform(iterations: 251) { number in
            let tree = Forest(seed: 9).tree(number)
            lock.withLock {wood[number] = tree}
        }
        var run = started(.endless, seed: 9)
        var sum = 0.0, high: Float = 0, entry: Float = 0, promised: Course?, angle: Float?, arrived: Float?
        var round: Float = 0
        var crossed = 0, ticks = 0, sound = true, drift = 0.0, airborne = 0, paused = false
        while crossed < 250 && run.phase == .climbing && ticks < 4_000_000 {
            let flying = run.crossing != nil, boosted = run.boostLeft
            if !flying, run.next == nil, run.climb.passed == run.climb.course.limbs.count, run.tree < 250 {run.expect(wood[run.tree + 1]!, number: run.tree + 1)}
            if flying && airborne == 50 && !paused {
                run.pause()
                let frozen = run
                sound = sound && run.step(steer: 1).isEmpty && run == frozen
                run.resume()
                paused = true
            }
            let events = run.step(steer: flying ? 1 : pilot(run))
            ticks += 1
            if flying {
                airborne += 1
                sound = sound && run.boostLeft == boosted && events.filter {$0 != .fire(false)}.allSatisfy {$0 == .landed}
            } else {
                high = max(high, run.climb.height)
            }
            // The side is known from the first tick on a tree, never changes, and lies near the one before.
            if angle == nil {
                angle = run.crossingAngle
                sound = sound && angle != nil && abs(angle!-(arrived ?? 0)) <= Ascent.bend+1e-4
            }
            sound = sound && (events.contains(.landed) || run.crossingAngle == angle)
            if promised == nil, let next = run.next {
                promised = next
                sound = sound && run.climb.passed == run.climb.course.limbs.count
            }
            if events.contains(.leapt) {
                sound = sound && !events.contains(.contact(.finish)) && run.crossing?.landing.angle == angle
                    && run.crossing?.launch.angle == run.climb.angle && run.next == promised
                    && run.crossing?.turning == run.climb.angularVelocity
                round = max(round, abs(Climb.wrap(run.climb.angle - angle!)))
                airborne = 0
                paused = false
            }
            if events.contains(.landed) {
                sum += Double(high) - Double(entry)
                entry = Crossing.landingHeight
                high = entry
                crossed += 1
                sound = sound && airborne == Crossing.ticks && run.climb.course == promised && run.tree == crossed
                    && run.climb.height == entry && run.climb.angle == angle && run.climb.speed == 0.6
                    && run.taken.isEmpty && run.next == nil && run.crossingAngle != nil
                promised = nil
                arrived = angle
                angle = nil
            }
            drift = max(drift, abs(run.metres - (sum + Double(high) - Double(entry))))
        }
        print("crossings: \(crossed) in \(ticks) ticks, \(run.metres) m, drift \(drift) m, hearts \(run.hearts)")
        print("most of a turn left for a leap: \(round) rad")
        expect(round < 2.2, "the run-out leads round to the leap")
        expect(crossed == 250, "two hundred and fifty tall trees can be crossed")
        expect(sound, "every crossing promises a tree, lands on it and costs no boost or pause")
        expect(drift < 0.001, "no drift in the score")
    }

    /// What one wood says of its bolder leaps.
    struct Leaps: Sendable {
        var all = 0, offered = 0, taken = 0, hearts = 0, bad: [String] = []
        var least: Float = 9
        mutating func expect(_ good: Bool, _ what: @autoclosure () -> String) {if !good {bad.append(what())}}
    }
    /// Every bolder leap can be taken, and costs nothing if it is not. From the last bark of the old tree the run is
    /// carried on in many ways: held to the end, let go at every sort of moment, held to the wrong side, never held.
    static func bold(woods: Int, trees: Int, from: Int = 0) {
        let jobs = woods * 3
        nonisolated(unsafe) var found = [Leaps](repeating: Leaps(), count: jobs)
        let lock = NSLock()
        DispatchQueue.concurrentPerform(iterations: jobs) { job in
            let one = wood(UInt32(truncatingIfNeeded: (from + job / 3) &* 2_654_435_761 &+ 11), Tempo.allCases[job % 3], trees)
            lock.withLock {found[job] = one}
        }
        var sum = Leaps()
        for one in found {
            sum.all += one.all; sum.offered += one.offered; sum.taken += one.taken; sum.hearts += one.hearts
            sum.least = min(sum.least, one.least)
            for what in one.bad {expect(false, what)}
        }
        print("bolder leaps: \(sum.offered) offered on \(sum.all) leaps after the first two, \(sum.taken) ways of leaping, \(sum.hearts) with a heart, "
              + "at least \(sum.least) s from the landing to the last turn for the first row")
        expect(sum.offered * 4 > sum.all && sum.offered * 5 < sum.all * 2, "about one leap in three offers a choice")
        expect(sum.taken > 0, "some were taken")
    }
    static func wood(_ seed: UInt32, _ tempo: Tempo, _ trees: Int) -> Leaps {
        var told = Leaps()
        let forest = Forest(seed: seed, tempo: tempo)
        var run = Ascent(.endless, seed: seed, tempo: tempo, weather: seed % 2 == 0)
        run.start()
        run.expect(forest.tree(1), number: 1)
        var before = run
        while run.tree < trees && run.phase == .climbing {
            let name = "seed \(seed) \(tempo) tree \(run.tree)"
            // The last bark under the edge, before anything has to be held.
            if run.crossing == nil, run.climb.height > run.climb.course.length - Dare.metre - 0.1, before.climb.height <= run.climb.course.length - Dare.metre - 0.1 {
                // The first two of a run never offer one.
                if run.tree >= Forest.boldest - 1 {told.all += 1}
                if let dare = run.dare {
                    told.offered += 1
                    if dare.beyond.last?.kind == .heart {told.hearts += 1}
                    told.expect(run.tree >= Forest.boldest - 1, "\(name): a choice too early in the run")
                    // Slippery bark is seen as long before as after a usual landing.
                    if let next = run.next {
                        let edge = Float(run.metres) + run.climb.course.length - run.climb.height
                        for patch in Patch.all(on: next, seed: seed) where patch.height - patch.halfLength < dare.landing.height + Season.notice {
                            told.expect(patch.slick(Season(metres: edge + patch.height, seed: seed)) < 0.06, "\(name): a slippery place too soon after the bolder landing")
                        }
                    }
                    leaps(run, dare, tempo, name, &told)
                }
            }
            before = run
            let events = run.step(steer: pilot(run))
            told.expect(run.crossing?.bold == nil, "\(name): the bolder leap was taken unasked")
            if events.contains(.landed) {run.expect(forest.tree(run.tree + 1), number: run.tree + 1)}
        }
        told.expect(run.tree == trees, "seed \(seed) \(tempo): the pilot fell on tree \(run.tree)")
        return told
    }
    static func leaps(_ start: Ascent, _ dare: Dare, _ tempo: Tempo, _ name: String, _ told: inout Leaps) {
        /// On from here, turning by `steer`, until it has come down.
        func on(_ steer: (Ascent) -> Float) -> (run: Ascent, events: [RunEvent]) {
            var run = start, events: [RunEvent] = [], last = run.metres
            while run.tree == start.tree && run.phase == .climbing {
                events += run.step(steer: steer(run))
                told.expect(run.metres >= last - 1e-6 && run.metres - last < 0.06, "\(name): the metres jump")
                last = run.metres
            }
            told.taken += 1
            told.expect(run.phase == .climbing && run.hearts == start.hearts, "\(name): a leap costs a heart")
            return (run, events)
        }
        let usual = start.crossingAngle!
        func high(_ run: Ascent) -> Bool {run.climb.height == dare.landing.height && run.climb.angle == dare.landing.angle && run.climb.speed == Dare.speed}
        func low(_ run: Ascent) -> Bool {run.climb.height == Crossing.landingHeight && run.climb.angle == usual && run.climb.speed == Ascent.landingSpeed}
        let all = on {_ in dare.side}, none = on {_ in 0}
        told.expect(high(all.run), "\(name): held to the end it does not reach the higher place")
        told.expect(low(none.run) && low(on {_ in -dare.side}.run), "\(name): not held it does not land where one always lands")
        told.expect(abs(all.run.metres - none.run.metres - Double(dare.landing.height - Crossing.landingHeight)) < 0.002, "\(name): the metres saved are not counted")
        told.expect(all.events.filter {if case .took(let find) = $0 {return dare.flown.dropFirst(Dare.open).contains(find)} else {return false}}.count == dare.flown.count - Dare.open,
                    "\(name): the acorns in the air are not on the way")
        // Let go at any moment, for good.
        for tick in stride(from: 0, through: 60, by: 3) {
            let it = on {($0.crossing?.tick ?? -1) >= tick ? 0 : dare.side}.run
            told.expect(tick > Dare.air ? high(it) : tick < Dare.air - Dare.slack ? low(it) : high(it) || low(it), "\(name): let go after \(tick) ticks it lands elsewhere")
        }
        for metres: Float in [0.1, 0.3, 0.5, 0.7] {
            let edge = start.climb.course.length
            let it = on {$0.crossing == nil && $0.climb.height < edge - metres ? 0 : dare.side}.run
            told.expect(metres > 0.85 ? high(it) : low(it), "\(name): held for the last \(metres) m only it lands elsewhere")
        }
        // From either place a careful player gets past the first two rows with nothing lost, and so does a late one.
        for (run, bold) in [(all.run, true), (none.run, false)] {
            var on = run, driver = Forest.Driver(reaction: run.climb.course.drive.patience), clean = true, boosted = 0
            let end = run.climb.course.limbs[1].height + 0.4
            on.heed(false)
            while on.phase == .climbing && on.climb.height < end {
                // A boost picked up past the first row is no part of the landing, and a touch in it costs no heart.
                told.expect(!bold || on.boostLeft == 0 || on.climb.height > run.climb.course.limbs[0].height, "\(name): a boost before the first row")
                let steer = driver.steer(on.climb), touched = on.step(steer: steer).contains {$0 == .contact(.scrape) || $0 == .contact(.collision)}
                if touched && on.climb.speed <= on.climb.fullPace * 1.001 && boosted == 0 {clean = false}
                if on.boostLeft > 0 && (!bold || on.climb.height > run.climb.course.limbs[0].height) {boosted = 60} else {boosted = max(0, boosted - 1)}
            }
            told.expect(clean && on.hearts == start.hearts, "\(name): the late driver touches a limb after the \(bold ? "bolder" : "usual") leap, at \(on.climb.height) from \(run.climb.angle)")
        }
        // How long one has from the higher landing on.
        let row = all.run.climb.course.limbs[0]
        var low = 0, high = 400
        func clears(_ wait: Int) -> Bool {
            var climb = Forest.Entry(all.run.climb.course, angle: row.angle, perch: all.run.climb.course.perch!).climb, driver = Forest.Driver(reaction: 0), tick = 0
            while climb.phase == .climbing && climb.height < row.height + 0.45 {
                let steer = driver.steer(climb)
                if climb.step(steer: tick < wait ? 0 : steer).contains(.scrape) {return false}
                tick += 1
            }
            return climb.phase != .impact
        }
        while high - low > 1 {let middle = (low + high) / 2; if clears(middle) {low = middle} else {high = middle}}
        told.least = min(told.least, Float(low) / Climb.Tuning.ticksPerSecond)
        told.expect(Float(low) / Climb.Tuning.ticksPerSecond >= all.run.climb.course.drive.warning, "\(name): only \(low) ticks to turn after the bolder leap")
        // The same wood and the same hand give the same run, stops or no stops.
        var one = start, two = start
        for tick in 0..<400 where one.phase == .climbing {
            if tick % 37 == 0 {two.pause(); _ = two.step(steer: 1); two.resume()}
            told.expect(one.step(steer: dare.side) == two.step(steer: dare.side) && one == two, "\(name): the same leap differs")
        }
    }

    static func cost() {
        var run = started(.endless, seed: 3, weather: true)
        let clock = ContinuousClock()
        var spent = Duration.zero
        let count = 200_000
        // The app grows the next tree in the background and hands it over.
        var given = -1
        for _ in 0..<count {
            let steer = pilot(run)
            if given != run.tree {
                given = run.tree
                run.expect(Forest(seed: 3).tree(given + 1), number: given + 1)
            }
            let before = clock.now
            _ = run.step(steer: steer)
            _ = run.next
            spent += clock.now - before
            if run.phase != .climbing {run.start()}
        }
        let micro = (Double(spent.components.seconds) * 1e6 + Double(spent.components.attoseconds) * 1e-12) / Double(count)
        print("cost: \(micro) microseconds a tick")
        expect(micro < 5, "a tick is cheap")
    }
}
