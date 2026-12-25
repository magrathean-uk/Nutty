import MetalKit
import simd

/// The places on one tree where a robin could sit, with the twigs for them.
struct RobinPerches {
    let list: [Robin.Perch]
    let length: Float
    private let vertices, indices: MTLBuffer?
    private let parts: [(offset: Int, count: Int)]
    var buffers: [MTLBuffer] {[vertices,indices].compactMap {$0}}

    init(_ device: MTLDevice, _ grove: Grove) throws {
        list = Robin.perches(grove)
        length = grove.bark.course.length
        var mesh = OakMesh(), parts: [(offset: Int, count: Int)] = []
        for perch in list {
            let first = mesh.indices.count
            Self.tube(perch.line,from:0,whole:perch.line.count-1,seat:perch.share,sides:11,&mesh)
            for fork in perch.forks {
                Self.tube(fork.line,from:Float(fork.from)/Float(perch.line.count-1),whole:0,seat:perch.share,sides:7,&mesh)
            }
            parts.append((first*4,mesh.indices.count-first))
        }
        self.parts = parts
        guard !mesh.indices.isEmpty else {(vertices,indices) = (nil,nil);return}
        guard let v = device.makeBuffer(bytes:mesh.vertices,length:mesh.vertices.count*MemoryLayout<OakVertex>.stride),
              let i = device.makeBuffer(bytes:mesh.indices,length:mesh.indices.count*4) else {throw Renderer.Failure.noBuffer}
        v.label = "Twigs for a robin"
        i.label = "Twigs for a robin, indices"
        (vertices,indices) = (v,i)
    }

    /// The bend at each ring goes into the place's w: 1 where the bird sits.
    private static func tube(_ line: [SIMD4<Float>], from: Float, whole: Int, seat: Float, sides: Int, _ mesh: inout OakMesh) {
        typealias V = SIMD3<Float>
        func at(_ i: Int) -> V {V(line[i].x,line[i].y,line[i].z)}
        let base = UInt32(mesh.vertices.count)
        var side = simd_normalize(simd_cross(at(1)-at(0),V(0.3,1,0.2))), far: Float = 0
        for i in line.indices {
            let t = simd_normalize(at(min(line.count-1,i+1))-at(max(0,i-1)))
            side = simd_normalize(side-t*simd_dot(side,t))
            let other = simd_cross(t,side)
            if i > 0 {far += simd_distance(at(i),at(i-1))}
            let share = whole > 0 ? Float(i)/Float(whole) : from, bend = (share/seat)*(share/seat)
            for k in 0...sides {
                let a = 2 * .pi*Float(k)/Float(sides), n = side*cos(a)+other*sin(a)
                // Not quite round.
                let r = line[i].w*(1+0.07*cos(2*a+Float(i)*0.3)+0.04*cos(3*a))
                var v = OakVertex(at(i)+n*r,n,SIMD2(Float(k)/Float(sides),far*1000),occlusion:whole > 0 ? 0.45+0.55*min(1,far/0.02) : 1)
                v.position.w = bend
                mesh.vertices.append(v)
            }
        }
        let row = UInt32(sides+1)
        for i in 0..<UInt32(line.count-1) {for k in 0..<UInt32(sides) {
            let a = base+i*row+k
            mesh.indices += [a,a+1,a+row+1,a,a+row+1,a+row]
        }}
        // A closed end, a little rounded.
        let end = base+UInt32(line.count-1)*row, tip = UInt32(mesh.vertices.count), n = simd_normalize(at(line.count-1)-at(line.count-2))
        var v = OakVertex(at(line.count-1)+n*line.last!.w*0.6,n,SIMD2(0,far*1000))
        v.position.w = mesh.vertices.last!.position.w
        mesh.vertices.append(v)
        for k in 0..<UInt32(sides) {mesh.indices += [end+k,end+k+1,tip]}
    }

    func draw(_ e: some ForestDrawing, _ i: Int, foot: SIMD3<Float>, bend: SIMD3<Float>) {
        guard let vertices, let indices else {return}
        var place = Placement.on(ForestFrame.line(foot))
        (place.origin,place.tone) = (F4(foot,1),F4(bend,0))
        e.mesh(vertices,offset:0,place:place,wind:nil)
        e.indexed(indices,count:parts[i].count,type:.uint32,offset:parts[i].offset,base:0)
    }
}

