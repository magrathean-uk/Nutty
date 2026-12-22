import Foundation

/// Standalone checks, optimised because the bypass sweeps climb the course many times:
///   swiftc -O -swift-version 5 Sources/World.swift Sources/Climb.swift Tests/RunChecks.swift -o <out> && <out>
/// Name groups to run only those, for example `<out> leftturns` beside `<out> rightturns`.
///
/// Winning trace. The course is a slalom: left of limb 1, right of 2 and 3, left of 4.
/// Three tilts of one strength, each let go so that the squirrel brakes and holds its line.
/// Each entry is (120 Hz steps, steer) and the last one is held until the run ends.
let winningTrace: [(steps: Int, steer: Float)] = [
    (120, 0),        // 1.0 s: gather speed straight up the front
    (85, -0.75),     // left to about -0.8 rad, clear of limb 1 at 3.6 m
    (185, 0),        // hold
    (157, 0.75),     // right to about 0.7 rad, clear of limb 2 at 7.6 m
    (503, 0),        // hold past limb 3 at 12.0 m
    (157, -0.75),    // left to about -0.8 rad again, clear of limb 4 at 15.0 m
    (1, 0)           // hold on to 18 m
]

struct Log {
    var climb: Climb
    var contacts: [Contact] = []
    var states: [Climb] = []
    func count(_ contact: Contact) -> Int { contacts.filter { $0 == contact }.count }
}

/// Runs until the climb ends, asking `steer` for each step's input. Bounded at 200 s, far
/// longer than any climb.
func run(_ climb: Climb = Climb(), steer: (Int, Climb) -> Float) -> Log {
    var log = Log(climb: climb)
    log.climb.start()
    var tick = 0
    while log.climb.phase == .climbing && tick < 24000 {
        log.contacts += log.climb.step(steer: steer(tick, log.climb))
        log.states.append(log.climb)
        tick += 1
    }
    return log
}

/// As `run`, keeping only the final state, for the sweeps.
func finish(_ climb: Climb = Climb(), steer: (Int) -> Float) -> Climb {
    var climb = climb
    climb.start()
    var tick = 0
    while climb.phase == .climbing && tick < 24000 {
        _ = climb.step(steer: steer(tick))
        tick += 1
    }
    return climb
}

/// Radians of clear bark between the body and the edge of a limb at its own height.
func clearance(_ angle: Float, _ limb: Limb) -> Float {
    abs(Climb.wrap(angle - limb.angle)) - limb.halfWidth - Climb.Tuning.bodyHalfWidth
}

func traceSteer(_ tick: Int) -> Float {
    var end = 0
    for part in winningTrace {
        end += part.steps
        if tick < end { return part.steer }
    }
    return winningTrace.last!.steer
}

/// Closed-loop steering to a continuous angle, for placing the body in contact tests.
func toward(_ target: Float) -> (Int, Climb) -> Float {
    { _, climb in min(max((target - climb.angle) * 6, -1), 1) }
}

@main
struct RunChecks {
    static var checks = 0
    static var failures = 0

    static func expect(_ condition: Bool, _ message: String, line: Int = #line) {
        checks += 1
        if !condition {
            failures += 1
            print("FAIL line \(line): \(message)")
        }
    }

    static func near(_ a: Float, _ b: Float, _ tolerance: Float) -> Bool { abs(a - b) <= tolerance }

    static func main() {
        let groups: [(String, () -> Void)] = [
            ("lifecycle", lifecycle), ("movement", movement), ("holding", holding), ("gait", gait),
            ("layout", layout), ("neutral", neutralHit), ("winning", winningRun), ("replay", replay),
            ("contacts", limbContacts), ("fairness", heldTurnFairness), ("visible", visibleContacts),
            ("seam", seam), ("back", backRoute), ("held", heldTilts), ("leftturns", { singleTurns(-1) }), ("rightturns", { singleTurns(1) })
        ]
        let wanted = CommandLine.arguments.dropFirst()
        let unknown = wanted.filter { name in !groups.contains { $0.0 == name } }
        expect(unknown.isEmpty, "unknown groups \(unknown)")
        for (name, group) in groups where wanted.isEmpty || wanted.contains(name) { group() }
        print("\(checks - failures)/\(checks) checks passed")
        exit(failures == 0 ? 0 : 1)
    }

