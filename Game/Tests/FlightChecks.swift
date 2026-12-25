import Foundation
import simd

/// The leap between two trees, seen from the eye. It has to leave one bark and reach the next
/// without a jump, pass over the torn top and keep out of the wood. Build with
/// Sources/{World,Climb,Ascent,Forest,Paws,Oak,FindModels,Flight,Renderer}.swift.
@main @MainActor
struct FlightChecks {
    typealias V = SIMD3<Float>
    static var checks = 0, failures = 0
    /// From where round the trunk it leaps, measured from the side that faces the next tree, and how fast it
    /// still goes round there. The run-out leads it towards that side, but any place has to look right.
    static let turns: [(Float,Float)] = [(-1.2,0),(-0.4,0),(0,0),(0.7,0),(1.2,0),(0.5,-2),(-1.2,2.35),(1.8,-2.35),(-2.4,2.35),(3.1,-2.35),(-3.1,0)]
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
                for (turn,turning) in Self.turns {
                    let landing = Float(seed)*1.3+Float(number)*0.7
                    // Off the edge at the first pace, at full speed and boosted.
                    for speed in [Climb.Pace.first,Climb.Pace.full,Climb.Pace.full*Ascent.boostPace] {
                    let leap = Crossing(launch:.init(height:old.length,angle:landing+turn),
                                        landing:.init(height:Crossing.landingHeight,angle:landing),speed:speed,turning:turning)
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
            for (turn,turning) in turns {
                for speed in [Climb.Pace.first,Climb.Pace.full*Ascent.boostPace] {
                    camera(from,to,launch:Float(seed)*1.3+turn,landing:Float(seed)*1.3,speed:speed,turning:turning)
                }
            }
        }
        for seed:UInt32 in [7,2,3] {run(bark,seed:seed)}
        for number in 0..<2 {beside(Bark(bark,course:Forest(seed:7).tree(number)))}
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
    static func camera(_ from: Bark, _ to: Bark, launch: Float, landing: Float, speed: Float, turning: Float) {
        let old = from.course, new = to.course, axis = V(0,1,0), step: Float = 1.0/60
        let leap = Crossing(launch:.init(height:old.length,angle:launch),landing:.init(height:Crossing.landingHeight,angle:landing),speed:speed,turning:turning)
        let foot = Flight.offset(top:old.length,angle:landing), frames = Crossing.ticks/2
        func out(_ b: Bark, _ h: Climb.Hold) -> Float {b.stance(h.angle,h.height)+ViewPose.eyeOffset}
        let far = (old:out(from,leap.launch),new:out(to,leap.landing))
        for behind in 0..<2 {
            var eyes = [V](), looks = [V]()
            for i in -10...frames+30 {
                let flying = i >= 0 && i <= frames, landed = i > frames
                let age = Float(landed ? i-frames : 0)*step, course = landed ? new : old, bark = landed ? to : from
                let height = landed ? Crossing.landingHeight+Ascent.landingSpeed*age : old.length+speed*step*Float(min(0,i))
                var pose = ViewPose(height:height,angle:landed ? landing : launch+turning*step*Float(min(0,i)),stride:height/0.42,time:Float(i)*step)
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

    /// A run over two trees from behind, with the pilot of the audits at the controls and at full speed. The
    /// camera may not answer to a limb at all. It keeps its distance, and whatever wood comes between it and
    /// the animal goes out of the way. The limbs ahead are all there.
    static func run(_ bark: Bark, seed: UInt32) {
        var run = Ascent(.endless,seed:seed), last = run, barks: [Int:Bark] = [:]
        var eyes = [V](), looks = [V](), ends = [Int](), hard = Set<Int>(), covered = 0, frames = 0, through: Float = 0, ahead: Float = 1, near: Float = 9, far: Float = 0
        var side: Float = 0, high: Float = 0, groves: [Int:[V]] = [:]
        run.start()
        while run.tree < 2 && run.phase == .climbing {
            for _ in 0..<2 {last = run;_ = run.step(steer:AuditDriver.steer(run))}
            guard run.crossing == nil else {if ends.last != eyes.count {ends.append(eyes.count)};continue}
            let pose: ViewPose = {var p = ViewPose(from:last,to:run,blend:1);p.chase = 1;return p}()
            if barks[run.tree] == nil {
                let own = Bark(bark,course:run.climb.course)
                barks[run.tree] = own
                groves[run.tree] = limbs(own)
            }
            let own = barks[run.tree]!, radial = Course.radial(pose.angle), axis = V(0,1,0)
            let shift = pose.reaction, pitch = ViewPose.pitch+shift.w
            let eye = radial*(own.stance(pose.angle,pose.height)+ViewPose.eyeOffset+shift.z)+axis*(pose.height+shift.y)+Course.tangent(pose.angle)*shift.x
            let view = ChaseView(pose,flight:nil,bark:own,eye:eye,forward:axis*cos(pitch)-radial*sin(pitch),
                                 up:radial*cos(pitch)+axis*sin(pitch),right:Course.tangent(pose.angle))
            // A blow and a slip are meant to be felt.
            if run.slip != nil || pose.reaction != .zero {hard.insert(eyes.count)}
            eyes.append(view.eye)
            looks.append(view.forward)
            frames += 1
            let to = view.chest-view.eye, tall = ViewPose.projectionScale(aspect:0.46), deep = simd_dot(to,view.forward)
            (near,far) = (min(near,simd_length(to)),max(far,simd_length(to)))
            side = max(side,abs(simd_dot(to,view.right))/(deep*tall*0.46))
            high = max(high,abs(simd_dot(to,view.up))/(deep*tall))
            let seen = sight(view,groves[run.tree]!,height:pose.height,stance:own.stance(pose.angle,pose.height))
            (through,ahead) = (max(through,seen.through),min(ahead,seen.ahead))
            if seen.hides {covered += 1}
        }
        var jolt: Float = 0, sway: Float = 0
        for i in stride(from:1,to:eyes.count-1,by:1) where !ends.contains(where:{abs($0-i) < 2}) && !(i-2...i+2).contains(where:hard.contains) {
            jolt = max(jolt,simd_length(eyes[i+1]-eyes[i]*2+eyes[i-1])*60)
            sway = max(sway,simd_distance(looks[i+1],looks[i])*60)
        }
        print("Run",seed,"from behind:",frames,"frames over",run.tree,"trees,",run.metres,"m. Most change of speed",jolt,"m/s, of the look",sway,"rad/s. From the back",near,"to",far,
              "m. Wood in between in",covered,"frames, at most",through,"of it drawn. Least of a limb ahead",ahead)
        expect(run.tree == 2,"the run from behind ends early")
        expect(jolt < 0.6,"the camera from behind jolts")
        expect(near > 0.5 && far < 0.8,"the camera from behind comes too close or falls behind")
        expect(side < 0.75 && high < 0.85,"the squirrel leaves the picture in a run")
        expect(through < 0.35,"wood hides the squirrel")
        expect(ahead == 1,"a limb ahead is not all there")
    }

    /// The wood of the limbs near the trunk, from the foot up.
    static func limbs(_ bark: Bark) -> [V] {
        Grove(bark:bark).wood.vertices.compactMap {
            let p = V($0.position.x,$0.position.y,$0.position.z)
            return $0.position.w >= 1 && $0.position.w < 1.5 && hypotf(p.x,p.z) < 1.2 ? p : nil
        }.sorted {$0.y < $1.y}
    }
    /// What the limbs do to the view: whether wood lies between the eye and the head, the back or the hips,
    /// how much of it is drawn there, and the least that is drawn of any limb further up.
    static func sight(_ view: ChaseView, _ wood: [V], height: Float, stance: Float) -> (hides: Bool, through: Float, ahead: Float) {
        var low = 0, top = wood.count, hides = false, through: Float = 0, ahead: Float = 1
        while low < top {let m = (low+top)/2;if wood[m].y < view.eye.y-0.1 {low = m+1} else {top = m}}
        for p in wood[low...] {
            if p.y > height+2.5 {break}
            let there = ChaseView.shown(p,eye:view.eye,chest:view.chest)
            if p.y > height+0.25 {ahead = min(ahead,there);continue}
            // The foot of a limb stays on the bark, where it hides nothing.
            guard hypotf(p.x,p.z) > stance+0.07 else {continue}
            for (up,across) in [(Float(0.09),Float(0)),(0,0.03),(0,-0.03),(-0.08,0)] {
                let goal = view.chest+V(0,up,0)+view.right*across, line = goal-view.eye
                let along = simd_dot(p-view.eye,line)/simd_dot(line,line)
                guard along > 0 && along < 0.75, simd_distance(p,view.eye+line*along) < 0.03 else {continue}
                hides = true
                through = max(through,there)
            }
        }
        return (hides,through,ahead)
    }
    /// Past every limb of a tree, turning in over it as early as the rules allow. The pilot never comes so close.
    static func beside(_ bark: Bark) {
        let wood = limbs(bark), axis = V(0,1,0), pitch = ViewPose.pitch
        var places = 0, covered = 0, through: Float = 0, ahead: Float = 1
        for limb in bark.course.boughs {
            for side: Float in [-0.9,-0.4,0,0.4,0.9] {
                for k in 0..<12 {
                    let angle = limb.angle+side*(limb.halfWidth+Climb.Tuning.bodyHalfWidth)
                    let height = limb.height+limb.radius+Climb.Tuning.bodyHalfLength+Float(k)*0.05
                    guard height < bark.course.length else {continue}
                    var pose = ViewPose(height:height,angle:angle,stride:height/0.42,time:0)
                    (pose.course,pose.boughs,pose.chase) = (bark.course,bark.course.boughs,1)
                    let radial = Course.radial(angle), stance = bark.stance(angle,height)
                    let view = ChaseView(pose,flight:nil,bark:bark,eye:radial*(stance+ViewPose.eyeOffset)+axis*height,
                                         forward:axis*cos(pitch)-radial*sin(pitch),up:radial*cos(pitch)+axis*sin(pitch),right:Course.tangent(angle))
                    let seen = sight(view,wood,height:height,stance:stance)
                    places += 1
                    if seen.hides {covered += 1}
                    (through,ahead) = (max(through,seen.through),min(ahead,seen.ahead))
                }
            }
        }
        print("Close over the limbs:",places,"places, wood in between in",covered,"of them, at most",through,"of it drawn. Least of a limb ahead",ahead)
        expect(covered > 100,"no limb came in between, so nothing was tested")
        expect(through < 0.35,"wood hides the squirrel beside a limb")
        expect(ahead == 1,"a limb ahead is not all there")
    }

    /// Wood that the path can come near, thinned to what matters at a hand's width.
    static func near(_ grove: Grove) -> [V] {
        (grove.trunk.vertices.enumerated().filter {$0.offset%5 == 0}.map(\.element)+grove.wood.vertices).compactMap {
            let p = V($0.position.x,$0.position.y,$0.position.z)
            return hypotf(p.x,p.z) < 6.5 && p.y > 0.5 ? p : nil
        }
    }
}
