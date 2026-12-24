import Foundation
import MetalKit
import simd

/// The red squirrel of the app icon.
///
/// Its shape, colours and groom are sculpted by Tools/SquirrelBake.swift into
/// Assets/Squirrel.bin; SquirrelRig.swift holds what the two agree on. Every vertex follows at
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

    /// Every bone in world space, a pure function of the pose: climbing, waiting beside the
    /// trunk, or part of the way from one to the other.
    static func skeleton(_ body: Body, bark: Bark) -> [Segment] {
        let perch = body.pose.perch
        if perch <= 0 {return climbing(body,bark:bark)}
        let waiting = waiting(body.pose,bark:bark)
        if perch >= 1 {return waiting}
        // It swings out from the wood as it turns, bone by bone.
        let out = Course.radial(body.pose.angle)*(0.040*sin(.pi*perch))
        var all = zip(climbing(body,bark:bark),waiting).map {blend($0,$1,perch,out:out)}
        fold(&all,perch,out:out)
        return all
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
        return Segment(a:a,b:a+q.act(V(0,1,0))*long,up:q.act(V(0,0,1)),wide:mix(one.wide,two.wide,t))
    }

    /// Blending bone by bone leaves an arm held out like a pole half way through. It is folded
    /// instead: the hand draws in towards the shoulder and the elbow drops behind it.
    private static func fold(_ all: inout [Segment], _ perch: Float, out: V) {
        let w = sin(.pi*perch)
        for k in 0..<2 {
            let i = Rig.arms+k*3
            let root = all[i].a, reach = all[i+2].a
            let wrist = reach+(root-reach)*(0.28*w)
            let pole = all[i].b-(root+reach)/2-V(0,0.02,0)-out*0.01
            let bend = joint(root,wrist,0.030,0.037,towards:pole)
            let elbow = all[i].b+(bend-all[i].b)*w
            let hand = all[i+2].b-all[i+2].a
            all[i].b = elbow
            all[i+1].a = elbow
            all[i+1].b = wrist
            all[i+2].a = wrist
            all[i+2].b = wrist+hand
        }
    }

    private static func climbing(_ body: Body, bark: Bark) -> [Segment] {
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
        var spine = Rig.spine
        spine[0] += V(-0.006*sway*moving-0.006*turn,0.008*gather,-0.003*flex+0.004*slip)
        spine[1] += V(-0.003*sway*moving-0.003*turn,0.004*gather,0.008*flex+0.012*hump)
        spine[2] += V(0.002*sway*moving,0,0.004*flex+0.010*hump)
        spine[3] += V(0.006*sway*moving+0.003*turn,-0.002*gather,0.008*slip)
        spine[4] += V(0.003*sway*moving+0.007*turn,-0.003*gather,0.010*slip-0.004*air)
        spine[5] += V(0.020*turn+0.002*sin(pose.time*2.1)*(1-moving),-0.004*gather-0.008*slip,
                      0.014*slip-0.012*air*(1-ramp(0.7,1,u)))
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
            let tip = ear.b+V(s*flick,-0.014*air-flick,-0.008*air)
            all.append(Segment(a:onHead(ear.a),b:onHead(tip),up:forward))
        }

        let grips = pose.grips()
        for (s,grip) in [(Float(-1),grips.0),(Float(1),grips.1)] {
            let root = at(Rig.shoulder(s)+spine[3]-Rig.spine[3])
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
            let root = at(Rig.hip(s)+spine[0]-Rig.spine[0])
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
        var point = at(Rig.tailRoot+spine[0]-Rig.spine[0])
        for i in 0..<Rig.tailBones {
            let t = Float(i+1)/Float(Rig.tailBones), f = Float(i)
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
            var next = point+simd_normalize(-forward+up*rise+right*side)*Rig.tailStep
            if pose.crossing == nil {
                // The brush lies on the bark and never in it.
                let angle = atan2(next.x,next.z), out = hypotf(next.x,next.z)
                let floor = bark.radius(angle,next.y)+0.046
                if out < floor {next += Course.radial(angle)*(floor-out)}
                next = point+simd_normalize(next-point)*Rig.tailStep
            }
            // Slimmer on the move, so that the back shows past it.
            all.append(Segment(a:point,b:next,up:up,wide:0.66))
            point = next
        }
        return all
    }

}

