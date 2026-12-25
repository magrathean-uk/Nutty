import MetalKit
import simd

/// One arm as it stands in a picture: the bones of Paws.swift bent so that the claws are where the
/// climb wants them. Everything follows from the frame and the bark, with no memory, so a still, a
/// replay and a test see the same arm. The length of a stride does not matter: the shoulder glides
/// forward with the reach, and the elbow takes up the rest.
struct ArmPose {
    typealias V = SIMD3<Float>
    typealias Segment = SquirrelRig.Segment
    /// The arm's bones in the world, in the order of `Paws.rest`.
    private(set) var bones: [Segment] = []
    /// How the air and the arm's own movement push the ends of its hair, in shares of a hair's length.
    private(set) var stir = V.zero
    /// 1 while the hand bears weight, 0 at the top of the swing.
    private(set) var load: Float = 1

    /// What the shaders read: three rows a bone, the stir and the load, then the solid parts
    /// as pairs of ends with a radius, for the shade they throw on the bark.
    static let solids = 19, rows = Paws.bones*3+1+solids*2
    private static let unbent = [Float(-1),1].map {side in Paws.rest(side:side).map(\.matrix.inverse)}

    private static func ease(_ a: Float, _ b: Float, _ v: Float) -> Float {Paws.ramp(a,b,v)}

    /// The bark as it is drawn, two flat triangles to a cell. This is surfaceRadius of Common.h; a
    /// blend of the four corners would be up to a millimetre off, and a claw shows that.
    static func wood(_ bark: Bark) -> (Float,Float) -> Float {
        let columns = Float(Grove.trunkColumns), turn = 2*Float.pi, step = turn/columns, base = bark.grid.base, per = TrunkGrid.perMetre
        return {angle,height in
            let along = (angle/turn+0.5)*columns, k = floor(along), u = along-k
            let up = max(0,(height-base)*per), j = floor(up), v = up-j
            func corner(_ x: Float, _ y: Float) -> Float {bark.radius(((k+x+0.0002)/columns-0.5)*turn,base+(j+y+0.0002)/per)}
            let b = corner(1,0), c = corner(0,1), left = sin(u*step), right = sin((1-u)*step)
            if right*b*(1-v) >= left*c*v {
                let a = corner(0,0)
                return sin(step)*(a+(c-a)*v)*b/(left*a+right*b)
            }
            let d = corner(1,1)
            return sin(step)*(b+(d-b)*v)*c/(left*c+right*d)
        }
    }

