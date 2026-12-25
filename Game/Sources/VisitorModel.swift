import MetalKit
import simd

/// Draws the visitor of a tree, if it has one. Nothing is done for it while it is out of the picture.
/// The other squirrel shares the player's mesh and hair; the marten has a file of its own.
final class VisitorModel: ScenePart {
    typealias V = SIMD3<Float>
    private static let copies = 12
    private let squirrel, marten: SquirrelModel
    private let nut: (vertices: MTLBuffer, indices: MTLBuffer)
    private let nuts: [MTLBuffer]
    private let skin, sheet: MTLRenderPipelineState
    /// The soft shade it lays on the wood: a sheet that lies on it, worked out here corner by corner.
    private static let grid = (across:25,along:41)
    private let order: MTLBuffer
    private let sheets: [MTLBuffer]
    private var turn = 0, laid = 0
    private var watch = VisitorWatch()
    /// Worked out for the sun's map and used again for the picture.
    private var last: (key: [Float], pose: Visitor.Pose)?
    /// Heights on a tree where some other animal is, for whoever else draws one. Nobody comes near them.
    var taken: (Int) -> [Float] = {_ in []}
    /// Set by the tests: the only moment there is, for close views and films.
    var staged: (place: Int, moment: Visitor.Moment)?
    /// Who is on the tree that is climbed, for the sound: its place, whether it has food, since when it is alarmed
    /// and when it was last looked at. The marten may be there before one can see it.
    private(set) var present: (place: Visitor.Place, fed: Bool, alarm: Float?, time: Float)?
    /// Off, the climb goes on exactly as with it.
    var isOn = true

    var pipelines: [MTLRenderPipelineState] {[sheet]}
    /// What the other squirrel shares with the player's comes twice, which does no harm.
    var buffers: [MTLBuffer] {squirrel.buffers+marten.buffers+[nut.vertices,nut.indices,order]+nuts+sheets}

    init(_ kit: SceneKit, like own: SquirrelModel) throws {
        squirrel = try SquirrelModel(like:own,kit.device)
        marten = try SquirrelModel(kit.device,bundle:kit.bundle,asset:"Marten",resting:MartenRig.rest,small:MartenRig.scale,
                                   pipelines:(own.pipelines[0],own.pipelines[1]))
        skin = own.pipelines[0]
        sheet = try kit.pipeline("visitorShadeVertex","bodyShadePixel",blended:true)
        let mesh = Self.hazelnut()
        nut = (try kit.buffer(mesh.vertices,"Nut"),try kit.buffer(mesh.indices,"Nut indices"))
        nuts = try (0..<Self.copies).map {_ in try kit.buffer([F4](repeating:.zero,count:3),"Nut in the paws")}
        let (across,along) = Self.grid
        var list: [UInt16] = []
        for y in 0..<along-1 {for x in 0..<across-1 {
            let a = UInt16(y*across+x), b = a+UInt16(across)
            list += [a,a+1,b+1,a,b+1,b]
        }}
        order = try kit.buffer(list,"Shade of a visitor")
        sheets = try (0..<Self.copies).map {_ in try kit.buffer([F4](repeating:.zero,count:across*along*2),"Shade of a visitor, corners")}
    }

