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
        precondition(input.ready && input.begin(at:0.505))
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
        precondition(input.problem(at:0.619) == nil && input.problem(at:0.621) == .interrupted)
        precondition(input.reading(at:.nan) == nil)
        input = stream()
        // A fresh latest callback does not rescue an earlier simulation tick
        // for which the only delivered reading was already over 100 ms old.
        input.receive(x:0,y:-1,measured:0.595,received:0.602)
        precondition(input.problem(at:0.606) == nil && input.reading(at:0.601) == nil)
        precondition(input.reading(at:0.604)?.measured == 0.595)

        for (x,y,time,arrival,expected) in [
            (0.0,-1.0,0.61,0.611,MotionSteering.Fault.interrupted), // fresh after a gap
            (0,-1,0.51,0.605,.interrupted),                         // delivery stall
            (0,-1,0.49,0.515,.interrupted),                         // clock went backwards
            (0,-1,0.54,0.510,.interrupted),                         // clock in the future
            (0,-1,0.51,0.620,.interrupted),                         // stale at delivery
            (0,0,0.51,0.513,.flat),
            (Double.nan,-1,0.51,0.513,.interrupted),
            (0,-1,0.51,Double.nan,.interrupted)
        ] {
            input = stream()
            input.receive(x:x,y:y,measured:time,received:arrival)
            input.receive(x:0,y:-1,measured:0.62,received:0.623)
            precondition(input.problem(at:0.625) == expected)
            precondition(input.reading(at:0.626) == nil)
            input.stop()
            precondition(!input.active && !input.ready && !input.begin(at:0.626))
        }
        input = stream()
        input.receive(x:0.35,y:-0.93,measured:0.5,received:0.509)
        precondition(input.reading(at:0.512)?.demand == 0)
        input.interrupt()
        precondition(input.problem(at:0.512) == .interrupted)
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
                precondition(input.problem(at:now) == nil)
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
        print("Causal tilt, interrupted streams and identical tick demands at 30 / 60 / 90 / 100 / 120 draws per second")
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
                        precondition(input.preparation(at:1.003) == .ready)
                        precondition(input.begin(at:1.003))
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
                precondition(input.begin(at:0.005,settling:1.2))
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
            precondition(tilt.calibrate())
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
        precondition(input.begin(at:1.003))
        hold(17,101,150)
        precondition(input.reading(at:1.503)!.demand > 0.7)
        input.stop()
        precondition(input.preparation(at:1.51) == .waking && !input.begin(at:1.51))
        hold(17,151,190)
        precondition(input.begin(at:1.903))
        hold(17,191,230)
        precondition(input.reading(at:2.303)!.demand > 0.7)
        hold(5,231,280)
        precondition(input.reading(at:2.803)!.demand == 0)
        // After a rest another grip is a new neutral, even one close by.
        input.stop()
        hold(-6,281,380)
        precondition(input.begin(at:3.803))
        hold(-6,381,420)
        precondition(input.reading(at:4.203)!.demand == 0)
        // And at once if it is held in another way altogether.
        input.stop()
        hold(48,421,430)
        precondition(input.begin(at:4.303))
        hold(48,431,470)
        precondition(input.reading(at:4.703)!.demand == 0)

        input = MotionSteering()
        input.receive(x:0,y:0.01,measured:0,received:0.001)
        precondition(input.preparation(at:0.01) == .upright && !input.begin(at:0.01))
        input.receive(x:0,y:-1,measured:0.02,received:0.021)
        precondition(input.preparation(at:0.03) == .ready)
        precondition(input.preparation(at:0.121) == .missing && !input.begin(at:0.121))
        input.interrupt()
        precondition(input.preparation(at:0.13) == .missing)
        print("Neutral",trials,"restless starts, none delayed, none steering once back in the usual hold")
    }

    static func main() {
        delivery()
        restlessStart()
        for hz in [30,60,100,120] {
            var tilt = Tilt()
            let s = Double(hz)
            precondition(!tilt.calibrate())
            for step in 0...hz { _ = sample(7,Double(step)/s,true,&tilt) }
            precondition(tilt.fresh(at:1.099) && !tilt.fresh(at:1.101))
            precondition(!tilt.fresh(at:0.5) && !tilt.fresh(at:.nan))
            precondition(tilt.ready && tilt.calibrate())
            var value: Float = 0
            for i in 1...hz { value = sample(8.8,1+Double(i)/s,false,&tilt) }
            precondition(value == 0)
            for i in 1...hz { value = sample(15.5,2+Double(i)/s,false,&tilt) }
            precondition(abs(value-0.5)<0.001)
            for i in 1...hz { value = sample(-12,3+Double(i)/s,false,&tilt) }
            precondition(value == -1)
            _ = tilt.read(x:0,y:0,at:4.1,idle:false)
            precondition(!tilt.isUpright && !tilt.ready)
            for i in 1...hz { _ = sample(i%2==0 ? 179 : -179,5+Double(i)/s,true,&tilt) }
            precondition(tilt.ready && tilt.calibrate())
            precondition(abs(sample(180,6.01,false,&tilt))<0.001)
            _ = tilt.read(x:.nan,y:0,at:6.2,idle:false)
            precondition(!tilt.ready && !tilt.isUpright)
            _ = sample(7,9,true,&tilt)
            precondition(tilt.ready && tilt.fresh(at:9))
            print("Passed gravity, calibration and response at",hz,"Hz")
        }
    }
}
