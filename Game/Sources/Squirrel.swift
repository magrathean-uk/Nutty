import Foundation
import MetalKit
import simd

/// An original procedural Eurasian red squirrel for the view from behind.
///
/// The mesh is built once in body space: +X its right, +Y towards the nose, +Z off the bark, in
/// metres, with z = 0 at the bark. Materials match the paws: 2 fur, 3 claw and eye, 4 skin,
/// 5 guard hair. Every vertex follows at most two bones. The skeleton is worked out afresh from
/// each pose, with no memory and no simulation, so a still and a replay show the same animal.
enum Squirrel {
    static let triangleLimit = 45_000

    typealias V = SIMD3<Float>

    /// Pelvis to head, two ears, three bones to each limb and ten down the tail.
    static let bones = 29
    private static let pelvis = 0, mid = 1, chest = 2, neck = 3, head = 4, ears = 5
    private static let arms = 7, legs = 13, tail = 19, tailBones = 10
    private static let tailStep: Float = 0.018

    /// Where a bone runs from and to, and which way its back faces.
    struct Segment {
        var a, b, up: V
        var matrix: simd_float4x4 {
            let along = b-a, d = simd_normalize(along)
            let back = simd_normalize(up-d*simd_dot(up,d)), side = simd_cross(d,back)
            return simd_float4x4(SIMD4(side,0),SIMD4(along,0),SIMD4(back,0),SIMD4(a,1))
        }
    }

    // MARK: - The resting shape

    private static func shoulder(_ s: Float) -> V {V(s*0.022,0.038,0.043)}
    private static func elbow(_ s: Float) -> V {V(s*0.043,0.036,0.028)}
    private static func wrist(_ s: Float) -> V {V(s*0.035,0.068,0.013)}
    private static func palm(_ s: Float) -> V {V(s*0.035,0.084,0.006)}
    private static func hip(_ s: Float) -> V {V(s*0.024,-0.050,0.043)}
    private static func knee(_ s: Float) -> V {V(s*0.052,-0.022,0.034)}
    private static func ankle(_ s: Float) -> V {V(s*0.048,-0.067,0.017)}
    private static func ball(_ s: Float) -> V {V(s*0.052,-0.032,0.006)}
    private static func earRoot(_ s: Float) -> V {V(s*0.015,0.092,0.072)}
    private static func earTip(_ s: Float) -> V {V(s*0.026,0.083,0.106)}
    private static let tailRoot = V(0,-0.074,0.050)

    static let rest: [Segment] = {
        let z = V(0,0,1)
        var all = [Segment(a:V(0,-0.074,0.048),b:V(0,-0.032,0.052),up:z),
                   Segment(a:V(0,-0.032,0.052),b:V(0,0.012,0.050),up:z),
                   Segment(a:V(0,0.012,0.050),b:V(0,0.056,0.047),up:z),
                   Segment(a:V(0,0.056,0.047),b:V(0,0.082,0.055),up:z),
                   Segment(a:V(0,0.082,0.055),b:V(0,0.132,0.050),up:z)]
        for s: Float in [-1,1] {all.append(Segment(a:earRoot(s),b:earTip(s),up:V(0,1,0)))}
        for s: Float in [-1,1] {
            all += [Segment(a:shoulder(s),b:elbow(s),up:z),Segment(a:elbow(s),b:wrist(s),up:z),
                    Segment(a:wrist(s),b:palm(s),up:z)]
        }
        for s: Float in [-1,1] {
            all += [Segment(a:hip(s),b:knee(s),up:z),Segment(a:knee(s),b:ankle(s),up:z),
                    Segment(a:ankle(s),b:ball(s),up:z)]
        }
        for i in 0..<tailBones {
            let a = tailRoot-V(0,Float(i)*tailStep,0)
            all.append(Segment(a:a,b:a-V(0,tailStep,0),up:z))
        }
        return all
    }()

    // MARK: - Pose

    /// Where the body is in the world: the point of bark under its middle and the three axes
    /// of the first-person rig, which in the air turn with the flight.
    struct Body {
        /// The pose as the camera takes it: past the middle of a leap it is the landing.
        let pose: ViewPose
        let origin, forward, back, right: V
        /// 0 on the bark, 1 stretched out in the air.
        let air, progress: Float

        init(_ given: ViewPose, flight: Flight?, bark: Bark) {
            var pose = given
            if let flight, flight.arrived, let leap = pose.crossing?.leap {
                pose.height = leap.landing.height
                pose.angle = leap.landing.angle
                pose.stride = 0
                pose.turning = 0
                pose.leftHold = nil
                pose.rightHold = nil
                pose.boughs = pose.next?.course.boughs ?? []
            }
            self.pose = pose
            let axis = V(0,1,0)
            if let flight {
                let c = cos(ViewPose.pitch), s = sin(ViewPose.pitch)
                forward = flight.forward*c+flight.up*s
                back = flight.up*c-flight.forward*s
                right = flight.right
                origin = flight.eye-back*ViewPose.eyeOffset
                air = flight.reach
            } else {
                let radial = Course.radial(pose.angle)
                forward = axis
                back = radial
                right = Course.tangent(pose.angle)
                origin = radial*bark.stance(pose.angle,pose.height)+axis*pose.height
                air = 0
            }
            progress = pose.crossing?.progress ?? 0
        }
    }