/// When a robin first took notice and when it left. It is worked out from the height and the pace at the
/// moment the squirrel came too near, so that every rate of pictures shows the same. That it has gone
/// must be remembered: the squirrel may stop below its twig.
struct RobinWatch {
    struct Visit {
        /// Which perch, or none on this tree.
        var perch: Int?
        var alarm, flight: Float?
        var time: Float, height: Float
    }
    private var visits: [Int:Visit] = [:]
    private var wood: UInt32 = 0

    /// How far below it the squirrel is when it takes notice and when it leaves. A fast one sends it off sooner,
    /// and it hears one that comes up the far side of the trunk later.
    static func reach(speed: Float, across: Float) -> (alarm: Float, flight: Float) {
        let seen = 1-0.45*min(1,max(0,(abs(across)-1.3)/0.6))
        return ((1.6+0.85*speed)*seen,(1.0+0.38*speed)*seen)
    }

    mutating func visit(_ perches: RobinPerches, tree: Int, pose: ViewPose) -> Visit {
        if pose.wood != wood {(visits,wood) = ([:],pose.wood)}
        let here = tree == pose.tree
        var visit = visits[tree]
        // Another run, or a picture from anywhere: begin afresh.
        if let old = visit, pose.time < old.time-0.001 || pose.time > old.time+1.5 || (here && pose.height < old.height-1) {visit = nil}
        var now = visit ?? Visit(perch:Robin.resident(perches.list,tree:tree,wood:pose.wood) {perch in
            let way = here ? perch.height-pose.height : perch.height+pose.course.length-pose.height
            return pose.climbed+way/3
        },alarm:nil,flight:nil,time:pose.time,height:pose.height)
        now.time = pose.time
        if here {
            now.height = pose.height
            if let i = now.perch, now.flight == nil {
                let perch = perches.list[i], speed = max(0.5,pose.speed), gap = perch.height-pose.height
                let reach = Self.reach(speed:speed,across:Climb.wrap(perch.angle-pose.angle))
                if now.alarm == nil && gap < reach.alarm {now.alarm = pose.time-(reach.alarm-gap)/speed}
                if gap < reach.flight {now.flight = pose.time-(reach.flight-gap)/speed}
            }
        }
        visits[tree] = now
        if visits.count > 6 {visits = visits.filter {abs($0.key-pose.tree) < 3}}
        return now
    }
}

/// Draws the one robin of a tree. Nothing is done for it while it is out of the picture.
final class RobinModel: ScenePart {
    private static let copies = 24, wide = (near:7,far:3), high = (near:15,far:7)
    private let shape = Robin.Shape()
    private let clumps: [RobinBody.Clump], bare: Int
    private let vertices, indices, strands, blade, coarse: MTLBuffer
    private let ribbons: [Int:MTLBuffer]
    private let rigs: [MTLBuffer]
    /// The bee is drawn with the first two as well.
    let skin, barbs: MTLRenderPipelineState
    private let quill, twig: MTLRenderPipelineState
    private let skinShade, quillShade, twigShade: MTLRenderPipelineState
    private var turn = 0
    private var written: [SIMD4<Float>] = []
    private var watch = RobinWatch()
    /// The robin of the tree under the paws, for the sound: where it sits, the seed that `Robin.phrases` takes, and when
    /// it fell silent and left, in the seconds of the forest clock.
    private(set) var singer: (place: SIMD3<Float>, seed: UInt32, alarm: Float?, flight: Float?)?
    /// Set by the tests: the only moment there is, for close views and films.
    var staged: (perch: Int, moment: Robin.Moment)?
    /// Off, the climb goes on exactly as with it.
    var isOn = true
    /// Off, it throws no shade. For the tests, which look at the shade alone.
    var shades = true

    var pipelines: [MTLRenderPipelineState] {[skin,barbs,quill,twig,skinShade,quillShade,twigShade]}
    var buffers: [MTLBuffer] {[vertices,indices,strands,blade,coarse]+ribbons.values+rigs}