    /// A hazelnut 17 mm long, gnawed open at the point. Its colours are in it; the shell shines as a claw does.
    private static func hazelnut() -> OakMesh {
        var mesh = OakMesh()
        let around = 20, along = 14
        func packed(_ r: Float, _ g: Float, _ b: Float) -> Float {Float(Int(r)+Int(g)*256+Int(b)*65536)}
        func point(_ u: Float, _ v: Float) -> V {
            // From the blunt end to the hole at the point.
            let a = v*2.62, wide: Float = 0.0072*sin(a)*(1+0.10*cos(a)), ragged = v > 0.93 ? 0.0004*sin(u*2 * .pi*5) : 0
            return V(cos(u*2 * .pi)*wide,-0.0086*cos(a)+ragged,sin(u*2 * .pi)*wide*0.93)
        }
        for j in 0...along {
            for i in 0...around {
                let u = Float(i)/Float(around), v = max(0.002,Float(j)/Float(along)), p = point(u,v)
                var n = simd_cross(point(u,min(1,v+0.02))-point(u,max(0,v-0.02)),point(u+0.02,v)-point(u-0.02,v))
                n = simd_length(n) > 1e-12 ? simd_normalize(n) : simd_normalize(p)
                let streak = 0.90+0.10*sin(u*2 * .pi*9+sin(v*7)), foot: Float = v < 0.2 ? 1.25 : 1, gnawed = j >= along-1
                let colour = gnawed ? packed(206,178,132) : packed(min(255,112*streak*foot),min(255,70*streak*foot),min(255,42*streak*foot))
                mesh.vertices.append(OakVertex(p,n,SIMD2(0,colour),material:27,aux:[0,colour]))
            }
        }
        let row = UInt32(around+1)
        for j in 0..<UInt32(along) {for i in 0..<UInt32(around) {
            let a = j*row+i, b = a+row
            mesh.indices += [a,b,a+1,a+1,b,b+1]
        }}
        // The kernel shows in the hole.
        let first = UInt32(mesh.vertices.count), rim = UInt32(along)*row, pale = packed(226,208,170)
        mesh.vertices.append(OakVertex(V(0,0.0056,0),V(0,1,0),SIMD2(0,pale),material:27,aux:[0,pale]))
        for i in 0..<UInt32(around) {mesh.indices += [rim+i,first,rim+i+1]}
        return mesh
    }

    /// Each animal's own size and colour.
    private static func own(_ place: Visitor.Place) -> (beast: Visitor.Beast, tone: F4) {
        func share(_ salt: Int) -> Float {Visitor.draw(place.seed,salt)}
        guard place.kind == .squirrel else {return (.marten(0.94+0.12*share(20)),F4(1,1,1,1))}
        // From pale ginger to a brown that is nearly black.
        let tones: [F4] = [F4(1.22,1.10,0.86,0),F4(1.10,0.86,0.66,0),F4(0.62,0.54,0.50,0),F4(0.84,0.70,0.60,0)]
        return (.squirrel(0.90+0.16*share(20)),tones[min(3,Int(share(21)*4))])
    }

