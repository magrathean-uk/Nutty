import Foundation

/// Standalone checks of when and where the body meets a limb:
///   swiftc -O -swift-version 6 Sources/World.swift Sources/Climb.swift Tests/ContactChecks.swift -o <out> && <out>
///
/// The references are independent of the solver: closed-form contact points, and a plain
/// point-by-point overlap test, run densely as the truth and at 4 samples as the old rule.
@main @MainActor
struct ContactChecks {
    typealias T = Climb.Tuning
    static var checks = 0
    static var failures = 0

    static func expect(_ condition: Bool, _ message: String, line: Int = #line) {
        checks += 1
        if !condition {
            failures += 1
            print("FAIL line \(line): \(message)")
        }
    }

    static func main() {
        oldFalseImpact()
        dense()
        sideways()
        slidingAway()
        strictLimits()
        print("\(checks - failures)/\(checks) checks passed")
        exit(failures == 0 ? 0 : 1)
    }

    // MARK: - Paths

    static func touched(_ contacts: [Contact]) -> Contact? {
        contacts.first { $0 == .scrape || $0 == .collision }
    }

    /// States from the start onwards, ending with the first touch or after `ticks` steps.
    static func climb(_ limbs: [Limb], ticks: Int, steer: (Int) -> Float) -> (states: [Climb], touch: Contact?) {
        var climb = Climb(limbs: limbs)
        climb.start()
        var states = [climb]
        for tick in 0..<ticks where climb.phase == .climbing {
            let touch = touched(climb.step(steer: steer(tick)))
            states.append(climb)
            if touch != nil { return (states, touch) }
        }
        return (states, nil)
    }

    /// One tick of an unobstructed climb: a straight line from `a` to `b`.
    struct Move {
        let a: Climb, b: Climb
        var rise: Double { Double(b.height) - Double(a.height) }
        var swing: Double { Double(b.angle) - Double(a.angle) }

        /// Overlap across the whole limb at `t`, or nil when the two are apart.
        func depth(_ limb: Limb, _ t: Double) -> Double? {
            let gap = max(0, abs(Double(a.height) + rise * t - Double(limb.height)) - Double(T.bodyHalfLength))
            let level = gap / Double(limb.radius)
            let off = remainder(Double(a.angle) + swing * t - Double(limb.angle), 2 * .pi)
            let across = abs(off) - Double(T.bodyHalfWidth), half = Double(limb.halfWidth)
            guard level < 1, across < half * (1 - level * level).squareRoot() else { return nil }
            return half - across
        }

        /// Walks this move in `samples` equal steps, as the old sweep did, keeping its velocity.
        func sampled(_ limb: Limb, _ samples: Int, stopAtFirst: Bool) -> (time: Double, contact: Contact)? {
            var first: (Double, Contact)?
            for k in 1...samples {
                let t = Double(k) / Double(samples)
                guard let depth = depth(limb, t) else { continue }
                if depth > Double(T.scrapeDepth) { return (t, .collision) }
                if first == nil { first = (t, .scrape) }
                if stopAtFirst { return first }
            }
            return first
        }
    }

    /// A limb whose rounded underside meets the body's upper corner exactly `part` of the way
    /// through `move`, overlapping by `depth` across, on the given side of the body.
    static func limb(meeting move: Move, at part: Double, depth: Double, side: Double,
                     halfWidth: Float = 0.5, radius: Float = 0.15) -> Limb {
        let across = Double(halfWidth) - depth
        let gap = Double(radius) * (1 - pow(max(across, 0) / Double(halfWidth), 2)).squareRoot()
        return Limb(height: Float(Double(move.a.height) + move.rise * part + Double(T.bodyHalfLength) + gap),
                    angle: Float(Double(move.a.angle) + move.swing * part + side * (across + Double(T.bodyHalfWidth))),
                    halfWidth: halfWidth, radius: radius)
    }

    // MARK: - Checks

    /// A fair graze while turning in. The old sweep went on sliding after the scrape and
    /// crossed the fatal depth inside the same tick.
    static func oldFalseImpact() {
        for side: Float in [1, -1] {
            let steer: (Int) -> Float = { $0 < 200 ? 0 : side }
            let free = climb([], ticks: 240, steer: steer).states
            let move = Move(a: free[239], b: free[240])
            let part = 0.1
            let limb = limb(meeting: move, at: part, depth: 0.093, side: Double(side))
            expect(move.sampled(limb, 4, stopAtFirst: false)?.contact == .collision, "the old sweep ends this run")

            let run = climb([limb], ticks: 240, steer: steer)
            let end = run.states.last!
            expect(run.touch == .scrape && end.phase == .climbing && run.states.count == 241, "a fair graze only scrapes")
            expect(end.angularVelocity == 0, "the slide into the limb stops")
            expect(end.speed == move.b.speed * T.scrapeSpeedKept, "a scrape keeps 45% of the speed")
            expect(abs(Double(end.angle) - Double(move.a.angle) - move.swing * part) < 2e-6, "the angle is held from the contact")
            let rise = move.rise * (part + (1 - part) * Double(T.scrapeSpeedKept))
            expect(abs(Double(end.height) - Double(move.a.height) - rise) < 2e-6, "the rest of the tick is slowed")
            expect(end.contactSide * side > 0.8, "a graze is heard on its own side")

            var after = end
            var next = after.step(steer: 0)
            expect(touched(next) == nil && after.speed > end.speed, "speed recovers from the next tick")
            while after.phase == .climbing { next += after.step(steer: 0) }
            expect(after.phase == .summit && touched(next) == nil, "letting go survives, with one scrape")
        }
    }