    /// `side` is -1 for the left arm. `radius` is the bark at an angle and a height.
    init(_ f: ForestFrame, side: Float, radius: (Float,Float) -> Float) {
        let grip = side < 0 ? f.left : f.right, unit = Paws.scale
        let height = grip.y, lift = grip.w, body = f.feedback.x, now = V(f.eyeTime.x,f.eyeTime.y,f.eyeTime.z)
        let chest = V(sin(body),0,cos(body))
        // Just before a landing the hold comes up faster than any hand could follow. So the arm is bent
        // for the moment of the landing and carried along with the eye until then: the hands open towards
        // the place where the bark will be, and they are there when it is.
        let landing = f.skyShift.w > 0 && f.skyShift.x*chest.x+f.skyShift.z*chest.z < 0
        let still = ViewPose(height:0,angle:0,stride:0,time:0).paw(side)
        let eye = landing ? chest*(f.feedback.y+ViewPose.eyeOffset)+V(0,height-still.height,0) : now
        let radial = V(sin(grip.x),0,cos(grip.x)), tangent = V(radial.z,0,-radial.x)*side, axis = V(0,1,0)
        // Hand space of the right hand; the left one is its mirror.
        let foot = radius(grip.x,height)
        func surface(_ x: Float, _ y: Float) -> Float {
            let turn = asin(max(-0.9,min(0.9,x/foot)))
            return radius(grip.x+side*turn,height+y)*cos(turn)-foot
        }
        func world(_ p: V) -> V {tangent*p.x+axis*(height+p.y)+radial*(foot+p.z)}

        let swing = min(1,lift/0.012), up = Self.ease(0,0.45,swing)
        // Above the eye the hand has just landed; near it, it is about to let go.
        let ahead = height-eye.y, reaching = Self.ease(0.075,0.125,ahead)
        load = 1-up

        // Fingers turn in a little as a group. In the air they draw together, then open for the hold.
        let inward: Float = -0.10
        func turned(_ p: V, _ a: Float) -> V {V(p.x*cos(a)+p.y*sin(a),p.y*cos(a)-p.x*sin(a),p.z)}

        // The palm takes the slope of the wood under it and rests on the highest of it. Its heel
        // peels off as the body passes.
        let lean = SIMD2(max(-0.55,min(0.55,(surface(0.0085,0)-surface(-0.0085,0))/0.017)),
                         max(-0.45,min(0.45,(surface(0,0.010)-surface(0,-0.012))/0.022)))*0.85
        func plane(_ x: Float, _ y: Float) -> Float {lean.x*x+lean.y*y}
        var rest = -Float.infinity
        for (x,y,spare) in [(Float(0),Float(-0.002),Float(0)),(-0.0045,-0.004,0),(0.0045,-0.004,0),(-0.004,0.004,0),(0.004,0.004,0),
                            (-0.0078,-0.003,0.0006),(0,-0.012,0.0020)] {
            rest = max(rest,surface(x,y)-plane(x,y)-spare)
        }
        let out = simd_normalize(V(-lean.x,-lean.y,1)), ahead_ = simd_normalize(V(0,1,lean.y)), beyond = simd_cross(ahead_,out)
        func tilted(_ p: V) -> V {beyond*p.x+ahead_*p.y+out*p.z}
        let rise = 0.0055*(1-Self.ease(0.055,0.125,ahead))+lift*(0.75+0.55*(1-reaching))
        let crown = tilted(turned(Paws.crown*unit,inward))+V(0,0,rest+lift*1.35)
        let long = simd_distance(Paws.crown,Paws.wrist)*unit
        let way = simd_normalize(tilted(turned((Paws.crown-Paws.wrist)*unit,inward))-out*rise)
        let wrist = crown-way*long
        let back = simd_normalize(out-way*simd_dot(way,out))
        let across = simd_normalize(simd_cross(way,back))

        // Fingers, knuckle to claw, in hand space.
        struct Finger {var knuckle, last, pad, up: V}
        var fingers: [Finger] = []
        for d in Paws.digits {
            let own = (d.knuckle-Paws.crown)*unit
            let flat = simd_normalize(Paws.crown-Paws.wrist), level = simd_normalize(V(0,0,1)-flat*flat.z), beside = simd_cross(flat,level)
            let knuckle = crown+across*simd_dot(own,beside)+way*simd_dot(own,flat)+back*simd_dot(own,level)
            let fan = inward-atan2(d.heading.x,d.heading.y)*up*(0.45-0.60*reaching)
            let heading = turned(d.heading,fan)
            // Along the finger, a ledge whose upper lip a claw can hook over. A mean over all
            // places, weighed by how good they are, moves smoothly where the best one would jump.
            let base = turned((d.tip-d.knuckle)*unit,fan)+turned(d.knuckle*unit,inward)
            var sum: Float = 0, shift: Float = 0
            for k in -3...2 {
                let s = Float(k)*0.0010, q = base+heading*s
                let fall = surface(q.x-heading.x*0.0016,q.y-heading.y*0.0016)-surface(q.x+heading.x*0.0010,q.y+heading.y*0.0010)
                let good = exp(min(3,fall*1800)-s*s*2.2e5)
                sum += good
                shift += good*s
            }
            // Off the bark the fingers trail and curl, then stretch out for the next hold.
            var tip = base+heading*(shift/sum-up*(0.0026*(1-reaching)-0.0012*reaching))
            tip.z = surface(tip.x,tip.y)-0.0004+lift*1.12+up*0.0008
            // The last bone leans until its pad lies on the wood.
            let toPad = (d.pad-d.tip)*unit, length = -simd_dot(toPad,d.heading), high = toPad.z
            let under = tip-heading*length
            let wanted = surface(under.x,under.y)+d.pad.z*unit+lift*1.12
            let bend = max(-0.45,min(0.55,(tip.z+high-wanted)/length))*(1-up)+up*(0.50*(1-reaching)-0.10)
            let c = cos(bend), s = sin(bend)
            func leaned(_ p: V) -> V {
                let along = simd_dot(p,d.heading), z = p.z
                return heading*(along*c+z*s)+V(0,0,z*c-along*s)
            }
            // Away from the tip, `leaned` turns the finger about the point of the claw.
            fingers.append(Finger(knuckle:knuckle,last:tip+leaned((d.last-d.tip)*unit),pad:tip+leaned(toPad),up:leaned(V(0,0,1))))
        }

        // Into the world.
        var hand = (wrist:world(wrist),crown:world(crown),back:tangent*back.x+axis*back.y+radial*back.z)
        func turnedOut(_ v: V) -> V {tangent*v.x+axis*v.y+radial*v.z}
        var chain = fingers.map {Finger(knuckle:world($0.knuckle),last:world($0.last),pad:world($0.pad),up:turnedOut($0.up))}
        let beside = V(chest.z,0,-chest.x)*side
        // In a narrow gap the other hand may stand right under the chin. This shoulder makes room for it.
        let other = Climb.wrap((side < 0 ? f.right : f.left).x-body)*Course.radius*side
        // At full reach it opens outwards, or the upper arm would run down the edge of the picture as a post.
        let apart = 0.034+0.018*reaching+0.5*(max(0,other+0.0105)+max(0,other+0.0155))
        var root = chest*(f.feedback.y+0.037)+axis*(eye.y-0.046)+beside*apart
        var pole = beside*1.45-axis*0.30+chest*0.26
        var air = f.skyShift.w
        if air > 0 {
            // The hands of a squirrel that jumps off stay out in front, where it sees them, as soon as
            // the last hold is further off than an arm is long.
            let beyond = landing ? 0 : Self.ease(0.125,0.240,simd_distance(hand.crown,root))*Self.ease(0,0.2,air)
            air = max(1-(1-air)*(1-air)*(1-air),beyond)
            let carried = now-eye, eye = now
            hand.wrist += carried
            hand.crown += carried
            root += carried
            for i in chain.indices {
                chain[i].knuckle += carried
                chain[i].last += carried
                chain[i].pad += carried
            }
            // In the leap the arms belong to the squirrel. They reach ahead with the fingers wide.
            let right = V(f.rightX.x,f.rightX.y,f.rightX.z)*side, top = V(f.upY.x,f.upY.y,f.upY.z), look = V(f.look.x,f.look.y,f.look.z)
            // They point a little outwards, or perspective would fold them in at the wrist.
            let line = simd_normalize(look*0.95+top*0.20+right*0.22), sky = simd_normalize(top-line*simd_dot(top,line)-look*0.12)
            let out = simd_normalize(simd_cross(line,sky)*side)*side
            // For a moment nothing weighs anything: the hands float up and apart with the fingers wide, each in its
            // own time. Then they go out for the bark.
            let light = f.clear.y, own = f.clear.x*3.6+side*0.8, drift = air*min(1,f.clear.x*3)
            var at = eye+look*(0.150-0.010*light)-top*0.050+right*0.040
            at += top*(0.021*light+0.0045*drift*sin(own))+right*(0.005*light+0.0035*drift*sin(own*0.8+1.9*side))
            func fly(_ p: V) -> V {at+out*p.x+line*p.y+sky*p.z}
            let open: Float = 0.30+0.20*light
            func blend(_ a: V, _ b: V) -> V {a+(b-a)*air}
            hand = (blend(hand.wrist,fly(Paws.wrist*unit)),blend(hand.crown,fly(Paws.crown*unit)),simd_normalize(blend(hand.back,sky)))
            for (i,d) in Paws.digits.enumerated() {
                let wide = atan2(d.heading.x,d.heading.y)*open
                func flown(_ p: V) -> V {fly((d.knuckle+turned(p-d.knuckle,wide)+V(0,0,max(0,p.y-d.knuckle.y)*0.10))*unit)}
                chain[i] = Finger(knuckle:blend(chain[i].knuckle,fly(d.knuckle*unit)),last:blend(chain[i].last,flown(d.last)),
                                  pad:blend(chain[i].pad,flown(d.pad)),up:simd_normalize(blend(chain[i].up,sky)))
            }
            root = blend(root,eye+look*0.018-top*0.066+right*0.022)
            pole = blend(pole,right*1.0-top*0.45-look*0.2)
        }

        // The shoulder blade glides after a long reach, and the elbow keeps its bend.
        let one = simd_distance(Paws.shoulder,Paws.elbow)*unit, two = simd_distance(Paws.elbow,Paws.wrist)*unit
        let span = hand.wrist-root, far = simd_length(span), most = (one+two)*0.945
        let over = far-most, soft: Float = 0.008
        root += span/far*(over > soft ? over : over < -soft ? 0 : (over+soft)*(over+soft)/(4*soft))
        var elbow = Paws.joint(root,hand.wrist,one,two,towards:pole)
        // Beside a branch the elbow tucks in and stands off the bark instead.
        var tight: Float = 0
        for limb in [f.rootLeft,f.rootRight] where limb.z > 0 {
            let q = SIMD2(Climb.wrap(atan2(elbow.x,elbow.z)-limb.x)/limb.z,(elbow.y-limb.y)*limb.w)
            tight = max(tight,1-Self.ease(1.04,1.42,simd_length(q)))
        }
        if tight > 0 {
            elbow = Paws.joint(root,hand.wrist,one,two,towards:pole+(beside*0.12-axis*0.30+chest*0.9-pole)*(tight*(1-air)))
        }
        bones = [Segment(a:root,b:elbow,up:simd_normalize(chest+axis*0.35)),Segment(a:elbow,b:hand.wrist,up:hand.back),
                 Segment(a:hand.wrist,b:hand.crown,up:hand.back)]
        for (d,c) in zip(Paws.digits,chain) {
            let middle = Paws.joint(c.knuckle,c.last,d.lengths.0*unit,d.lengths.1*unit,towards:hand.back+c.up*0.3)
            bones += [Segment(a:c.knuckle,b:middle,up:hand.back+c.up*0.2),Segment(a:middle,b:c.last,up:hand.back+c.up),
                      Segment(a:c.last,b:c.pad,up:c.up)]
        }

        let ribs = air > 0 ? simd_normalize(simd_mix(-axis,-V(f.look.x,f.look.y,f.look.z),V(repeating:air))) : -axis
        // It runs on from the upper arm, but never inwards, where the other arm is.
        var on = simd_normalize(root-elbow)+ribs*0.45
        on += beside*(0.12-min(0,simd_dot(on,beside)))
        bones.append(Segment(a:root+simd_normalize(on)*0.036,b:root,up:simd_normalize(chest+axis*0.2)))

        // Hair trails behind the swing. When the hand stops it swings on, twice, and is still.
        let since = max(0,(0.128-ahead)/Climb.Tuning.climbSpeed)
        let ring = lift > 0 || air > 0 ? 0 : 0.30*exp(-since*26)*sin(since*95)
        stir = axis*(ring-0.42*Self.ease(0.1,0.9,swing))*(1-air)+radial*(0.10*swing)
        if air > 0 {stir -= V(f.look.x,f.look.y,f.look.z)*(0.40*air)}
    }

