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
        // The animal goes over every hump of the bark, the camera over their mean. By a leap and after a
        // landing it is back at the measure of the flight.
        var ride: Float = 0
        if flight == nil && pose.menu == 0 {
            let h = pose.height, a = pose.angle
            let mean = (bark.stance(a,h-0.16)+bark.stance(a,h-0.08)+bark.stance(a,h)+bark.stance(a,h+0.08)+bark.stance(a,h+0.16))/5
            ride = (mean-bark.stance(a,h))*Self.ease((pose.course.length-h)/0.6)*Self.ease((h-Crossing.landingHeight)/0.6)
        }
        // It never gives way to a limb: that would be a jolt for each one it passes. The wood in between
        // goes instead, see `shown(_:eye:chest:)`.
        var place = far+body.back*ride
        let shift = body.pose.reaction
        place += body.right*shift.x+body.forward*shift.y+body.back*shift.z
        let pitch = ViewPose.pitch+shift.w
        let look = body.forward*cos(pitch)-body.back*sin(pitch)
        let top = body.back*cos(pitch)+body.forward*sin(pitch)
        // In the air the flight already holds the frame, so only the place moves.
        let aim = flight == nil ? look : forward, crown = flight == nil ? top : up
        self.eye = eye+(place-eye)*t
        self.forward = simd_normalize(simd_mix(forward,aim,V(repeating:t)))
        self.right = right
        self.up = simd_normalize(simd_mix(up,crown,V(repeating:t)))
    }

    /// Metres round the line from the eye to the back in which no limb is drawn, and those over which it
    /// comes back. `outOfTheWay` in Common.h has the same numbers.
    static let gone: Float = 0.17, whole: Float = 0.36
    /// How much is drawn of the wood of a limb at `p`, 0...1. Beside the squirrel itself all of it is.
    static func shown(_ p: V, eye: V, chest: V) -> Float {
        let way = chest-eye, to = p-eye, along = simd_dot(to,way)/simd_dot(way,way)
        let off = simd_distance(to,way*min(1,max(0,along)))
        return max(ease((off-gone)/(whole-gone)),ease((along-0.75)/0.25))
    }
    /// Whether a box may hold wood that is not all there.
    static func touches(_ centre: V, _ half: V, eye: V, chest: V) -> Bool {
        let way = chest-eye, along = min(1,max(0,simd_dot(centre-eye,way)/simd_dot(way,way)))
        return simd_distance(centre,eye+way*along) < whole+simd_length(half)
    }
}
