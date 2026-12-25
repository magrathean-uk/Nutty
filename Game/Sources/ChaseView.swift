import Foundation
import simd

/// The camera behind the squirrel, a little further out from the bark than its back. It turns
/// with the same angle as the eyes, so steering feels the same, and in the air it keeps the
/// frame of the flight. Everything follows from the pose, so there is nothing to lag or cut.
struct ChaseView {
    typealias V = SIMD3<Float>
    let eye, forward, up, right: V
    /// The back of the animal, which nothing may hide.
    let chest: V

    /// Seconds for a whole move between the two views.
    static let changeTime: Float = 0.6
    /// From the chest: back down the trunk and out from the bark. This puts the chest about two
    /// thirds of the way down the screen, with the whole animal above the bottom edge.
    static let back: Float = 0.50, out: Float = 0.31

    /// `chase` on its way to the chosen view after `seconds` more.
    static func changing(_ chase: Float, towards target: Float, seconds: Float) -> Float {
        let step = max(0,seconds)/changeTime
        return chase < target ? min(target,chase+step) : max(target,chase-step)
    }
    private static func ease(_ x: Float) -> Float {let v = min(1,max(0,x));return v*v*(3-2*v)}
    /// How much of the squirrel is drawn. It arrives once the camera is clear of its head,
    /// and the first person paws leave as it does.
    static func shown(_ chase: Float) -> Float {ease((chase-0.15)/0.6)}

    /// `eye`, `forward`, `up` and `right` are the first person view of the same pose.
    init(_ pose: ViewPose, flight: Flight?, bark: Bark, eye: V, forward: V, up: V, right: V) {
        let body = Squirrel.Body(pose,flight:flight,bark:bark)
        let t = Self.ease(pose.chase)
        let chest = body.origin+body.forward*0.025+body.back*0.055
        // In a leap it drops back and lifts, to take in the outstretched animal.
        let swell = flight?.swell ?? 0
        let far = chest-body.forward*(Self.back+0.24*swell)+body.back*(Self.out+0.20*swell)
        self.chest = chest
        // Pulled right in, it is beside the back: just over a limb that the squirrel has cleared.
        let near = chest-body.forward*0.07+body.back*0.25
        let room = body.air < 1 ? Self.room(from:chest,to:far,near:near,boughs:body.pose.boughs) : 1
        var place = near+(far-near)*(room+(1-room)*body.air)
        let shift = body.pose.reaction
        place += body.right*shift.x+body.forward*shift.y+body.back*shift.z
        // Close in, it tips towards the bark to keep the animal in the picture.
        let pitch = ViewPose.pitch+shift.w+0.45*(1-room)*(1-body.air)
        let look = body.forward*cos(pitch)-body.back*sin(pitch)
        let top = body.back*cos(pitch)+body.forward*sin(pitch)
        // In the air the flight already holds the frame, so only the place moves.
        let aim = flight == nil ? look : forward, crown = flight == nil ? top : up
        self.eye = eye+(place-eye)*t
        self.forward = simd_normalize(simd_mix(forward,aim,V(repeating:t)))
        self.right = right
        self.up = simd_normalize(simd_mix(up,crown,V(repeating:t)))
    }

    /// How far out from `near` towards `far` the camera may stand with no limb between it and
    /// the chest: 1 in open air. It shrinks smoothly as wood comes into the line, so the
    /// camera slides in and out rather than jumping.
    private static func room(from chest: V, to far: V, near: V, boughs: [Limb]) -> Float {
        var room: Float = 1
        for k in 1...24 {
            let s = Float(k)/24
            let p = near+(far-near)*s
            let blocked = max(blocks(p,boughs),blocks(chest+(p-chest)*0.65,boughs))
            room = min(room,1-blocked*(1-s+1/24))
        }
        return max(0,room)
    }

    /// 1 inside the wood of a bough, falling to 0 a little way off it. The shape follows the
    /// drawn limbs: out along the radius, sweeping aside, rising and tapering.
    private static func blocks(_ p: V, _ boughs: [Limb]) -> Float {
        var most: Float = 0
        for limb in boughs {
            let radial = Course.radial(limb.angle), along = simd_dot(p,radial)
            let s = along-Course.radius
            guard along > 0.1 && s < 2.4 else {continue}
            let taper = max(0.35,1-0.34*max(0,s))
            let sweep: Float = (limb.angle >= 0 ? 0.15 : -0.15)*max(0,s)
            let across = (simd_dot(p,Course.tangent(limb.angle))-sweep)/(limb.halfWidth*Course.radius*taper+0.035)
            let high = (p.y-limb.height-0.18*max(0,s))/(limb.radius*taper+0.035)
            most = max(most,ease((1.35-hypotf(across,high))/0.35))
        }
        return most
    }
}