    /// Random turning climbs into random limbs, against the dense walk from the first tick.
    static func dense() {
        var state: UInt64 = 0x9E3779B97F4A7C15
        func random(_ low: Double, _ high: Double) -> Double {
            state ^= state << 13; state ^= state >> 7; state ^= state << 17
            return low + (high - low) * Double(state >> 11) / Double(1 << 53)
        }
        let samples = 2048
        var tried = 0, scrapes = 0, falseImpacts = 0, missed = 0, worst = 0.0
        while tried < 3000 {
            let tilt = Float(random(-1, 1)), begin = Int(random(0, 200)), length = Int(random(5, 300))
            let steer: (Int) -> Float = { $0 >= begin && $0 < begin + length ? tilt : 0 }
            let tick = Int(random(150, 420))
            let free = climb([], ticks: tick + 60, steer: steer).states
            let depth = random(0, 1) < 0.6 ? random(0.002, 0.12) : random(0.12, 0.5)
            let made = limb(meeting: Move(a: free[tick], b: free[tick + 1]), at: random(0, 1), depth: depth,
                            side: random(0, 1) < 0.5 ? -1 : 1,
                            halfWidth: Float(random(0.5, 0.7)), radius: Float(random(0.13, 0.17)))
            // The same place, written as an angle within one turn, so some limbs cross the seam.
            let limb = Limb(height: made.height, angle: Climb.wrap(made.angle), halfWidth: made.halfWidth, radius: made.radius)

            var truth: (tick: Int, time: Double, contact: Contact)?
            for k in 0..<(free.count - 1) where abs(free[k].height - limb.height) < 0.32 {
                if let hit = Move(a: free[k], b: free[k + 1]).sampled(limb, samples, stopAtFirst: true) {
                    truth = (k, hit.time, hit.contact)
                    break
                }
            }
            // Leave out what sampling cannot settle: no touch seen, or a depth at the fatal limit.
            guard let truth else { continue }
            let move = Move(a: free[truth.tick], b: free[truth.tick + 1])
            guard abs(move.depth(limb, truth.time)! - Double(T.scrapeDepth)) > 1e-4 else { continue }
            tried += 1

            let run = climb([limb], ticks: free.count - 1, steer: steer), end = run.states.last!
            expect(run.touch == truth.contact && run.states.count == truth.tick + 2,
                   "\(String(describing: run.touch)) for \(truth), \(limb)")
            guard run.touch == truth.contact, run.states.count == truth.tick + 2 else { continue }

            let gone = (Double(end.height) - Double(move.a.height)) / move.rise
            let kept = Double(T.scrapeSpeedKept)
            let time = truth.contact == .collision ? gone : (gone - kept) / (1 - kept)
            worst = max(worst, abs(time - truth.time))
            let bearing = remainder(Double(limb.angle) - Double(move.a.angle) - move.swing * truth.time, 2 * .pi)
            expect(abs(end.contactSide) <= 1 && (abs(bearing) < 1e-4 || Double(end.contactSide) * bearing > 0),
                   "contact side follows the limb")

            if truth.contact == .scrape {
                scrapes += 1
                let old = move.sampled(limb, 4, stopAtFirst: false)?.contact
                if old == .collision { falseImpacts += 1 }
                if old == nil { missed += 1 }
            }
        }
        print("dense: \(tried) touches, \(scrapes) scrapes, worst time difference \(worst) of a tick")
        print("old sweep on those scrapes: \(falseImpacts) false impacts, \(missed) not seen in their tick")
        // One sample, plus the rounding of a Float height against a tick's rise.
        expect(worst < 1 / Double(samples) + 2e-4, "contact time matches the dense walk")
        expect(scrapes > 500 && tried - scrapes > 500, "both kinds of touch are covered")
        expect(falseImpacts > 0, "the old false impact occurs in ordinary turns")
    }

