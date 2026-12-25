import Foundation
import simd

/// The pose of the start screen, that of the app icon as a living squirrel takes it: clinging to
/// the side of the trunk, one hand high, chest turned out, the head tilted towards the player.
/// Points are given in metres from the bark under it: x out from the wood (right in the
/// picture), y up and z towards the camera.
extension Squirrel {
    static func ease(_ x: Float) -> Float {let t = min(1,max(0,x));return t*t*(3-2*t)}

    /// Now and then it looks up the tree.
    static func glance(_ time: Float) -> Float {
        let phase = (time+4).truncatingRemainder(dividingBy:11)
        return ease((phase-7)/0.22)*(1-ease((phase-8.8)/0.30))
    }

    /// The point between its eyes.
    static let waitingHead = V(0.080,0.077,0.042)

    /// Its hands: how far round towards the camera and how high up, in metres. Right, then left.
    static let waitingHolds = (SIMD2<Float>(-0.006,0.112),SIMD2<Float>(0.036,0.032))

    static func waiting(_ pose: ViewPose, bark: Bark) -> [Segment] {
        let angle = pose.angle, t = pose.time
        let out = Course.radial(angle), axis = V(0,1,0), toEye = -Course.tangent(angle)
        let origin = out*bark.stance(angle,pose.height)+axis*pose.height
        func way(_ d: V) -> V {out*d.x+axis*d.y+toEye*d.z}
        func at(_ p: V) -> V {origin+way(p)}
        /// A hold on the bark, `arc` metres round towards the camera.
        func wood(_ arc: Float, _ height: Float, _ off: Float) -> (place: V, out: V) {
            let a = angle-arc/Course.radius, r = Course.radial(a), h = pose.height+height
            return (r*(bark.radius(a,h)+off)+axis*h,r)
        }
        // Small animals breathe fast. It holds its breath while it looks.
        let glance = glance(t), breath = sin(t*7.4)*(1-0.7*glance)

        var all: [Segment] = []
        // The hind end sits close against the wood and a little behind it, the chest leans out.
        var spine = [V(0.023,-0.054,-0.026),V(0.036,-0.022,-0.021),V(0.054,0.011,-0.009),
                     V(0.064,0.046,0.004),V.zero]
        spine[1] += V(0.0006,0,0)*breath
        spine[2] += V(0.0009,0.0002,0)*breath
        // It hangs in its shoulders and is never quite still: the weight goes slowly from hand to hand.
        if !pose.reduced {
            let sway = sin(t*0.83)+0.5*sin(t*1.37+1)
            spine[1] += V(0.0003,0,0.0004)*sway
            spine[2] += V(0.0006,0,0.0009)*sway
            spine[3] += V(0.0005,0.0002,0.0008)*sway
        }
        let backs = [V(0.98,0.10,0.10),V(0.97,0,-0.16),V(0.89,0,-0.44),V(0.78,0,-0.62)]
        for i in 0..<3 {all.append(Segment(a:at(spine[i]),b:at(spine[i+1]),up:way(backs[i]),wide:1+breath*[0.004,0.013,0.008][i]))}

        // The head turns quickly from one stillness to the next, never drifting.
        let slot = floor(t/2.3), into = t/2.3-slot
        func look(_ n: Float) -> V {
            // Mostly a small shift, now and then right round to a sound.
            let far: Float = sin(n*4.71+0.6) > 0.55 ? 2.3 : 1
            return V(sin(n*12.9898)*0.11*far,sin(n*78.233)*0.05,sin(n*37.719)*0.06)
        }
        let aside = look(slot)+(look(slot+1)-look(slot))*ease((into-0.90)/0.09)
        let yaw = simd_quatf(angle:0.30+aside.x-0.16*glance,axis:V(0,1,0))
        let pitch = simd_quatf(angle:0.22+aside.y-0.34*glance,axis:V(1,0,0))
        let roll = simd_quatf(angle:-0.36+aside.z+0.16*glance,axis:V(0,0,1))
        let turn = yaw*pitch*roll
        // It turns on the top of the neck.
        let pivot = V(0,-4,-28)*Rig.unit
        let rest = yaw*simd_quatf(angle:0.22,axis:V(1,0,0))*simd_quatf(angle:-0.36,axis:V(0,0,1))
        let nape = waitingHead+rest.act(pivot)
        func onHead(_ body: V) -> V {
            let d = body-Rig.headOrigin
            return at(nape+turn.act(V(-d.x,d.z,d.y)-pivot)+V(0.0003,0,0)*breath)
        }
        spine[4] = nape
        // Half of the turn is the neck's.
        let chestWay = simd_quatf(simd_float3x3(columns:{
            let f = simd_normalize(spine[3]-spine[2]), b = simd_normalize(backs[3]-f*simd_dot(backs[3],f))
            return (simd_cross(f,b),f,b)
        }())), headWay = simd_quatf(simd_float3x3(turn.act(V(-1,0,0)),turn.act(V(0,0,1)),turn.act(V(0,1,0))))
        all.append(Segment(a:at(spine[3]),b:at(spine[4]),up:way(simd_slerp(chestWay,headWay,0.36).act(V(0,0,1)))))
        all.append(Segment(a:onHead(Rig.spine[4]),b:onHead(Rig.spine[5]),up:way(turn.act(V(0,1,0)))))
        for (i,s) in [Float(-1),1].enumerated() {
            let flick = pow(max(0,sin(t*1.7+s*1.9)),60)*0.005
            let ear = Rig.rest[Rig.ears+i], own = pose.reduced ? 0 : -s*listening(t,s)
            all.append(Segment(a:onHead(ear.a),b:onHead(ear.b+V(s*flick,-flick,0)),up:way(turn.act(V(sin(own),0,cos(own))))))
        }

        /// Where the body carries a shoulder or a hip, from its place in the resting body.
        func rooted(_ joint: V, _ k: Int) -> V {
            let forward = simd_normalize(way(spine[k+1]-spine[k])), back = way(backs[k])
            let right = simd_normalize(simd_cross(forward,back)), top = simd_cross(right,forward)
            let off = joint-Rig.spine[k]
            return at(spine[k])+right*off.x+forward*off.y+top*off.z
        }
        for s: Float in [-1,1] {
            // Its right hand holds on high up, the left one across the bark below the chin.
            let high = s > 0
            let grip = high ? waitingHolds.0 : waitingHolds.1, hold = wood(grip.x,grip.y,0.0035)
            let up = hold.out
            var along = way(high ? V(-0.10,1,0.10) : V(-0.20,0.80,0.10))
            along = simd_normalize(along-up*simd_dot(along,up))
            let wrist = hold.place-along*0.0125+up*0.0050
            let root = rooted(Rig.shoulder(s),3-1)
            let bend = joint(root,wrist,Rig.arm.0,Rig.arm.1,towards:way(high ? V(0.8,-0.3,-0.5) : V(0.75,-0.7,0.35)))
            all += [Segment(a:root,b:bend,up:way(high ? V(0.89,0,-0.44) : V(0.92,0.10,0.10))),Segment(a:bend,b:wrist,up:high ? up : way(V(0.3,1,0.3))),Segment(a:wrist,b:hold.place,up:up)]
        }
        for s: Float in [-1,1] {
            let far = s > 0
            let hold = far ? wood(-0.055,-0.030,0.0035) : wood(0.015,-0.017,0.0035)
            let up = hold.out
            var along = way(V(0,0.90,far ? -0.42 : 0.30))
            along = simd_normalize(along-up*simd_dot(along,up))
            let heel = hold.place-along*0.0325+up*0.0085
            let root = rooted(Rig.hip(s),0)
            let bend = joint(root,heel,Rig.leg.0,Rig.leg.1,towards:way(far ? V(0.35,1.10,-0.6) : V(0.30,1.0,0.90)))
            all += [Segment(a:root,b:bend,up:way(backs[0])),Segment(a:bend,b:heel,up:up),Segment(a:heel,b:hold.place,up:up)]
        }

        // The tail hangs: out from the rump, down, and lifted a little at its end.
        let start = at(spine[0])
        let shape = (0..<Rig.tailBones).map {i -> V in
            let f = Float(i)/Float(Rig.tailBones-1)
            let lean = 0.72*(1-ease(f/0.40))+0.03+0.42*f*f*f
            return way(simd_normalize(V(sin(lean),-cos(lean),0.10-0.16*f)))
        }
        let line = Tail.hang(from:start,rest:shape,at:t,still:pose.reduced,weight:0.6,stream:.zero,stiff:1,root:{back in
            // Now and then the rump gives a twitch, and the tail answers late. It breathes as well.
            let then = t-back, twitch = pow(max(0,sin(then*0.9+1.1)),30)
            return start+way(V(0.0045*twitch*sin(then*13),0,0.0030*twitch*sin(then*13+0.8)))
        },clear:{p in
            let angle = atan2(p.x,p.z), off = hypotf(p.x,p.z), floor = bark.radius(angle,p.y)+0.014
            return off < floor ? p+Course.radial(angle)*(floor-off) : p
        })
        for i in 0..<Rig.tailBones {all.append(Segment(a:line[i],b:line[i+1],up:way(V(0.35,0,0.94))))}
        return all
    }
}
