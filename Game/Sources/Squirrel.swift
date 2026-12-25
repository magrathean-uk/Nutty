import Foundation
import MetalKit
import simd

/// The red squirrel.
///
/// Its skin and every hair of its coat are sculpted by Tools/SquirrelBake.swift into
/// Assets/Squirrel.bin; SquirrelRig.swift holds what the two agree on. Everything follows at
/// most two bones. The skeleton is worked out afresh from each pose, with no memory and no
/// simulation, so a still and a replay show the same animal. It climbs (below) or waits beside
/// the trunk (SquirrelWaiting.swift).
enum Squirrel {
    typealias V = SIMD3<Float>
    typealias Rig = SquirrelRig
    typealias Segment = SquirrelRig.Segment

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
                pose.steps = nil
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
    static func mix(_ a: Float, _ b: Float, _ t: Float) -> Float {a+(b-a)*t}

    /// The middle joint of a two-bone limb. A reach beyond both bones stretches them, so that
    /// a planted foot never leaves its hold.
    static func joint(_ root: V, _ end: V, _ one: Float, _ two: Float, towards pole: V) -> V {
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
        if let steps = pose.steps {return bounding(side,pose,steps)}
        let cycle = Climb.Tuning.strideLength, duty: Float = 0.22
        let offset: Float = side < 0 ? 0 : 0.5
        let phase = pose.stride+offset-floor(pose.stride+offset)
        let lean = pose.turning*min(1,2*pose.stride)
        let pace = hypotf(Climb.Tuning.climbSpeed,lean*Course.radius)
        func landing(after distance: Float) -> Climb.Hold {
            Climb.Hold(height:pose.height-0.016+distance*Climb.Tuning.climbSpeed/pace,
                       angle:pose.angle+side*0.040/Course.radius+(distance+duty*cycle/2)*lean/pace)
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
        let still = Climb.Hold(height:pose.height-0.044,angle:pose.angle+side*0.042/Course.radius)
        hold.height = mix(still.height,hold.height,moving)
        hold.angle = mix(still.angle,hold.angle,moving)
        return (hold.braced(side,against:pose.boughs,lift:lift),lift*moving)
    }

    /// In the endless run the climb itself says where a hind foot stands and when it lands.
    private static func bounding(_ side: Float, _ pose: ViewPose, _ steps: Climb.Steps) -> (hold: Climb.Hold, lift: Float) {
        let foot = pose.paw(side < 0 ? .leftFoot : .rightFoot,steps)
        // Both feet stand square before the first stride.
        let moving = min(1,2.5*pose.stride), lift = foot.lift*moving*pose.liftFactor
        let hold = Climb.Hold(height:mix(pose.height-0.044,foot.height,moving),
                              angle:mix(pose.angle+side*0.042/Course.radius,foot.angle,moving))
        return (hold.braced(side,against:pose.boughs,lift:lift),lift)
    }

    /// What a bound does to the spine, joint by joint from the rump to the nose. The hands land on the
    /// whole stride, the feet a third of a stride later. It is gathered as the feet land, with a round
    /// back, and stretched out long in the flight. The end that bears weight sinks.
    private static func bend(_ stride: Float) -> [V] {
        func wave(_ peak: Float) -> Float {cos(2 * .pi*(stride-peak))}
        let gather = wave(0.40), hop = 0.003+0.007*wave(0.74), hands = wave(0.12), feet = wave(0.46)
        let along: [Float] = [0.015,0.008,0,-0.008,-0.010,-0.012]
        let arch: [Float] = [-0.002,0.009,0.011,0.003,0,0]
        let front: [Float] = [0,0.1,0.5,1,0.8,0.5], rear: [Float] = [1,0.8,0.3,0,0,0]
        return (0..<6).map {V(0,along[$0]*gather,arch[$0]*gather+hop-0.005*(front[$0]*hands+rear[$0]*feet))}
    }

    /// Every bone in world space, a pure function of the pose: climbing, waiting beside the
    /// trunk, or part of the way from one to the other.
    static func skeleton(_ body: Body, bark: Bark) -> [Segment] {
        let perch = body.pose.perch
        if perch <= 0 {return climbing(body,bark:bark)}
        let waiting = waiting(body.pose,bark:bark)
        if perch >= 1 {return waiting}
        // It swings out from the wood as it turns, bone by bone.
        let out = Course.radial(body.pose.angle)*(0.012*sin(.pi*perch))
        return zip(climbing(body,bark:bark),waiting).map {blend($0,$1,perch,out:out)}
    }

    private static func turn(_ s: Segment) -> simd_quatf {
        let d = simd_normalize(s.b-s.a)
        let back = simd_normalize(s.up-d*simd_dot(s.up,d))
        return simd_quatf(simd_float3x3(simd_cross(d,back),d,back))
    }
    private static func blend(_ one: Segment, _ two: Segment, _ t: Float, out: V) -> Segment {
        let q = simd_slerp(turn(one),turn(two),t)
        let a = one.a+(two.a-one.a)*t+out
        let long = mix(simd_distance(one.a,one.b),simd_distance(two.a,two.b),t)
        return Segment(a:a,b:a+q.act(V(0,1,0))*long,up:q.act(V(0,0,1)),wide:mix(one.wide,two.wide,t),deep:mix(one.deep,two.deep,t))
    }

    private static func climbing(_ body: Body, bark: Bark) -> [Segment] {
        let pose = body.pose, air = body.air, u = body.progress
        let moving = min(1,2.5*pose.stride)*(1-air)
        let turn = max(-1.6,min(1.6,pose.turning))
        let slip = ramp(0,0.12,pose.slip)*(1-ramp(0.78,1,pose.slip))
        // It points where it is going, a little, while the camera only follows round.
        let pace = pose.steps == nil ? Climb.Tuning.climbSpeed : max(Climb.Tuning.climbSpeed,pose.speed)
        let heading = atan2(turn*Course.radius,pace)*0.8*(1-air)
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
        // In a bound it does so once a stride, and does not sway.
        let bound = pose.bounding*moving, walk = moving*(1-pose.bounding)
        let beat = 4 * .pi * pose.stride, sway = sin(2 * .pi * pose.stride)
        let flex = sin(beat)*walk, gather = cos(beat)*walk
        // Over the edge it stretches long, then humps to bring the hind feet through.
        let hump = air*sin(.pi*ramp(0.3,0.85,u))
        var spine = Rig.spine
        spine[0] += V(-0.006*sway*walk-0.006*turn,0.008*gather,-0.003*flex+0.004*slip)
        spine[1] += V(-0.003*sway*walk-0.003*turn,0.004*gather,0.008*flex+0.012*hump)
        spine[2] += V(0.002*sway*walk,0,0.004*flex+0.010*hump)
        spine[3] += V(0.006*sway*walk+0.003*turn,-0.002*gather,0.008*slip)
        spine[4] += V(0.003*sway*walk+0.007*turn,-0.003*gather+0.005*air*(1-ramp(0.6,0.95,u)),0.010*slip-0.004*air)
        spine[5] += V(0.020*turn+0.002*sin(pose.time*2.1)*(1-moving),-0.004*gather-0.008*slip,
                      0.014*slip-0.012*air*(1-ramp(0.7,1,u)))
        if bound > 0 {
            let bend = bend(pose.stride)
            for i in spine.indices {spine[i] += bend[i]*bound}
        }
        // The shoulder blade glides after a long reach, and the hip after a long push.
        func gliding(_ root: V, _ end: V, _ long: Float, _ most: Float) -> V {
            guard pose.steps != nil else {return root}
            let way = end-root, far = simd_length(way), over = far-long*0.94, soft: Float = 0.006
            let slack = over > soft ? over : over < -soft ? 0 : (over+soft)*(over+soft)/(4*soft)
            return root+way/max(0.001,far)*(most*tanh(slack/most)*(1-air))
        }
        var all = [Segment]()
        for i in 0..<4 {all.append(Segment(a:at(spine[i]),b:at(spine[i+1]),up:up))}
        // The head keeps its length, whatever the spine does beneath it.
        let nape = at(spine[4])
        all.append(Segment(a:nape,b:nape+simd_normalize(at(spine[5])-nape)*simd_distance(Rig.spine[4],Rig.spine[5]),up:up))

        // The ears ride on the head and flick now and then.
        let skull = all[Rig.head].matrix*Rig.rest[Rig.head].matrix.inverse
        func onHead(_ p: V) -> V {let q = skull*SIMD4(p,1);return V(q.x,q.y,q.z)}
        for s: Float in [-1,1] {
            let flick = pow(max(0,sin(pose.time*2.3+s*1.9)),18)*0.004
            let ear = Rig.rest[Rig.ears+(s < 0 ? 0 : 1)]
            let tip = ear.b+V(s*flick,-0.009*air-flick,-0.004*air)
            all.append(Segment(a:onHead(ear.a),b:onHead(tip),up:forward))
        }

        let grips = pose.grips()
        for (s,grip) in [(Float(-1),grips.0),(Float(1),grips.1)] {
            var root = at(Rig.shoulder(s)+spine[3]-Rig.spine[3])
            // The hands land on the holds the simulation gives. A wider swing than the first
            // person paws use lets the reach read from behind.
            let across = grip.angle+s*(0.004+0.016*slip)/Course.radius
            var paw = wood(across,grip.height+0.016*slip,0.0035+grip.lift*1.4)
            if air > 0 {
                // Side by side in front, the head between them, then down and apart to meet the new bark.
                let meet = ramp(0.60,0.92,u)
                let flying = at(V(s*mix(0.026,0.046,meet),mix(0.134,0.112,meet),mix(0.030,-0.004,meet)))
                paw += (flying-paw)*air
            }
            let along = simd_normalize(forward+right*(s*(0.12+0.3*slip)))
            let hand = paw-along*0.0125+up*0.0052
            root = gliding(root,hand,Rig.arm.0+Rig.arm.1,0.024)
            // In the air both blades slide forward, and the elbows stay in below the chest.
            root += (forward*0.013-right*(s*0.003))*air
            let bend = joint(root,hand,Rig.arm.0,Rig.arm.1,towards:right*(s*(1-0.45*air))-forward*0.7-up*(0.10+0.65*air))
            all += [Segment(a:root,b:bend,up:up),Segment(a:bend,b:hand,up:up),Segment(a:hand,b:paw,up:up)]
        }
        for s: Float in [-1,1] {
            var root = at(Rig.hip(s)+spine[0]-Rig.spine[0])
            let foot = hindFoot(s,pose)
            var toe = wood(foot.hold.angle+s*0.012*slip/Course.radius,foot.hold.height-0.018*slip,0.0035+foot.lift)
            // The long foot lies on the bark with its toes turned out.
            var along = simd_normalize(forward+right*(s*(0.52+0.25*slip)))
            var heel = toe-along*0.0325+up*0.0095
            if air > 0 {
                // They push off, trail close together below the root of the tail, and swing through under
                // the belly to land.
                let meet = ramp(0.52,0.94,u), trailing = ramp(0.14,0.36,u), under = sin(.pi*meet)
                let flying = at(V(s*mix(mix(0.034,0.019,trailing),0.044,meet),mix(-0.168,-0.026,meet),mix(0.026,-0.002,meet)-0.026*under))
                let pushed: V = right*(s*0.10)-forward, reaching: V = forward+right*(s*0.35)
                let trail = simd_normalize(simd_mix(pushed,reaching,V(repeating:meet))-up*(0.9*under))
                toe += (flying-toe)*air
                along = simd_normalize(simd_mix(along,trail,V(repeating:air)))
                heel = toe-along*0.0325+up*(0.0095*(1-air*(1-meet)))
            }
            // A heel drawn up to the hip would leave the knee free to spin about it.
            let tucked = max(0,0.034-simd_distance(root,heel))
            heel += (right*(s*0.6)-forward*0.8)*tucked
            root = gliding(root,heel,Rig.leg.0+Rig.leg.1,0.016)
            // Stretched out behind, the knees stay in below the hips.
            let long = air*(1-ramp(0.52,0.9,u))
            let bend = joint(root,heel,Rig.leg.0,Rig.leg.1,towards:right*(s*(0.80-0.60*long))+forward*(0.95-0.55*long)-up*(0.60+0.30*long))
            all += [Segment(a:root,b:bend,up:up),Segment(a:bend,b:heel,up:up),Segment(a:heel,b:toe,up:up)]
        }

        // The tail hangs from the rump. Its rest is a shallow S out from the body and along the bark;
        // the rump's own way through the last moments, weight and air do the rest.
        let landed = pose.height-pose.stride*Climb.Tuning.strideLength
        // A new tree is reached low down, and a tail spread for the landing settles in a stride.
        let settling = (1-ramp(0.05,0.9,pose.stride))
            * (pose.steps == nil ? ramp(0.9,1.3,landed)*(1-ramp(2.2,2.6,landed)) : pose.tree > 0 && pose.height < 3.5 ? 1 : 0)
        let flare = max(settling*(1-air),air*ramp(0.6,0.95,u))
        // In the air a slow wave runs down it, with which the squirrel steers.
        let shape = (0..<Rig.tailBones).map {i -> V in
            let t = Float(i+1)/Float(Rig.tailBones)
            // At speed the tail streams out straight behind.
            let calm = 1-0.65*min(1,pose.rush)*(1-air)
            var rise = mix((0.34-0.75*t+0.50*t*t)*calm,0.03+0.10*sin(.pi*(t-0.9*u)),air), side = mix((0.42*sin(.pi*t*1.1)-0.10*t)*calm-turn*0.35*t,0.17*sin(.pi*(1.3*t-1.5*u)),air)
            rise += flare*(0.12+0.40*t)+slip*0.30*t
            side += flare*0.70*sin(.pi*t*0.8)+slip*0.75*sin(.pi*t*1.4)
            return simd_normalize(-forward+up*rise+right*side)
        }
        let start = at(Rig.tailRoot+spine[0]-Rig.spine[0])
        let axisUp = V(0,1,0), away = simd_dot(body.origin,Course.radial(pose.angle))
        let line = Tail.hang(from:start,rest:shape,at:pose.time,still:pose.reduced,weight:1-air,
                             stream:body.forward*(-4*air),stiff:1+1.6*air,glide:pose.bounding*(1-air),
            root:{back in
                // Where the rump was `back` seconds ago, by the stride that led here.
                guard air == 0, pose.liftFactor > 0 else {return start}
                let long = pose.steps == nil ? Climb.Tuning.strideLength : pose.length
                let speed = pose.steps == nil ? Climb.Tuning.climbSpeed : max(0.05,pose.speed)
                let gone = min(pose.stride,back*speed/long), then = pose.stride-gone
                // The quick beat of the endless run would set the brush swinging. It streams instead.
                let way = gone*long, alive = min(1,2.5*then)*(pose.steps == nil ? 1 : 0.4*(1-pose.bounding))
                let beat = 4 * .pi * then, sway = sin(2 * .pi * then)
                let hip = V(-0.006*sway*alive-0.006*turn,0.008*cos(beat)*alive,-0.003*sin(beat)*alive+0.004*slip)
                let angle = pose.angle-turn*way/speed
                let radial = Course.radial(angle), beside = Course.tangent(angle)
                let p = Rig.tailRoot+hip
                let ahead = axisUp*cos(heading)+beside*sin(heading), across = beside*cos(heading)-axisUp*sin(heading)
                var old = radial*(away+p.z)
                old += axisUp*(pose.height-way)
                old += ahead*p.y
                old += across*p.x
                return old
            },clear:{p in
                guard pose.crossing == nil else {return p}
                // The brush lies on the bark and never in it.
                let angle = atan2(p.x,p.z), out = hypotf(p.x,p.z), floor = bark.radius(angle,p.y)+0.020
                return out < floor ? p+Course.radial(angle)*(floor-out) : p
            })
        for i in 0..<Rig.tailBones {
            // In the air the hair parts to both sides, and the brush lies on it flat and wide.
            var piece = Segment(a:line[i],b:line[i+1],up:up)
            (piece.wide,piece.deep) = (1+0.28*air,1-0.25*air)
            all.append(piece)
        }
        return all
    }

}

/// A chain with weight that hangs from the rump and springs back to its rest. It keeps no memory:
/// each picture runs the last moments again, from the rest up to its own time, so that a still, a
/// replay and a dropped frame all show the same tail. The run is long enough for the start of it to
/// have died away.
enum Tail {
    typealias V = SIMD3<Float>
    private static let steps = 40, tick: Float = 1/64