/// The squirrel's buffers. The mesh never changes. Each new pose writes its bones into the
/// next of a few copies of the rig, so that a frame still being drawn keeps its own.
final class SquirrelModel {
    private static let copies = 4
    private let vertices, indices: MTLBuffer
    private let rigs: [MTLBuffer]
    private let rest: [simd_float4x4]
    /// Where each part of SquirrelRig.Part lies in the indices.
    private let parts: [(offset: Int, count: Int)]
    private let skin, fur: MTLRenderPipelineState
    private var turn = 0
    private var written: [SIMD4<Float>] = []

    init(_ device: MTLDevice, bundle: Bundle = .main, pipelines: (skin: MTLRenderPipelineState, fur: MTLRenderPipelineState)) throws {
        guard let url = bundle.url(forResource:"Squirrel",withExtension:"bin"),
              let data = try? Data(contentsOf:url,options:.mappedIfSafe), data.count > 36
        else {throw Renderer.Failure.missingAsset("Squirrel")}
        let head = 2+SquirrelRig.Part.allCases.count
        let header = data.withUnsafeBytes {bytes in (0..<head).map {bytes.loadUnaligned(fromByteOffset:$0*4,as:UInt32.self)}}
        let vertexBytes = Int(header[1])*MemoryLayout<OakVertex>.stride
        var offset = 0
        parts = header[2...].map {count in
            defer {offset += Int(count)*4}
            return (offset,Int(count))
        }
        guard header[0] == 0x31_52_51_53, data.count == head*4+vertexBytes+offset
        else {throw Renderer.Failure.missingAsset("Squirrel")}
        let buffers = data.withUnsafeBytes {bytes in
            (device.makeBuffer(bytes:bytes.baseAddress!+head*4,length:vertexBytes),
             device.makeBuffer(bytes:bytes.baseAddress!+head*4+vertexBytes,length:offset))
        }
        guard let v = buffers.0, let i = buffers.1 else {throw Renderer.Failure.noBuffer}
        v.label = "Squirrel"
        i.label = "Squirrel indices"
        vertices = v
        indices = i
        (skin,fur) = pipelines
        rigs = try (0..<Self.copies).map { _ in
            guard let rig = device.makeBuffer(length:SquirrelRig.bones*3*MemoryLayout<SIMD4<Float>>.stride,options:.storageModeShared)
            else {throw Renderer.Failure.noBuffer}
            rig.label = "Squirrel bones"
            return rig
        }
        rest = SquirrelRig.rest.map {$0.matrix.inverse}
    }

    var buffers: [MTLBuffer] {[vertices,indices]+rigs}
    var pipelines: [MTLRenderPipelineState] {[skin,fur]}

    /// `shown` below one brings it in grain by grain. In the sun's pass only the skin is drawn,
    /// with the pipeline already set; `colour` is the pipeline to go back to afterwards.
    func draw(_ e: some ForestDrawing, pose: ViewPose, flight: Flight?, bark: Bark, shown: Float,
              colour: MTLRenderPipelineState? = nil) {
        let body = Squirrel.Body(pose,flight:flight,bark:bark)
        var rows: [SIMD4<Float>] = []
        rows.reserveCapacity(SquirrelRig.bones*3)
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
        // Close up on the start screen; in play it is small in the picture and the coarse skin
        // with a few layers will do. The sun needs no more than the coarse shape.
        let near = pose.menu > 0.4
        func send(_ part: SquirrelRig.Part, layers: Int = 0) {
            let range = parts[part.rawValue]
            e.mesh(vertices,offset:0,place:Placement(origin:F4(0,0,0,shown),spin:F4(Float(layers),0,0,0),part:[5,0,0,0]),
                   wind:rigs[turn])
            e.indexed(indices,count:range.count,type:.uint32,offset:range.offset,base:0,instances:max(1,layers))
        }
        guard let colour else {
            send(.farCoat)
            send(.farTail)
            return
        }
        e.pipeline(skin)
        send(.solid)
        send(near ? .coat : .farCoat)
        send(near ? .tail : .farTail)
        send(.hair)
        if near {send(.fuzz)}
        e.pipeline(fur)
        send(near ? .coat : .farCoat,layers:near ? 7 : 5)
        send(near ? .tail : .farTail,layers:near ? 10 : 8)
        e.pipeline(colour)
    }
}