    private static func ramp(_ a: Float, _ b: Float, _ v: Float) -> Float {
        let t = min(1,max(0,(v-a)/(b-a)))
        return t*t*(3-2*t)
    }
    private static func mix(_ a: Float, _ b: Float, _ t: Float) -> Float {a+(b-a)*t}

    /// The middle joint of a two-bone limb. A reach beyond both bones stretches them, so that
    /// a planted foot never leaves its hold.
    private static func joint(_ root: V, _ end: V, _ one: Float, _ two: Float, towards pole: V) -> V {
        let line = end-root, d = max(0.001,simd_length(line)), along = line/d
        let stretch = max(1,d/(one+two)*1.001), a = one*stretch, b = two*stretch
        let x = min(a,max(-a,(a*a-b*b+d*d)/(2*d)))
        var side = pole-along*simd_dot(pole,along)
        side = simd_normalize(side)
        return root+along*x+side*max(0,a*a-x*x).squareRoot()
    }

    /// Where a hind foot is: its place in the unrolled bark and its height off the wood. It
    /// lands as the front paw across from it does, holds while it pushes, then gathers up.
    private static func hindFoot(_ side: Float, _ pose: ViewPose) -> (hold: Climb.Hold, lift: Float) {
        let cycle = Climb.Tuning.strideLength, duty: Float = 0.22
        let offset: Float = side < 0 ? 0 : 0.5
        let phase = pose.stride+offset-floor(pose.stride+offset)
        let lean = pose.turning*min(1,2*pose.stride)
        let pace = hypotf(Climb.Tuning.climbSpeed,lean*Course.radius)
        func landing(after distance: Float) -> Climb.Hold {
            Climb.Hold(height:pose.height-0.022+distance*Climb.Tuning.climbSpeed/pace,
                       angle:pose.angle+side*0.063/Course.radius+(distance+duty*cycle/2)*lean/pace)
        }
        var hold = landing(after:-cycle*phase), lift: Float = 0
        if phase > duty {
            let t = (phase-duty)/(1-duty), eased = t*t*(3-2*t), next = landing(after:cycle*(1-phase))
            hold.height += (next.height-hold.height)*eased
            hold.angle += (next.angle-hold.angle)*eased
            lift = 0.020*sin(.pi*t)*pose.liftFactor
        }
        // Both feet stand square before the first stride.
        let moving = min(1,2.5*pose.stride)
        let still = Climb.Hold(height:pose.height-0.062,angle:pose.angle+side*0.064/Course.radius)
        hold.height = mix(still.height,hold.height,moving)
        hold.angle = mix(still.angle,hold.angle,moving)
        return (hold.braced(side,against:pose.boughs,lift:lift),lift*moving)
    }

