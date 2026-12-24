import Foundation
import simd

/// The pose of the app icon: clinging to the side of the trunk, head tilted, looking at the
/// player. Points are given in the icon's own frame: from the spot between the eyes, x out from
/// the wood (right in the picture), y up and z towards the camera, in eye distances.
extension Squirrel {
    static func ease(_ x: Float) -> Float {let t = min(1,max(0,x));return t*t*(3-2*t)}

    /// Now and then it looks up the tree. `squirrelGlance` in Forest.metal is the same.
    static func glance(_ time: Float) -> Float {
        let phase = (time+4).truncatingRemainder(dividingBy:11)
        return ease((phase-7)/0.35)*(1-ease((phase-8.5)/0.45))
    }

    static func waiting(_ pose: ViewPose, bark: Bark) -> [Segment] {
        let angle = pose.angle, t = pose.time, unit = Rig.unit
        let origin = MenuView.head(pose,bark:bark)
        let out = Course.radial(angle), axis = V(0,1,0), toEye = -Course.tangent(angle)
        func way(_ d: V) -> V {out*d.x+axis*d.y+toEye*d.z}
        func at(_ p: V) -> V {origin+way(p)*unit}
        /// How far towards the camera the bark stands at this place in the picture.
        func wood(_ x: Float, _ y: Float) -> Float {
            var near: Float = 8, far: Float = -3
            for _ in 0..<18 {
                let z = (near+far)/2, p = at(V(x,y,z))
                if hypotf(p.x,p.z) > bark.radius(atan2(p.x,p.z),p.y) {near = z} else {far = z}
            }
            return near
        }
        let breath = sin(t*2.3), glance = glance(t)

        var all: [Segment] = []
        // The body hangs below the head, its back turned out and away.
        var spine = [V(0.38,-3.45,-0.72),V(0.36,-2.78,-0.62),V(0.22,-2.05,-0.60),
                     V(-0.02,-1.30,-0.75),V(-0.30,-0.62,-0.92)]
        spine[2] += V(0,0.012*breath,0)
        spine[3] += V(0,0.026*breath,0)
        spine[4] += V(0,0.026*breath,0)
        let backWay = simd_normalize(V(0.72,0.05,-0.70))
        for i in 0..<4 {all.append(Segment(a:at(spine[i]),b:at(spine[i+1]),up:way(backWay)))}

        // The head: tilted to the icon's angle and turned a little past the camera.
        let roll = simd_quatf(angle:-0.44-0.015*sin(t*0.63)+0.04*glance,axis:V(0,0,1))
        let yaw = simd_quatf(angle:0.13+0.035*sin(t*0.41)-0.05*glance,axis:V(0,1,0))
        let pitch = simd_quatf(angle:0.04+0.012*sin(t*0.83)-0.22*glance,axis:V(1,0,0))
        let turn = yaw*pitch*roll
        // It turns about the back of the neck, so a glance does not move the face far.
        let pivot = V(0,-0.35,-0.75), lift = V(-0.21,0.022*breath,0)
        func onHead(_ body: V) -> V {
            let d = (body-Rig.headOrigin)/unit
            return at(pivot+turn.act(V(-d.x,d.z,d.y)-pivot)+lift)
        }
        all.append(Segment(a:onHead(Rig.spine[4]),b:onHead(Rig.spine[5]),up:way(turn.act(V(0,1,0)))))
        for (i,s) in [Float(-1),1].enumerated() {
            let flick = pow(max(0,sin(t*1.9+s*1.9)),40)*0.006
            let ear = Rig.rest[Rig.ears+i]
            all.append(Segment(a:onHead(ear.a),b:onHead(ear.b+V(s*flick,-flick,0)),up:way(turn.act(V(0,0,1)))))
        }

        /// Where the body carries a shoulder or a hip, from its place in the resting body.
        func rooted(_ joint: V, _ spineJoint: Int) -> V {
            let forward = simd_normalize(way(spine[min(4,spineJoint+1)]-spine[spineJoint]))
            let up = way(backWay)
            let right = simd_normalize(simd_cross(forward,up)), top = simd_cross(right,forward)
            let off = joint-Rig.spine[spineJoint]
            return at(spine[spineJoint])+right*off.x+forward*off.y+top*off.z
        }
        /// Where to stand so as to be seen at `x`, `y` on the start screen: the camera there is
        /// below the head, a little turned, and near enough for nearer things to spread.
        func seen(_ x: Float, _ y: Float, lift: Float, least: Float, fixed: Bool = false) -> V {
            var p = V(x,y,least)
            for _ in 0..<3 {
                p.z = fixed ? least : max(least,wood(p.x-0.25,p.y)+lift)
                let near = (11.2-p.z)/11.2
                p.x = -0.07+(x+0.07)*near+0.16*p.z
                p.y = -1.7+(y+1.7)*near
            }
            return p
        }
        /// A paw from the wrist to the palm, drawn a little under the size it was sculpted.
        let small: Float = 0.80
        // Hands grip the edge of the bark, one above the other. It is its own right hand that
        // reaches up behind the head.
        for s: Float in [-1,1] {
            let high = s > 0
            let place = high ? seen(-1.06-0.16*glance,0.66+0.16*glance,lift:0,least:0.62,fixed:true) : seen(-0.62,-1.14,lift:0.20,least:0.55)
            let palm = at(place)
            let up = simd_normalize(way(high ? V(0.10,0.30,0.95) : V(0.22,0.42,0.88)))
            var along = way(high ? V(-0.75,0.42,0.50) : V(-1,-0.04,-0.42))
            along = simd_normalize(along-up*simd_dot(along,up))
            let wrist = palm-(along*0.0155-up*(high ? 0.001 : 0.0055))*small
            var root = rooted(Rig.shoulder(s),3)
            if high {root = at(V(-0.70,-0.35,-1.15))}
            // The raised arm goes out behind the head, and only the paw comes forward at the edge.
            let bend = high ? at(V(-0.75,0.10,-1.05))
                            : Squirrel.joint(root,wrist,0.030,0.036,towards:way(V(0.3,-1,-0.6)))
            all += [Segment(a:root,b:bend,up:up,wide:high ? 0.50 : 0.9),Segment(a:bend,b:wrist,up:up,wide:high ? 0.46 : 0.88),
                    Segment(a:wrist,b:palm,up:up,wide:small)]
        }
        for s: Float in [-1,1] {
            let toe = at(s > 0 ? seen(-0.42,-3.05,lift:0.18,least:-0.3) : seen(-0.05,-3.75,lift:0.18,least:-0.3))
            let up = simd_normalize(way(V(0.45,0,1)))
            var along = way(V(-1,0.30,-0.18))
            along = simd_normalize(along-up*simd_dot(along,up))
            let heel = toe-along*0.034+up*0.010
            let root = rooted(Rig.hip(s),0)
            let bend = Squirrel.joint(root,heel,0.040,0.045,towards:way(V(-0.2,0.4,1)))
            all += [Segment(a:root,b:bend,up:up),Segment(a:bend,b:heel,up:up),Segment(a:heel,b:toe,up:up)]
        }

        // The tail rises behind on the far side from the wood and curls over at its tip.
        let curve: [V] = [V(0.40,-3.30,-1.05),V(0.82,-3.60,-1.25),V(1.32,-3.48,-1.45),V(1.58,-3.02,-1.60),
                          V(1.58,-2.46,-1.70),V(1.40,-1.97,-1.80),V(1.22,-1.52,-1.90),V(1.18,-1.08,-2.00),
                          V(1.30,-0.70,-2.05),V(1.55,-0.55,-2.05),V(1.82,-0.70,-2.00)]
        var point = at(curve[0])
        for i in 0..<Rig.tailBones {
            let f = Float(i)/Float(Rig.tailBones-1)
            let gust = OakBreeze.gust(time:t-Float(i)*0.045,at:point)
            let swish = V(sin(t*1.5-Float(i)*0.42),0.4*sin(t*1.5-Float(i)*0.42+1.2),0)*(0.11*f*(0.7+0.6*gust))
            let next = at(curve[i+1]+swish)
            let end = point+simd_normalize(next-point)*(simd_distance(curve[i],curve[i+1])*unit)
            all.append(Segment(a:point,b:end,up:way(V(0,0,1)),wide:0.86))
            point = end
        }
        return all
    }
}