    /// `rest` holds the way of each piece when nothing pulls at it. `root` tells where the first joint
    /// was so many seconds ago, and `clear` moves a place out of the wood. `stream` is air that comes
    /// on top of the wood's own wind. With `glide` it skims the ridges of the bark, which would
    /// otherwise throw it up at speed.
    /// `long` is the length of a piece. `moving` gives the rest as it was so many seconds ago, for a tail that is flicked.
    static func hang(from start: V, rest: [V], at time: Float, still: Bool, weight: Float, stream: V, stiff: Float, glide: Float = 0,
                     long: Float = SquirrelRig.tailStep, moving: ((Float) -> [V])? = nil,
                     root: (Float) -> V, clear: (V) -> V) -> [V] {
        let count = rest.count
        var goal = moving?(Float(steps)*tick) ?? rest
        func laid(_ from: V) -> [V] {goal.reduce(into:[from]) {$0.append($0.last!+$1*long)}}
        var now = laid(root(Float(steps)*tick)), before = now
        let first = root(Float(steps+1)*tick)-now[0]
        for i in before.indices {before[i] += first}
        for step in stride(from:steps-1,through:0,by:-1) {
            let back = Float(step)*tick, moment = time-back
            let base = step == 0 ? start : root(back)
            if let moving {goal = step == 0 ? rest : moving(back)}
            var old = now
            now[0] = base
            for i in 1...count {
                let t = Float(i)/Float(count), p = old[i]
                let speed = (p-before[i])/tick
                // The brush catches the air more the longer its hair is, and flutters a little.
                let gust = OakBreeze.gust(time:moment-Float(i)*0.03,at:p)
                let flutter = 0.35*sin(moment*13.7-Float(i)*0.9)+0.22*sin(moment*21.3-Float(i)*1.4+1.7)
                var air = stream*(1+0.12*flutter)
                air += V(0.829,0.10*flutter,0.559)*(still ? 0 : gust*(1.9+flutter))
                let drag = (3.2+5.0*t)*(1-0.45*max(0,1-t*3))
                let push = V(0,-3.4*weight,0)+(air-speed)*drag
                var next = p+(p-before[i])*0.985+push*(tick*tick)
                // It springs back towards its rest, seen from the piece before: firm at the rump, loose
                // at the end.
                var want = now[i-1]+goal[i-1]*long
                if i > 1 {
                    let bent: V = now[i-1]-now[i-2]-goal[i-2]*long
                    want += bent*0.72
                }
                let loose = 1-t, spring = min(0.9,(0.34*loose*loose+0.045)*stiff)
                next += (want-next)*spring
                let free = next
                next = clear(next)
                // A move out of the wood gives it no speed.
                if glide > 0 {old[i] += (next-free)*glide}
                next = now[i-1]+simd_normalize(next-now[i-1])*long
                now[i] = next
            }
            before = old
        }
        return now
    }
}

/// The squirrel's buffers. The mesh and the hairs never change. Each new pose writes its bones
/// into the next of a few copies of the rig, so that a frame still being drawn keeps its own.
final class SquirrelModel {
    typealias Rig = SquirrelRig
    private static let copies = 16, batch = Rig.clump, bones = Rig.bones*3
    private let vertices, indices, strands: MTLBuffer
    /// Triangles along 64 hairs of so many steps, the same for every batch.
    private let ribbons: [Int:MTLBuffer]
    private let rigs: [MTLBuffer]
    private let rest: [simd_float4x4]
    /// Where each part of SquirrelRig.Part lies in the indices.
    private let parts: [(offset: Int, count: Int)]
    private let clumps: [Rig.Clump]
    /// The clumps that are drawn, sorted by the steps of their hairs and by how many of these, in eighths.
    private var drawn = [[SIMD4<Float>]](repeating:[],count:8*16)
    private let skin, hair: MTLRenderPipelineState
    /// The share of the coat that an older chip draws.
    private let thin: Float
    private let small: Float
    private var turn = 0
    private var written: [SIMD4<Float>] = []