    /// Every bone in world space, a pure function of the pose.
    static func skeleton(_ body: Body, bark: Bark) -> [Segment] {
        let pose = body.pose, air = body.air, u = body.progress
        let moving = min(1,2.5*pose.stride)*(1-air)
        let turn = max(-1.6,min(1.6,pose.turning))
        let slip = ramp(0,0.12,pose.slip)*(1-ramp(0.78,1,pose.slip))
        // It points where it is going, a little, while the camera only follows round.
        let heading = atan2(turn*Course.radius,Climb.Tuning.climbSpeed)*0.8*(1-air)
        let up = body.back
        let forward = body.forward*cos(heading)+body.right*sin(heading)
        let right = body.right*cos(heading)-body.forward*sin(heading)
        func at(_ p: V) -> V {body.origin+right*p.x+forward*p.y+up*p.z}
        /// A hold on the bark, `off` metres out. Through a leap it is carried along with the
        /// body, so that no leg reaches back for the tree it has left or on to the next one.
        func wood(_ angle: Float, _ height: Float, _ off: Float) -> V {
            if pose.crossing != nil {
                let proud = bark.radius(angle,height)-bark.stance(pose.angle,pose.height)
                return at(V(Climb.wrap(angle-pose.angle)*Course.radius,height-pose.height,off+proud))
            }
            return Course.radial(angle)*(bark.radius(angle,height)+off)+V(0,height,0)
        }

        // The spine gathers and stretches twice a stride and bows towards the reaching paw.
        let beat = 4 * .pi * pose.stride, sway = sin(2 * .pi * pose.stride)
        let flex = sin(beat)*moving, gather = cos(beat)*moving
        // Over the edge it stretches long, then humps to bring the hind feet through.
        let hump = air*sin(.pi*ramp(0.3,0.85,u))
        var spine = [V(0,-0.074,0.048),V(0,-0.032,0.052),V(0,0.012,0.050),
                     V(0,0.056,0.047),V(0,0.082,0.055),V(0,0.132,0.050)]
        spine[0] += V(-0.006*sway*moving-0.006*turn,0.008*gather,-0.003*flex+0.004*slip)
        spine[1] += V(-0.003*sway*moving-0.003*turn,0.004*gather,0.008*flex+0.012*hump)
        spine[2] += V(0.002*sway*moving,0,0.004*flex+0.010*hump)
        spine[3] += V(0.006*sway*moving+0.003*turn,-0.002*gather,0.008*slip)
        spine[4] += V(0.003*sway*moving+0.007*turn,-0.003*gather,0.010*slip-0.004*air)
        spine[5] += V(0.020*turn+0.002*sin(pose.time*2.1)*(1-moving),-0.004*gather-0.008*slip,
                      0.014*slip-0.012*air*(1-ramp(0.7,1,u)))
        var all = [Segment]()
        for i in 0..<5 {all.append(Segment(a:at(spine[i]),b:at(spine[i+1]),up:up))}

        // The ears ride on the head and flick now and then.
        let skull = all[head].matrix*rest[head].matrix.inverse
        func onHead(_ p: V) -> V {let q = skull*SIMD4(p,1);return V(q.x,q.y,q.z)}
        for s: Float in [-1,1] {
            let flick = pow(max(0,sin(pose.time*2.3+s*1.9)),18)*0.004
            let tip = earTip(s)+V(s*flick,-0.012*air-flick,-0.006*air)
            all.append(Segment(a:onHead(earRoot(s)),b:onHead(tip),up:forward))
        }

        let grips = pose.grips()
        for (s,grip) in [(Float(-1),grips.0),(Float(1),grips.1)] {
            let root = at(shoulder(s)+spine[3]-V(0,0.056,0.047))
            // The hands land on the holds the simulation gives. A wider swing than the first
            // person paws use lets the reach read from behind.
            let across = grip.angle+s*(0.004+0.016*slip)/Course.radius
            var paw = wood(across,grip.height+0.016*slip,0.005+grip.lift*1.4)
            if air > 0 {
                // Thrown forward off the edge, then down and apart to meet the new bark.
                let meet = ramp(0.55,0.9,u)
                let flying = at(V(s*mix(0.052,0.050,meet),mix(0.128,0.120,meet),mix(0.030,-0.004,meet)))
                paw += (flying-paw)*air
            }
            let along = simd_normalize(forward+right*(s*(0.12+0.3*slip)))
            let hand = paw-along*0.016+up*0.007
            let bend = joint(root,hand,0.026,0.038,towards:right*s-forward*0.5+up*0.15)
            all += [Segment(a:root,b:bend,up:up),Segment(a:bend,b:hand,up:up),Segment(a:hand,b:paw,up:up)]
        }
        for s: Float in [-1,1] {
            let root = at(hip(s)+spine[0]-V(0,-0.074,0.048))
            let foot = hindFoot(s,pose)
            var toe = wood(foot.hold.angle+s*0.012*slip/Course.radius,foot.hold.height-0.018*slip,0.005+foot.lift)
            // The long foot lies on the bark with its toes turned out.
            var along = simd_normalize(forward+right*(s*(0.35+0.25*slip)))
            var heel = toe-along*0.036+up*0.012
            if air > 0 {
                // Legs trail straight after the push and come through under the belly to land.
                let meet = ramp(0.45,0.92,u)
                let flying = at(V(s*mix(0.064,0.060,meet),mix(-0.186,-0.034,meet),mix(0.030,-0.002,meet)))
                let pushed: V = right*(s*0.1)-forward, reaching: V = forward+right*(s*0.35)
                let trail = simd_normalize(simd_mix(pushed,reaching,V(repeating:meet)))
                toe += (flying-toe)*air
                along = simd_normalize(simd_mix(along,trail,V(repeating:air)))
                heel = toe-along*0.036+up*(0.012*(1-air*(1-meet)))
            }
            // A heel drawn up to the hip would leave the knee free to spin about it.
            let tucked = max(0,0.055-simd_distance(root,heel))
            heel += (right*(s*0.8)-forward*0.6)*tucked
            let bend = joint(root,heel,0.043,0.052,towards:right*(s*0.8)+forward*(0.7-air*(1-ramp(0.45,0.9,u))*0.9)+up*0.25)
            all += [Segment(a:root,b:bend,up:up),Segment(a:bend,b:heel,up:up),Segment(a:heel,b:toe,up:up)]
        }

        // The tail hangs behind, a plume with its own delay: each joint takes the stride and the
        // gust a little later than the one before it.
        let landed = pose.height-pose.stride*Climb.Tuning.strideLength
        // A new tree is reached low down, and a tail spread for the landing settles in a stride.
        let settling = (1-ramp(0.05,0.9,pose.stride))*ramp(0.9,1.3,landed)*(1-ramp(2.2,2.6,landed))
        let flare = max(settling*(1-air),air*ramp(0.6,0.95,u))
        var point = at(tailRoot+spine[0]-V(0,-0.074,0.048))
        for i in 0..<tailBones {
            let t = Float(i+1)/Float(tailBones), f = Float(i)
            let gust = OakBreeze.gust(time:pose.time-f*0.045,at:point)
            // Out from the rump, down to the bark and along it in a shallow S.
            var rise = 0.30-0.75*t+0.45*t*t
            var side = 0.62*sin(.pi*t*1.1)-0.10*t+0.24*sin(2 * .pi * pose.stride-f*0.55)*t*moving
            side += -turn*0.65*t + gust*0.35*t*simd_dot(V(0.829,0,0.559),right)
            rise += 0.10*sin(beat-f*0.6)*t*moving+gust*0.14*t
            side += slip*(0.75*sin(.pi*t*1.4)+0.35*sin(pose.time*15-f*0.7)*t)
            rise += slip*0.30*t
            // Streaming straight out in the air, spread and raised to brake before landing.
            rise = mix(rise,0.05+0.16*sin(pose.time*17-f*0.75)*t,air)
            side = mix(side,0.10*sin(pose.time*11-f*0.6)*t,air)
            rise += flare*(0.12+0.40*t)
            side += flare*0.70*sin(.pi*t*0.8)
            var next = point+simd_normalize(-forward+up*rise+right*side)*tailStep
            if pose.crossing == nil {
                // The brush lies on the bark and never in it.
                let angle = atan2(next.x,next.z), out = hypotf(next.x,next.z)
                let floor = bark.radius(angle,next.y)+0.030
                if out < floor {next += Course.radial(angle)*(floor-out)}
                next = point+simd_normalize(next-point)*tailStep
            }
            all.append(Segment(a:point,b:next,up:up))
            point = next
        }
        return all
    }