    /// `trees` are the one under the paws and any other in sight, each with its number and its foot. `after` is
    /// the pipeline to go back to: that of the wood, or of the sun's map when `shadow` is set.
    func draw(_ e: some ForestDrawing, trees: [(places: [Visitor.Place], number: Int, foot: V)], pose: ViewPose, frame: ForestFrame,
              volume: ClipVolume?, height: Int, shadow: Bool, after: MTLRenderPipelineState, soft: MTLDepthStencilState, solid: MTLDepthStencilState) {
        guard isOn, pose.menu < 1 else {return}
        let eye = V(frame.eyeTime.x,frame.eyeTime.y,frame.eyeTime.z)
        for tree in trees where !tree.places.isEmpty {
            var moment = Visitor.Moment(time:pose.time,player:Course.radial(pose.angle)*(Course.radius+0.06)+V(0,pose.height+0.1,0),still:pose.reduced)
            let index: Int
            var other = false
            if let staged {
                guard tree.number == pose.tree, tree.places.indices.contains(staged.place) else {continue}
                index = staged.place
                moment = staged.moment
            } else {
                let visit = watch.visit(tree.places,tree:tree.number,pose:pose,taken:taken(tree.number))
                guard let place = visit.place else {continue}
                index = place
                other = visit.other
                moment.legs = visit.legs
                if let alarm = visit.alarm {moment.alarm = pose.time-alarm}
                // In autumn there is always something to carry off.
                let own = tree.places[place]
                moment.fed = Visitor.draw(own.seed,22) < 0.55+0.45*frame.weather.z
                if tree.number == pose.tree {present = (own,moment.fed,visit.alarm,pose.time)}
            }
            let place = other ? tree.places[index].otherWay : tree.places[index], (beast,tone) = Self.own(place)
            // Below five pixels it is not there yet.
            let long: Float = place.kind == .marten ? 0.45 : 0.20, pixels = Float(height)*0.5/frame.upY.w
            // The wood it is on has bent, and it goes with that bone by bone.
            let trunk = frame.trunk(at:tree.foot), seat = trunk.grown(tree.foot+place.middle)
            guard pixels*long/max(0.1,simd_distance(eye,seat)) > 5 else {continue}
            // Its way may lead it as far as this from where it sat.
            guard volume?.touches(seat,V(repeating:place.limb < 0 ? 1.4 : 2.6)) != false else {continue}
            let key: [Float] = [Float(tree.number),Float(index),moment.time,moment.alarm ?? -1,other ? 1 : 0,moment.legs.last?.to ?? 0,pose.height,pose.angle]
            let now: Visitor.Pose
            if let last, last.key == key {now = last.pose} else {
                now = Visitor.pose(moment,at:place,beast)
                last = (key,now)
            }
            let middle = trunk.grown(tree.foot+now.middle), scale = pixels/max(0.1,simd_distance(eye,middle))
            guard volume?.touches(middle,V(repeating:long*1.5)) != false else {continue}
            if place.limb < 0 && !shadow && Self.hidden(place,now,trunk.home(eye,at:tree.foot.y+now.middle.y)-tree.foot) {continue}
            var bones = now.bones
            for i in bones.indices {
                let turn = TrunkLine.turn(trunk.at(tree.foot.y+bones[i].a.y).tilt)
                (bones[i].a,bones[i].b,bones[i].up) = (trunk.grown(tree.foot+bones[i].a),trunk.grown(tree.foot+bones[i].b),turn*bones[i].up)
            }
            if !shadow && scale > 110 {
                shade(e,place,beast,now.bones,middle:now.middle,foot:tree.foot,trunk:trunk,shown:Visitor.ease(110,220,scale),soft:soft,solid:solid)
            }
            if shadow {e.pipeline(after)}
            (place.kind == .marten ? marten : squirrel).draw(e,bones:bones,shown:1,eye:eye,fov:frame.upY.w,height:height,tone:tone,size:beast.size/(place.kind == .marten ? MartenRig.scale : 1),
                                                           colour:shadow ? nil : after)
            if let shell = now.nut, scale > 260, !shadow {
                turn = (turn+1)%Self.copies
                var m = shell
                m.columns.3 += SIMD4(tree.foot,0)
                let t = (trunk.stiff(m.columns.3.y)*m).transpose
                [t.columns.0,t.columns.1,t.columns.2].withUnsafeBytes {nuts[turn].contents().copyMemory(from:$0.baseAddress!,byteCount:$0.count)}
                e.pipeline(skin)
                e.mesh(nut.vertices,offset:0,place:Placement(part:[5,0,0,0],tone:F4(1,1,1,1)),wind:nuts[turn])
                e.indexed(nut.indices,count:nut.indices.length/4,type:.uint32,offset:0,base:0)
                e.pipeline(after)
            }
        }
    }

    /// Whether the trunk stands between it and the eye, brush and all.
    private static func hidden(_ place: Visitor.Place, _ now: Visitor.Pose, _ eye: V) -> Bool {
        // A trunk is never thinner than this.
        let core: Float = 0.24, own = hypotf(eye.x,eye.z)
        guard own > core else {return false}
        return now.bones.allSatisfy {bone in
            let r = hypotf(bone.b.x,bone.b.z)
            guard r > core else {return true}
            // Both lines from the axis to the outline of the trunk, with room for the hair.
            return abs(Climb.wrap(atan2(bone.b.x,bone.b.z)-atan2(eye.x,eye.z))) > acos(core/own)+acos(core/(r+0.05))
        }
    }

