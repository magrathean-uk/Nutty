import Foundation
import simd

/// The picture of a leap from one trunk to the next. The squirrel runs over the broken top of the
/// old tree, jumps, and lands on the near side of the new one with its head up again. Everything
/// is worked out from the progress alone, so the same leap always looks the same.
struct Flight {
    typealias V = SIMD3<Float>
    let eye, forward, up, right: V
    /// 0 with the paws on bark, 1 with both arms stretched out ahead.
    let reach: Float
    /// Added to the eye where the far forest is looked up. It lets the wood around glide past
    /// instead of jumping when the ground under the squirrel becomes another tree's.
    let skyShift: V
    /// Past the middle of the leap, everything is measured from the foot of the new tree.
    let arrived: Bool
    /// How far the wood around and the floor have changed from the old tree's to the new one's.
    let glide: Float

    static let rebase: Float = 0.5
    private static let crest: Float = 0.50
    private static var seconds: Float {Float(Crossing.ticks)/Climb.Tuning.ticksPerSecond}
    private static let gravity: Float = 9.81

    /// The foot of the new tree, seen from the foot of the old one.
    static func offset(top: Float, angle: Float) -> V {
        -Course.radial(angle)*Crossing.distance + V(0,top-Crossing.drop-Crossing.landingHeight,0)
    }

    /// `out` is the distance of the eye from the axis of the trunk at both ends.
    init(_ crossing: Crossing, progress: Float, out: (old: Float, new: Float), reduced: Bool = false) {
        let u = min(1,max(0,progress)), t = u*Self.seconds
        let a = crossing.launch.angle, b = crossing.landing.angle, top = crossing.launch.height
        let turn = Climb.wrap(a-b), axis = V(0,1,0), away = -Course.radial(b)
        let foot = Self.offset(top:top,angle:b)
        func ease(_ x: Float) -> Float {let v = min(1,max(0,x));return v*v*(3-2*v)}

        // Over the edge first, then a thrown stone. Both pieces meet with the same speed.
        let start = Course.radial(a)*out.old+axis*top
        let end = foot+Course.radial(b)*out.new+axis*Crossing.landingHeight
        let brow = away*0.14+axis*(top+0.62)
        let air = Self.seconds-Self.crest
        var thrown = (end-brow)/air
        thrown.y += 0.5*Self.gravity*air
        let place: V
        if t < Self.crest {
            let s = t/Self.crest, s2 = s*s, s3 = s2*s
            let run = axis*(Climb.Tuning.climbSpeed*Self.crest), push = thrown*Self.crest
            place = start*(2*s3-3*s2+1)+run*(s3-2*s2+s)+brow*(3*s2-2*s3)+push*(s3-s2)
        } else {
            let s = t-Self.crest
            place = brow+thrown*s-axis*(0.5*Self.gravity*s*s)
        }

        // Look over the edge, then at the bark ahead, then up along it for the landing.
        let level: Float = reduced ? 1.18 : 1.47
        let over = ease((t-0.08)/0.50), back = ease((t-0.90)/(Self.seconds-0.90))
        let pitch = ViewPose.pitch+(level-ViewPose.pitch)*over*(1-back)
        let radial = Course.radial(b+turn*(1-ease(t/0.55)))
        forward = axis*cos(pitch)-radial*sin(pitch)
        up = radial*cos(pitch)+axis*sin(pitch)
        right = simd_normalize(simd_cross(forward,up))
        reach = ease((t-0.12)/0.26)*(1-ease((t-1.10)/(Self.seconds-1.10)))
        glide = ease((t-0.2)/(Self.seconds-0.2))
        arrived = u >= Self.rebase
        eye = arrived ? place-foot : place
        skyShift = arrived ? foot*(1-glide) : -foot*glide
    }
}