    // MARK: - Mesh

    /// Two bones and how much of the second, then how much the cream of the belly shows.
    typealias Skin = SIMD4<Float>

    static func make() -> (mesh: OakMesh, skin: [Skin]) {
        var sculptor = Sculptor()
        sculptor.addBody()
        sculptor.addHead()
        sculptor.addLimbs()
        sculptor.addTail()
        sculptor.addCoat(limit:triangleLimit-200)
        return (sculptor.mesh,sculptor.skin)
    }

    private struct Ring {
        var centre: V
        var across, deep: Float
        var bones: Skin
    }

    /// The hair that grows on one patch of skin.
    private struct Coat {
        var length, width, density, lift: Float
        var flow: V
        var tip: Float = 0.62
    }

    private struct Patch {
        var a, b, c: Int
        var coat: Coat
        var weight: Float
    }

    private struct Sculptor {
        var mesh = OakMesh()
        var skin: [Skin] = []
        var patches: [Patch] = []
        var seed: UInt64 = 0x5_C1F_FE12

        mutating func random() -> Float {
            seed &+= 0x9E37_79B9_7F4A_7C15
            var z = seed
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            z ^= z >> 31
            return Float(z >> 40) / 16_777_216
        }

        mutating func add(_ p: V, _ n: V, _ uv: SIMD2<Float>, _ material: Float, _ open: Float,
                          _ tone: Float, _ tip: Float, _ bones: Skin) -> Int {
            mesh.vertices.append(OakVertex(p,n,uv,material:material,occlusion:open,aux:SIMD2(tone,tip)))
            skin.append(bones)
            return mesh.vertices.count-1
        }

        mutating func face(_ a: Int, _ b: Int, _ c: Int) {
            mesh.indices += [UInt32(a),UInt32(b),UInt32(c)]
        }

        /// A skin stretched over oval rings. `tone` is the warmth of the coat, and `cream`
        /// marks the pale underside, both from the place and the way it faces.
        mutating func loft(_ rings: [Ring], sides: Int, material: Float = 2, coat: Coat? = nil,
                           tone: (V,V) -> Float, cream: (V,V) -> Float = {_,_ in 0}) {
            let first = mesh.vertices.count
            var length: Float = 0
            for (j,ring) in rings.enumerated() {
                if j > 0 {length += simd_distance(ring.centre,rings[j-1].centre)}
                let along = simd_normalize(rings[min(j+1,rings.count-1)].centre-rings[max(0,j-1)].centre)
                let hint = abs(along.z) > 0.93 ? V(0,1,0) : V(0,0,1)
                let side = simd_normalize(simd_cross(along,hint)), top = simd_cross(side,along)
                for s in 0...sides {
                    let turn = Float(s)/Float(sides)*2 * .pi - .pi/2
                    let c = cos(turn), h = sin(turn)
                    let p = ring.centre+side*(c*ring.across)+top*(h*ring.deep)
                    let n = simd_normalize(side*(c/ring.across)+top*(h/ring.deep))
                    let pale = cream(p,n)
                    var bones = ring.bones
                    bones.w = pale
                    // Arc and length in the units of the paws' coat, 16 by 24 mm.
                    let arc = (turn * .pi * (ring.across+ring.deep)/2)/0.05
                    let open = (material == 2 ? 0.62+0.38*max(0,min(1,n.z*0.8+0.5)) : 0.9)*(1+0.7*pale)
                    _ = add(p,n,SIMD2(arc,length/0.024),material,open,tone(p,n),0.34,bones)
                }
            }
            for j in 0..<rings.count-1 {
                for s in 0..<sides {
                    let a = first+j*(sides+1)+s, b = a+sides+1
                    face(a,a+1,b+1)
                    face(a,b+1,b)
                    guard let coat else {continue}
                    for (i,k,l) in [(a,a+1,b+1),(a,b+1,b)] {
                        func xyz(_ v: Int) -> V {V(mesh.vertices[v].position.x,mesh.vertices[v].position.y,mesh.vertices[v].position.z)}
                        let area = simd_length(simd_cross(xyz(k)-xyz(i),xyz(l)-xyz(i)))/2
                        if area > 1e-9 {patches.append(Patch(a:i,b:k,c:l,coat:coat,weight:area*coat.density))}
                    }
                }
            }
        }