    /// Another animal in the same coat, with bones of its own.
    init(like one: SquirrelModel, _ device: MTLDevice) throws {
        (vertices,indices,strands,ribbons) = (one.vertices,one.indices,one.strands,one.ribbons)
        (rest,parts,clumps,skin,hair,thin,small) = (one.rest,one.parts,one.clumps,one.skin,one.hair,one.thin,one.small)
        rigs = try Self.rigs(device,one.clumps.count)
    }
    private static func rigs(_ device: MTLDevice, _ clumps: Int) throws -> [MTLBuffer] {
        try (0..<copies).map { _ in
            guard let rig = device.makeBuffer(length:(bones+clumps)*MemoryLayout<SIMD4<Float>>.stride,options:.storageModeShared)
            else {throw Renderer.Failure.noBuffer}
            rig.label = "Squirrel bones"
            return rig
        }
    }

    /// `asset` holds an animal with these bones, which rest as `resting` says. `small` is how large a unit
    /// of its file is, for the width of its hairs.
    init(_ device: MTLDevice, bundle: Bundle = .main, asset: String = "Squirrel", resting: [Rig.Segment] = Rig.rest, small: Float = 1,
         pipelines: (skin: MTLRenderPipelineState, hair: MTLRenderPipelineState)) throws {
        self.small = small
        guard let url = bundle.url(forResource:asset,withExtension:"bin"),
              let data = try? Data(contentsOf:url,options:.mappedIfSafe), data.count > 64
        else {throw Renderer.Failure.missingAsset(asset)}
        let head = 2+Rig.Part.allCases.count+Rig.Tuft.allCases.count
        let header = data.withUnsafeBytes {bytes in (0..<head).map {bytes.loadUnaligned(fromByteOffset:$0*4,as:UInt32.self)}}
        func lay(_ counts: ArraySlice<UInt32>, _ size: Int) -> ([(offset: Int, count: Int)],Int) {
            var offset = 0
            return (counts.map {count in
                defer {offset += Int(count)*size}
                return (offset,Int(count))
            },offset)
        }
        let vertexBytes = Int(header[1])*MemoryLayout<OakVertex>.stride, split = 2+Rig.Part.allCases.count
        let (parts,indexBytes) = lay(header[2..<split],4)
        let count = header[split...].reduce(0) {$0+Int($1)}
        let hairBytes = count*Self.batch*MemoryLayout<Rig.Strand>.stride, clumpBytes = count*MemoryLayout<Rig.Clump>.stride
        guard header[0] == 0x33_52_51_53, data.count == head*4+vertexBytes+indexBytes+hairBytes+clumpBytes
        else {throw Renderer.Failure.missingAsset(asset)}
        self.parts = parts
        clumps = data.withUnsafeBytes {bytes in
            (0..<count).map {bytes.loadUnaligned(fromByteOffset:data.count-clumpBytes+$0*MemoryLayout<Rig.Clump>.stride,as:Rig.Clump.self)}
        }
        func buffer(_ label: String, _ length: Int, _ from: UnsafeRawPointer) throws -> MTLBuffer {
            guard let b = device.makeBuffer(bytes:from,length:length) else {throw Renderer.Failure.noBuffer}
            b.label = label
            return b
        }
        (vertices,indices,strands) = try data.withUnsafeBytes {bytes in
            let first = bytes.baseAddress!+head*4
            return (try buffer("Squirrel",vertexBytes,first),try buffer("Squirrel indices",indexBytes,first+vertexBytes),
                    try buffer("Squirrel hair",hairBytes,first+vertexBytes+indexBytes))
        }
        var ribbons: [Int:MTLBuffer] = [:]
        for steps in Set(Rig.Tuft.allCases.flatMap {[$0.steps.near,$0.steps.far]}) {
            var list: [UInt16] = []
            for i in 0..<Self.batch {
                for k in 0..<steps {
                    let a = UInt16(i*(2*steps+1)+k*2)
                    list += k < steps-1 ? [a,a+1,a+3,a,a+3,a+2] : [a,a+1,a+2]
                }
            }
            ribbons[steps] = try list.withUnsafeBytes {try buffer("Ribbons of \(steps)",$0.count,$0.baseAddress!)}
        }
        self.ribbons = ribbons
        (skin,hair) = pipelines
        thin = device.supportsFamily(.apple8) ? 1 : 0.55
        rigs = try Self.rigs(device,count)
        rest = resting.map {$0.matrix.inverse}
    }