    /// Turning into the side of a limb from beside it: a scrape at the edge, then a fatal hit
    /// exactly `scrapeDepth` further in. Here both angles are known in closed form.
    static func sideways() {
        var seams = 0
        for turn in [0, 150, 275, 480] {
            for way: Float in [1, -1] {
                for side: Float in [1, -1] {
                    let settle: (Int) -> Float = { $0 < turn ? way : 0 }
                    let rest = climb([], ticks: turn + 120, steer: settle).states.last!
                    let edge = Double(T.bodyHalfWidth) + 0.5
                    let limb = Limb(height: rest.height + 1, angle: Climb.wrap(rest.angle + side * Float(edge + 0.02)),
                                    halfWidth: 0.5, radius: 0.15)
                    if abs(limb.angle) + 0.5 > .pi { seams += 1 }
                    var body = Climb(limbs: [limb])
                    body.start()
                    var tick = 0, scrape: Climb?
                    while body.phase == .climbing && tick < 2000 {
                        let turning = body.height > limb.height - 0.18
                        let touch = touched(body.step(steer: tick < turn ? way : turning ? side : 0))
                        if touch == .scrape {
                            expect(scrape == nil, "one scrape per limb")
                            scrape = body
                        }
                        tick += 1
                    }
                    func off(_ climb: Climb) -> Double {
                        abs(remainder(Double(climb.angle) - Double(limb.angle), 2 * .pi))
                    }
                    guard let scrape else { expect(false, "the side scrapes first"); continue }
                    expect(abs(scrape.height - limb.height) < T.bodyHalfLength, "met beside the limb")
                    expect(abs(off(scrape) - edge) < 2e-6, "scrape is at the edge, \(off(scrape) - edge)")
                    expect(body.phase == .impact, "pushing on is fatal")
                    expect(abs(off(body) - (edge - Double(T.scrapeDepth))) < 2e-6, "fatal at the limit")
                    expect(scrape.contactSide * side > 0.99 && body.contactSide * side > 0.8, "heard on the limb's side")
                    expect(abs(body.angle - rest.angle) < 0.2, "the angle stays continuous")
                }
            }
        }
        expect(seams >= 2, "some of these limbs cross the seam")

        // A wide limb over the seam, met after a turn by each way round.
        for way: Float in [1, -1] {
            let wide = Limb(height: 9, angle: 3.1, halfWidth: 1.4, radius: 0.15)
            let run = climb([wide], ticks: 2000) { $0 < 240 ? way : 0 }
            let end = run.states.last!
            let bearing = Climb.wrap(wide.angle - end.angle)
            expect(run.touch == .collision && abs(end.angle) > 2, "a wide limb is solid across the seam")
            expect(abs(end.contactSide - bearing / (1.4 + T.bodyHalfWidth)) < 1e-5, "its bearing crosses the seam too")
        }
    }

    /// Clipping a corner while already sliding away costs speed, never the slide.
    static func slidingAway() {
        for side: Float in [1, -1] {
            let steer: (Int) -> Float = { $0 < 200 ? 0 : -side * 0.4 }
            let free = climb([], ticks: 240, steer: steer).states
            let move = Move(a: free[239], b: free[240])
            let run = climb([limb(meeting: move, at: 0.5, depth: 0.05, side: Double(side))], ticks: 240, steer: steer)
            let end = run.states.last!
            expect(run.touch == .scrape && run.states.count == 241, "the corner is clipped")
            expect(end.angularVelocity == move.b.angularVelocity && end.angularVelocity != 0, "the slide away is kept")
            expect(abs(end.angle - move.b.angle) < 1e-6, "and fills the tick")
            expect(end.contactSide * side > 0, "on the limb's side")
        }
    }

    /// Straight up, one Float either side of touching and of the fatal width.
    static func strictLimits() {
        func meet(_ angle: Float) -> Climb {
            let run = climb([Limb(height: 6, angle: angle, halfWidth: 0.5, radius: 0.15)], ticks: 2000) { _ in 0 }
            touch = run.touch
            return run.states.last!
        }
        var touch: Contact?
        func firstFloat(from limit: Double) -> Float {
            let near = Float(limit)
            return Double(near) < limit ? near.nextUp : near
        }
        let edge = 0.5 + Double(T.bodyHalfWidth)
        let tangent = firstFloat(from: edge), limit = firstFloat(from: edge - Double(T.scrapeDepth))
        for side: Float in [1, -1] {
            let clear = meet(side * tangent)
            expect(touch == nil && clear.phase == .summit && clear.contactSide == 0, "a tangent is clear")
            _ = meet(side * tangent.nextDown)
            expect(touch == .scrape, "the least overlap scrapes")
            _ = meet(side * limit)
            expect(touch == .scrape, "exactly the scrape depth is survivable")
            _ = meet(side * limit.nextDown)
            expect(touch == .collision, "anything deeper is fatal")
        }
        let square = meet(0)
        expect(touch == .collision && square.contactSide == 0, "a square hit is centred")
        expect(abs(square.height - (6 - 0.15 - T.bodyHalfLength)) < 2e-6, "and stops at the underside")
        var again = square
        again.start()
        expect(again.contactSide == 0 && again.phase == .climbing, "a new climb starts centred")
    }
}
