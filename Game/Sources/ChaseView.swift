import Foundation
import simd

/// The camera behind the squirrel, a little further out from the bark than its back. In the air it keeps the
/// frame of the flight. Round the trunk it takes the way that the squirrel took (`Trail`), which leads past every
/// limb. Everything follows from the pose, so there is nothing to cut.
struct ChaseView {
    typealias V = SIMD3<Float>
    let eye, forward, up, right: V
    /// The back of the animal, which nothing may hide.
    let chest: V

    /// Seconds for a whole move between the two views.
    static let changeTime: Float = 0.6
    /// From the chest: back down the trunk and out from the bark. From 42 degrees above its back the whole
    /// animal is seen, and not its brush alone. The chest lies about two thirds of the way down the screen.
    static let back: Float = 0.43, out: Float = 0.39
    /// How far it looks down on the bark ahead. The more, the more of the back is seen and the less of the way.
    static let pitch: Float = 0.54
    /// The most that the back of the animal lies to the side, to a metre of depth. The rim is at 0.42.
    private static let aside: Float = 0.17
    /// How far it swings round the animal in a leap, in radians.
    private static let orbit: Float = 0.42

    /// `chase` on its way to the chosen view after `seconds` more.
    static func changing(_ chase: Float, towards target: Float, seconds: Float) -> Float {
        let step = max(0,seconds)/changeTime
        return chase < target ? min(target,chase+step) : max(target,chase-step)
    }
    private static func ease(_ x: Float) -> Float {let v = min(1,max(0,x));return v*v*(3-2*v)}
    /// How much of the squirrel is drawn. It arrives once the camera is clear of its head,
    /// and the first person paws leave as it does.
    static func shown(_ chase: Float) -> Float {ease((chase-0.15)/0.6)}

    /// How far it keeps from the middle of a limb, in radians, how softly that sets in, and over what turn it changes from
    /// one side to the other when the squirrel crosses above the limb.
    private static let clear: Float = 0.84, soft: Float = 0.12, over: Float = 0.70
    /// Metres below a limb from which it begins to make way, and above it until which it goes on. At 7.6 m/s, the hard
    /// pace, that is a third of a second each way. A shorter way round is felt as a jolt.
    private static let ahead: Float = 2.4, after: Float = 2.4
    /// Seconds in which it comes back once a limb is burnt.
    private static let healing: Float = 0.6

    /// How far it turns round the trunk to pass the limbs, from the way that the squirrel took. Of two limbs in a row each
    /// has its say, so between them it keeps to the middle.
    private static func room(_ pose: ViewPose, height: Float, angle: Float) -> Float {
        func ease(_ x: Float) -> Float {let v = min(1,max(0,x));return v*v*v*(v*(6*v-15)+10)}
        var aside: Float = 0
        func pass(_ limb: Limb, _ share: Float) {
            let off = height-limb.height-0.16, near = 1-ease(abs(off)/(off < 0 ? ahead : after))
            guard near > 0 else {return}
            // A limb grows a little to one side, see Grove.
            let away = Climb.wrap(angle-limb.angle-(limb.angle >= 0 ? 0.06 : -0.06)), need = clear-abs(away)
            guard need > -soft else {return}
            let more = need > soft ? need : (need+soft)*(need+soft)/(4*soft)
            aside += copysign(more*ease(abs(away)/over)*near*share,away)
        }
        for limb in pose.boughs {pass(limb,1)}
        // What has burnt is out of the way at once, but the camera must not jump into its place.
        for hole in pose.broken where hole.age < healing && pose.course.boughs.indices.contains(hole.limb) {
            pass(pose.course.boughs[hole.limb],1-ease(hole.age/healing))
        }
        return aside
    }