    static func lifecycle() {
        var climb = Climb()
        expect(climb.phase == .ready, "new climb is ready")
        climb.pause()
        climb.resume()
        expect(climb.step(steer: 1).isEmpty && climb == Climb(), "nothing moves before start")

        climb.start()
        expect(climb.phase == .climbing && climb.height == 0, "start runs from the ground")
        climb.resume()
        expect(climb.phase == .climbing, "resume while climbing is ignored")
        for _ in 0..<90 { _ = climb.step(steer: -0.6) }
        expect(near(climb.elapsed, 0.75, 1e-6), "90 steps are 0.75 s")

        var uninterrupted = climb
        climb.pause()
        let frozen = climb
        for _ in 0..<500 { expect(climb.step(steer: 1).isEmpty, "paused step is silent") }
        expect(climb == frozen && climb.phase == .paused, "pause freezes all state")
        climb.resume()
        for _ in 0..<60 {
            expect(climb.step(steer: 0.3) == uninterrupted.step(steer: 0.3), "same contacts after pause")
        }
        expect(climb == uninterrupted, "pausing does not alter the run")

        climb.pause()
        climb.start()
        var fresh = Climb()
        fresh.start()
        expect(climb == fresh, "start resets from paused")

        var crashed = run { _, _ in 0 }.climb
        let ended = crashed
        crashed.pause()
        crashed.resume()
        expect(crashed.step(steer: 1).isEmpty && crashed == ended, "impact is final until start")
        crashed.start()
        expect(crashed == fresh, "start resets from impact")

        var won = run { tick, _ in traceSteer(tick) }.climb
        won.start()
        expect(won == fresh, "start resets from summit")
    }

    static func movement() {
        let open = Climb(limbs: [])
        for side: Float in [1, -1] {
            let log = run(open) { _, _ in side }
            let rates = log.states.dropLast().map { $0.angularVelocity * side }
            expect(rates.allSatisfy { $0 > 0 && $0 <= 1.5701 }, "turn follows steer and stays capped")
            expect(near(rates.max()!, 1.57, 0.01), "full steer reaches the turn cap")
            expect(rates[23] > 0.8 && rates[23] < 1.3, "turn builds over a fraction of a second")
            expect(log.climb.angle * side > 4 * .pi, "full circles are free")
        }

        let straight = run(open) { _, _ in 0 }
        let speeds = straight.states.dropLast().map(\.speed)
        expect(zip(speeds, speeds.dropFirst()).allSatisfy { $0 <= $1 }, "climb accelerates smoothly")
        expect(speeds.max() == 1.5, "climb tops out at 1.5 m/s")
        expect(straight.climb.angle == 0, "neutral goes straight up")
        expect(straight.climb.height == 18 && straight.climb.phase == .summit, "open trunk finishes at 18 m")

        // Released on level bark: stops without reversing, quicker than it built up.
        let brake = run(open) { tick, _ in tick < 12 ? 1 : 0 }
        let released = brake.states[11].angularVelocity
        expect(released > 0.4, "short press starts a turn")
        expect(brake.states[60].angularVelocity < 0.05, "neutral brakes the turn")
        expect(brake.states[12..<60].allSatisfy { $0.angularVelocity >= 0 }, "braking does not reverse")
        let reversal = run(open) { tick, _ in tick < 60 ? 1 : -1 }
        let drop = reversal.states[59].angularVelocity - reversal.states[60].angularVelocity
        expect(drop <= 9.0 / 120 + 1e-4 && drop > 5.5 / 120, "reversal brakes at the braking limit")

        // Climb speed depends on nothing but time: full tilt either way climbs like neutral.
        for side: Float in [1, -1] {
            let round = run(open) { _, _ in side }
            expect(round.states.map(\.speed) == straight.states.map(\.speed), "no slowdown round the trunk")
            expect(round.climb.elapsed == straight.climb.elapsed, "no time penalty round the trunk")
        }

        // Bad input is contained.
        let capped = run(open) { _, _ in 1 }.climb
        expect(run(open) { _, _ in 50 }.climb == capped, "steer is clamped")
        expect(run(open) { _, _ in .infinity }.climb == straight.climb, "infinite steer is neutral")
        expect(run(open) { _, _ in .nan }.climb == straight.climb, "NaN steer is neutral")
    }