        /// A smooth run of rings through a few measured sections.
        static func rings(_ sections: [(V,Float,Float)], steps: Int, bones: (V,Float) -> Skin) -> [Ring] {
            var all: [Ring] = []
            let count = sections.count-1
            for i in 0..<count {
                let a = sections[max(0,i-1)], b = sections[i], c = sections[i+1], d = sections[min(count,i+2)]
                for k in 0..<(i == count-1 ? steps+1 : steps) {
                    let t = Float(k)/Float(steps), t2 = t*t, t3 = t2*t
                    func curve(_ p: Float, _ q: Float, _ r: Float, _ s: Float) -> Float {
                        0.5*(2*q+(r-p)*t+(2*p-5*q+4*r-s)*t2+(3*q-p-3*r+s)*t3)
                    }
                    let centre = V(curve(a.0.x,b.0.x,c.0.x,d.0.x),curve(a.0.y,b.0.y,c.0.y,d.0.y),curve(a.0.z,b.0.z,c.0.z,d.0.z))
                    let across = max(0.0004,curve(a.1,b.1,c.1,d.1)), deep = max(0.0004,curve(a.2,b.2,c.2,d.2))
                    all.append(Ring(centre:centre,across:across,deep:deep,bones:bones(centre,(Float(i)+t)/Float(count))))
                }
            }
            return all
        }

        /// Shares a place between the two bones of a chain whose middles lie either side of it.
        static func share(_ along: Float, _ middles: [Float], from first: Int) -> Skin {
            if along <= middles[0] {return Skin(Float(first),Float(first),0,0)}
            for i in 1..<middles.count where along <= middles[i] {
                let t = (along-middles[i-1])/(middles[i]-middles[i-1])
                return Skin(Float(first+i-1),Float(first+i),t,0)
            }
            let last = Float(first+middles.count-1)
            return Skin(last,last,0,0)
        }

        // MARK: Trunk and head

        static func belly(_ p: V, _ n: V) -> Float {
            // The pale front runs from the chin to the groin and just shows along the flanks.
            Squirrel.ramp(0.08,-0.42,n.z)
        }
        static func russet(_ p: V, _ n: V) -> Float {
            // A deep saddle down the back and brighter flanks, broken up in soft patches.
            let saddle = Squirrel.ramp(0.55,1,n.z)*(1-Squirrel.ramp(0.006,0.022,abs(p.x)))
            let patches = sin(p.y*210+p.x*90)*sin(p.x*260-p.z*170)
            return 0.76-0.36*saddle+0.10*patches
        }

        mutating func addBody() {
            let sections: [(V,Float,Float)] = [
                (V(0,-0.088,0.050),0.002,0.002), (V(0,-0.079,0.050),0.020,0.020),
                (V(0,-0.060,0.050),0.033,0.031), (V(0,-0.035,0.052),0.035,0.033),
                (V(0,-0.008,0.051),0.030,0.029), (V(0,0.020,0.049),0.030,0.028),
                (V(0,0.042,0.048),0.028,0.026), (V(0,0.062,0.050),0.020,0.020),
                (V(0,0.078,0.054),0.013,0.013)
            ]
            let middles: [Float] = [-0.053,-0.010,0.034,0.069]
            let rings = Self.rings(sections,steps:5) {centre,_ in Self.share(centre.y,middles,from:pelvis)}
            loft(rings,sides:28,coat:Coat(length:0.011,width:0.0015,density:1,lift:0.30,flow:V(0,-1,0)),
                 tone:Self.russet,cream:Self.belly)
        }

