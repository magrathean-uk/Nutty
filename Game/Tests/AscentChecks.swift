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

    static func main() {
        practice()
        replay()
        hearts()
        boost()
        fireball()
        finds()
        crossings()
        cost()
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
        expect(lasted > Ascent.boostTicks && lasted < 2 * Ascent.boostTicks && run.climb.speed == 5, "and then it ends")

        var hit = started(.endless, limbs: [ahead], finds: [find(0, .speed, 4)])
        var got: [RunEvent] = []
        while hit.slip == nil {got = hit.step(steer: 0)}
        expect(got.contains(.boost(false)) && hit.boostLeft == 0 && hit.hearts == Ascent.fullHearts, "a hit cancels the boost and costs no heart")
    }

    static func fireball() {
        let second = Limb(height: 9, angle: 0, halfWidth: 0.5, radius: 0.15)
        var run = started(.endless, limbs: [ahead, second], finds: [find(0, .fireball, 2), find(1, .fireball, 3)])
        var events: [RunEvent] = []
        var free = started(.endless, limbs: [])
        while run.climb.height < 7 {events += run.step(steer: 0); _ = free.step(steer: 0)}
        expect(run.acorns == 1, "a spare charge is worth an acorn")
        expect(events.filter {$0 == .broke(0)}.count == 1 && !events.contains(.contact(.collision))
               && !events.contains(.contact(.scrape)), "a charge goes through the limb")
        expect(!run.charged && run.hearts == 3 && abs(run.climb.speed - free.climb.speed) < 1e-4 && abs(run.climb.height - free.climb.height) < 1e-4
               && run.climb.angle == 0, "speed and line are kept")
        expect(run.climb.boughs == [second], "the broken limb is gone for the paws too")
        while run.slip == nil {events += run.step(steer: 0)}
        expect(run.hearts == 2 && run.climb.boughs == [second], "a charge breaks exactly one limb")

        let aside = Limb(height: 6, angle: 0.5 + Climb.Tuning.bodyHalfWidth - 0.06, halfWidth: 0.5, radius: 0.15)
        var graze = started(.endless, limbs: [aside], finds: [find(0, .fireball, 2)])
        var touched = false
        while graze.climb.height < 7 {touched = graze.step(steer: 0).contains(.contact(.scrape)) || touched}
        expect(touched && graze.charged, "a scrape leaves the charge alone")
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
        var run = started(.endless, seed: 9)
        var sum = 0.0, high: Float = 0, entry: Float = 0, promised: Course?, angle: Float?, arrived: Float?
        var round: Float = 0
        var crossed = 0, ticks = 0, sound = true, drift = 0.0, airborne = 0, paused = false
        while crossed < 250 && run.phase == .climbing && ticks < 4_000_000 {
            let flying = run.crossing != nil, boosted = run.boostLeft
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
                sound = sound && run.boostLeft == boosted && (events.isEmpty || events == [.landed])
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
