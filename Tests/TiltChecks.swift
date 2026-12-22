import Foundation

@main
struct TiltChecks {
    static func sample(_ degrees: Double, _ time: Double, _ idle: Bool, _ tilt: inout Tilt) -> Float {
        let a = degrees * .pi / 180
        return tilt.read(x:sin(a),y:-cos(a),at:time,idle:idle)
    }
    static func main() {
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