    init(_ kit: SceneKit) throws {
        let body = RobinBody()
        (clumps,bare) = (body.clumps,body.bare)
        vertices = try kit.buffer(body.mesh.vertices,"Robin")
        indices = try kit.buffer(body.mesh.indices,"Robin indices")
        strands = try kit.buffer(body.strands,"Robin barbs")
        func sheet(_ wide: Int, _ high: Int) throws -> MTLBuffer {
            var list: [UInt16] = []
            for y in 0..<high-1 {for x in 0..<wide-1 {
                let a = UInt16(y*wide+x), b = a+UInt16(wide)
                list += [a,a+1,b+1,a,b+1,b]
            }}
            return try kit.buffer(list,"Robin blade \(wide)")
        }
        blade = try sheet(Self.wide.near,Self.high.near)
        coarse = try sheet(Self.wide.far,Self.high.far)
        var ribbons: [Int:MTLBuffer] = [:]
        for steps in [1,2,3] {
            var list: [UInt16] = []
            for i in 0..<RobinBody.clump {
                for k in 0..<steps {
                    let a = UInt16(i*(2*steps+1)+k*2)
                    list += k < steps-1 ? [a,a+1,a+3,a,a+3,a+2] : [a,a+1,a+2]
                }
            }
            ribbons[steps] = try kit.buffer(list,"Robin ribbons \(steps)")
        }
        self.ribbons = ribbons
        let room = 1+RobinBody.Bone.allCases.count*3+(12+2*shape.wing.count)*5+clumps.count
        rigs = try (0..<Self.copies).map {_ in try kit.buffer([SIMD4<Float>](repeating:.zero,count:room),"Robin bones")}
        skin = try kit.pipeline("robinVertex","robinPixel")
        barbs = try kit.pipeline("robinBarbVertex","strandPixel")
        quill = try kit.pipeline("robinQuillVertex","robinQuillPixel")
        twig = try kit.pipeline("robinTwigVertex","robinTwigPixel")
        skinShade = try kit.pipeline("robinDepth")
        quillShade = try kit.pipeline("robinQuillDepth")
        twigShade = try kit.pipeline("robinTwigDepth")
    }

    /// `after` is the pipeline to go back to: that of the wood, or of the sun's map when `shadow` is set.
    func draw(_ e: some ForestDrawing, trees: [(perches: RobinPerches, number: Int, foot: SIMD3<Float>)], pose: ViewPose, frame: ForestFrame,
              volume: ClipVolume?, height: Int, shadow: Bool, after: MTLRenderPipelineState) {
        guard isOn, pose.menu < 1 else {singer = nil;return}
        if shadow && !shades {return}
        for tree in trees where !tree.perches.list.isEmpty {
            let index: Int
            var moment = Robin.Moment(time:pose.time,squirrel:Course.radial(pose.angle)*(Course.radius+0.06)+SIMD3(0,pose.height,0),still:pose.reduced)
            if let staged {
                guard tree.number == pose.tree, tree.perches.list.indices.contains(staged.perch) else {continue}
                index = staged.perch
                moment = staged.moment
            } else {
                let visit = watch.visit(tree.perches,tree:tree.number,pose:pose)
                if tree.number == pose.tree {
                    singer = visit.perch.map {(tree.perches.list[$0].place,tree.perches.list[$0].seed,visit.alarm,visit.flight)}
                }
                guard let perch = visit.perch else {continue}
                index = perch
                if let alarm = visit.alarm {moment.alarm = pose.time-alarm}
                if let flight = visit.flight {moment.flight = max(0,pose.time-flight)}
            }
            let perch = tree.perches.list[index], eye = SIMD3(frame.eyeTime.x,frame.eyeTime.y,frame.eyeTime.z)
            // It sits on the tree as that has grown. All of the bird turns with its perch.
            let trunk = frame.trunk(at:tree.foot), stand = trunk.stiff(tree.foot.y+perch.place.y)
            func there(_ p: SIMD3<Float>) -> SIMD3<Float> {let q = stand*F4(tree.foot+p,1);return SIMD3(q.x,q.y,q.z)}
            let pixels = Float(height)*0.5/frame.upY.w, off = simd_distance(eye,there(perch.place))
            // The twig stays when the bird has left.
            let gone = moment.flight.map {$0 > Robin.gone} ?? false
            let twigSeen = pixels*0.006/off > 0.7 && volume?.touches(there(perch.place),SIMD3(repeating:0.32)) != false
            if !twigSeen && moment.flight == nil && pixels*0.14/off < 3 {continue}
            if !twigSeen && (moment.flight == nil || gone) {continue}
            let now = Robin.pose(moment,on:perch,model:shape)
            if twigSeen {
                e.pipeline(shadow ? twigShade : twig)
                tree.perches.draw(e,index,foot:tree.foot,bend:now.twig)
            }
            let middle = there(now.middle), far = max(0.05,simd_distance(eye,middle)), scale = pixels/far
            if !gone && scale*0.14 > 3 && volume?.touches(middle,SIMD3(repeating:now.spread > 0.2 ? 0.14 : 0.09)) != false {
                bird(e,now,stand:stand*simd_float4x4(F4(1,0,0,0),F4(0,1,0,0),F4(0,0,1,0),F4(tree.foot,1)),eye:eye,scale:scale,shadow:shadow)
            }
            e.pipeline(after)
        }
    }

