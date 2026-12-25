import Foundation
import simd

/// The leap between two trees, seen from the eye. It has to leave one bark and reach the next
/// without a jump, pass over the torn top and keep out of the wood. Build with
/// Sources/{World,Climb,Ascent,Forest,Paws,Oak,FindModels,Flight,Renderer}.swift.
@main @MainActor
struct FlightChecks {
    typealias V = SIMD3<Float>
    static var checks = 0, failures = 0
    static func expect(_ passed: Bool, _ what: String) {
        checks += 1
        if !passed {failures += 1;print("FAIL",what)}
    }

    static func main() throws {
        let bark = Bark(Bundle(path:CommandLine.arguments[1])!)
        guard bark.complete else {print("usage: flight <Assets>");exit(2)}
        let steps = Crossing.ticks
        var closest: Float = 9, over: Float = 9, fastest: Float = 0, sharpest: Float = 0
        // "camera" as a second word leaves out the long search for wood in the way.
        let quick = CommandLine.arguments.dropFirst(2).contains("camera")
        for seed:UInt32 in quick ? [] : [1,2,3,4,5,6] {
            let forest = Forest(seed:seed)
            for number in 0..<2 {
                let old = forest.tree(number), new = forest.tree(number+1)
                let from = Bark(bark,course:old), to = Bark(bark,course:new)
                let woods = [Grove(bark:from),Grove(bark:to)].map(near)
                for turn:Float in [-1.2,-0.4,0,0.7,1.2] {
                    let landing = Float(seed)*1.3+Float(number)*0.7
                    // Off the edge at the first pace, at full speed and boosted.
                    for speed in [Climb.Pace.first,Climb.Pace.full,Climb.Pace.full*Ascent.boostPace] {
                    let leap = Crossing(launch:.init(height:old.length,angle:landing+turn),
                                        landing:.init(height:Crossing.landingHeight,angle:landing),speed:speed)
                    let foot = Flight.offset(top:old.length,angle:landing)
                    func out(_ b: Bark, _ h: Climb.Hold) -> Float {b.stance(h.angle,h.height)+ViewPose.eyeOffset}
                    let far = (old:out(from,leap.launch),new:out(to,leap.landing))
                    var last: (eye: V, forward: V)?
                    for i in 0...steps {
                        let f = Flight(leap,progress:Float(i)/Float(steps),out:far)
                        let eye = f.arrived ? f.eye+foot : f.eye
                        if let last {
                            fastest = max(fastest,simd_distance(eye,last.eye)*120)
                            sharpest = max(sharpest,acos(min(1,simd_dot(last.forward,f.forward)))*120)
                        }
                        last = (eye,f.forward)
                        // Above the torn rim there is only air. Beside it the trunk keeps its distance.
                        if hypotf(eye.x,eye.z) < 0.36 {over = min(over,eye.y-old.length)}
                        for (points,shift) in zip(woods,[V.zero,foot]) {
                            for p in points where simd_distance_squared(p+shift,eye) < closest*closest {closest = simd_distance(p+shift,eye)}
                        }
                        if i == 0 {
                            let start = Course.radial(leap.launch.angle)*far.old+V(0,old.length,0)
                            expect(simd_distance(eye,start) < 0.0001 && f.reach == 0 && !f.arrived,"the leap starts where the climb ended")
                        }
                        if i == steps {
                            let end = Course.radial(landing)*far.new+V(0,Crossing.landingHeight,0)
                            expect(simd_distance(f.eye,end) < 0.001 && f.reach == 0 && f.arrived && simd_length(f.skyShift) < 0.001,"the leap ends where the climb begins")
                            let ahead = V(0,1,0)*cos(ViewPose.pitch)-Course.radial(landing)*sin(ViewPose.pitch)
                            expect(simd_distance(ahead,f.forward) < 0.001,"the eye looks up the new trunk")
                        }
                    }
                    }
                }
            }
        }
        for seed:UInt32 in 1...6 {
            let forest = Forest(seed:seed)
            let old = forest.tree(0), new = forest.tree(1)
            let from = Bark(bark,course:old), to = Bark(bark,course:new)
            for turn:Float in [-1.2,-0.4,0,0.7,1.2] {
                for speed in [Climb.Pace.first,Climb.Pace.full*Ascent.boostPace] {
                    camera(from,to,launch:Float(seed)*1.3+turn,landing:Float(seed)*1.3,speed:speed)
                }
            }
        }
        print("Through its eyes and from behind, the most that a sixtieth of a second changes the speed",kick,"m/s, the turning",twist,"rad/s",worst)
        print("The squirrel lies at most",aside,"to the side and",under,"below or above the middle, of half a screen")
        expect(kick.max() < 1.3,"the camera jerks")
        expect(twist.max() < 0.5,"the camera turns with a jerk")
        expect(aside < 0.75 && under < 0.85,"the squirrel leaves the picture")
        if !quick {print("Closest wood",closest,"m, least height over the rim",over,"m, fastest",fastest,"m/s, quickest look",sharpest,"rad/s")}
        expect(closest > 0.075,"the eye goes through wood")
        expect(quick || fastest > 0,"nothing was looked at")
        expect(over > 0.24,"the eye clips the torn top")
        expect(fastest < 9.5 && sharpest < 5.5,"the leap jerks")
        print("\(checks-failures)/\(checks) flight checks passed")
        if failures > 0 {exit(1)}
    }