    private func shade(_ e: some ForestDrawing, _ place: Visitor.Place, _ beast: Visitor.Beast, _ bones: [SquirrelRig.Segment], middle: V, foot: V, trunk: TrunkStand, shown: Float,
                       soft: MTLDepthStencilState, solid: MTLDepthStencilState) {
        typealias Rig = SquirrelRig
        let k = beast.size, slim: Float = place.kind == .marten ? 0.82 : 1
        // The solid parts of it and how thick they are with their coat, as BodyShade has them.
        var parts: [(a: V, b: V, r: Float)] = []
        for (i,wide) in [Float(0.028),0.029,0.026,0.020,0.017].enumerated() {parts.append((bones[i].a,bones[i].b,wide*k*slim))}
        for side in 0..<2 {
            let arm = Rig.arms+side*3, leg = Rig.legs+side*3
            parts += [(bones[arm].a,bones[arm].b,0.010*k),(bones[arm+1].a,bones[arm+1].b,0.007*k),(bones[arm+2].a,bones[arm+2].b,0.006*k)]
            parts += [(bones[leg].a,bones[leg].b,0.015*k),(bones[leg+1].a,bones[leg+1].b,0.009*k),(bones[leg+2].a,bones[leg+2].b,0.006*k)]
        }
        for i in stride(from:0,to:Rig.tailBones,by:2) {parts.append((bones[Rig.tail+i].a,bones[Rig.tail+i+1].b,0.014*k*slim))}
        // The sheet lies round the middle of the body, along and across the wood.
        let ground = place.ground
        let (across,along) = Self.grid, onTrunk = place.limb < 0
        let seat: SIMD2<Float> = {
            if onTrunk {return SIMD2(middle.y-place.height,Climb.wrap(atan2(middle.x,middle.z)-place.angle)*Course.radius)}
            // The nearest of the places along its way.
            var best = SIMD2<Float>.zero, least = Float.infinity
            for i in stride(from:0,to:place.path.points.count,by:6) {
                let q = place.path.points[i], d = simd_distance_squared(ground.smooth(q),middle)
                if d < least {(best,least) = (q,d)}
            }
            return best
        }()
        let half = onTrunk ? SIMD2<Float>(0.21,0.15)*k : SIMD2<Float>(0.36,0.13)
        var corners = [F4]()
        corners.reserveCapacity(across*along*2)
        for j in 0..<along {
            let v = Float(j)/Float(along-1)*2-1
            for i in 0..<across {
                let u = Float(i)/Float(across-1)*2-1, q = seat+SIMD2(v*half.x,u*half.y), n = ground.out(q), p = ground.skin(q)+n*0.001
                var open: Float = 1
                for part in parts {
                    let line = part.b-part.a, s = min(1,max(0,simd_dot(p-part.a,line)/max(1e-9,simd_length_squared(line)))), gap = part.a+line*s-p, d = simd_length(gap)
                    if d > part.r*9 {continue}
                    let near = min(1,part.r/max(d,part.r*0.8))
                    open *= 1-0.86*pow(near,1.35)*min(1,max(0,simd_dot(gap,n)/max(d,1e-5)*0.8+0.30))
                }
                let edge = Visitor.ease(1,0.72,abs(u))*Visitor.ease(1,0.80,abs(v))
                corners.append(F4(trunk.grown(p+foot),(1-open)*edge))
            }
        }
        laid = (laid+1)%Self.copies
        corners.withUnsafeBytes {sheets[laid].contents().copyMemory(from:$0.baseAddress!,byteCount:$0.count)}
        e.depth(soft)
        e.pipeline(sheet)
        e.mesh(order,offset:0,place:Placement(origin:F4(0,0,0,shown)),wind:sheets[laid])
        e.indexed(order,count:(across-1)*(along-1)*6,type:.uint16,offset:0,base:0)
        e.depth(solid)
    }
}