        mutating func addHead() {
            let bone = Skin(Float(head),Float(head),0,0)
            let sections: [(V,Float,Float)] = [
                (V(0,0.066,0.052),0.006,0.006), (V(0,0.074,0.055),0.018,0.017),
                (V(0,0.090,0.058),0.0235,0.0215), (V(0,0.104,0.056),0.0195,0.0180),
                (V(0,0.117,0.052),0.0125,0.0118), (V(0,0.127,0.050),0.0075,0.0072),
                (V(0,0.133,0.050),0.0015,0.0015)
            ]
            let rings = Self.rings(sections,steps:4) {centre,_ in
                centre.y > 0.082 ? bone : Skin(Float(neck),Float(head),Squirrel.ramp(0.066,0.082,centre.y),0)
            }
            loft(rings,sides:22,coat:Coat(length:0.0055,width:0.0012,density:1.2,lift:0.28,flow:V(0,-1,0)),
                 tone:{p,n in 0.74-0.26*Squirrel.ramp(0.5,1,n.z)*(1-Squirrel.ramp(0.004,0.015,abs(p.x)))},
                 cream:{p,n in Squirrel.ramp(0.0,-0.5,n.z)})
            for (i,s) in [Float(-1),1].enumerated() {
                // A dark bright eye in a pale ring, set high on the side.
                sphere(V(s*0.0180,0.1035,0.0635),0.0058,9,0.0,3,bone)
                for k in 0..<14 {
                    let turn = Float(k)/14*2 * .pi
                    let rim = V(s*0.0198,0.1035+cos(turn)*0.0075,0.0632+sin(turn)*0.0072)
                    hair(rim,V(s,0.1,0.3),simd_normalize(V(s*0.3,cos(turn),sin(turn))),0.0032,0.0022,
                         material:5,open:1.5,tone:1.5,tip:0.75,Skin(bone.x,bone.y,0,0.7))
                }
                // Tall ears, broad at the root, with the winter's long tufts.
                let ear = Skin(Float(ears+i),Float(ears+i),0,0)
                let root = earRoot(s), tip = earTip(s), middle = (root+tip)/2
                loft(Self.rings([(root-V(0,0,0.004),0.0072,0.0045),(middle,0.0082,0.0030),(tip,0.0016,0.0012)],steps:4) {_,_ in ear},
                     sides:10,coat:Coat(length:0.0045,width:0.0011,density:1.6,lift:0.2,flow:simd_normalize(tip-root)),
                     tone:{_,n in n.y < -0.2 ? 0.30 : 0.62})
                for k in 0..<70 {
                    let spread = V(random()-0.5,random()-0.5,random()-0.5)
                    let way = simd_normalize(simd_normalize(tip-root)+spread*0.55)
                    let from = tip+(root-tip)*(random()*0.22)
                    hair(from,V(0,-1,0.2),way,0.014+random()*0.022,0.0012,material:5,open:0.7,
                         tone:0.20+Float(k%5)*0.08,tip:0.3,ear)
                }
                // Whiskers.
                for k in 0..<6 {
                    let from = V(s*0.0075,0.122-Float(k%3)*0.003,0.049-Float(k/3)*0.003)
                    hair(from,V(s,0,1),simd_normalize(V(s,0.25-Float(k%3)*0.3,0.18-Float(k/3)*0.3)),0.026,0.0005,
                         material:5,open:1.2,tone:0.2,tip:0.3,bone)
                }
            }
            sphere(V(0,0.1315,0.0505),0.0032,7,0.2,4,bone)
        }

        mutating func sphere(_ centre: V, _ r: Float, _ sides: Int, _ tip: Float, _ material: Float, _ bones: Skin) {
            let first = mesh.vertices.count, rows = sides*2/3+2
            for j in 0...rows {
                let v = Float(j)/Float(rows) * .pi - .pi/2
                for s in 0...sides {
                    let turn = Float(s)/Float(sides)*2 * .pi
                    let n = V(cos(v)*cos(turn),sin(v),cos(v)*sin(turn))
                    _ = add(centre+n*r,n,SIMD2(Float(s)/Float(sides),Float(j)/Float(rows)),material,1,0.4,tip,bones)
                }
            }
            for j in 0..<rows {
                for s in 0..<sides {
                    let a = first+j*(sides+1)+s, b = a+sides+1
                    face(a,a+1,b+1)
                    face(a,b+1,b)
                }
            }
        }

        // MARK: Limbs

        /// A rounded limb from one joint to the next. Its ends share the neighbouring bone, so
        /// that a bent knee stays closed.
        mutating func limb(_ a: V, _ b: V, _ ra: Float, _ rb: Float, _ bone: Int, _ parent: Int,
                           coat: Coat, tone: Float, ends: Float) {
            let d = simd_normalize(b-a)
            let sections: [(V,Float,Float)] = [
                (a-d*ra*0.8,ra*0.25,ra*0.25), (a,ra,ra), (a+(b-a)*0.5,(ra+rb)*0.52,(ra+rb)*0.48),
                (b,rb,rb), (b+d*rb*0.8,rb*0.2,rb*0.2)
            ]
            let rings = Self.rings(sections,steps:3) {centre,_ in
                let t = simd_dot(centre-a,b-a)/simd_length_squared(b-a)
                return Skin(Float(parent),Float(bone),parent == bone ? 0 : 0.5+0.5*Squirrel.ramp(0,0.35,t),0)
            }
            loft(rings,sides:12,coat:coat,tone:{p,n in mix(tone,ends,Squirrel.ramp(0,1,simd_dot(p-a,b-a)/simd_length_squared(b-a)))},
                 cream:{p,n in Squirrel.ramp(-0.35,-0.85,n.z)*0.7})
        }

