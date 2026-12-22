import Foundation

// A finite, conservative recoverability search. Each candidate is executed
// again with unmodified physics, including both gates and every side bough.
// We rotate the course, never teleport the player or change the turn model.
#if !CHECK_CULLING
@main
#endif
struct LineChecks {
    static let dt = Climb.Tuning.dt
    static let lag = 12                        // 100 ms stress budget, in addition to filtering
    static let slew: Float = 150               // degrees per second, one full reversal in 200 ms
    static let margin: Float = 0.035           // 10.5 mm beyond the expanded branch bounds
    static let turn: Float = .pi * 2
    static let tickHz: Float = 120
    static let capacity = 420
    static let bands = Course.limbs.map { middle in
        (Course.limbs + Course.sideLimbs).filter { $0.height == middle.height }.sorted { $0.angle < $1.angle }
    }
    struct Gap {
        let lo, hi: Float
        var centre: Float { (lo+hi)/2 }
        func contains(_ angle: Float, inset: Float = 0) -> Bool {
            abs(Climb.wrap(angle-centre)) < (hi-lo)/2-inset
        }
    }
    static func gaps(_ limbs: [Limb]) -> [Gap] {
        limbs.indices.map { i in
            let a = limbs[i], b = limbs[(i+1) % limbs.count]
            return Gap(lo:a.angle+a.halfWidth+Climb.Tuning.bodyHalfWidth,
                       hi:b.angle-b.halfWidth-Climb.Tuning.bodyHalfWidth+(i+1==limbs.count ? turn : 0))
        }
    }
    static func shift(_ obstacles: [Limb], by angle: Float) -> [Limb] {
        obstacles.map {Limb(height:$0.height, angle:Climb.wrap($0.angle + angle), halfWidth:$0.halfWidth, radius:$0.radius)}
    }
    struct Trial {
        var run: Climb
        let courseRotation: Float
        var entry: Float { Climb.wrap(run.angle-courseRotation) }
    }
    struct Section {
        let release, centre, enter, exit: Int
        let from, towards: [Limb]
        init(_ i: Int) {
            let previous = i == 0 ? [] : bands[i-1], next = bands[i]
            let ext = next.map(\.radius).max()! + Climb.Tuning.bodyHalfLength
            let last = (previous.first?.height ?? 0)+(previous.map(\.radius).max() ?? 0)+Climb.Tuning.bodyHalfLength
            var run = Climb(limbs:[])
            run.start()
            var ticks = 0
            func advance(to height: Float) -> Int {
                while run.height <= height {
                    _ = run.step(steer:0)
                    ticks += 1
                    precondition(run.phase == .climbing)
                }
                return ticks
            }
            let start = i == 0 ? 0 : advance(to:last)
            release = start
            enter = advance(to:next[0].height-ext)-1-start
            centre = advance(to:next[0].height)-start
            exit = advance(to:next[0].height+ext)-start
            precondition(enter > lag && exit < capacity)
            from = previous
            towards = next
        }

        /// Keep samples that can clear the preceding gate at the specified
        /// constant turn rate. They need not be reachable from the base
        /// through every earlier gate. The two-gate problem stands alone.
        func start(_ theta: Float, at speed: Float) -> Trial? {
            var ruler = Climb(limbs:[])
            ruler.start()
            for _ in 0..<release { _ = ruler.step(steer:speed) }
            let rotation = Climb.wrap(ruler.angle - theta)
            var run = Climb(limbs:[],sideLimbs:shift(from+towards,by:rotation))
            run.start()
            for _ in 0..<release {
                let events = run.step(steer:speed)
                if events.contains(.scrape) || run.phase != .climbing {return nil}
            }
            let result = Trial(run:run,courseRotation:rotation)
            precondition(abs(Climb.wrap(result.entry-theta)) < 0.00001)
            precondition(abs(run.angularVelocity-speed*Climb.Tuning.turnSpeed)<0.00001)
            return result
        }
    }

    /// A bounded physical tilt, held for a whole number of ticks, then
    /// returned to neutral. Use the same filter and grip as the game.
    struct Pulse {
        var demand: [Float] = []
        var angle: [Float] = [0]
        var settled = 0
        init(_ incoming: Float, _ direction: Float, _ duration: Int) {
            var sensor = Tilt()
            var run = Climb(limbs:[])
            run.start()
            for i in 0...60 { _ = sensor.read(x:0,y:-1,at:Double(i)/120,idle:true) }
            precondition(sensor.calibrate())
            var hand: Float = incoming == 0 ? 0 : (incoming < 0 ? -2 : 2)+incoming*13
            func read(_ n: Int) -> Float {
                let r = Double(hand)*Double.pi/180
                return sensor.read(x:sin(r),y:-cos(r),at:Double(n)/120,idle:false)
            }
            for i in 61...180 { _ = read(i); _ = run.step(steer:incoming) }
            let initial = run.angle
            for i in 0..<capacity {
                let target: Float = i < duration ? direction*15 : 0
                hand += min(slew*dt,max(-slew*dt,target-hand))
                let value = read(181+i)
                demand.append(value)
                _ = run.step(steer:value)
                angle.append(run.angle-initial)
                if abs(run.angularVelocity) > 0.0001 || abs(value) > 0.0001 {settled = i+2}
            }
        }
    }
    struct Answer {
        let wait, pulse: Int
        let finish: Float
    }