    var buffers: [MTLBuffer] {[vertices,indices,strands]+ribbons.values+rigs}
    var pipelines: [MTLRenderPipelineState] {[skin,hair]}

    /// The bones of one picture, written where the shaders read them.
    private func bones(_ pose: ViewPose, _ flight: Flight?, _ bark: Bark) -> (rows: [SIMD4<Float>], skeleton: [Rig.Segment]) {
        let skeleton = Squirrel.skeleton(Squirrel.Body(pose,flight:flight,bark:bark),bark:bark)
        return (zip(skeleton,rest).flatMap {bone,inverse in
            let m = (bone.matrix*inverse).transpose
            return [m.columns.0,m.columns.1,m.columns.2]
        },skeleton)
    }
    /// Its outline for the rays of Tracing.swift. They come before the sun's pass, which finds the same bones.
    func skin(_ pose: ViewPose, flight: Flight?, bark: Bark) -> ContactTracer.Skin {
        let rows = bones(pose,flight,bark).rows
        if rows != written {
            turn = (turn+1)%Self.copies
            rows.withUnsafeBytes {rigs[turn].contents().copyMemory(from:$0.baseAddress!,byteCount:$0.count)}
            written = rows
        }
        let range = parts[Rig.Part.shade.rawValue]
        return .init(part:5,vertices:vertices,order:indices,first:range.offset/4,count:range.count,rig:rigs[turn])
    }

