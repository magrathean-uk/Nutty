import Foundation

/// Standalone checks:
///   swiftc -swift-version 5 Sources/World.swift Sources/Climb.swift Tests/RunChecks.swift -o <out> && <out>
///
/// Winning trace. The course is a slalom: left of limb 1, right of 2 and 3, left of 4.
/// Each entry is (120 Hz steps, steer) and the last one is held until the run ends.
let winningTrace: [(steps: Int, steer: Float)] = [
    (120, 0),        // 1.0 s: gather speed straight up the front
    (55, -1),        // swing left, clear of limb 1 at 3.6 m
    (215, -0.2),     // a light left tilt balances the lean at about -0.55 rad
    (105, 1),        // cross to the right before limb 2 at 7.6 m
    (565, 0.2),      // hold right past limb 2 and limb 3 at 12.0 m
    (105, -1),       // cross back to the left before limb 4 at 15.0 m
    (1, -0.2)        // hold left past limb 4 and on to 18 m
]

struct Log {
    var climb: Climb
    var contacts: [Contact] = []
    var states: [Climb] = []
    func count(_ contact: Contact) -> Int { contacts.filter { $0 == contact }.count }
}

/// Runs until the climb ends, asking `steer` for each step's input. Bounded at 200 s,
/// longer than crawling the whole trunk on the overhang.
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
        lifecycle()
        movement()
        gait()
        neutralHit()
        winningRun()
        replay()
        limbContacts()
        seam()
        bypass()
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

        // The far side: slow to climb, and an idle squirrel slips back to the front.
        for side: Float in [1, -1] {
            let back = run(open) { tick, _ in tick < 300 ? side : 0 }
            expect(abs(Climb.wrap(back.states[299].angle)) > 2, "2.5 seconds of tilt reaches the far side")
            expect(back.states.contains { near($0.speed, 0.1, 1e-4) }, "overhang slows the climb")
            expect(abs(Climb.wrap(back.climb.angle)) < 0.4, "letting go returns to the front")
            expect(back.states[back.states.count - 2].speed == 1.5, "front restores climb speed")
        }

        // Bad input is contained.
        let capped = run(open) { _, _ in 1 }.climb
        expect(run(open) { _, _ in 50 }.climb == capped, "steer is clamped")
        expect(run(open) { _, _ in .infinity }.climb == straight.climb, "infinite steer is neutral")
        expect(run(open) { _, _ in .nan }.climb == straight.climb, "NaN steer is neutral")
    }

    static func gait() {
        let log = run(Climb(limbs: [])) { tick, _ in tick % 300 < 150 ? 1 : -1 }
        let paws = log.contacts.filter { $0 == .left || $0 == .right }
        expect(paws.first == .left, "left paw lands first")
        expect(zip(paws, paws.dropFirst()).allSatisfy { $0 != $1 }, "paws alternate")
        expect(paws.count == Int(log.climb.stride * 2), "one left/right pair per cycle")
        expect(zip(log.states, log.states.dropFirst()).allSatisfy { $0.stride < $1.stride }, "stride only increases")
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
        for limb in Course.limbs {
            if let state = log.states.first(where: { $0.height >= limb.height }) {
                let miss = abs(Climb.wrap(state.angle - limb.angle)) - limb.halfWidth - Climb.Tuning.bodyHalfWidth
                print("winning trace: \(limb.height) m at angle \(state.angle), clearance \(miss) rad")
            }
        }
        print("winning trace: \(log.climb.phase) at \(log.climb.height) m, \(log.climb.elapsed) s, passed \(log.climb.passed)")
    }

    static func replay() {
        let steer: (Int, Climb) -> Float = { tick, _ in traceSteer(tick) + sin(Float(tick) * 0.37) * 0.05 }
        let first = run(steer: steer)
        let second = run(steer: steer)
        expect(first.states == second.states && first.contacts == second.contacts, "replay is identical at every step")
    }

    static func limbContacts() {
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

    static func seam() {
        // Approach a limb that straddles ±π from both sides of the seam.
        let limb = Limb(height: 9, angle: 3.1, halfWidth: 0.4, radius: 0.15)
        for target: Float in [3.0, -3.0, 3.3, -3.3] {
            let log = run(Climb(limbs: [limb]), steer: toward(target))
            expect(log.climb.phase == .impact, "limb over the seam is solid from \(target)")
        }
        let clear = run(Climb(limbs: [limb]), steer: toward(-2.5))
        expect(clear.climb.phase == .summit, "beside the seam limb is free")

        // The real course after a whole turn: the angle is near ±2π, not 0.
        for turn: Float in [2 * .pi, -2 * .pi] {
            let log = run { tick, climb in
                climb.height < 7 ? toward(turn / 2)(tick, climb) : toward(turn)(tick, climb)
            }
            expect(log.climb.phase == .impact, "whole turn does not escape the limbs")
            expect(abs(log.climb.angle) > 4, "impact happens on the next turn")
        }
    }

    /// Going round the back is allowed but must not be a dependable way past the limbs.
    static func bypass() {
        var held: [Float] = []
        var streak = 0, widest = 0
        for i in -200...200 {
            let steer = Float(i) / 200
            if run(steer: { _, _ in steer }).climb.phase == .summit {
                held.append(steer)
                streak += 1
                widest = max(widest, streak)
            } else {
                streak = 0
            }
        }
        print("held tilt summits: \(held.count)/401 \(held)")
        // Four fixed limbs cannot block every spiral. Keep the survivors rare and too
        // narrow to hold by hand, and keep them away from the tilt stops.
        expect(held.count <= 12, "held tilts rarely reach the summit")
        expect(widest <= 6, "no comfortable range of held tilt wins")
        expect(!held.contains(1) && !held.contains(-1), "full tilt does not spiral past the course")

        var pulses: [String] = []
        var total = 0
        for side: Float in [-1, 1] {
            for start in stride(from: 0, through: 240, by: 40) {
                for length in 1...400 {
                    total += 1
                    let log = run { tick, _ in tick >= start && tick < start + length ? side : 0 }
                    if log.climb.phase == .summit { pulses.append("\(side)@\(start)+\(length)") }
                }
            }
        }
        print("single turn summits: \(pulses.count)/\(total) \(pulses.prefix(12))")
        expect(pulses.isEmpty, "no single turn then neutral reaches the summit")

        // Actively balancing on the far side stays possible; it has to cost far more time.
        let slalom = run { tick, _ in traceSteer(tick) }.climb.elapsed
        for target: Float in [1.15, 1.2, 1.25, 1.3, 1.5, .pi, -1.2, -1.25, -1.3, -1.35, -1.5] {
            let lurk = run(steer: toward(target)).climb
            print("balancing at \(target): \(lurk.phase) after \(lurk.elapsed) s")
            expect(lurk.phase != .summit || lurk.elapsed > slalom * 4, "far side is no shortcut at \(target)")
        }
    }
}
