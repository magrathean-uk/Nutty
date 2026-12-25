import Foundation
import simd

/// The camera behind the squirrel over many woods, at the usual pace and at the hard one, with a pilot who runs on and with
/// one who turns back over every limb. FlightChecks looks closely at three woods, this one looks for the rare pair of
/// limbs that none of them has. Built and run by Tools/chase.sh, with the limits of FlightChecks.
@main struct ChaseChecks {
    typealias V = SIMD3<Float>
    /// Wood and leaves near the trunk, by slices of a tenth of a metre from the foot up.
    struct Near {
        /// With the limb that it grows on, or -1.
        typealias Point = (at: V, limb: Int)
        var wood: [[Point]], leaves: [[Point]]
        static let slice: Float = 0.1
        init(_ bark: Bark) {
            let grove = Grove(bark:bark), count = Int((bark.course.length+4)/Self.slice)
            var wood = [[Point]](repeating:[],count:count), leaves = wood, limb = 0
            func put(_ p: V, _ list: inout [[Point]]) {
                let k = Int(p.y/Self.slice)
                if p.y >= 0, k < count, hypotf(p.x,p.z) < 4 {list[k].append((p,limb))}
            }
            // Triangles are long on a straight twig, so their middles count as well.
            let v = grove.wood.vertices, order = grove.wood.indices
            func at(_ i: UInt32) -> V {let p = v[Int(i)].position;return V(p.x,p.y,p.z)}
            for i in stride(from:0,to:grove.limbRanges.last!.wood,by:3) {
                while limb < grove.limbRanges.count && i >= grove.limbRanges[limb].wood {limb += 1}
                let (a,b,c) = (at(order[i]),at(order[i+1]),at(order[i+2]))
                put(a,&wood);put((a+b)/2,&wood);put((b+c)/2,&wood)
            }
            // The order of the leaves names each of them several times, and in one piece for each limb.
            var last = [Int](repeating:-1,count:grove.leaves.vertices.count), from = 0
            for (i,range) in grove.limbRanges.enumerated() {
                for k in from..<range.leaves {last[Int(grove.leaves.indices[k])] = i}
                from = range.leaves
            }
            for (i,leaf) in grove.leaves.vertices.map({LeafRecord($0)}).enumerated() {
                limb = last[i]
                for t: Float in [0,0.5,1] {put(leaf.anchor+leaf.pose.act(V(0,leaf.length*t,0)),&leaves)}
            }
            for leaf in Life(grove).leaves where leaf.limb >= 0 {limb = leaf.limb;for i in [1,7,13,16] {put(Life.corner(leaf,i),&leaves)}}
            (self.wood,self.leaves) = (wood,leaves)
        }
        static func between(_ low: Float, _ high: Float, _ list: [[Point]], without gone: [Int], _ body: (V) -> Void) {
            let a = max(0,Int(low/slice)), b = min(list.count-1,Int(high/slice))
            if a <= b {for k in a...b {for p in list[k] where !gone.contains(p.limb) {body(p.at)}}}
        }
    }
    /// The nearest wood and leaf to the lens, and to the lines from it to the head, the back and the hips.
    static func room(_ view: ChaseView, _ near: Near, _ foot: V, without gone: [Int]) -> (wood: Float, leaf: Float, line: Float, leafLine: Float) {
        let eye = view.eye-foot, chest = view.chest-foot
        let goals = [(Float(0.09),Float(0)),(0,0.03),(0,-0.03),(-0.08,0)].map {chest+view.up*$0+view.right*$1}
        let low = min(eye.y,chest.y)-0.35, high = max(eye.y,chest.y)+0.35
        func least(_ list: [[Near.Point]]) -> (Float,Float) {
            var lens: Float = 9, line: Float = 9
            Near.between(low,high,list,without:gone) {p in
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


    struct Frame {let pose: ViewPose, flight: Flight?, ground: Bark, eye, ahead, up, right, stand: V
        let near: Near?, other: Near?, foot, otherFoot: V, hard: Bool, metres: Float, tree: Int}
    struct Film {var name = "", frames: [Frame] = []}
    struct Look {var jolt: Float = 0, at = 0, lens: Float = 9, lensAt = 0, leaf: Float = 9, line: Float = 9, leafLine: Float = 9, side: Float = 0, high: Float = 0, near: Float = 9, far: Float = 0, leap: Float = 0, sway: Float = 0, rough = 0, seen: Double = 0, count = 0}

    static func film(_ bark: Bark, _ seed: UInt32, _ tempo: Tempo, wild: Bool, places: [(Bark,Near?)]) -> Film {
        var out = Film(name:"\(seed) \(tempo) \(wild ? "wild" : "plain")")
        var run = Ascent(.endless,seed:seed,tempo:tempo), last = run, foot = V.zero
        run.start()
        while run.tree < 2 && run.phase == .climbing {
            for _ in 0..<2 {last = run;_ = run.step(steer:wild ? back(run) : AuditDriver.steer(run))}
            if run.tree >= 2 {break}
            let pose: ViewPose = {var p = ViewPose(from:last,to:run,blend:1);p.chase = 1;return p}()
            if last.tree != run.tree {foot += Flight.offset(top:last.climb.course.length,angle:last.crossingAngle!)}
            let own = places[run.tree], axis = V(0,1,0)
            var flight: Flight?, other: Near?, otherFoot = V.zero, stand = foot, ground = own.0
            if let air = pose.crossing {
                let there = places[run.tree+1], leap = air.leap
                flight = Flight(leap,progress:air.progress,out:(own.0.stance(leap.launch.angle,leap.launch.height)+ViewPose.eyeOffset,
                                there.0.stance(leap.landing.angle,leap.landing.height)+ViewPose.eyeOffset),slope:Flight.slope(own.0,leap.launch))
                let way = Flight.offset(top:run.climb.course.length,angle:leap.landing.angle)
                (other,otherFoot) = (there.1,flight!.arrived ? .zero : way)
                if flight!.arrived {stand += way;ground = there.0}
            }
            let radial = Course.radial(pose.angle), shift = pose.reaction, pitch = ViewPose.pitch+shift.w
            let eye = flight?.eye ?? radial*(ground.stance(pose.angle,pose.height)+ViewPose.eyeOffset+shift.z)+axis*(pose.height+shift.y)+Course.tangent(pose.angle)*shift.x
            let ownFoot = flight?.arrived == true ? -Flight.offset(top:run.climb.course.length,angle:pose.crossing!.leap.landing.angle) : V.zero
            out.frames.append(Frame(pose:pose,flight:flight,ground:ground,eye:eye,ahead:flight?.forward ?? axis*cos(pitch)-radial*sin(pitch),
                up:flight?.up ?? radial*cos(pitch)+axis*sin(pitch),right:flight?.right ?? Course.tangent(pose.angle),stand:stand,near:own.1,other:other,foot:ownFoot,otherFoot:otherFoot,
                hard:run.slip != nil || pose.reaction != .zero,metres:run.climb.height,tree:run.tree))
        }
        return out
    }
    static func view(_ f: Frame) -> ChaseView {ChaseView(f.pose,flight:f.flight,bark:f.ground,eye:f.eye,forward:f.ahead,up:f.up,right:f.right)}

    static func judge(_ film: Film, wood: Bool) -> Look {
        var l = Look(), eyes = [V](), looks = [V]()
        for (i,f) in film.frames.enumerated() {
            let v = view(f)
            eyes.append(v.eye+f.stand);looks.append(v.forward)
            let to = v.chest-v.eye, tall = ViewPose.projectionScale(aspect:0.46), deep = simd_dot(to,v.forward)
            if f.flight == nil {l.near = min(l.near,simd_length(to));l.far = max(l.far,simd_length(to))}
            l.side = max(l.side,abs(simd_dot(to,v.right))/(deep*tall*0.46))
            l.high = max(l.high,abs(simd_dot(to,v.up))/(deep*tall))
            func look(_ n: Near?, _ foot: V, _ gone: [Int]) {
                guard wood, let n else {return}
                let r = room(v,n,foot,without:gone)
                if r.wood < l.lens {(l.lens,l.lensAt) = (r.wood,i)}
                l.leaf = min(l.leaf,r.leaf);l.line = min(l.line,r.line);l.leafLine = min(l.leafLine,r.leafLine)
            }
            look(f.near,f.foot,f.pose.broken.map(\.limb));look(f.other,f.otherFoot,[])
            // How many metres of rows ahead are on the screen, as a mean.
            if f.flight == nil {
                for limb in f.pose.boughs where limb.height > f.pose.height+0.3 && limb.height < f.pose.height+8 {
                    let p = Course.radial(limb.angle)*(Course.radius+0.05)+V(0,limb.height,0)-v.eye, d = simd_dot(p,v.forward)
                    l.count += 1
                    if d > 0 && abs(simd_dot(p,v.right)) < d*tall*0.46 && abs(simd_dot(p,v.up)) < d*tall && Climb.wrap(limb.angle-atan2(v.eye.x,v.eye.z)).magnitude < 1.45 {l.seen += 1}
                }
            }
        }
        let hard = film.frames.map(\.hard)
        for i in 1..<max(2,eyes.count-1) where eyes.count > 3 {
            if (max(0,i-2)...min(eyes.count-1,i+2)).contains(where:{hard[$0]}) {continue}
            let change = simd_length(eyes[i+1]-eyes[i]*2+eyes[i-1])*60
            if (i-1...i+1).contains(where:{film.frames[$0].flight != nil}) {l.leap = max(l.leap,change)}
            else {if change > l.jolt {(l.jolt,l.at) = (change,i)};if change >= 0.6 {l.rough += 1}}
            l.sway = max(l.sway,simd_distance(looks[i+1],looks[i])*60)
        }
        return l
    }

    static func main() {
        let args = CommandLine.arguments, bark = Bark(Bundle(path:args[1])!), first = args.count > 2 ? UInt32(args[2])! : 1, last = args.count > 3 ? UInt32(args[3])! : 40
        guard bark.complete, first <= last else {print("usage: chase <Assets> [first seed] [last seed]");exit(2)}
        let jobs = (first...last).flatMap {s in [Tempo.standard,.hard].map {(s,$0)}}
        // Each wood has its own place, so that they need not wait for each other.
        nonisolated(unsafe) let found = UnsafeMutablePointer<[(String,Look,Int)]>.allocate(capacity:jobs.count)
        found.initialize(repeating:[],count:jobs.count)
        DispatchQueue.concurrentPerform(iterations:jobs.count) {j in
            let (seed,tempo) = jobs[j], forest = Forest(seed:seed,tempo:tempo)
            let places: [(Bark,Near?)] = (0..<3).map {let b = Bark(bark,course:forest.tree($0));return (b,Near(b))}
            for wild in [false,true] {
                let film = film(bark,seed,tempo,wild:wild,places:places)
                found[j].append((film.name,judge(film,wood:true),film.frames.count))
            }
        }
        let all = jobs.indices.flatMap {found[$0]}, frames = all.reduce(0) {$0+$1.2}
        var failures = 0
        func expect(_ what: String, most: Bool, _ limit: Float, _ key: (Look) -> Float) {
            let worst = all.max {most ? key($0.1) < key($1.1) : key($0.1) > key($1.1)}!, value = key(worst.1)
            let bad = all.filter {most ? !(key($0.1) < limit) : !(key($0.1) >= limit)}
            print(bad.isEmpty ? "  " : "FAIL",what,value,most ? "below" : "from",limit,"in",worst.0,bad.isEmpty ? "" : "and in all \(bad.count) runs")
            failures += bad.count
        }
        print(all.count,"runs from behind,",frames,"frames")
        // The limits are those of FlightChecks.
        expect("change of speed in a sixtieth",most:true,0.6) {$0.jolt}
        expect("the same in a leap",most:true,1.3) {$0.leap}
        expect("wood to the lens",most:false,0.10) {$0.lens}
        expect("a leaf to the lens",most:false,0.08) {$0.leaf}
        expect("wood to the line of sight",most:false,0.03) {$0.line}
        expect("a leaf to the line of sight",most:false,0.02) {$0.leafLine}
        expect("the animal to the side",most:true,0.75) {$0.side}
        expect("the animal up or down",most:true,0.85) {$0.high}
        expect("from the back at least",most:false,0.5) {$0.near}
        expect("from the back at most",most:true,0.8) {$0.far}
        if all.contains(where:{$0.2 < 1000}) {failures += 1;print("FAIL a run ends before it has begun")}
        print(failures == 0 ? "The camera from behind passed" : "The camera from behind failed \(failures) times")
        exit(failures == 0 ? 0 : 1)
    }
}