    /// `shown` below one brings it in grain by grain. In the sun's pass only its outline is drawn,
    /// with the pipeline already set; `colour` is the pipeline to go back to afterwards. `eye` is
    /// where the camera is, `fov` half the height it sees at a metre, and `height` that of the
    /// picture in pixels.
    func draw(_ e: some ForestDrawing, pose: ViewPose, flight: Flight?, bark: Bark, shown: Float,
              eye: SIMD3<Float>, fov: Float, height: Int, colour: MTLRenderPipelineState? = nil) {
        #if PROFILE_SCENE
        // What the picture costs without it, or without its tufts.
        let without = ProcessInfo.processInfo.environment["COST_WITHOUT"]
        if without == "squirrel" {return}
        #endif
        draw(e,bones:Squirrel.skeleton(Squirrel.Body(pose,flight:flight,bark:bark),bark:bark),shown:shown,eye:eye,fov:fov,height:height,colour:colour)
    }

    /// The same for any set of bones. `tone` is this animal's own colour, as a share of the one in the file,
    /// and `size` how large it is.
    func draw(_ e: some ForestDrawing, bones skeleton: [Rig.Segment], shown: Float, eye: SIMD3<Float>, fov: Float, height: Int,
              tone: F4 = F4(1,1,1,0), size: Float = 1, colour: MTLRenderPipelineState? = nil) {
        #if PROFILE_SCENE
        let without = ProcessInfo.processInfo.environment["COST_WITHOUT"]
        #endif
        var rows: [SIMD4<Float>] = []
        rows.reserveCapacity(Self.bones+(colour == nil ? 0 : 6000))
        for (bone,inverse) in zip(skeleton,rest) {
            let m = (bone.matrix*inverse).transpose
            rows += [m.columns.0,m.columns.1,m.columns.2]
        }
        let scale = Float(height)*0.5/(fov*max(0.1,simd_distance(eye,skeleton[Rig.chest].a)))
        var draws: [(steps: Int, hairs: Int, first: Int, count: Int)] = []
        if colour != nil {draws = choose(&rows,eye:eye,pixels:Float(height)*0.5/fov,near:scale > 5000,shown:shown,size:size*small)}
        // The sun's pass writes the bones, the eye's the same with the hair it sees.
        if rows != written {
            turn = (turn+1)%Self.copies
            rows.withUnsafeBytes {rigs[turn].contents().copyMemory(from:$0.baseAddress!,byteCount:$0.count)}
            written = rows
        }
        func send(_ part: Rig.Part) {
            let range = parts[part.rawValue]
            e.mesh(vertices,offset:0,place:Placement(origin:F4(0,0,0,shown),spin:.zero,part:[5,0,0,0],tone:tone),wind:rigs[turn])
            e.indexed(indices,count:range.count,type:.uint32,offset:range.offset,base:0)
        }
        guard let colour else {
            send(.shade)
            return
        }
        e.pipeline(hair)
        #if PROFILE_SCENE
        if without == "tufts" {draws = []}
        #endif
        for d in draws {
            e.mesh(strands,offset:0,place:Placement(origin:F4(0,0,0,shown),spin:F4(Float(d.steps),0,0,0),
                   part:[5,UInt32(d.first),0,0],tone:tone),wind:rigs[turn])
            e.indexed(ribbons[d.steps]!,count:d.hairs*(d.steps*6-3),type:.uint16,offset:0,base:0,instances:d.count)
        }
        e.pipeline(skin)
        send(.bare)
        send(scale > 5000 ? .coat : .far)
        e.pipeline(colour)
    }

