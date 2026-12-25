import Foundation

@main
struct TiltChecks {
    static func sample(_ degrees: Double, _ time: Double, _ idle: Bool, _ tilt: inout Tilt) -> Float {
        let a = degrees * .pi / 180
        return tilt.read(x:sin(a),y:-cos(a),at:time,idle:idle)
    }
    static func stream() -> MotionSteering {
        var input = MotionSteering()
        for i in 0...50 {
            let t = Double(i)*0.01
            input.receive(x:0,y:-1,measured:t,received:t+0.003)
        }
        input.begin(at:0.505)
        precondition(input.active)
        return input
    }

    static func delivery() {
        var input = stream()
        // Two callbacks, both delivered before the next draw, must not
        // retroactively steer the earlier ticks of the same frame.
        input.receive(x:0.35,y:-0.93,measured:0.51,received:0.526)
        input.receive(x:-0.35,y:-0.93,measured:0.52,received:0.531)
        precondition(input.reading(at:0.525)?.demand == 0)
        precondition(input.reading(at:0.526)!.demand > 0)
        precondition(input.reading(at:0.535)!.demand < 0)
        precondition(input.reading(at:.nan) == nil)
        // A reading that comes in late steers from then on, never the steps before it.
        input = stream()
        input.receive(x:0.35,y:-0.93,measured:0.595,received:0.780)
        precondition(input.reading(at:0.779)?.demand == 0 && input.reading(at:0.781)!.demand > 0)
        var reference: [Float] = []
        for hz in [30,60,90,100,120] {
            input = stream()
            var demands: [Float] = []
            var sample = 1, tick = 1
            for frame in 1...hz {
                let now = 0.505+Double(frame)/Double(hz)
                while true {
                    let measured = 0.5+Double(sample)*0.010
                    let arrival = measured + 0.0013 + 0.001*Double(sample%4)
                    if arrival > now {break}
                    let amount = 0.27*sin(12*measured)
                    input.receive(x:sin(amount),y:-cos(amount),measured:measured,received:arrival)
                    sample += 1
                }
                precondition(!input.silent(at:now))
                while tick <= 120 && 0.505+Double(tick)/120 <= now {
                    let due = 0.505+Double(tick)/120
                    let reading = input.reading(at:due)!
                    precondition(reading.received <= due && reading.measured <= due)
                    demands.append(reading.demand)
                    tick += 1
                }
            }
            precondition(demands.count == 120 && demands.min()! < -0.95 && demands.max()! > 0.95)
            if reference.isEmpty {reference = demands}
            precondition(reference == demands)
        }
        print("Causal tilt and identical tick demands at 30 / 60 / 90 / 100 / 120 draws per second")
    }

