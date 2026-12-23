import Foundation

/// A synthetic phone stream passes through the shipping calibration,
/// filter, time queue and physics. Every draw schedule gets identical
/// measurement and delivery times. No input is altered in response to play.
@main
struct TiltRouteChecks {
    struct Gravity {
        let x,y,measured,received:Double
    }

    struct Outcome: Equatable {
        var run = Climb()
        var input = [Float]()
        var contacts = [(Int,Contact)]()
        var oldest:Double = 0
        static func == (a:Self,b:Self) -> Bool {
            a.run == b.run && a.input == b.input && a.oldest == b.oldest &&
                a.contacts.elementsEqual(b.contacts,by:==)
        }
    }

    struct Counts {
        var clean = 0, saved = 0, collisions = [0,0,0,0]
        var oldest:Double = 0, ticks = 0
        mutating func add(_ trial:Outcome) {
            oldest = max(oldest,trial.oldest)
            ticks += trial.input.count
            if trial.run.phase == .impact {
                collisions[trial.run.passed] += 1
            } else {
                precondition(trial.run.phase == .summit && trial.run.passed==4)
                if trial.contacts.contains(where:{$0.1 == .scrape}) {saved += 1}
                else {
                    precondition(trial.input.count==1500)
                    clean += 1
                }
            }
        }
        func report(_ name:String) {
            print(name,"clean",clean,"recovered",saved,"hits per fork",collisions,
                  "ticks per schedule",ticks,"oldest reading ms",oldest*1000)
        }
    }

    // Same three movements as the first route. Slew the phone at a
    // finite rate. Shake, tilt and delivery times use independent periods.
    static func stream(hz:Int,roll:Double,scale:Double,slew:Double,lag:Double,
                       error:Double,release:[Double],phase:Double) -> [Gravity] {
        let degrees = 11.75+error
        let movements = [(1.0,85.0/120,-degrees),(3.25,157.0/120,degrees),
                         (8.75,157.0/120,-degrees)]
        var observations = [Gravity]()
        var previous = 0.0
        for i in 0...(18*hz) {
            let index = Double(i)
            let measured = (index+0.085*sin(index*1.63+phase))/Double(hz)
            let time = measured-1
            var rotation = roll+0.31*sin(measured*32+phase)+0.11*cos(measured*52-phase)
            for (k,part) in movements.enumerated() {
                let elapsed = time-part.0
                let width = part.1+release[k]
                let travel = min(degrees,max(0,elapsed*slew))-min(degrees,max(0,(elapsed-width)*slew))
                rotation += part.2<0 ? -travel:travel
            }
            let radians = rotation*Double.pi/180
            let jitter = 0.0015*(1+cos(index*0.43+phase))
            let delay = lag+jitter+(i%89==58 ? 0.013:0)
            let delivery = max(previous,measured+delay)
            observations.append(Gravity(x:scale*sin(radians),y:-scale*cos(radians),
                                        measured:measured,received:delivery))
            previous = delivery
        }
        return observations
    }

    static func play(_ stream:[Gravity],draws:[Int]) -> Outcome {
        var cursor = 0
        var motion = MotionSteering(), trial = Outcome()
        func receive(until time:Double) {
            while cursor<stream.count && stream[cursor].received<=time {
                let v = stream[cursor]
                motion.receive(x:v.x,y:v.y,measured:v.measured,received:v.received)
                cursor += 1
            }
        }
        receive(until:1)
        precondition(motion.begin(at:1))
        trial.run.start()
        var frame = 0
        while trial.run.phase == .climbing {
            let length = draws[frame%draws.count]
            let now = 1+Double(trial.input.count+length)/120
            receive(until:now)
            precondition(motion.problem(at:now)==nil && now<17)
            for _ in 0..<length where trial.run.phase == .climbing {
                let tick = trial.input.count+1, due = 1+Double(tick)/120
                guard let value = motion.reading(at:due) else {preconditionFailure("Missing tick")}
                precondition(value.measured<=value.received && value.received<=due)
                trial.oldest = max(trial.oldest,due-value.measured)
                trial.input.append(value.demand)
                for contact in trial.run.step(steer:value.demand) {trial.contacts.append((tick,contact))}
            }
            frame += 1
        }
        return trial
    }

    static func main() {
        let schedules = [[1],[2],[4],[2,1,2,2,4,2,5,1,2]]
        var total = 0, ticks = 0
        func compare(_ observations:[Gravity]) -> Outcome {
            let first = play(observations,draws:schedules[0])
            for schedule in schedules.dropFirst() {
                precondition(first == play(observations,draws:schedule),
                             "Drawing frequency changed the input, contacts or outcome")
            }
            total += 1
            ticks += first.input.count
            return first
        }
        var primary = Counts(), perturbed = Counts(), wider = Counts()
        for hz in [30,60,100,120] {
            var local = Counts()
            for roll in [-19.0,0,14] {
                for scale in [0.35,0.7,1] {
                    for speed in [90.0,150,240] {
                        for lag in [0.002,0.012,0.029] {
                            let values = stream(hz:hz,roll:roll,scale:scale,slew:speed,lag:lag,
                                                error:0,release:[0,0,0],phase:roll+speed+scale)
                            let result = compare(values)
                            primary.add(result)
                            local.add(result)
                        }
                    }
                }
            }
            local.report("Sensor \(hz) Hz")
            // Vary three releases independently. Measure the limits
            // of the route without correcting after a turn goes wide.
            for (delta,angle) in [(0.06,0.7),(0.13,1.5)] {
                let jitter = [-delta,0,delta]
                for error in [-angle,0,angle] {
                    for a in jitter {for b in jitter {for c in jitter {
                        let inputs = stream(hz:hz,roll:4,scale:0.8,slew:140,lag:0.012,
                                            error:error,release:[a,b,c],phase:1.2)
                        let outcome = compare(inputs)
                        if delta<0.1 {perturbed.add(outcome)}
                        else {wider.add(outcome)}
                    }}}
                }
            }
        }
        primary.report("Fixed turns")
        perturbed.report("Varying release by up to 60 ms and angle by 0.7 degrees")
        wider.report("Varying release by up to 130 ms and angle by 1.5 degrees")
        print(total,"phone streams,",schedules.count,"draw schedules,",ticks*schedules.count,
              "checked ticks. All matched.")
        fflush(stdout)
        precondition(total==972 && primary.clean==324 && perturbed.clean+perturbed.saved==324 && primary.oldest<0.100)
    }
}