    func rows(side: Float) -> [SIMD4<Float>] {
        var all: [SIMD4<Float>] = []
        all.reserveCapacity(Self.rows)
        for (bone,inverse) in zip(bones,Self.unbent[side < 0 ? 0 : 1]) {
            let m = (bone.matrix*inverse).transpose
            all += [m.columns.0,m.columns.1,m.columns.2]
        }
        all.append(SIMD4(stir,load))
        func solid(_ a: V, _ b: V, _ from: Float, _ to: Float) {
            all += [SIMD4(a,from*Paws.scale),SIMD4(b,to*Paws.scale)]
        }
        let hand = bones[Paws.hand], fore = bones[Paws.fore]
        solid(fore.b,fore.a,3.4,5.4)
        solid(bones[0].b,bones[0].a,5.6,9.0)
        solid(hand.a,hand.b,3.3,3.9)
        for i in 0..<4 {
            let p = bones[Paws.finger(i,0)], q = bones[Paws.finger(i,1)], r = bones[Paws.finger(i,2)], d = Paws.digits[i]
            solid(p.a,p.b,1.5,1.3)
            solid(q.a,q.b,1.3,1.1)
            solid(r.a,r.b,1.1,1.1)
            // From the root of the claw to its point.
            let tip = (Paws.digits[i].tip-d.pad)*Paws.scale, way = simd_normalize(r.b-r.a), up = simd_normalize(r.up-way*simd_dot(r.up,way))
            let line = simd_normalize(d.pad-d.last), high = simd_normalize(V(0,0,1)-line*line.z)
            solid(r.b+up*(0.6*Paws.scale),r.b+way*simd_dot(tip,line)+up*simd_dot(tip,high),0.55,0.12)
        }
        return all
    }
}