    /// Neutral stops the turn and then holds that exact angle anywhere on the trunk.
    static func holding() {
        let open = Climb(limbs: [])
        var reached: [Float] = []
        for side: Float in [1, -1] {
            for tilt: Float in [0.05, 0.3, 1] {
                for length in stride(from: 5, through: 600, by: 35) {
                    let log = run(open) { tick, _ in tick < length ? side * tilt : 0 }
                    let release = log.states[length - 1], after = log.states[length...].dropLast()
                    guard let rest = after.firstIndex(where: { $0.angularVelocity == 0 }) else {
                        expect(false, "turn never stops")
                        continue
                    }
                    let held = log.states[rest].angle
                    reached.append(Climb.wrap(held))
                    expect(rest - length < 60, "turn is at rest within 0.5 s")
                    expect((held - release.angle) * side >= 0 && abs(held - release.angle) < 0.2, "short coast, same way")
                    expect(log.states[rest...].allSatisfy { $0.angle == held }, "held angle never drifts")
                }
            }
        }
        for sector in 0..<12 {
            let low = -Float.pi + Float(sector) * .pi / 6
            expect(reached.contains { $0 >= low && $0 < low + .pi / 6 }, "held angles cover sector \(sector)")
        }

        // The turn itself is the same from any angle: nothing pulls towards the front.
        let press: (Int) -> Float = { $0 < 40 ? 0.7 : 0 }
        for offset in [0, 150, 300, 450] {
            let log = run(open) { tick, _ in tick < offset ? 1 : tick < offset + 100 ? 0 : press(tick - offset - 100) }
            let from = log.states[offset + 99].angle
            expect(near(log.climb.angle - from, finish(open, steer: press).angle, 1e-3), "same press, same turn from \(from)")
        }
    }

    static func gait() {
        let log = run(Climb(limbs: [])) { tick, _ in tick % 300 < 150 ? 1 : -1 }
        let paws = log.contacts.filter { $0 == .left || $0 == .right }
        expect(paws.first == .left, "left paw lands first")
        expect(zip(paws, paws.dropFirst()).allSatisfy { $0 != $1 }, "paws alternate")
        expect(paws.count == Int(log.climb.stride * 2), "one left/right pair per cycle")
        expect(zip(log.states, log.states.dropFirst()).allSatisfy { $0.stride < $1.stride }, "stride only increases")
    }

    static func layout() {
        expect(Course.limbs == [
            Limb(height: 3.6, angle: 0.22, halfWidth: 0.51, radius: 0.136),
            Limb(height: 7.6, angle: -0.58, halfWidth: 0.62, radius: 0.155),
            Limb(height: 12.0, angle: -0.35, halfWidth: 0.57, radius: 0.15),
            Limb(height: 15.0, angle: 0.47, halfWidth: 0.65, radius: 0.166)
        ], "front limbs are unchanged")
        for limb in Course.sideLimbs {
            expect(Course.limbs.contains { $0.height == limb.height }, "side limbs share the primary heights")
            expect(abs(Climb.wrap(limb.angle)) - limb.halfWidth >= 1.199, "side limbs stay off the front corridor")
        }
        // Clear openings for the centre of the body, by angle, at each height.
        for height in Course.limbs.map(\.height) {
            let limbs = (Course.limbs + Course.sideLimbs).filter { $0.height == height }
            for (i, a) in limbs.enumerated() {
                for b in limbs[(i + 1)...] {
                    expect(abs(Climb.wrap(a.angle - b.angle)) > a.halfWidth + b.halfWidth, "limbs do not overlap")
                }
            }
            var opening = 0, widest = 0
            for step in 0...300 {
                let angle = 1.3 + Float(step) / 300 * (2 * .pi - 2.6)
                opening = limbs.allSatisfy { clearance(angle, $0) > 0 } ? opening + 1 : 0
                widest = max(widest, opening)
            }
            let width = Float(widest) / 300 * (2 * .pi - 2.6)
            print("opening round the back at \(height) m: \(width) rad")
            expect(width > 0.65, "the back stays open at \(height) m")
        }
    }

    static func neutralHit() {
        let log = run { _, _ in 0 }
        expect(log.climb.phase == .impact, "neutral run ends on a limb")
        expect(log.climb.passed == 0 && log.count(.clear) == 0, "neutral run passes nothing")
        expect(log.count(.collision) == 1 && log.count(.scrape) == 0, "square hit is one collision, no scrape")
        expect(log.contacts.last == .collision, "collision is the last contact")
        expect(log.climb.height > 3.6 - 0.136 - 0.11 && log.climb.height < 3.6, "stops under limb 1")
        expect(log.climb.speed == 0 && log.climb.angularVelocity == 0, "impact stops the body")
        print("neutral: impact at \(log.climb.height) m, \(log.climb.elapsed) s")
    }