    private func bird(_ e: some ForestDrawing, _ now: Robin.Pose, stand: simd_float4x4, eye: SIMD3<Float>, scale: Float, shadow: Bool) {
        var rows: [SIMD4<Float>] = [SIMD4(now.puff,now.breath,now.throat,0)]
        rows.reserveCapacity(2000)
        for bone in now.bones {
            let t = (stand*bone).transpose
            rows += [t.columns.0,t.columns.1,t.columns.2]
        }
        func at(_ p: F4) -> F4 {var q = stand*F4(p.x,p.y,p.z,1);q.w = p.w;return q}
        func way(_ d: F4) -> F4 {var q = stand*F4(d.x,d.y,d.z,0);q.w = d.w;return q}
        // The outermost first: they hide most of the others.
        for q in now.quills.reversed() {rows += [at(q.rows.0),at(q.rows.1),at(q.rows.2),way(q.rows.3),way(q.rows.4)]}
        let first = rows.count
        let steps = scale > 9000 ? 3 : scale > 700 ? 2 : 1
        var hairs = 0
        if !shadow {hairs = choose(&rows,eye:eye,scale:scale)}
        if rows != written {
            turn = (turn+1)%Self.copies
            rows.withUnsafeBytes {rigs[turn].contents().copyMemory(from:$0.baseAddress!,byteCount:$0.count)}
            written = rows
        }
        let rig = rigs[turn], count = rows.count-first
        if count > 0 {
            e.pipeline(barbs)
            e.mesh(strands,offset:0,place:Placement(spin:F4(Float(steps),0,0,0),part:[6,UInt32(first),0,0]),wind:rig)
            e.indexed(ribbons[steps]!,count:hairs*(steps*6-3),type:.uint16,offset:0,base:0,instances:count)
        }
        e.pipeline(shadow ? skinShade : skin)
        e.mesh(vertices,offset:0,place:Placement(),wind:rig)
        e.indexed(indices,count:shadow ? bare : indices.length/4,type:.uint32,offset:0,base:0)
        // The long feathers cut their own rims, so they come last and are spared where something covers them.
        e.pipeline(shadow ? quillShade : quill)
        let near = scale > 900 && !shadow, wide = near ? Self.wide.near : Self.wide.far, high = near ? Self.high.near : Self.high.far
        e.mesh(blade,offset:0,place:Placement(spin:F4(Float(wide),Float(high),0,0)),wind:rig)
        e.indexed(near ? blade : coarse,count:(wide-1)*(high-1)*6,type:.uint16,offset:0,base:0,instances:now.quills.count)
    }

    /// Adds a row for each clump on this side of the bird and says how many barbs of each to draw. A barb
    /// is about a pixel wide: from afar fewer and wider ones cover the same.
    private func choose(_ rows: inout [SIMD4<Float>], eye: SIMD3<Float>, scale: Float) -> Int {
        var most: Float = 0
        for (i,c) in clumps.enumerated() {
            let a = 1+Int(c.bones & 15)*3
            let p = SIMD4(c.place,1), n = SIMD4(c.way,0)
            let place = SIMD3((rows[a]*p).sum(),(rows[a+1]*p).sum(),(rows[a+2]*p).sum())
            let way = SIMD3((rows[a]*n).sum(),(rows[a+1]*n).sum(),(rows[a+2]*n).sum())
            let to = eye-place, facing = simd_dot(way,to)/max(0.01,simd_length(to)), spread = max(0,1-simd_length_squared(c.way)).squareRoot()
            // The neck may turn a clump that hangs on two bones, so those get some room.
            if facing+spread < (c.bones >> 8 > 0 ? -0.50 : -0.15) {continue}
            let share = max(0.06,min(1,c.width*scale/1.20)), wider = pow(1/share,0.90)
            let hairs = share*Float(RobinBody.clump)
            most = max(most,hairs)
            rows.append(SIMD4(Float(i),hairs,wider,0))
        }
        return min(RobinBody.clump,Int(most.rounded(.up)))
    }
}