    /// Whatever the sensor does, a climb goes on. The last lean holds for a moment, then the squirrel
    /// straightens out, and the first good reading steers again from the same neutral.
    static func neverStops() {
        func turned(_ input: inout MotionSteering, _ degrees: Double, _ from: Int, _ to: Int, late: Double = 0.002) {
            for i in from...to {
                let t = Double(i)*0.01, a = degrees*Double.pi/180
                input.receive(x:sin(a),y:-cos(a),measured:t,received:t+late)
            }
        }
        // The lean is full. Then nothing comes for 0.8 s.
        var input = stream()
        turned(&input,15,51,100)
        let full = input.reading(at:1.003)!.demand
        precondition(full > 0.99 && input.reading(at:1.25)!.demand == full)
        var last = full
        for i in 0..<30 {
            guard let reading = input.reading(at:1.255+Double(i)*0.00833) else {break}
            precondition(reading.demand <= last && reading.demand >= 0)
            last = reading.demand
        }
        precondition(last < 0.1 && input.reading(at:1.51) == nil && input.active)
        precondition(!input.silent(at:1.99) && input.silent(at:2.01))
        turned(&input,15,180,200)
        precondition(input.reading(at:2.003)!.demand > 0.99 && !input.silent(at:2.01))
        turned(&input,0,201,230)
        precondition(input.reading(at:2.303)!.demand == 0)

        // A second in which nothing was drawn or delivered: all of it comes at once.
        input = stream()
        for i in 51...150 {
            let a = (i < 100 ? 15.0 : -15)*Double.pi/180
            input.receive(x:sin(a),y:-cos(a),measured:Double(i)*0.01,received:1.503)
        }
        precondition(input.active && input.reading(at:1.504)!.demand < -0.99)

        // Readings that make no sense are left out.
        for (x,y,time,arrival) in [(Double.nan,-1.0,0.51,0.513),(0,.infinity,0.51,0.513),(0.5,-0.8,.nan,0.513),
                                   (0.5,-0.8,0.51,.nan),(0.5,-0.8,0.49,0.515),(0.5,-0.8,0.5,0.515),(0.5,-0.8,0.54,0.51)] {
            input = stream()
            input.receive(x:x,y:y,measured:time,received:arrival)
            precondition(input.active && input.reading(at:0.52)!.demand == 0)
            turned(&input,15,52,80)
            precondition(input.reading(at:0.803)!.demand > 0.99)
        }

        // Held up, lowered until it lies flat, and raised again, always leaning the same way about its
        // long side: the side never changes and nothing jumps.
        for side in [-1.0,1.0] {
            input = stream()
            var before: Float = 0, step: Float = 0
            for i in 51...900 {
                let t = Double(i)*0.01, raised = abs(1-(t-0.5)/4.25), lean = side*min(1,(t-0.5)*2)*5*Double.pi/180
                let up = max(0,sin(raised*Double.pi/2))
                input.receive(x:sin(lean),y:-up*cos(lean),measured:t,received:t+0.002)
                let demand = input.reading(at:t+0.003)!.demand
                precondition(Double(demand)*side >= 0 && (t < 1.2 || abs(demand) > 0.2))
                step = max(step,abs(demand-before))
                before = demand
            }
            precondition(step < 0.06,"a jump of \(step)")
        }

        // Started while it lies flat, at whatever slant: straight on there, a turn both ways, and the
        // usual steering once it is picked up.
        for slant in [-0.12,0,0.09] {
            input = MotionSteering()
            for i in 0...100 {input.receive(x:slant,y:-0.02,measured:Double(i)*0.01,received:Double(i)*0.01+0.002)}
            input.begin(at:1.003)
            func flat(_ x: Double, _ from: Int, _ to: Int) -> Float {
                for i in from...to {input.receive(x:slant+x,y:-0.02,measured:Double(i)*0.01,received:Double(i)*0.01+0.002)}
                return input.reading(at:Double(to)*0.01+0.003)!.demand
            }
            precondition(flat(0,101,130) == 0)
            precondition(flat(0.14,131,160) > 0.99 && flat(-0.14,161,190) < -0.99 && flat(0,191,220) == 0)
            turned(&input,0,221,260)
            precondition(input.reading(at:2.603)!.demand == 0)
            turned(&input,15,261,300)
            precondition(input.reading(at:3.003)!.demand > 0.99)
        }

        // Leaning to one side was neutral in the last run. Started flat after that, tipping the phone
        // forward or back still steers nothing, and to the side it steers.
        input = MotionSteering()
        turned(&input,20,0,100)
        input.begin(at:1.003)
        turned(&input,20,101,120)
        input.stop()
        for i in 121...220 {input.receive(x:0,y:-0.02,measured:Double(i)*0.01,received:Double(i)*0.01+0.002)}
        input.begin(at:2.203)
        for i in 221...420 {
            let tip = 0.26*sin(Double(i-220)*0.05)
            input.receive(x:0,y:tip,measured:Double(i)*0.01,received:Double(i)*0.01+0.002)
            precondition(input.reading(at:Double(i)*0.01+0.003)!.demand == 0)
        }
        for i in 421...450 {input.receive(x:0.14,y:0,measured:Double(i)*0.01,received:Double(i)*0.01+0.002)}
        precondition(input.reading(at:4.503)!.demand > 0.99)
        // Held up with the same lean and then tipped flat about the player's own axis: straight on.
        input = MotionSteering()
        turned(&input,20,0,100)
        input.begin(at:1.003)
        for i in 101...300 {
            let a = 20*Double.pi/180, along = max(0,1-Double(i-100)*0.006)
            input.receive(x:along*sin(a),y:-along*cos(a),measured:Double(i)*0.01,received:Double(i)*0.01+0.002)
            precondition(input.reading(at:Double(i)*0.01+0.003)!.demand == 0)
        }

        // A retry in the middle of a turn, before the sensor has spoken again: the turn goes on.
        input = MotionSteering()
        turned(&input,0,0,100)
        input.begin(at:1.003)
        turned(&input,14,101,150)
        precondition(input.reading(at:1.503)!.demand > 0.9)
        input.stop()
        input.begin(at:1.504)
        turned(&input,14,151,190)
        precondition(input.reading(at:1.903)!.demand > 0.9)

        // A busy phone hands over its readings in clumps, with a fifth of a second between them. Resting in
        // another grip, not far from the last one, is still a new neutral for a retry.
        input = MotionSteering()
        turned(&input,3,0,100)
        input.begin(at:1.003)
        turned(&input,3,101,120)
        input.stop()
        for clump in 0..<8 {
            let from = 121+clump*22
            turned(&input,-6.2,from,from+3)
        }
        input.begin(at:2.79)
        turned(&input,-6.2,280,310)
        precondition(input.reading(at:3.103)!.demand == 0)

        // A start before the sensor has said a word. The hold of its first moments is neutral.
        input = MotionSteering()
        input.begin(at:0)
        precondition(input.active && input.reading(at:0.1) == nil && !input.silent(at:0.9) && input.silent(at:1.1))
        turned(&input,23,120,155)
        precondition(input.reading(at:1.553)!.demand == 0 && !input.silent(at:1.553))
        turned(&input,38,156,190)
        precondition(input.reading(at:1.903)!.demand > 0.99)
        print("Gaps, late bursts, broken readings, a flat phone and a sleeping sensor: none stops a climb")
    }