    static func winningRun() {
        let log = run { tick, _ in traceSteer(tick) }
        expect(log.climb.phase == .summit, "trace reaches the summit")
        expect(log.climb.height == 18, "summit height is exactly 18")
        expect(log.climb.passed == 4 && log.count(.clear) == 4, "each of four limbs is passed once")
        expect(log.count(.scrape) == 0 && log.count(.collision) == 0, "trace is clean")
        expect(log.count(.finish) == 1 && log.contacts.last == .finish, "finish is reported once, last")
        for (limb, left) in zip(Course.limbs, [true, false, false, true]) {
            let state = log.states.first { $0.height >= limb.height }!
            let miss = (Course.limbs + Course.sideLimbs).filter { $0.height == limb.height }
                .map { clearance(state.angle, $0) }.min()!
            expect((state.angle < limb.angle) == left && abs(state.angle) < 1.2, "route is left, right, right, left on the front")
            expect(miss > 0.2, "trace has room at \(limb.height) m")
            print("winning trace: \(limb.height) m at angle \(state.angle), clearance \(miss) rad")
        }

        // Not a knife edge: the same three tilts, each early or late and a little weak or strong.
        var wins = 0, tried = 0
        for a in [-12, 0, 12] { for b in [-12, 0, 12] { for c in [-12, 0, 12] { for gain: Float in [0.93, 1, 1.07] {
            tried += 1
            let end = finish { tick in
                traceSteer(tick < 300 ? max(0, tick - a) : tick < 800 ? tick - b : tick - c) * gain
            }
            if end.phase == .summit { wins += 1 }
        } } } }
        print("winning trace with 0.1 s and 7% errors: \(wins)/\(tried) summits")
        expect(wins == tried, "trace tolerates small errors of hand")
        print("winning trace: \(log.climb.phase) at \(log.climb.height) m, \(log.climb.elapsed) s, passed \(log.climb.passed)")
    }

    static func replay() {
        let steer: (Int, Climb) -> Float = { tick, _ in traceSteer(tick) + sin(Float(tick) * 0.37) * 0.05 }
        let first = run(steer: steer)
        let second = run(steer: steer)
        expect(first.states == second.states && first.contacts == second.contacts, "replay is identical at every step")
    }

    static func limbContacts() {
        expect(Climb(limbs: []) == Climb(limbs: [], sideLimbs: []), "custom layouts have no side limbs by default")

        // A side limb is as solid as any other, but is not counted.
        let ahead = Limb(height: 6, angle: 0, halfWidth: 0.4, radius: 0.15)
        let solid = run(Climb(limbs: [], sideLimbs: [ahead])) { _, _ in 0 }
        expect(solid.climb.phase == .impact && solid.count(.collision) == 1, "side limb stops the climb")
        let aside = Limb(height: 6, angle: 0.4 + Climb.Tuning.bodyHalfWidth - 0.06, halfWidth: 0.4, radius: 0.15)
        let brushed = run(Climb(limbs: [], sideLimbs: [aside])) { _, _ in 0 }
        expect(brushed.climb.phase == .summit && brushed.count(.scrape) == 1, "side limb scrapes once")
        expect(brushed.climb.passed == 0 && brushed.count(.clear) == 0, "side limb is not counted")

        // One limb on the right; the body holds 0 and the limb's edge is moved across it.
        func meet(overlap: Float) -> Log {
            let body = Climb.Tuning.bodyHalfWidth
            let limb = Limb(height: 6, angle: 0.5 + body - overlap, halfWidth: 0.5, radius: 0.15)
            return run(Climb(limbs: [limb])) { _, _ in 0 }
        }
        let miss = meet(overlap: -0.01)
        expect(miss.climb.phase == .summit && miss.count(.scrape) == 0, "near miss does not touch")
        expect(miss.climb.passed == 1 && miss.count(.clear) == 1, "near miss counts once")

        let scrape = meet(overlap: 0.06)
        expect(scrape.climb.phase == .summit, "edge scrape is survivable")
        expect(scrape.count(.scrape) == 1, "edge scrape is reported once")
        expect(scrape.climb.passed == 1 && scrape.count(.clear) == 1, "scraped limb counts once")
        expect(scrape.climb.elapsed > miss.climb.elapsed + 0.1, "scrape costs time")
        expect(scrape.states.contains { $0.height > 5 && $0.speed < 0.7 }, "scrape slows the climb")
        expect(scrape.states[scrape.states.count - 2].speed == 1.5, "speed recovers after a scrape")

        let square = meet(overlap: 0.2)
        expect(square.climb.phase == .impact && square.count(.scrape) == 0, "deeper overlap ends the run")

        // Finite extent: the same angle is free just above and just below the limb.
        let limb = Limb(height: 6, angle: 0, halfWidth: 0.5, radius: 0.15)
        let reach: Float = 0.15 + Climb.Tuning.bodyHalfLength
        let around = run(Climb(limbs: [limb])) { tick, climb in
            toward(climb.height < 3.5 || climb.height > 6 + reach ? 0 : 0.9)(tick, climb)
        }
        expect(around.climb.phase == .summit && around.count(.scrape) == 0, "limb blocks only its own height")
        expect(near(around.climb.angle, 0, 0.05), "body returns behind the limb")

        // Turning into the side of a limb while alongside it.
        let sideways = run(Climb(limbs: [limb])) { tick, climb in
            toward(climb.height < 5.7 ? 0.8 : 0)(tick, climb)
        }
        expect(sideways.count(.scrape) == 1, "side contact scrapes first")
        expect(sideways.climb.phase == .impact, "pushing on into the side is an impact")
    }