    static var worst = ["",""]
    static var kick = SIMD2<Float>.zero, twist = SIMD2<Float>.zero, aside: Float = 0, under: Float = 0

    /// Both cameras from the last metre of the climb to half a second after the landing, as a film of
    /// sixtieths. Neither their speed nor their turning may change with a jerk, and the squirrel stays in view.
    static func camera(_ from: Bark, _ to: Bark, launch: Float, landing: Float, speed: Float) {
        let old = from.course, new = to.course, axis = V(0,1,0), step: Float = 1.0/60
        let leap = Crossing(launch:.init(height:old.length,angle:launch),landing:.init(height:Crossing.landingHeight,angle:landing),speed:speed)
        let foot = Flight.offset(top:old.length,angle:landing), frames = Crossing.ticks/2
        func out(_ b: Bark, _ h: Climb.Hold) -> Float {b.stance(h.angle,h.height)+ViewPose.eyeOffset}
        let far = (old:out(from,leap.launch),new:out(to,leap.landing))
        for behind in 0..<2 {
            var eyes = [V](), looks = [V]()
            for i in -10...frames+30 {
                let flying = i >= 0 && i <= frames, landed = i > frames
                let age = Float(landed ? i-frames : 0)*step, course = landed ? new : old, bark = landed ? to : from
                let height = landed ? Crossing.landingHeight+Ascent.landingSpeed*age : old.length+speed*step*Float(min(0,i))
                var pose = ViewPose(height:height,angle:landed ? landing : launch,stride:height/0.42,time:Float(i)*step)
                (pose.course,pose.boughs,pose.chase) = (course,course.boughs,1)
                if !landed {pose.next = (new,landing,1)}
                if landed {pose.reaction = ViewPose.settling(age)}
                var flight: Flight?
                if flying {
                    pose.crossing = (leap,Float(i)/Float(frames))
                    flight = Flight(leap,progress:Float(i)/Float(frames),out:far)
                }
                let arrived = landed || flight?.arrived == true, ground = arrived ? to : bark, radial = Course.radial(pose.angle)
                let pitch = ViewPose.pitch+pose.reaction.w
                var eye = flight?.eye ?? radial*(out(bark,.init(height:height,angle:pose.angle))+pose.reaction.z)+axis*(height+pose.reaction.y)
                var look = flight?.forward ?? axis*cos(pitch)-radial*sin(pitch)
                if behind == 1 {
                    let top = flight?.up ?? radial*cos(pitch)+axis*sin(pitch), right = flight?.right ?? Course.tangent(pose.angle)
                    let view = ChaseView(pose,flight:flight,bark:ground,eye:eye,forward:look,up:top,right:right)
                    (eye,look) = (view.eye,view.forward)
                    let to = view.chest-eye, tall = ViewPose.projectionScale(aspect:0.46), deep = simd_dot(to,look)
                    aside = max(aside,abs(simd_dot(to,view.right))/(deep*tall*0.46))
                    under = max(under,abs(simd_dot(to,view.up))/(deep*tall))
                }
                eyes.append(arrived ? eye+foot : eye)
                looks.append(look)
            }
            for i in 1..<eyes.count-1 {
                let now = simd_length(eyes[i+1]-eyes[i]*2+eyes[i-1])/step
                if now > kick[behind] {(kick[behind],worst[behind]) = (now,"frame \(i-10) of \(frames) at \(speed) m/s, \(launch-landing) round")}
                func turned(_ k: Int) -> V {simd_cross(looks[k],looks[k+1])/step}
                if i+2 < looks.count {twist[behind] = max(twist[behind],simd_distance(turned(i),turned(i-1)))}
            }
        }
    }

    /// Wood that the path can come near, thinned to what matters at a hand's width.
    static func near(_ grove: Grove) -> [V] {
        (grove.trunk.vertices.enumerated().filter {$0.offset%5 == 0}.map(\.element)+grove.wood.vertices).compactMap {
            let p = V($0.position.x,$0.position.y,$0.position.z)
            return hypotf(p.x,p.z) < 6.5 && p.y > 0.5 ? p : nil
        }
    }
}
