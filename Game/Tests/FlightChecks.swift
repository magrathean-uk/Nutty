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
                    for speed in [Climb.Pace.first,Climb.Pace.full,Climb.Pace.full*Tempo.standard.boost] {
                    for bold: Float in turning == 0 ? [0,1,-1] : [0] {
                    var leap = Crossing(launch:.init(height:old.length,angle:landing+turn),
                                        landing:.init(height:Crossing.landingHeight,angle:landing),speed:speed,turning:turning)
                    if bold != 0 {leap.bold = .init(height:3.2,angle:landing+bold*0.7)}
                    let foot = Flight.offset(top:old.length,angle:landing)
                    func out(_ b: Bark, _ h: Climb.Hold) -> Float {b.stance(h.angle,h.height)+ViewPose.eyeOffset}
                    let far = (old:out(from,leap.launch),new:out(to,leap.landing)), high = out(to,leap.goal)
                    var last: (eye: V, forward: V)?
                    for i in 0...steps {
                        let f = Flight(leap,progress:Float(i)/Float(steps),out:far,high:high)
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
                            let end = Course.radial(leap.goal.angle)*high+V(0,leap.goal.height,0)
                            expect(simd_distance(f.eye,end) < 0.001 && f.reach == 0 && f.arrived && simd_length(f.skyShift) < 0.001,"the leap ends where the climb begins")
                            let ahead = V(0,1,0)*cos(ViewPose.pitch)-Course.radial(leap.goal.angle)*sin(ViewPose.pitch)
                            expect(simd_distance(ahead,f.forward) < 0.001,"the eye looks up the new trunk")
                        }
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
                for speed in [Climb.Pace.first,Climb.Pace.full*Tempo.standard.boost] {
                    camera(from,to,launch:Float(seed)*1.3+turn,landing:Float(seed)*1.3,speed:speed,turning:turning)
                    // The bolder landing to either side, held to the end or let go early, in the middle and late.
                    for side: Float in seed % 2 == 0 ? [1] : [-1] {
                        for gaveUp in [nil,8,24,43] {
                            camera(from,to,launch:Float(seed)*1.3+turn,landing:Float(seed)*1.3,speed:speed,turning:turning,
                                   bold:.init(height:3.2,angle:Float(seed)*1.3+side*0.7),gaveUp:gaveUp)
                        }
                    }
                }
            }
        }
        // A number as a third word looks at one run only, for a quick answer.
        let only = CommandLine.arguments.dropFirst(3).first.flatMap {UInt32($0)}
        for seed:UInt32 in only.map({[$0]}) ?? [7,2,3] {for wild in [false,true] {run(bark,seed:seed,wild:wild)}}
        for rate: Float in [60,80,120] {seams(seed:7,rate:rate,bark)}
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
    static func camera(_ from: Bark, _ to: Bark, launch: Float, landing: Float, speed: Float, turning: Float,
                       bold: Climb.Hold? = nil, gaveUp: Int? = nil) {
        let old = from.course, new = to.course, axis = V(0,1,0), step: Float = 1.0/60
        var leap = Crossing(launch:.init(height:old.length,angle:launch),landing:.init(height:Crossing.landingHeight,angle:landing),speed:speed,turning:turning)
        leap.bold = bold
        let end = gaveUp == nil ? leap.goal : leap.landing, fast = gaveUp == nil ? leap.entrySpeed : Ascent.landingSpeed
        let foot = Flight.offset(top:old.length,angle:landing), frames = Crossing.ticks/2
        func out(_ b: Bark, _ h: Climb.Hold) -> Float {b.stance(h.angle,h.height)+ViewPose.eyeOffset}
        let far = (old:out(from,leap.launch),new:out(to,leap.landing)), high = bold.map {out(to,$0)}
        for behind in 0..<2 {
            var eyes = [V](), looks = [V]()
            for i in -10...frames+30 {
                let flying = i >= 0 && i <= frames, landed = i > frames
                let age = Float(landed ? i-frames : 0)*step, course = landed ? new : old, bark = landed ? to : from
                let height = landed ? end.height+fast*age : old.length+speed*step*Float(min(0,i))
                var pose = ViewPose(height:height,angle:landed ? end.angle : launch+turning*step*Float(min(0,i)),stride:height/0.42,time:Float(i)*step)
                (pose.course,pose.boughs,pose.chase) = (course,course.boughs,1)
                if !landed {pose.next = (new,landing,1)}
                if landed {(pose.reaction,pose.touchdown) = (ViewPose.settling(age),(end,fast))}
                // As in a run, it is only known from the moment on at which the turn was let go.
                leap.gaveUp = gaveUp.flatMap {i*2 >= $0 ? $0 : nil}
                var flight: Flight?
                if flying {
                    pose.crossing = (leap,Float(i)/Float(frames))
                    flight = Flight(leap,progress:Float(i)/Float(frames),out:far,high:high)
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
                if now > kick[behind] {(kick[behind],worst[behind]) = (now,"frame \(i-10) of \(frames) at \(speed) m/s, \(launch-landing) round\(bold == nil ? "" : ", bold, let go \(gaveUp ?? -1)")")}
                func turned(_ k: Int) -> V {simd_cross(looks[k],looks[k+1])/step}
                if i+2 < looks.count {twist[behind] = max(twist[behind],simd_distance(turned(i),turned(i-1)))}
            }
        }
    }

    /// Wood and leaves near the trunk, by slices of a tenth of a metre from the foot up.
    struct Near {
        var wood: [[V]], leaves: [[V]]
        static let slice: Float = 0.1
        init(_ bark: Bark) {
            let grove = Grove(bark:bark), count = Int((bark.course.length+4)/Self.slice)
            var wood = [[V]](repeating:[],count:count), leaves = wood
            func put(_ p: V, _ list: inout [[V]]) {
                let k = Int(p.y/Self.slice)
                if p.y >= 0, k < count, hypotf(p.x,p.z) < 4 {list[k].append(p)}
            }
            // Triangles are long on a straight twig, so their middles count as well.
            let v = grove.wood.vertices, order = grove.wood.indices
            func at(_ i: UInt32) -> V {let p = v[Int(i)].position;return V(p.x,p.y,p.z)}
            for i in stride(from:0,to:grove.limbRanges.last!.wood,by:3) {
                let (a,b,c) = (at(order[i]),at(order[i+1]),at(order[i+2]))
                put(a,&wood);put((a+b)/2,&wood);put((b+c)/2,&wood)
            }
            for leaf in grove.leaves.vertices.map({LeafRecord($0)}) {
                for t: Float in [0,0.5,1] {put(leaf.anchor+leaf.pose.act(V(0,leaf.length*t,0)),&leaves)}
            }
            for leaf in Life(grove).leaves where leaf.limb >= 0 {for i in [1,7,13,16] {put(Life.corner(leaf,i),&leaves)}}
            (self.wood,self.leaves) = (wood,leaves)
        }
        static func between(_ low: Float, _ high: Float, _ list: [[V]], _ body: (V) -> Void) {
            let a = max(0,Int(low/slice)), b = min(list.count-1,Int(high/slice))
            if a <= b {for k in a...b {list[k].forEach(body)}}
        }
    }
    /// The nearest wood and leaf to the lens, and to the lines from it to the head, the back and the hips.
    static func room(_ view: ChaseView, _ near: Near, _ foot: V) -> (wood: Float, leaf: Float, line: Float, leafLine: Float) {
        let eye = view.eye-foot, chest = view.chest-foot
        let goals = [(Float(0.09),Float(0)),(0,0.03),(0,-0.03),(-0.08,0)].map {chest+view.up*$0+view.right*$1}
        let low = min(eye.y,chest.y)-0.35, high = max(eye.y,chest.y)+0.35
        func least(_ list: [[V]]) -> (Float,Float) {
            var lens: Float = 9, line: Float = 9
            Near.between(low,high,list) {p in
                let d = simd_distance(p,eye)
                lens = min(lens,d)
                guard d < 1.2 else {return}
                for goal in goals {
                    let way = goal-eye, along = simd_dot(p-eye,way)/simd_dot(way,way)
                    if along > 0 && along < 0.82 {line = min(line,simd_distance(p,eye+way*along))}
                }
            }
            return (lens,line)
        }
        let a = least(near.wood), b = least(near.leaves)
        return (a.0,b.0,a.1,b.1)
    }

    /// A run over two trees from behind and at full speed. Every piece of wood is always there, so none may come
    /// between the camera and the animal or touch the lens. `wild` turns back over each limb as soon as
    /// the rules allow, which no way past a limb is harder for.
    static func run(_ bark: Bark, seed: UInt32, wild: Bool) {
        var run = Ascent(.endless,seed:seed), last = run, places: [Int:(bark: Bark, near: Near)] = [:]
        var eyes = [V](), looks = [V](), hard = Set<Int>(), air = Set<Int>(), foot = V.zero, frames = 0, close = 0
        var near: Float = 9, far: Float = 0, side: Float = 0, high: Float = 0
        var least = [(value: Float, what: String)](repeating:(9,""),count:4), touched = [0,0,0,0]
        func place(_ number: Int, _ course: Course) -> (bark: Bark, near: Near) {
            if let there = places[number] {return there}
            let own = Bark(bark,course:course), made = (own,Near(own))
            places[number] = made
            return made
        }
        run.start()
        while run.tree < 2 && run.phase == .climbing {
            for _ in 0..<2 {last = run;_ = run.step(steer:wild ? back(run) : AuditDriver.steer(run))}
            let pose: ViewPose = {var p = ViewPose(from:last,to:run,blend:1);p.chase = 1;return p}()
            if last.tree != run.tree {foot += Flight.offset(top:last.climb.course.length,angle:last.crossingAngle!)}
            let own = place(run.tree,run.climb.course), axis = V(0,1,0)
            var flight: Flight?, other: (near: Near, foot: V)?, stand = foot
            if let air = pose.crossing, let next = run.next {
                let there = place(run.tree+1,next), leap = air.leap
                flight = Flight(leap,progress:air.progress,out:(own.bark.stance(leap.launch.angle,leap.launch.height)+ViewPose.eyeOffset,
                                                               there.bark.stance(leap.landing.angle,leap.landing.height)+ViewPose.eyeOffset),slope:Flight.slope(own.bark,leap.launch))
                let way = Flight.offset(top:run.climb.course.length,angle:leap.landing.angle)
                other = (there.near,flight!.arrived ? .zero : way)
                if flight!.arrived {stand += way}
            }
            let ground = flight?.arrived == true ? places[run.tree+1]!.bark : own.bark
            let radial = Course.radial(pose.angle), shift = pose.reaction, pitch = ViewPose.pitch+shift.w
            let eye = flight?.eye ?? radial*(ground.stance(pose.angle,pose.height)+ViewPose.eyeOffset+shift.z)+axis*(pose.height+shift.y)+Course.tangent(pose.angle)*shift.x
            let view = ChaseView(pose,flight:flight,bark:ground,eye:eye,forward:flight?.forward ?? axis*cos(pitch)-radial*sin(pitch),
                                 up:flight?.up ?? radial*cos(pitch)+axis*sin(pitch),right:flight?.right ?? Course.tangent(pose.angle))
            // A blow and a slip are meant to be felt.
            if run.slip != nil || pose.reaction != .zero {hard.insert(eyes.count)}
            if flight != nil {air.insert(eyes.count)}
            eyes.append(view.eye+stand)
            looks.append(view.forward)
            frames += 1
            let to = view.chest-view.eye, tall = ViewPose.projectionScale(aspect:0.46), deep = simd_dot(to,view.forward)
            if flight == nil {(near,far) = (min(near,simd_length(to)),max(far,simd_length(to)))}
            side = max(side,abs(simd_dot(to,view.right))/(deep*tall*0.46))
            high = max(high,abs(simd_dot(to,view.up))/(deep*tall))
            func look(_ near: Near, _ foot: V, _ whose: Int) {
                let r = room(view,near,foot)
                if r.wood < 0.5 && flight == nil {close += 1}
                for (i,x) in [r.wood,r.leaf,r.line,r.leafLine].enumerated() {
                    if x < least[i].value {
                        least[i] = (x,String(format:"%.2f m%@ on tree %d, the eye %.2f m from its axis at %.2f m",run.climb.height,pose.crossing.map {String(format:", %.2f of the leap",$0.progress)} ?? "",whose,
                                              hypotf(view.eye.x-foot.x,view.eye.z-foot.z),view.eye.y-foot.y))
                    }
                    if x < limits[i] {touched[i] += 1}
                }
            }
            look(own.near,flight?.arrived == true ? -Flight.offset(top:run.climb.course.length,angle:pose.crossing!.leap.landing.angle) : .zero,run.tree)
            if let other {look(other.near,other.foot,run.tree+1)}
        }
        var jolt: Float = 0, rough = 0, leap: Float = 0, sway: Float = 0
        for i in stride(from:1,to:eyes.count-1,by:1) where !(i-2...i+2).contains(where:hard.contains) {
            let change = simd_length(eyes[i+1]-eyes[i]*2+eyes[i-1])*60
            if (i-1...i+1).contains(where:air.contains) {leap = max(leap,change)} else if change > jolt {(jolt,rough) = (change,i)}
            sway = max(sway,simd_distance(looks[i+1],looks[i])*60)
        }
        print("Run",seed,wild ? "back over every limb:" : "from behind:",frames,"frames over",run.tree,"trees, hearts",run.hearts,run.metres,"m. Most change of speed",jolt,"m/s in frame",rough,"in the leap",leap,"m/s, of the look",sway,"rad/s. From the back",near,"to",far,"m, to the side",side,"with a limb within half a metre in",close,"frames")
        for (i,what) in ["wood at the lens","a leaf at the lens","wood before the animal","a leaf before it"].enumerated() {
            print("  least room for",what,least[i].value,"m at",least[i].what,"| under",limits[i],"in",touched[i],"frames")
        }
        expect(run.tree == 2,"the run from behind ends early")
        expect(jolt < 0.6,"the camera from behind jolts")
        expect(leap < 1.3,"the camera from behind jolts in the leap")
        expect(close > 100,"no limb came near, so nothing was tested")
        expect(near > 0.5 && far < 0.8,"the camera from behind comes too close or falls behind")
        expect(side < 0.75 && high < 0.85,"the squirrel leaves the picture in a run")
        expect(touched[0] == 0,"a limb touches the lens")
        expect(touched[2] == 0,"wood hides the squirrel")
        expect(touched[1] == 0,"a leaf lies on the lens")
        expect(touched[3] == 0,"a leaf hides the squirrel")
    }
    /// Metres that wood and leaves keep from the lens, and from the lines to the squirrel.
    static let limits: [Float] = [0.10,0.08,0.03,0.02]
    /// The pilot, but on open bark it turns back over the limb it has just left behind.
    static func back(_ run: Ascent) -> Float {
        let climb = run.climb, steer = AuditDriver.steer(run,lapses:false)
        guard run.crossing == nil, run.slip == nil else {return steer}
        let above = climb.boughs.map {$0.height-climb.height}.filter {$0 > -0.05}.min() ?? 9
        let below = climb.boughs.filter {$0.height < climb.height && climb.height-$0.height < 2.2}
        guard above > max(1.6,climb.speed*0.85),
              let left = below.min(by:{abs(Climb.wrap($0.angle-climb.angle)) < abs(Climb.wrap($1.angle-climb.angle))}) else {return steer}
        return max(-1,min(1,Climb.wrap(left.angle-climb.angle)*4))
    }

    /// The eye from the last second on one tree to the first on the next, at a rate that does not fit the ticks.
    /// Where the leap begins and where it ends no step may differ from its neighbours.
    static func seams(seed: UInt32, rate: Float, _ bark: Bark) {
        var run = Ascent(.endless,seed:seed), last = run, foot = V.zero, tick = 0
        run.start()
        while run.climb.height < run.climb.course.length-1.5 {last = run;_ = run.step(steer:AuditDriver.steer(run));tick += 1}
        let trees = [run.climb.course,Forest(seed:seed).tree(1)].map {Bark(bark,course:$0)}
        var worst: (step: Float, where: Float) = (0,0), seam: Float = 0
        for behind in [false,true] {
            var run = run, last = last, tick = tick, eyes = [(eye: V, at: Float)](), now = Float(tick), landed = 0
            foot = .zero
            while landed < 40 {
                now += Climb.Tuning.ticksPerSecond/rate
                while Float(tick) < now {last = run;_ = run.step(steer:AuditDriver.steer(run));tick += 1}
                var pose = ViewPose(from:last,to:run,blend:now-Float(tick)+1)
                pose.chase = behind ? 1 : 0
                if run.tree > 0 {landed += 1}
                let way = Flight.offset(top:trees[0].course.length,angle:pose.crossing?.leap.landing.angle ?? run.cameFrom ?? 0)
                let own = pose.crossing == nil && run.tree > 0 ? trees[1] : trees[0], radial = Course.radial(pose.angle), axis = V(0,1,0)
                let flight = pose.crossing.map {air in Flight(air.leap,progress:air.progress,
                    out:(trees[0].stance(air.leap.launch.angle,air.leap.launch.height)+ViewPose.eyeOffset,trees[1].stance(air.leap.landing.angle,air.leap.landing.height)+ViewPose.eyeOffset),slope:Flight.slope(trees[0],air.leap.launch))}
                let shift = pose.reaction, pitch = ViewPose.pitch+shift.w
                var eye = flight?.eye ?? radial*(own.stance(pose.angle,pose.height)+ViewPose.eyeOffset+shift.z)+axis*(pose.height+shift.y)
                if behind {
                    eye = ChaseView(pose,flight:flight,bark:flight?.arrived == true ? trees[1] : own,eye:eye,forward:flight?.forward ?? axis*cos(pitch)-radial*sin(pitch),
                                    up:flight?.up ?? radial*cos(pitch)+axis*sin(pitch),right:flight?.right ?? Course.tangent(pose.angle)).eye
                }
                foot = flight?.arrived == true || pose.crossing == nil && run.tree > 0 ? way : .zero
                eyes.append((eye+foot,pose.crossing?.progress ?? (run.tree > 0 ? 2 : -1)))
            }
            for i in 1..<eyes.count-1 {
                let edge = simd_length(eyes[i+1].eye-eyes[i].eye*2+eyes[i-1].eye)
                if edge > worst.step {worst = (edge,eyes[i].at)}
                // The three pictures about the edge and those about the landing.
                func ends(_ k: Int) -> Bool {(eyes[k].at < 0) != (eyes[k+1].at < 0) || (eyes[k].at < 1.5) != (eyes[k+1].at < 1.5)}
                if ends(i-1) || ends(i) {seam = max(seam,edge)}
            }
        }
        print("At",rate,"pictures a second the step of the eye changes by at most",worst.step*1000,"mm, at",worst.where,"and where the leap begins and ends by",seam*1000)
        expect(seam < 0.006,"the leap begins or ends with a jerk at \(rate) pictures a second")
    }

    /// Wood that the path can come near, thinned to what matters at a hand's width.
    static func near(_ grove: Grove) -> [V] {
        (grove.trunk.vertices.enumerated().filter {$0.offset%5 == 0}.map(\.element)+grove.wood.vertices).compactMap {
            let p = V($0.position.x,$0.position.y,$0.position.z)
            return hypotf(p.x,p.z) < 6.5 && p.y > 0.5 ? p : nil
        }
    }
}
