import Foundation

/// A pair of continuous one-turn climbs for checking the sky. Inject
/// synthetic gravity, never an angle or a camera transform. Every claw
/// plant and every gate must be reproduced by the normal recording reader.
@main
struct OrbitChecks {
    static let spans: [(Double,Double,Double)] = [
        (0.12,2.52,0.30),(3.12,5.23,0.30),(5.78,8.15,0.32),
        (8.70,10.92,0.32),(11.25,12.46,0.285)
    ]

    static func roll(_ t:Double, right:Bool) -> Double {
        // Allow a small amount of roll for the filter and the final
        // braking interval. Neither trace corrects course in response to play.
        let targets = right ? [0,1.44,2.70,3.16,5.56,2*Double.pi+0.031]
                            : [0,-0.78,-1.49,-3.09,-4.88,-2*Double.pi-0.045]
        for (i,window) in spans.enumerated() {
            let (a,b,ramp) = window
            guard t >= a-0.05 && t <= b+0.05 else {continue}
            // Roll through the neutral band, then follow a trapezoid.
            let reach = targets[i+1]-targets[i]
            let peak = reach / ((b-a-ramp) * Double(Climb.Tuning.turnSpeed))
            let band = min(1,min(t-a+0.05,b+0.05-t)/0.05)
            let f = max(0,min(1,min(t-a,b-t)/ramp))
            let degrees = (right ? 2.0 : -2.0)*band + 13*peak*f
            precondition(abs(degrees) <= 15)
            return degrees
        }
        return 0
    }

    static func trace(_ right:Bool, hz:Int, draws:[Int], show:Bool) throws -> String {
        var sensor = MotionSteering(), input = 0
        let origin = 1.0
        let record = RunRecord(origin,folder:URL(fileURLWithPath:"."))
        func deliver(through time:Double) {
            while true {
                let captured = Double(input)/Double(hz)
                let delivered = captured+0.012+0.0015*sin(Double(input)*0.14)
                if delivered > time {return}
                let r = roll(captured-origin,right:right)*Double.pi/180
                sensor.receive(x:0.8*sin(r),y:-0.8*cos(r),measured:captured,received:delivered)
                input += 1
            }
        }
        deliver(through:origin)
        precondition(sensor.begin(at:origin))
        var run = Climb()
        run.start()
        var before = Float(0), grazes = 0, frame = 0, clearance = Float.infinity
        var turns = [Float]()
        var demands = [Float]()
        while run.phase == .climbing {
            let count = draws[frame%draws.count]
            let now = origin+Double(run.ticks+count)/120
            deliver(through:now)
            precondition(sensor.problem(at:now)==nil)
            for _ in 0..<count where run.phase == .climbing {
                let due = origin+Double(run.ticks+1)/120
                let reading = sensor.reading(at:due)!
                let events = run.step(steer:reading.demand)
                if events.contains(.scrape) {grazes += 1}
                if events.contains(.clear) {turns.append(run.angle)}
                for limb in run.boughs where abs(run.height-limb.height) <= limb.radius + Climb.Tuning.bodyHalfLength {
                    let space = abs(Climb.wrap(run.angle-limb.angle))-limb.halfWidth-Climb.Tuning.bodyHalfWidth
                    clearance = min(clearance,space)
                }
                precondition(right ? run.angle>=before : run.angle<=before)
                before = run.angle
                demands.append(reading.demand)
                record.append(run,events:events,due:due,input:reading.demand,source:.tilt,
                              sample:reading.measured,delivered:reading.received)
            }
            frame += 1
        }
        if show {
            print(right ? "Right" : "Left",hz,"Hz",run.phase,run.ticks,"grazes",grazes,
                  "gates rad",turns,"finish degrees",run.angle*180 / .pi,
                  "min angular margin",clearance)
            fflush(stdout)
        }
        precondition(run.phase == .summit && run.ticks == 1500 && turns.count == 4 && grazes == 0)
        let degrees = abs(run.angle)*180 / Float.pi
        precondition((360...361).contains(degrees) && clearance>0.11)
        let samples = record.csv()
        let replayed = try RunRecord.replay(samples)
        precondition(replayed == demands)
        return samples
    }

    static func main() throws {
        for right in [false,true] {
            for rate in [100,30,60,120] {
                let reference = try trace(right,hz:rate,draws:[1],show:true)
                for schedule in [[2],[4],[2,1,5,3,1,2]] {
                    let replay = try trace(right,hz:rate,draws:schedule,show:false)
                    precondition(replay == reference)
                }
                if rate == 100, CommandLine.arguments.count > 1 {
                    let path = URL(fileURLWithPath:CommandLine.arguments[1])
                        .appendingPathComponent(right ? "Right.csv" : "Left.csv")
                    try Data(reference.utf8).write(to:path,options:.withoutOverwriting)
                }
            }
        }
        print("Both full turns completed at 4 sensor rates. All 4 draw schedules matched at each rate.")
    }
}