/// The squirrel's own arms, seen through its eyes.
final class ArmsModel: ScenePart {
    private static let copies = 16, batch = 64
    private let skins: [GpuMesh]
    private let short, long: [MTLBuffer]
    private let counts: [(short: Int, long: Int)]
    private let ribbons: [Int:MTLBuffer]
    private let shade, shadeOrder: MTLBuffer
    private let fur, hair, contact: MTLRenderPipelineState
    private let locks: MTLTexture
    /// How many of a skin's indices are skin with a coat. Pads and claws come after them.
    private let coated: [Int]
    /// A few copies in turn, so that a picture still being drawn keeps its own.
    private let rigs: [[MTLBuffer]]
    private var turn = 0
    private var written: [[SIMD4<Float>]] = [[],[]]
    /// How many locks an older chip passes over for each one it draws.
    private let thin: Int
    /// The patch of bark round a hand on which its shade is worked out: places across and along.
    private static let patch = (across:46,along:84)

    init(_ kit: SceneKit) throws {
        let sides: [Float] = [-1,1]
        nonisolated(unsafe) var coats = [Paws.Coat](repeating:Paws.Coat(),count:2), meshes = [OakMesh](repeating:OakMesh(),count:2)
        let lock = NSLock()
        DispatchQueue.concurrentPerform(iterations:4) {i in
            if i < 2 {
                let made = Paws.coat(side:sides[i])
                lock.withLock {coats[i] = made}
            } else {
                let made = Paws.make(side:sides[i-2])
                lock.withLock {meshes[i-2] = made}
            }
        }
        coated = meshes.indices.map {i in
            let all = meshes[i].indices, list = meshes[i].vertices
            let corners = stride(from:0,to:all.count,by:3).map {Array(all[$0..<$0+3])}
            let skin = corners.filter {list[Int($0[0])].position.w == 2}
            meshes[i].indices = (skin+corners.filter {list[Int($0[0])].position.w != 2}).flatMap {$0}
            return skin.count*3
        }
        skins = try meshes.map {try GpuMesh(kit.device,$0,label:"Skin of an arm")}
        short = try coats.map {try kit.buffer($0.short,"Hair of a hand")}
        long = try coats.map {try kit.buffer($0.long,"Hair of an arm")}
        counts = coats.map {($0.short.count,$0.long.count)}
        var made: [Int:MTLBuffer] = [:]
        for steps in [2,3] {
            var list: [UInt16] = []
            for i in 0..<Self.batch {for k in 0..<steps {
                let a = UInt16(i*2*(steps+1)+k*2)
                list += [a,a+1,a+3,a,a+3,a+2]
            }}
            made[steps] = try kit.buffer(list,"Locks of \(steps)")
        }
        ribbons = made
        let (across,along) = Self.patch
        var order: [UInt16] = []
        for y in 0..<along-1 {for x in 0..<across-1 {
            let a = UInt16(y*across+x), b = a+UInt16(across)
            order += [a,a+1,b+1,a,b+1,b]
        }}
        shadeOrder = try kit.buffer(order,"Shade of a hand")
        shade = try kit.buffer([SIMD4<Float>.zero],"Nothing")
        fur = try kit.pipeline("armFurVertex","armFurPixel")
        hair = try kit.pipeline("armHairVertex","armHairPixel")
        locks = try kit.texture("Locks")
        contact = try kit.pipeline("armShadeVertex","armShadePixel",blended:true)
        thin = kit.device.supportsFamily(.apple8) ? 1 : 2
        rigs = try (0..<Self.copies).map {_ in try sides.map {_ in try kit.buffer([SIMD4<Float>](repeating:.zero,count:ArmPose.rows+CoatPaint.count),"Bones of an arm")}}
    }
    var pipelines: [MTLRenderPipelineState] {[fur,hair,contact]}
    var textures: [Int:MTLTexture] {[19:locks]}
    var buffers: [MTLBuffer] {skins.flatMap(\.buffers)+short+long+ribbons.values+[shade,shadeOrder]+rigs.flatMap {$0}}

