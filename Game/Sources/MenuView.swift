import Foundation
import simd

/// The camera of the start screen. It stands beside the trunk, level with the squirrel that
/// waits there, with the wood on the left as on the app icon. On Start it swings in behind the
/// squirrel, and from there the camera of the chosen view takes over.
struct MenuView {
    typealias V = SIMD3<Float>
    let eye, forward, up, right: V
    /// Half the height of the picture at one metre. Narrower than in play, as for a portrait.
    let fov: Float

    /// Seconds from the press to the first step of the climb.
    static let glide: Float = 1.0

    /// The middle of the waiting squirrel's head, beside the wood.
    static func head(_ pose: ViewPose, bark: Bark) -> V {
        let place = Squirrel.waitingHead
        let out = Course.radial(pose.angle)*(bark.stance(pose.angle,pose.height)+place.x)
        return out-Course.tangent(pose.angle)*place.z+V(0,pose.height+place.y,0)
    }

    /// Any camera at all, for close-ups of the waiting squirrel in tests.
    init(eye: V, forward: V, up: V, right: V, fov: Float) {
        (self.eye,self.forward,self.up,self.right,self.fov) = (eye,forward,up,right,fov)
    }

    /// `head` is what the camera looks at. `aspect` is width over height.
    init(head: V, angle: Float, aspect: Float) {
        let out = Course.radial(angle), along = Course.tangent(angle), axis = V(0,1,0)
        // A little outside the line along the wood, so that the bark shows its face as well.
        let turn: Float = 0.16
        let ahead = along*cos(turn)-out*sin(turn)
        fov = 0.322
        let distance: Float = 0.47
        // The words and the button take the lower half of a tall screen and the middle of a wide one.
        let tall = aspect < 0.8
        let across: Float = tall ? 0.17 : -0.52, above: Float = tall ? 0.33 : 0.06
        right = simd_normalize(simd_cross(ahead,axis))
        up = axis
        forward = ahead
        eye = head-ahead*distance-right*(across*fov*aspect*distance)-axis*(above*fov*distance)
    }

    /// Where the parts of the glide stand, `along` from 0 at the press to 1.
    static func moving(_ along: Float) -> (menu: Float, perch: Float) {
        func ease(_ x: Float) -> Float {let v = min(1,max(0,x));return v*v*v*(v*(6*v-15)+10)}
        return (1-ease(along),1-ease(along/0.72))
    }

    /// The picture part of the way between this one and another, over the squirrel's shoulder
    /// rather than through it. `share` is how much of the start screen is left.
    func towards(_ other: (eye: V, forward: V, up: V, right: V, fov: Float), share: Float, out: V)
        -> (eye: V, forward: V, up: V, right: V, fov: Float) {
        func turn(_ f: V, _ u: V, _ r: V) -> simd_quatf {simd_quatf(simd_float3x3(r,u,-f))}
        let q = simd_slerp(turn(other.forward,other.up,other.right),turn(forward,up,right),share)
        let place = other.eye+(eye-other.eye)*share+out*(0.10*sin(.pi*share))
        return (place,q.act(V(0,0,-1)),q.act(V(0,1,0)),q.act(V(1,0,0)),other.fov+(fov-other.fov)*share)
    }
}