        mutating func addLimbs() {
            for (i,s) in [Float(-1),1].enumerated() {
                let arm = arms+i*3, leg = legs+i*3
                let close = Coat(length:0.0070,width:0.0012,density:1,lift:0.25,flow:V(0,-1,0))
                let haunch = Coat(length:0.0105,width:0.0015,density:1,lift:0.30,flow:V(0,-1,0))
                limb(shoulder(s),elbow(s),0.0145,0.0095,arm,chest,coat:close,tone:0.82,ends:0.74)
                limb(elbow(s),wrist(s),0.0098,0.0056,arm+1,arm,coat:close,tone:0.72,ends:0.18)
                // The great muscle of the thigh stands proud of the flank.
                limb(hip(s),knee(s),0.0200,0.0125,leg,pelvis,coat:haunch,tone:0.80,ends:0.76)
                limb(knee(s),ankle(s),0.0122,0.0058,leg+1,leg,coat:close,tone:0.72,ends:0.22)
                limb(ankle(s),ball(s),0.0058,0.0064,leg+2,leg+1,
                     coat:Coat(length:0.0045,width:0.0011,density:1.3,lift:0.2,flow:V(0,-1,0)),tone:0.16,ends:-0.18)
                // Four long fingers in front and five toes behind, each with a hooked claw.
                for k in 0..<4 {
                    let f = Float(k)-1.5
                    toe(palm(s)+V(f*0.0044,-0.003,0.000),V(f*0.36+s*0.06,1,0),0.0155-abs(f)*0.0014,arm+2)
                }
                limb(wrist(s),palm(s),0.0066,0.0068,arm+2,arm+2,
                     coat:Coat(length:0.0038,width:0.0010,density:1.3,lift:0.2,flow:V(0,-1,0)),tone:0.10,ends:-0.18)
                for k in 0..<5 {
                    let f = Float(k)-2
                    toe(ball(s)+V(f*0.0043,-0.002,0),V(f*0.32+s*0.22,1,0),0.0170-abs(f)*0.0019,leg+2)
                }
            }
        }

        mutating func toe(_ root: V, _ way: V, _ length: Float, _ bone: Int) {
            let bones = Skin(Float(bone),Float(bone),0,0)
            let d = simd_normalize(way)
            let knuckle = root+d*length*0.55+V(0,0,0.0032), end = root+d*length
            loft(Self.rings([(root,0.0028,0.0028),(knuckle,0.0021,0.0021),(end,0.0017,0.0017),(end+d*0.0012,0.0004,0.0004)],steps:2) {_,_ in bones},
                 sides:6,material:4,tone:{_,_ in 0.2})
            // Claws curve down into the bark.
            loft(Self.rings([(end,0.0013,0.0015),(end+d*0.0032+V(0,0,0.0010),0.0008,0.0011),
                             (end+d*0.0058-V(0,0,0.0032),0.0001,0.0001)],steps:2) {_,_ in bones},
                 sides:5,material:3,tone:{_,_ in 0.3})
        }

        // MARK: Tail

        mutating func addTail() {
            let root = tailRoot, long = Float(tailBones)*tailStep
            var sections: [(V,Float,Float)] = []
            for (t,r) in [(Float(-0.05),Float(0.006)),(0.05,0.0085),(0.2,0.012),(0.45,0.015),(0.7,0.014),(0.9,0.010),(1,0.002)] {
                sections.append((root-V(0,t*long,0),r,r*0.85))
            }
            let middles = (0..<tailBones).map {(Float($0)+0.5)*tailStep}
            let rings = Self.rings(sections,steps:7) {centre,_ in Self.share(root.y-centre.y,middles,from:tail)}
            loft(rings,sides:16,tone:{p,n in 0.55+0.10*sin((p.y-root.y)*300)})
            // The brush: long hairs all round, swept towards the tip and fuller beyond the root.
            let count = 4600
            for i in 0..<count {
                let t = (Float(i)+random())/Float(count)
                let turn = random()*2 * .pi
                let out = V(cos(turn),0,sin(turn))
                let full = 0.34+0.68*Squirrel.ramp(0,0.38,t)-0.20*Squirrel.ramp(0.86,1,t)
                let from = root-V(0,t*long,0)+out*(0.010*full)*V(1.25,0,0.8)
                let sweep = V(out.x*1.30,-0.62-random()*0.6,out.z*(0.52+0.2*random()))
                let way = simd_normalize(sweep+V(random()-0.5,0,random()-0.5)*0.35)
                let tip = t > 0.93
                let length = (0.020+random()*0.018)*full*(tip ? 1.2 : 1)
                // Darker down the middle and in bands, brighter at the fringe.
                let tone = 0.40+random()*0.34+0.16*abs(out.x)+0.08*sin(t*31)-(random() > 0.86 ? 0.35 : 0)
                hair(from,simd_normalize(out+V(0,0,0.35)),tip ? simd_normalize(way+V(0,-1.6,0)) : way,length,0.0019,
                     material:5,open:0.78+0.35*random(),tone:tone,tip:0.34+random()*0.28,
                     Self.share(t*long,middles,from:tail))
            }
        }

        // MARK: Hair

        mutating func hair(_ root: V, _ normal: V, _ way: V, _ length: Float, _ width: Float, material: Float,
                           open: Float, tone: Float, tip: Float, _ bones: Skin) {
            let n = simd_normalize(normal)
            var across = simd_cross(way,n)
            across = simd_length(across) > 1e-4 ? simd_normalize(across) : V(1,0,0)
            // A random roll keeps some of each tuft broadside from every side.
            let roll = (random()-0.5)*2.2
            across = across*cos(roll)+simd_cross(way,across)*sin(roll)
            let uv = SIMD2(root.x/0.016+root.z/0.022,root.y/0.024)
            let a = add(root-across*(width/2),n,uv,material,open*0.82,tone,0.2,bones)
            let b = add(root+across*(width/2),n,uv,material,open*0.82,tone,0.2,bones)
            let c = add(root+way*length,n,uv+SIMD2(0,length/0.024),material,open*1.1,tone,tip,bones)
            face(a,b,c)
        }