    /// Leaning on the side of a limb: the first touch is a warning with time to let go.
    static func heldTurnFairness() {
        for side: Float in [1, -1] {
            let limb = Limb(height: 6, angle: 0, halfWidth: 0.5, radius: 0.15)
            func lean(letGoAfter reaction: Int, then steer: Float) -> Log {
                var touched: Int?
                return run(Climb(limbs: [limb])) { tick, climb in
                    if climb.height < 5.89 { return toward(0.67 * side)(tick, climb) }
                    if touched == nil && climb.speed < 1.4 { touched = tick }
                    if let touched, tick - touched >= reaction { return steer * side }
                    return -side
                }
            }
            let held = lean(letGoAfter: 24000, then: 0)
            expect(held.count(.scrape) == 1 && held.climb.phase == .impact, "held turn scrapes, then hits")
            guard let first = held.states.firstIndex(where: { $0.height > 5.89 && $0.speed < 1.4 }) else {
                expect(false, "held turn registers a warning")
                continue
            }
            expect(held.states.count - first > 18, "over 0.15 s between scrape and impact")
            for steer: Float in [0, 1] {
                let saved = lean(letGoAfter: 12, then: steer)
                expect(saved.climb.phase == .summit && saved.count(.scrape) == 1, "letting go within 0.1 s survives")
            }
        }
    }

    /// Whatever the steering, contacts happen only on limbs the renderer is given, and every
    /// climb goes up at the fixed speed unless it scraped.
    static func visibleContacts() {
        let drawn = Course.limbs + Course.sideLimbs
        var state: UInt64 = 0x9E3779B97F4A7C15
        func random() -> Float {
            state ^= state << 13; state ^= state >> 7; state ^= state << 17
            return Float(state >> 40) / Float(1 << 24)
        }
        var impacts = 0, summits = 0, sound = true, steady = true
        for _ in 0..<2000 {
            let plan = (0..<14).map { _ in random() < 0.4 ? 0 : random() * 2 - 1 }
            var climb = Climb()
            climb.start()
            var tick = 0, scraped = false
            while climb.phase == .climbing {
                let before = climb.height
                let contacts = climb.step(steer: plan[min(tick / 120, 13)])
                tick += 1
                if contacts.contains(.scrape) || contacts.contains(.collision) {
                    scraped = true
                    let touching = drawn.contains {
                        abs(climb.height - $0.height) < $0.radius + Climb.Tuning.bodyHalfLength + 0.013
                            && clearance(climb.angle, $0) < 0.014
                    }
                    sound = sound && touching
                }
                if climb.phase == .climbing {
                    steady = steady && climb.height > before && (scraped || near(climb.speed, min(1.5, Float(tick) / 80), 1e-4))
                }
            }
            if climb.phase == .impact { impacts += 1 } else { summits += 1 }
        }
        print("random steering: \(impacts) impacts, \(summits) summits")
        expect(impacts > 100 && sound, "every contact is on a drawn limb")
        expect(steady, "never backwards, and never slowed without a scrape")
    }