    /// Adds to `rows` a line for each clump of hair that can be seen, as strandVertex reads it. A hair is
    /// to be about a pixel wide: where it would be finer, fewer and wider ones cover the same. As that
    /// goes by the distance alone, the coat thins out evenly on the camera's way back.
    private func choose(_ rows: inout [SIMD4<Float>], eye: SIMD3<Float>, pixels: Float, near: Bool, shown: Float, size: Float)
        -> [(steps: Int, hairs: Int, first: Int, count: Int)] {
        for key in drawn.indices {drawn[key].removeAll(keepingCapacity:true)}
        let kinds = Rig.Tuft.allCases
        rows.withUnsafeBufferPointer {rows in
            for (i,c) in clumps.enumerated() {
                let kind = kinds[Int(c.size.z)], packed = c.place.w, whole = packed.rounded(.down)
                let a = Int(whole)%32*3, b = Int(whole)/32*3, w = min(1,max(0,(packed-whole)/0.9)), p = SIMD4(c.place.x,c.place.y,c.place.z,1)
                let way = SIMD4(c.way.x,c.way.y,c.way.z,0)
                let x = rows[a]*(1-w)+rows[b]*w, y = rows[a+1]*(1-w)+rows[b+1]*w, z = rows[a+2]*(1-w)+rows[b+2]*w
                let place = SIMD3((x*p).sum(),(y*p).sum(),(z*p).sum())
                let to = eye-place, far = max(0.05,simd_length(to))
                let facing = simd_dot(simd_normalize(SIMD3((x*way).sum(),(y*way).sum(),(z*way).sum())),to)/far
                var share: Float = 1, wider: Float = 1
                let wide = c.size.x*size*pixels/far
                if kind == .whiskers {
                    // From afar they are too fine to show.
                    share = min(1,max(0,scaleOf(pixels/far)))
                    if share <= 0 {continue}
                    wider = max(1,0.95/wide)
                } else {
                    // Hair on the far side is behind the body. The brush is thin, so there one sees some of it.
                    let brush = kind == .tail, spread = max(0,1-c.way.w*c.way.w).squareRoot()
                    if facing+spread < (brush ? -0.45 : -0.22) {continue}
                    share = min(1,wide/Self.fine)*thin
                    wider = pow(1/share,0.92)
                    // Close to, the coat is deeper than it needs to be from afar.
                    share *= pow(share,0.25)
                    // Seen from above each hides its neighbour's root, and the skin below does its part. The
                    // outline keeps them all.
                    let open = min(1,max(0,(facing-0.30)/0.45))
                    share *= 1-(kind == .head ? 0.10 : brush ? 0.30 : 0.28*min(1,max(0,(0.95-wide)/0.4)))*open
                    if brush && facing < -0.2 {share *= 0.6}
                }
                let hairs = share*shown*c.size.w
                if hairs < 0.05 {continue}
                let steps = near ? kind.steps.near : kind.steps.far, eighth = min(8,Int(hairs/8)+1)
                drawn[steps*16+eighth].append(SIMD4(Float(i),hairs,wider*size,shown))
            }
        }
        var draws: [(steps: Int, hairs: Int, first: Int, count: Int)] = []
        for (key,list) in drawn.enumerated() where !list.isEmpty {
            draws.append((key/16,key%16*8,rows.count,list.count))
            rows += list
        }
        return draws
    }
    /// How wide a hair is to be, in pixels.
    private static let fine: Float = 0.75
    private func scaleOf(_ pixels: Float) -> Float {(pixels-4200)/1200}
}