    /// False where rays do it better. See Tracing.swift.
    var ownShade = true
    private func write(_ rows: [[SIMD4<Float>]]) {
        if rows == written {return}
        turn = (turn+1)%Self.copies
        for i in 0...1 {rows[i].withUnsafeBytes {rigs[turn][i].contents().copyMemory(from:$0.baseAddress!,byteCount:$0.count)}}
        written = rows
    }
    /// Both arms for the rays of Tracing.swift.
    func skins(_ frame: ForestFrame, coat: CoatPaint, bark: Bark) -> [ContactTracer.Skin] {
        let wood = ArmPose.wood(bark)
        write([Float(-1),1].map {ArmPose(frame,side:$0,radius:wood).rows(side:$0)+coat.rows})
        return [0,1].map {i in
            .init(part:UInt32(i+1),vertices:skins[i].vertices,order:skins[i].indices,first:0,count:skins[i].count,rig:rigs[turn][i])
        }
    }

    /// `shown` below one lets them go grain by grain as the camera leaves the head. `colour` is the
    /// pipeline to go back to afterwards. It is nil in the sun's pass: that map is too coarse for a
    /// finger, so the arms throw their own shade on the bark instead.
    func draw(_ e: some ForestDrawing, pose: ViewPose, frame: ForestFrame, bark: Bark, height: Int, shown: Float,
              colour: MTLRenderPipelineState?, solid: MTLDepthStencilState, soft: MTLDepthStencilState) {
        guard let colour else {return}
        let sides: [Float] = [-1,1]
        let wood = ArmPose.wood(bark), rows = sides.map {ArmPose(frame,side:$0,radius:wood).rows(side:$0)+pose.coat.rows}
        write(rows)
        func place(_ i: Int, _ spin: F4 = .zero, _ count: Int = 0) -> Placement {
            Placement(origin:F4(0,0,0,shown),spin:spin,part:[UInt32(i+1),0,UInt32(count),0],grow:[0,1,0,0])
        }
        for i in 0...1 {
            e.mesh(skins[i].vertices,offset:0,place:place(i),wind:rigs[turn][i])
            e.indexed(skins[i].indices,count:skins[i].count-coated[i],type:.uint32,offset:coated[i]*4,base:0)
        }
        e.pipeline(fur)
        for i in 0...1 {
            e.mesh(skins[i].vertices,offset:0,place:place(i),wind:rigs[turn][i])
            e.indexed(skins[i].indices,count:coated[i],type:.uint32,offset:0,base:0)
        }
        let (across,along) = Self.patch
        if frame.skyShift.w < 1 && ownShade {
            e.pipeline(contact)
            // The shade must not hide what is drawn after it.
            e.depth(soft)
            for i in 0...1 {
                e.mesh(shade,offset:0,place:place(i,F4(Float(across),Float(along),0,Float(height))),wind:rigs[turn][i])
                e.indexed(shadeOrder,count:(across-1)*(along-1)*6,type:.uint16,offset:0,base:0)
            }
            e.depth(solid)
        }
        e.pipeline(hair)
        let pass = max(thin,Int((1500/Float(height)).rounded(.down)))
        for i in 0...1 {
            for (list,count,steps) in [(short[i],counts[i].short,2),(long[i],counts[i].long,3)] {
                let drawn = (count+pass-1)/pass
                e.mesh(list,offset:0,place:place(i,F4(Float(steps),Float(pass),pow(Float(pass),0.9),Float(height)),count),wind:rigs[turn][i])
                e.indexed(ribbons[steps]!,count:Self.batch*steps*6,type:.uint16,offset:0,base:0,instances:(drawn+Self.batch-1)/Self.batch)
            }
        }
        e.pipeline(colour)
    }
}