    /// Search backwards to the tick. Keep a shoulder margin for the entire
    /// bounding slab, including both ends of each swept step. Stop turning
    /// by the far edge. The candidate set deliberately excludes scrapes.
    static func search(_ s: Section, _ trial: Trial, _ speed: Float, _ pulses: [Pulse]) -> [Answer?] {
        let exits = gaps(s.towards)
        var result = [Answer?](repeating:nil,count:exits.count)
        var missing = exits.count
        for wait in stride(from:s.enter-lag,through:0,by:-1) {
            let action = wait+lag, before = s.enter-action, after = s.exit-action
            let origin = trial.entry + speed*Climb.Tuning.turnSpeed*dt*Float(action)
            for p in 0..<min(2*(after+1),pulses.count) {
                let pulse = pulses[p]
                if pulse.settled > after {continue}
                let finish = Climb.wrap(origin+pulse.angle[after])
                guard let k = exits.firstIndex(where: { $0.contains(finish,inset:margin) }),
                      result[k] == nil else {continue}
                let gap = exits[k]
                let off = Climb.wrap(origin - gap.centre + pulse.angle[after]) - pulse.angle[after]
                let width = (gap.hi-gap.lo)/2-margin
                var safe = true
                for tick in before...after where abs(off + pulse.angle[tick]) > width {
                    safe = false
                    break
                }
                if !safe {continue}
                var run = trial.run
                for tick in 0..<s.exit {
                    let demand = tick < action ? speed : pulse.demand[tick-action]
                    let events = run.step(steer:demand)
                    precondition(!events.contains(.scrape) && run.phase == .climbing, "Replay disagrees with clearance search")
                }
                let actual = Climb.wrap(run.angle-trial.courseRotation)
                precondition(abs(Climb.wrap(actual-finish)) < 0.0003 && gap.contains(actual,inset:margin-0.0003))
                precondition(abs(run.angularVelocity)<0.0002)
                result[k] = Answer(wait:wait,pulse:p,finish:actual)
                missing -= 1
                if missing == 0 {return result}
            }
        }
        return result
    }

    static func main() throws {
        let sections = bands.indices.map(Section.init)
        var csv = "gate,entry_degrees,incoming_deg_s,exit_index,exit_centre_deg,latest_hand_tick,hand_s,pulse_deg,pulse_ticks,end_deg\n"
        var accepted = [Int](repeating:0,count:bands.count)
        var failed = accepted, short = accepted, valid = accepted, total = accepted
        var worst = [Int](repeating:capacity,count:bands.count)
        var failures: [String] = []
        func deg(_ r: Float) -> String {String(format:"%.4f",Climb.wrap(r)*180/Float.pi)}
        for velocity: Float in [0,-1,-0.5,0.5,1] {
            var pulses: [Pulse] = []
            for count in 0..<capacity {
                pulses.append(Pulse(velocity,-1,count))
                pulses.append(Pulse(velocity, 1,count))
            }
            for (i,section) in sections.enumerated() where i>0 || velocity==0 {
                let exits = gaps(section.towards)
                var samples: [Float] = [0]
                if i>0 {
                    samples = stride(from:-180,to:180,by:5).map { Float($0)*Float.pi/180 }
                    for g in gaps(section.from) {
                        samples += [g.lo+0.002,g.hi-0.002,g.centre].map(Climb.wrap)
                    }
                }
                for theta in samples {
                    total[i] += 1
                    guard let trial = section.start(theta,at:velocity) else {continue}
                    accepted[i] += 1
                    let answers = search(section,trial,velocity,pulses)
                    for (k,answer) in answers.enumerated() {
                        csv += "\(i+1),\(deg(theta)),\(deg(velocity*Climb.Tuning.turnSpeed)),\(k+1),\(deg(exits[k].centre)),"
                        if let answer {
                            valid[i] += 1
                            csv += "\(answer.wait),\(Float(answer.wait)/120),\(answer.pulse%2==0 ? -15 : 15),\(answer.pulse/2),\(deg(answer.finish))\n"
                        } else {csv += ",,,,\n"}
                    }
                    if let best = answers.compactMap({$0?.wait}).max() {
                        if best < 132 {short[i] += 1}
                        worst[i] = min(best,worst[i])
                    } else {
                        failures.append("gate \(i+1), \(deg(theta)) degrees, rate \(deg(velocity*Climb.Tuning.turnSpeed))")
                        failed[i] += 1
                    }
                }
            }
        }
        for i in sections.indices {
            print("Gate \(i+1) accepted \(accepted[i])/\(total[i]), verified exits \(valid[i])/\(accepted[i]*3), no exit \(failed[i]), best under 1.1 s \(short[i]), worst latest \(worst[i]) ticks")
        }
        print("Bounded steering sample. Filtered 150 deg/s, 12 extra ticks of lag, clear by at least 10.5 mm.")
        for line in failures.prefix(8) {print(line)}
        if CommandLine.arguments.count == 2 {
            try csv.write(toFile:CommandLine.arguments[1],atomically:true,encoding:.utf8)
        }
        precondition(accepted.min()! > 0 && failures.isEmpty)
        precondition(short.allSatisfy { $0 == 0 }, "Less than 1.1 s of decision time after a clean release")
        precondition(zip(valid,accepted).allSatisfy { $0 == $1*3 }, "One of three openings became unreachable")
    }
}
