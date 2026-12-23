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

    static func main() {
        delivery()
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
            for i in 1...hz { _ = sample(i%2==0 ? 0 : 9,7+Double(i)/s,true,&tilt) }
            precondition(!tilt.ready)
            _ = sample(7,9,true,&tilt)
            precondition(!tilt.ready && tilt.fresh(at:9))
            print("Passed gravity, calibration and response at",hz,"Hz")
        }
    }
}
