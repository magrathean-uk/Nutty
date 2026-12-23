import Foundation
import simd

/// Place a steering manoeuvre at each side of every root. Keep the
/// two neighbours, omit previous rows and rotate the starting line.
/// This is a local stress test, not a claim about reachable routes.
struct ArmSweep {
    struct Probe {
        var distance = Float.infinity
        var pose: ViewPose?
        mutating func keep(_ p:ViewPose,_ d:Float) {
            if d<distance {pose=p;distance=d}
        }
    }

    static func sample(varied:Bool, stream:UInt64 = 0, _ inspect:(ViewPose,Int)->Void) {
        let roots = Course.limbs+Course.sideLimbs
        var count = 0, impacts = 0, grazed = 0, looks = 0
        var aperture:Float = 1, clearance:Float = 1, peak:Float = 0
        var minimum:Float = 1, maximum:Float = 0
        var tight = 0, buried = 0, reached = 0, tooFast = 0, tooShort = 0
        var seed:UInt64 = 0x789130a21 &+ (stream &* 0x9e3779b97f4a7c15)
        func pick(_ limit:Int) -> Int {
            seed=seed &* 6364136223846793005 &+ 1
            return Int((seed>>32)%UInt64(limit))
        }
        let motions = varied ? (0..<25).map {_ in (pick(188)-166,pick(300)-150,pick(300)-150)} :
            [(0,0,0),(-100,-1,-1),(-90,1,1),(-74,1,-1),(-56,-1,1),
                       (-53,-1,0),(-44,1,0),(-36,-1,-1),(-29,1,1),(-21,-1,-1),
                       (-13,1,-1),(-5,-1,1),(2,1,1),(9,-1,0)]
        let dt = Climb.Tuning.dt
        let steps = 4
        func vector(_ grip:ViewPose.Grip)->SIMD3<Float> {
            SIMD3(grip.angle*Course.radius,grip.height,grip.lift)
        }
        for b in roots {
            let band = roots.filter {$0.height==b.height}
            var centre = Climb(limbs:[])
            centre.start()
            var clock = 0
            while centre.height<b.height {
                _ = centre.step(steer:0)
                clock += 1
            }
            for side:Float in [-1,1] {
                for (onset,first,second) in motions {
                    func steer(_ tick:Int)->Float {
                        let t = tick-clock-onset
                        if varied {return side*Float(t<0 ? 0 : t<14+abs(second)%40 ? first : second)/100}
                        return side*Float(t<0 ? 0 : t<28 ? first : second)
                    }
                    var line = Climb(limbs:[])
                    line.start()
                    for t in 0..<(clock-18) {_ = line.step(steer:steer(t))}
                    let edges:[Float] = varied ? (0..<16).map {_ in Float(pick(14200))/100-55} :
                        [-55,-37,-23,-13,-5,0,6,12,15.5,18,22,26,31,38,46,62,80]
                    for mm in edges {
                        let angle = b.angle+side*(b.halfWidth+mm*0.001/Course.radius)-line.angle
                        let row = band.map { Limb(height:b.height,angle:$0.angle-angle,
                                                  halfWidth:$0.halfWidth,radius:$0.radius) }
                        var run = Climb(limbs:[row[0]],sideLimbs:Array(row.dropFirst()))
                        run.start()
                        var narrow = Probe(), low = Probe(), touch = Probe(), quick = Probe()
                        var track: (SIMD3<Float>,SIMD3<Float>)?
                        var fast:Float = 0, high:Float = 0
                        for tick in 0..<(clock+160) {
                            let last = run
                            let events = run.step(steer:steer(tick))
                            if events.contains(.scrape) {grazed += 1}
                            if run.height<b.height-0.37 {continue}
                            if run.height>b.height+0.34 {break}
                            for s in 1...steps {
                                var p = ViewPose(from:last,to:run,blend:Float(s)/Float(steps))
                                p.angle += angle
                                p.leftHold!.angle += angle
                                p.rightHold!.angle += angle
                                p.boughs = band
                                let pair = p.grips()
                                let a = vector(pair.0), c = vector(pair.1)
                                narrow.keep(p,c.x-a.x)
                                low.keep(p,min(a.y,c.y)-p.height)
                                high = max(high,max(a.y,c.y)-p.height)
                                if let prev = track {
                                    let v = max(simd_distance(a,prev.0),simd_distance(c,prev.1))*Float(steps)/dt
                                    if v>3.6 {
                                        print("Burst",stream,count,b.height,b.angle,side,mm,onset,first,second,tick,s,v)
                                    }
                                    fast = max(fast,v)
                                    quick.keep(p,-v)
                                }
                                track = (a,c)
                                for grip in [pair.0,pair.1] {
                                    for root in band {
                                        let x = abs(Climb.wrap(grip.angle-root.angle))*Course.radius
                                        let y = abs(grip.height+0.01-root.height)
                                        let d = hypotf(max(0,x-0.02)/(Course.radius*root.halfWidth),max(0,y-0.032)/root.radius)
                                        touch.keep(p,d)
                                    }
                                }
                                looks += 1
                            }
                            if run.phase == .impact {
                                impacts += 1
                                var terminal = ViewPose(run:run,tail:0.12)
                                terminal.angle += angle
                                terminal.leftHold!.angle += angle
                                terminal.rightHold!.angle += angle
                                terminal.boughs = band
                                inspect(terminal,count)
                                break
                            }
                        }
                        for probe in [narrow,low,touch,quick] {inspect(probe.pose!,count)}
                        if narrow.distance<0.040 {tight+=1}
                        if touch.distance<0.9999 {buried+=1}
                        if high>0.18 {reached+=1}
                        if fast>3.6 {tooFast+=1}
                        if low.distance<0.03 {tooShort+=1}
                        minimum = min(minimum,low.distance)
                        maximum = max(maximum,high)
                        aperture = min(aperture,narrow.distance)
                        clearance = min(clearance,touch.distance)
                        peak = max(peak,fast)
                        count += 1
                    }
                }
            }
        }
        print("Sweep",count,"isolated approaches",looks,"poses",impacts,"hits",grazed,"grazes")
        print("Sweep speed",peak,"reach",minimum,maximum,"short",tooShort,"long",reached,"fast",tooFast)
        print("Sweep min span",aperture,"tight",tight,"min ellipse",clearance,"buried",buried)
        fflush(stdout)
        precondition(count == (varied ? 9600:5712) && impacts>1000 && grazed>1000)
        precondition(tooShort==0 && reached==0 && tooFast==0 && buried==0)
    }
}