    static func seam() {
        // Approach a limb that straddles ±π from both sides of the seam.
        let limb = Limb(height: 9, angle: 3.1, halfWidth: 0.4, radius: 0.15)
        for target: Float in [3.0, -3.0, 3.3, -3.3] {
            let log = run(Climb(limbs: [limb]), steer: toward(target))
            expect(log.climb.phase == .impact, "limb over the seam is solid from \(target)")
        }
        let clear = run(Climb(limbs: [limb]), steer: toward(-2.5))
        expect(clear.climb.phase == .summit, "beside the seam limb is free")

        // The limb is also there on the next turn, when the angle is near ±2π, not 0.
        let front = Limb(height: 9, angle: 0, halfWidth: 0.4, radius: 0.15)
        for turn: Float in [2 * .pi, -2 * .pi] {
            let log = run(Climb(limbs: [front]), steer: toward(turn))
            expect(log.climb.phase == .impact && abs(log.climb.angle) > 6, "whole turn does not escape a limb")
        }

        // On the course, the side limb over the seam at 3.6 m is met from both directions.
        let over = Climb(limbs: [], sideLimbs: Course.sideLimbs.filter { $0.height == 3.6 })
        for target: Float in [3.3, 3.3 - 2 * .pi] {
            let log = run(over, steer: toward(target))
            expect(log.climb.phase == .impact && near(log.climb.height, 3.6, 0.3), "course seam is solid at \(target)")
        }
    }

    /// The back is a route of its own, but it has to be steered.
    static func backRoute() {
        func follow(_ targets: [Float]) -> Log {
            run { tick, climb in toward(targets[climb.passed < 4 ? climb.passed : 3])(tick, climb) }
        }
        let back = follow([2.0, 2.7, 3.0, 1.9])
        expect(back.climb.phase == .summit && back.count(.scrape) == 0, "the back can be climbed cleanly")
        expect(back.climb.passed == 4 && back.count(.clear) == 4, "limbs count from the back too")
        // On round past the seam, joining the front route from behind after a whole turn.
        let round = follow([2.0, 2.95, 0.5 + 2 * .pi, -0.8 + 2 * .pi])
        expect(round.climb.phase == .summit && round.count(.scrape) == 0, "a whole turn joins the front route")
        let slalom = finish(steer: traceSteer)
        expect(back.climb.elapsed == slalom.elapsed && round.climb.elapsed == slalom.elapsed, "no route is slower")
        expect(finish { -traceSteer($0) }.phase == .impact, "the route steered backwards fails")
    }

    static func heldTilts() {
        var wins: [Float] = []
        for i in -2000...2000 {
            let steer = Float(i) / 2000
            if finish(steer: { _ in steer }).phase == .summit { wins.append(steer) }
        }
        print("held tilt summits: \(wins.count)/4001 \(wins.prefix(12))")
        expect(wins.isEmpty, "no held tilt, full, partial or neutral, reaches the summit")
    }

    /// One turn of any useful start, length and strength, then neutral.
    static func singleTurns(_ side: Float) {
        func end(_ tilt: Float, _ start: Int, _ length: Int) -> RunPhase {
            finish { $0 >= start && $0 < start + length ? tilt : 0 }.phase
        }
        var wins: [(tilt: Float, start: Int, length: Int)] = []
        var total = 0
        for tilt in [0.25, 0.5, 0.75, 1].map({ $0 * side }) {
            // Limb 1 ends a run that is still neutral after 2.8 s.
            for start in stride(from: 0, through: 340, by: 10) {
                for length in stride(from: 1, through: 1500, by: 4) {
                    total += 1
                    if end(tilt, start, length) == .summit { wins.append((tilt, start, length)) }
                }
            }
        }
        print("single turn summits, side \(side): \(wins.count)/\(total) \(wins.prefix(12))")
        // Fixed limbs cannot stand across every timed spiral. The few left over must be rare,
        // and none may survive the errors of hand that the winning trace takes without a miss.
        expect(wins.count * 2000 <= total, "at most one single turn in 2000 reaches the summit")
        var sturdiest = 0
        for win in wins {
            var held = 0
            for start in [-12, 0, 12] { for length in [-12, 0, 12] { for gain: Float in [0.93, 1, 1.07] {
                if end(win.tilt * gain, win.start + start, win.length + length) == .summit { held += 1 }
            } } }
            sturdiest = max(sturdiest, held)
        }
        print("sturdiest single turn with 0.1 s and 7% errors: \(sturdiest)/27 summits")
        expect(sturdiest <= 9, "no single turn can be relied on")
    }
}