    /// A start never waits. Whatever the hand did in the second before the press, the phone is
    /// neutral where it was held for most of that time, and going back there steers nothing.
    static func restlessStart() {
        var trials = 0
        var worst = 0.0
        for hz in [30,60,100,120] {
            let rate = Double(hz)
            for origin in [-179.9,-5.5,0,8.0,179.5] {
                for style in 0..<12 {
                    for sign in [-1.0,1.0] {
                        var input = MotionSteering()
                        for i in 0...hz {
                            let t = Double(i)/rate
                            let disturbance: Double
                            switch style {
                            case 0: disturbance = 0
                            case 1: disturbance = 0.92*cos(t*21)
                            case 2: disturbance = i==hz ? 30 : 0                     // one wild reading
                            case 3: disturbance = max(0,t-0.70)*60                   // a lean begun just before
                            case 4: disturbance = i%2==0 ? 0.78 : -1.03
                            case 5: disturbance = (0.60...0.85).contains(t) ? 7*sin((t-0.60)*25) : 0   // the thumb
                            case 6: disturbance = t < 0.35 ? 14*(1-t/0.35) : 0       // still coming up
                            case 7: disturbance = i%2==0 ? 3 : -3                    // never in the middle
                            case 8: disturbance = Int(t*8)%2==0 ? 3 : -3             // nor here, only slower
                            case 9: disturbance = (0.45...0.79).contains(t) ? 20 : 0 // a short lean and back
                            case 10: disturbance = (0.45...0.79).contains(t) ? 5 : 0 // and a slight one
                            default: disturbance = max(-5,min(5,(t-0.445)*40))       // rocked slowly from side to side
                            }
                            let a = (origin+sign*disturbance)*Double.pi/180
                            input.receive(x:sin(a),y:-cos(a),measured:t,received:t+0.002)
                        }
                        input.begin(at:1.003)
                        trials += 1
                        // Back where it was held, with half a degree of tremor. The filter has died
                        // down after a fifth of a second.
                        for i in 1...(2*hz) {
                            let t = 1.0+Double(i)/rate
                            let a = (origin+sin(Double(i)*0.21)*0.5)*Double.pi/180
                            input.receive(x:sin(a),y:-cos(a),measured:t,received:t+0.002)
                            let demand = input.reading(at:t+0.003)!.demand
                            if t > 1.25 {worst = max(worst,Double(abs(demand)))}
                        }
                    }
                }
            }
        }
        precondition(trials==480 && worst==0)

        // With time before the climb it goes on looking, and steers nothing until then. The first
        // reading is enough to begin.
        for origin in [-170.0,-12,0,31] {
            for sign in [-1.0,1.0] {
                var input = MotionSteering()
                let first = (origin+sign*40)*Double.pi/180
                input.receive(x:sin(first),y:-cos(first),measured:0,received:0.002)
                input.begin(at:0.005,settling:1.2)
                for i in 1...300 {
                    let t = Double(i)*0.01
                    // The hand arrives after a third of a second, and leans in the last tenth.
                    let away = t < 0.33 ? 40*(1-t/0.33) : (1.10...1.20).contains(t) ? -9 : 0
                    let turn = t > 2 ? 15.0 : 0
                    let a = (origin+sign*(away+turn))*Double.pi/180
                    input.receive(x:sin(a),y:-cos(a),measured:t,received:t+0.002)
                    let demand = input.reading(at:t+0.003)!.demand
                    if t < 1.2 || (1.4...2).contains(t) {precondition(demand == 0)}
                    if t > 2.3 {precondition(Double(demand)*sign > 0.99)}
                }
            }
        }

        // Any readings at all, from one to a second's worth, give a neutral among them, so that the
        // steering can never jam. The first trials are two readings after a gap: far apart, the
        // later one is neutral. Close together, it is at most half way between them.
        var seed: UInt64 = 7
        func random() -> Double {
            seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17
            return Double(seed >> 11)/Double(1 << 53)
        }
        for trial in 0..<20_000 {
            var tilt = Tilt()
            let count = trial < 2_000 ? 2 : 1+Int(random()*119), origin = random()*360-180, wide = random()*40
            var time = 0.0, all: [Double] = [], place = 0.0
            for _ in 0..<count {
                if random() < 0.2 {place = (random()*2-1)*wide}
                if trial < 2_000 {place = all.isEmpty ? 0 : (random() < 0.5 ? -1 : 1)*(8+random()*60)}
                time += trial < 2_000 ? 0.01 : 0.001+random()*0.03
                all.append(place)
                _ = sample(origin+place,time,true,&tilt)
            }
            tilt.calibrate()
            func demand(_ degrees: Double) -> Float {
                var held = tilt, value: Float = 0
                for step in 1...60 {value = sample(origin+degrees,time+Double(step)*0.01,false,&held)}
                return value
            }
            precondition(demand(all.min()!-20) == -1 && demand(all.max()!+20) == 1)
            if trial < 2_000 {precondition(abs(demand(all[1])) <= (abs(all[1]) > 16.01 ? 0 : 0.47))}
        }

        // A quick retry in the middle of a lean keeps the neutral of the run before.
        var input = MotionSteering()
        func hold(_ degrees: Double, _ from: Int, _ to: Int) {
            for i in from...to {
                let t = Double(i)*0.01, a = degrees*Double.pi/180
                input.receive(x:sin(a),y:-cos(a),measured:t,received:t+0.002)
            }
        }
        hold(5,0,100)
        input.begin(at:1.003)
        hold(17,101,150)
        precondition(input.reading(at:1.503)!.demand > 0.7)
        input.stop()
        hold(17,151,190)
        input.begin(at:1.903)
        hold(17,191,230)
        precondition(input.reading(at:2.303)!.demand > 0.7)
        hold(5,231,280)
        precondition(input.reading(at:2.803)!.demand == 0)
        // After a rest another grip is a new neutral, even one close by.
        input.stop()
        hold(-6,281,380)
        input.begin(at:3.803)
        hold(-6,381,420)
        precondition(input.reading(at:4.203)!.demand == 0)
        // And at once if it is held in another way altogether.
        input.stop()
        hold(48,421,430)
        input.begin(at:4.303)
        hold(48,431,470)
        precondition(input.reading(at:4.703)!.demand == 0)

        print("Neutral",trials,"restless starts, none delayed, none steering once back in the usual hold")
    }

    static func main() {
        delivery()
        restlessStart()
        neverStops()
        for hz in [30,60,100,120] {
            var tilt = Tilt()
            let s = Double(hz)
            for step in 0...hz { _ = sample(7,Double(step)/s,true,&tilt) }
            tilt.calibrate()
            var value: Float = 0
            for i in 1...hz { value = sample(8.8,1+Double(i)/s,false,&tilt) }
            precondition(value == 0)
            for i in 1...hz { value = sample(15.5,2+Double(i)/s,false,&tilt) }
            precondition(abs(value-0.5)<0.001)
            for i in 1...hz { value = sample(-12,3+Double(i)/s,false,&tilt) }
            precondition(value == -1)
            for i in 1...hz { _ = sample(i%2==0 ? 179 : -179,5+Double(i)/s,true,&tilt) }
            tilt.calibrate()
            precondition(abs(sample(180,6.01,false,&tilt))<0.001)
            print("Passed gravity, calibration and response at",hz,"Hz")
        }
    }
}