    /// `eye`, `forward`, `up` and `right` are the first person view of the same pose.
    init(_ pose: ViewPose, flight: Flight?, bark: Bark, eye: V, forward: V, up: V, right: V) {
        let body = Squirrel.Body(pose,flight:flight,bark:bark)
        let t = Self.ease(pose.chase)
        let chest = body.origin+body.forward*0.025+body.back*0.055
        // In a leap it drops back and lifts, to take in the outstretched animal.
        let swell = flight?.swell ?? 0
        let far = chest-body.forward*(Self.back+pose.sway.x*(1-pose.menu)+0.24*swell)+body.back*(Self.out+0.20*swell)
        self.chest = chest
        // The animal goes over every hump of the bark, the camera over their mean. By a leap and after a
        // landing it is back at the measure of the flight.
        var ride: Float = 0
        if flight == nil && pose.menu == 0 {
            let h = pose.height, a = pose.angle
            // At full speed a hump goes by in a few pictures, so it is the mean of nearly a metre, heaviest in the middle.
            var mean: Float = 0
            for k in -6...6 {mean += Float(7-abs(k))/49*bark.stance(a,h+0.075*Float(k))}
            ride = (mean-bark.stance(a,h))*Self.ease((pose.course.length-h)/0.6)*Self.ease((h-(pose.touchdown?.hold.height ?? Crossing.landingHeight))/0.6)
        }
        var place = far+body.back*ride
        // It sinks after the animal as that comes down, a little more than the eyes do.
        var shift = body.pose.reaction
        if flight == nil && pose.slip == 0 && pose.height < (pose.touchdown?.hold.height ?? -9)+1.5 {shift.y *= 1.6}
        place += body.right*shift.x+body.forward*shift.y+body.back*shift.z
        // The flight holds its own frame. The camera comes over to it and back again with the swell of the leap.
        let pitch = Self.pitch+shift.w
        let look = body.forward*cos(pitch)-body.back*sin(pitch)
        let top = body.back*cos(pitch)+body.forward*sin(pitch)
        // In the air the flight already holds the frame, so only the place moves.
        let more = (Self.pitch-ViewPose.pitch)*(1-swell)
        var aim = flight == nil ? look : forward*cos(more)-up*sin(more), crown = flight == nil ? top : up*cos(more)+forward*sin(more), beside = right
        // It goes round the trunk where the squirrel went, half a metre later. That way is free of limbs, and in
        // a turn the animal swings out to the side it runs to before the picture follows. Over the edge the two
        // come together again.
        let lag = pose.trail*(flight == nil ? 1 : 1-Self.ease((pose.crossing?.progress ?? 1)*Float(Crossing.ticks)/Climb.Tuning.ticksPerSecond/0.45))
        var swung = false
        // It keeps a little more room from a limb than the squirrel did, whose shoulder may brush it.
        var aside: Float = 0
        if flight == nil && pose.menu == 0 {
            aside = Self.room(pose,height:place.y,angle:pose.angle+lag)
        }
        if lag+aside != 0 {
            let round = simd_quatf(angle:lag+aside,axis:V(0,1,0))
            (place,aim,crown,beside) = (round.act(place),round.act(aim),round.act(crown),round.act(beside))
            // The look goes after the animal, so that it never comes near the rim of the picture.
            let to = chest-place, side = simd_dot(to,beside)/max(0.1,simd_dot(to,aim))
            let after = simd_quatf(angle:atan(Self.aside*tanh(side*0.5/Self.aside))-atan(side),axis:crown)
            (aim,beside) = (after.act(aim),after.act(beside))
        }
        func ease(_ x: Float) -> Float {let v = min(1,max(0,x));return v*v*v*(v*(6*v-15)+10)}
        if let flight, swell > 0, let leap = pose.crossing?.leap {
            // In the air it swings round to one side, so that the animal is seen in its whole length and the tree
            // it leaps to stands beside it and not behind it. It goes on round the way the turn brought it.
            let way: Float = Climb.wrap(leap.launch.angle-leap.landing.angle) < 0 ? 1 : -1
            let share = pose.reduced ? 0 : way*flight.aside
            let round = simd_quatf(angle:Self.orbit*share,axis:V(0,1,0)), turn = simd_quatf(angle:Self.orbit*0.47*share,axis:V(0,1,0))
            place = chest+round.act(place-chest)
            (aim,crown,beside) = (turn.act(aim),turn.act(crown),turn.act(beside))
            // It rises a little over the old crown, whose twigs Grove.dip keeps below its way. Any higher, and it
            // would have to whirl round to follow the squirrel down to the catch.
            let over = ease((flight.seconds-0.44)/0.52)*(1-ease((flight.seconds-1.0)/0.38))
            place += V(0,0.25*over,0)
            // The look goes after the animal, but only as it nears the rim of the picture, so that the camera
            // turns no faster than it must.
            let hold = ease(flight.seconds/0.85)*(1-ease((flight.seconds-0.95)/0.45))
            let to = chest-body.forward*0.013-place, ahead = simd_dot(to,aim)
            let side = atan2(simd_dot(to,beside),ahead), rise = atan2(simd_dot(to,crown),ahead)
            let across = simd_quatf(angle:hold*(0.36*tanh(side/0.36)-side),axis:crown)
            (aim,beside) = (across.act(aim),across.act(beside))
            let nod = simd_quatf(angle:hold*(rise-0.60*tanh(rise/0.60)),axis:beside)
            (aim,crown) = (nod.act(aim),nod.act(crown))
            swung = true
        }
        // It leans into a turn, as whoever runs behind would.
        if pose.sway.y != 0 && pose.menu == 0 {
            let lean = simd_quatf(angle:pose.sway.y,axis:aim)
            (crown,beside) = (lean.act(crown),lean.act(beside))
            swung = true
        }
        self.eye = eye+(place-eye)*t
        self.forward = simd_normalize(simd_mix(forward,aim,V(repeating:t)))
        let over = simd_normalize(simd_mix(up,crown,V(repeating:t)))
        if lag+aside != 0 {swung = true}
        self.right = !swung ? right : simd_normalize(simd_cross(self.forward,over))
        self.up = !swung ? over : simd_cross(self.right,self.forward)
    }
}
