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
    /// 0 at both ends, 1 in open air: the view widens and the camera behind falls back by it.
    let swell: Float
    /// The same for the way round to the side, which begins later and ends sooner.
    let aside: Float
    /// Since the edge, and how little the body weighs, 0...1, in the middle of the flight.
    let seconds, light: Float

    static let rebase: Float = 0.5
    private static let crest: Float = 0.50
    /// The last part, in which it spreads itself and swings up to the bark.
    private static let brake: Float = 0.42
    private static var whole: Float {Float(Crossing.ticks)/Climb.Tuning.ticksPerSecond}
    private static let gravity: Float = 9.81

    /// How the bark leads out just below the edge.
    static func slope(_ bark: Bark, _ launch: Climb.Hold) -> Float {
        (bark.stance(launch.angle,launch.height)-bark.stance(launch.angle,launch.height-0.03))/0.03
    }

    /// The foot of the new tree, seen from the foot of the old one.
    static func offset(top: Float, angle: Float) -> V {
        -Course.radial(angle)*Crossing.distance + V(0,top-Crossing.drop-Crossing.landingHeight,0)
    }

    /// `out` is the distance of the eye from the axis of the trunk at both ends, and `slope` how much further out
    /// the bark leads for each metre below the edge.
    init(_ crossing: Crossing, progress: Float, out: (old: Float, new: Float), slope: Float = 0, reduced: Bool = false) {
        let u = min(1,max(0,progress)), t = u*Self.whole
        let a = crossing.launch.angle, b = crossing.landing.angle, top = crossing.launch.height
        var turn = Climb.wrap(a-b)
        let axis = V(0,1,0), away = -Course.radial(b)
        let foot = Self.offset(top:top,angle:b)
        // Neither speed nor push jumps at its ends. Where the camera starts to turn or stops with a jerk, one sees it.
        func ease(_ x: Float) -> Float {let v = min(1,max(0,x));return v*v*v*(v*(6*v-15)+10)}

        // Over the edge first, then a thrown stone, then the swing up to the bark. The pieces meet with
        // the same speed and the same push.
        // From the far side it goes on round the way it was running, where that is the shorter turn in time.
        if turn*crossing.turning > 0 && 2*(.pi-abs(turn)) < 0.7*abs(crossing.turning) {turn -= copysign(2 * .pi,turn)}
        // A quarter of a turn takes 0.75 s. More takes longer, or the wood would whirl past.
        let far = min(1,max(0,(abs(turn)-1.2)/(.pi-1.2))), against = max(0,turn < 0 ? -crossing.turning : crossing.turning)
        let round = 0.75+(0.47+0.13*min(1,against/2.35))*far
        let start = Course.radial(a)*out.old+axis*top
        let end = foot+Course.radial(b)*out.new+axis*Crossing.landingHeight
        // From the side that already faces the next tree it leaps further out, or it would first swing back
        // over the splinters of the rim.
        let brow = away*(0.70+0.5*far)+axis*(top+0.62)
        let fall = -axis*Self.gravity, free = Self.whole-Self.crest-Self.brake, brake = Self.brake
        let after = axis*Ascent.landingSpeed
        // So fast that the swing ends on the bark, no matter how fast it ran up.
        var gap = end-brow-fall*(0.5*free*free)
        gap -= (after+fall*free)*(brake/2)
        gap -= fall*(brake*brake/12)
        let thrown = gap/(free+brake/2)
        let place: V
        if t < Self.crest {
            let s = t/Self.crest, s2 = s*s, s3 = s2*s
            let way = brow-start, run = (axis*crossing.speed+Course.radial(a)*(slope*crossing.speed)+Course.tangent(a)*(crossing.turning*out.old))*Self.crest, push = thrown*Self.crest, pull = fall*(Self.crest*Self.crest)
            let a = way*10-run*6-push*4+pull*0.5, b = way * -15+run*8+push*7-pull, c = way*6-run*3-push*3+pull*0.5
            place = start+run*s+(a+(b+c*s)*s)*s3
        } else if t < Self.crest+free {
            let s = t-Self.crest
            place = brow+thrown*s+fall*(0.5*s*s)
        } else {
            let s = (t-Self.crest-free)/brake, s2 = s*s, s3 = s2*s, s4 = s2*s2
            let from = brow+thrown*free+fall*(0.5*free*free), speed = thrown+fall*free
            var way = speed*(s-s3+0.5*s4)+after*(s3-0.5*s4)
            way += fall*(brake*(0.5*s2-s3*(2.0/3)+0.25*s4))
            place = from+way*brake
        }

        // Look over the edge, then at the bark ahead, then up along it for the landing.
        let level: Float = reduced ? 1.18 : 1.55
        let over = ease((t-0.02)/0.66), back = ease((t-0.68)/(Self.whole-0.68))
        let pitch = ViewPose.pitch+(level-ViewPose.pitch)*over*(1-back)
        // It takes over the turn in which the squirrel left the bark.
        let w = min(1,t/round), w3 = w*w*w
        let radial = Course.radial(b+turn*(1-ease(w))+crossing.turning*round*(w-w3*(6-w*(8-3*w))))
        forward = axis*cos(pitch)-radial*sin(pitch)
        up = radial*cos(pitch)+axis*sin(pitch)
        right = simd_normalize(simd_cross(forward,up))
        // The arms are kept out of the old bark until they are stretched out, so that has to be done before
        // they pass over the rim.
        reach = ease((t-0.06)/0.22)*(1-ease((t-1.02)/(Self.whole-1.02)))
        swell = ease(t/0.75)*(1-ease((t-0.65)/(Self.whole-0.65)))
        seconds = t
        light = ease((t-0.30)/0.32)*(1-ease((t-0.74)/0.36))
        aside = ease((t-0.05)/0.60)*(1-ease((t-0.66)/0.62))
        glide = ease((t-0.1)/(Self.whole-0.1))
        arrived = u >= Self.rebase
        eye = arrived ? place-foot : place
        skyShift = arrived ? foot*(1-glide) : -foot*glide
    }
}