        mutating func addCoat(limit: Int) {
            let total = patches.reduce(Float(0)) {$0+$1.weight}
            let count = limit-mesh.indices.count/3
            guard total > 0, count > 0 else {return}
            let step = total/Float(count)
            var index = 0, before: Float = 0
            for i in 0..<count {
                // Even steps through the surface, jittered: no bald patches, no rows.
                let target = (Float(i)+random())*step
                while index < patches.count-1 && before+patches[index].weight < target {
                    before += patches[index].weight
                    index += 1
                }
                let patch = patches[index], coat = patch.coat
                let va = mesh.vertices[patch.a], vb = mesh.vertices[patch.b], vc = mesh.vertices[patch.c]
                let s = random().squareRoot(), r = random()
                let wa = 1-s, wb = s*(1-r), wc = s*r
                func blend(_ a: SIMD4<Float>, _ b: SIMD4<Float>, _ c: SIMD4<Float>) -> SIMD4<Float> {a*wa+b*wb+c*wc}
                let p = blend(va.position,vb.position,vc.position), n = blend(va.normal,vb.normal,vc.normal)
                let aux = blend(va.uvAux,vb.uvAux,vc.uvAux)
                let normal = simd_normalize(V(n.x,n.y,n.z))
                var lie = coat.flow-normal*simd_dot(coat.flow,normal)
                lie = simd_length(lie) > 1e-3 ? simd_normalize(lie) : coat.flow
                let stray = V(random()-0.5,random()-0.5,random()-0.5)*0.45
                let way = simd_normalize(lie+normal*(coat.lift*(0.5+random()))+stray)
                let pale = skin[patch.a].w*wa+skin[patch.b].w*wb+skin[patch.c].w*wc
                var bones = skin[s > 0.5 ? (r < 0.5 ? patch.b : patch.c) : patch.a]
                bones.w = pale
                hair(V(p.x,p.y,p.z)-normal*0.0003,normal,way,coat.length*(0.7+0.6*random()),coat.width,material:5,
                     open:n.w,tone:aux.z+(random()-0.5)*0.34,tip:coat.tip*(0.6+0.5*random()),bones)
            }
        }
    }
}

/// The squirrel's buffers. The mesh never changes. Each new pose writes its bones into the
/// next of a few copies of the rig, so that a frame still being drawn keeps its own.
final class SquirrelModel {
    private static let copies = 4
    private let vertices, indices: MTLBuffer
    private let rigs: [MTLBuffer]
    private let rest: [simd_float4x4]
    private let count: Int
    private var turn = 0
    private var written: [SIMD4<Float>] = []

    init(_ device: MTLDevice) throws {
        let (mesh,skin) = Squirrel.make()
        let head = Squirrel.bones*3, stride = MemoryLayout<SIMD4<Float>>.stride
        guard let v = device.makeBuffer(bytes:mesh.vertices,length:mesh.vertices.count*MemoryLayout<OakVertex>.stride),
              let i = device.makeBuffer(bytes:mesh.indices,length:mesh.indices.count*MemoryLayout<UInt32>.stride)
        else {throw Renderer.Failure.noBuffer}
        v.label = "Squirrel"
        i.label = "Squirrel indices"
        vertices = v
        indices = i
        count = mesh.indices.count
        rigs = try (0..<Self.copies).map { _ in
            guard let rig = device.makeBuffer(length:(head+skin.count)*stride,options:.storageModeShared)
            else {throw Renderer.Failure.noBuffer}
            rig.label = "Squirrel bones and skin"
            skin.withUnsafeBytes {rig.contents().advanced(by:head*stride).copyMemory(from:$0.baseAddress!,byteCount:$0.count)}
            return rig
        }
        rest = Squirrel.rest.map {$0.matrix.inverse}
    }

    var buffers: [MTLBuffer] {[vertices,indices]+rigs}

    /// `shown` below one brings it in grain by grain.
    func draw(_ e: some ForestDrawing, pose: ViewPose, flight: Flight?, bark: Bark, shown: Float) {
        let body = Squirrel.Body(pose,flight:flight,bark:bark)
        var rows: [SIMD4<Float>] = []
        rows.reserveCapacity(Squirrel.bones*3)
        for (bone,inverse) in zip(Squirrel.skeleton(body,bark:bark),rest) {
            let m = (bone.matrix*inverse).transpose
            rows += [m.columns.0,m.columns.1,m.columns.2]
        }
        // The sun's pass and the eye's share one copy.
        if rows != written {
            turn = (turn+1)%Self.copies
            rows.withUnsafeBytes {rigs[turn].contents().copyMemory(from:$0.baseAddress!,byteCount:$0.count)}
            written = rows
        }
        e.mesh(vertices,offset:0,place:Placement(origin:F4(0,0,0,shown),part:[5,0,0,0]),wind:rigs[turn])
        e.indexed(indices,count:count,type:.uint32,offset:0,base:0)
    }
}
