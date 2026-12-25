import Foundation
import MetalKit
import simd

struct ViewPose {
    var height: Float
    var angle: Float
    var stride: Float
    var time: Float
    var turning: Float = 0
    /// Eye shift in the local frame (across, up, away from trunk) and pitch.
    var reaction: SIMD4<Float> = .zero
    /// Without holds, the paws are placed as if this height, angle and turn had been steady.
    var leftHold: Climb.Hold? = nil
    var rightHold: Climb.Hold? = nil
    var boughs: [Limb] = []
    var liftFactor: Float = 1
    /// The tree under the paws, and the one to leap to once it is known.
    var course = Course.practice
    var next: (course: Course, angle: Float, shown: Float)?
    /// The angle at which it came from the tree before, if there was one.
    var cameFrom: Float?
    var crossing: (leap: Crossing, progress: Float)?
    /// The bolder leap from this tree and what was taken of its string, where the last leap ended and how fast, and
    /// how far the camera behind is left back and leans over. See Ascent.swift.
    var dare: Dare?
    var strung: Set<Int> = []
    var touchdown: (hold: Climb.Hold, speed: Float)?
    var sway = SIMD2<Float>.zero
    /// What still lies on this tree's bark, and limbs a fireball went through, with seconds since.
    var finds: [Find] = []
    var broken: [(limb: Int, age: Float)] = []
    var reduced = false
    /// Which tree of the wood this is, and the wood's own seed. The hour and the weather follow.
    var tree = 0
    var wood: UInt32 = 0
    /// Metres that set the hour and the weather: a third of those climbed, since three times as many
    /// go by in a second as when the days of the wood were laid out.
    var climbed: Float = 0
    var light = Daylight.noon
    /// 0 in first person, 1 from behind, anywhere between while the camera moves.
    var chase: Float = 0
    /// The way from the squirrel's angle back to the one at which the camera behind it follows.
    var trail: Float = 0
    /// How far through a slip, 0...1, for the squirrel seen from behind.
    var slip: Float = 0
    /// 1 on the start screen, 0 in play: where the camera is, and how far the squirrel still
    /// waits beside the trunk instead of climbing.
    var menu: Float = 0
    var perch: Float = 0
    /// The colours of the squirrel's coat.
    var coat = CoatPaint.chestnut
    /// Whether it burns, and what the fire has left of its hair.
    var blaze = Blaze()
    /// The paws of a bounding squirrel. Without them the hands go in turn, as on the practice oak.
    var steps: Climb.Steps?
    /// 0 at a walk, 1 in a full bound.
    var bounding: Float = 0
    /// Climbing speed, m/s, and metres to a stride at it.
    var speed: Float = Climb.Tuning.climbSpeed, length: Float = Climb.Tuning.strideLength
    /// How fast it feels, 0...1 and more in a boost. The view opens and the air streams with it.
    var rush: Float = 0
}

extension ViewPose {
    static let pitch: Float = 0.34
    static let eyeOffset: Float = 0.116

    /// The narrowest phones need extra horizontal room to read the gripping paw.
    static func projectionScale(aspect: Float) -> Float {
        max(tan(Float.pi*38/180), min(0.96,0.42/max(aspect,0.1)))
    }
    init(run: Climb, tail: Float = 0, reduced: Bool = false) {
        self.init(from:run,to:run,blend:1,tail:tail,reduced:reduced)
    }

    static let reactionLength: Float = 0.36
    static func recoil(_ hit: Climb.Blow, at time: Float) -> SIMD4<Float> {
        // Displacement of a critically damped spring after a velocity impulse.
        // Use a single quiet deflection with no oscillating camera shake.
        let age = time-hit.time
        guard age > 0 && age < reactionLength else {return .zero}
        let decay: Float = hit.fatal ? 25 : 33
        let fade = min(1,(reactionLength-age)*20)
        let travel = hit.lostSpeed * age * exp(-decay * age) * fade * fade * (3-2*fade)
        // Positive side means the bough was on our right, so glance left.
        return SIMD4(-hit.side * 0.31,-0.44,0.115,hit.fatal ? 0.82 : 0.49)*travel
    }

    /// The weight after a landing, `age` seconds on. It sets in without a jerk, as the leap ends without one.
    static func settling(_ age: Float) -> SIMD4<Float> {
        age > 0 && age < 0.6 ? SIMD4(0,-0.55,-0.10,1.1)*(17*age*age*exp(-18*age)) : .zero
    }

    /// A limb that bursts against the fire gives the head a push of some millimetres, and it is over in a fifth of a second.
    static func burst(_ age: Float) -> SIMD4<Float> {
        guard age > 0 && age < 0.4 else {return .zero}
        return SIMD4(0,-0.007,0.004,0.016)*(age*34*exp(1-34*age))*min(1,(0.4-age)*10)
    }

    /// Part way through one simulation step, `blend` in 0...1.
    init(from previous: Climb, to run: Climb, blend: Float, tail: Float = 0, reduced: Bool = false) {
        func between(_ a: Float, _ b: Float) -> Float { a + (b - a) * blend }
        let stride = between(previous.stride, run.stride)
        self.init(height: between(previous.height, run.height), angle: between(previous.angle, run.angle),
                  stride: stride, time: between(previous.elapsed, run.elapsed),
                  turning: between(previous.lean, run.lean))
        // A paw that lands during this step keeps its old hold until the drawn stride gets there.
        func hold(_ side: Float, _ path: KeyPath<Climb, Climb.Hold>) -> Climb.Hold {
            let landed = Self.landings(side, stride) == Self.landings(side, run.stride)
            return (landed ? run : previous)[keyPath: path]
        }
        leftHold = hold(-1, \.leftTarget)
        rightHold = hold(1, \.rightTarget)
        boughs = run.boughs
        course = run.course
        self.reduced = reduced
        if let after = run.steps, let before = previous.steps {
            // A paw that lands during this step keeps its old hold until the drawn stride gets there.
            var now = after
            for paw in Climb.Paw.allCases where stride < after[paw].landed {now[paw] = before[paw]}
            steps = now
            bounding = between(previous.bounding,run.bounding)
            speed = between(previous.speed,run.speed)
            length = between(previous.strideLength,run.strideLength)
            rush = reduced ? 0 : between(previous.rush,run.rush)
        }
        if run.phase == .impact || run.phase == .summit {
            // The returning paw catches up and closes on the bark. A
            // loaded claw stays on its original point through the stop.
            let gather = min(1,max(0,tail / 0.093))
            liftFactor = 1-gather*gather*(3-2*gather)
        }
        if !reduced {
            if run.phase == .impact || run.phase == .summit {time += max(0,tail)}
            // If a second contact replaces a scrape partway through the tick,
            // retain the old impulse until the new contact time.
            let hit = run.blow.flatMap { time < $0.time ? previous.blow : $0 }
            if var hit {
                // At speed the head gives way no further than a neck allows.
                if steps != nil {hit = .init(time:hit.time,side:hit.side,lostSpeed:min(hit.lostSpeed,2.4),fatal:hit.fatal)}
                reaction = Self.recoil(hit,at:time)
            }
        }
    }

    /// The same for a whole run, with whatever lies on the bark and the next tree in sight.
    init(from previous: Ascent, to run: Ascent, blend: Float, tail: Float = 0, reduced: Bool = false) {
        // A landing starts on another tree. The tick that brings it is the last of the leap until all of it is
        // drawn, or the picture would stand still for that long and then have to catch up.
        let same = previous.tree == run.tree
        if !same, blend < 1, let air = previous.crossing {
            self.init(from:previous,to:previous,blend:1,tail:tail,reduced:reduced)
            var last = air
            last.tick += 1
            crossing = (crossing?.leap ?? air,min(1,last.shown(blend)))
            time += blend*Climb.Tuning.dt
            blaze = run.blaze(blend)
            return
        }
        self.init(from:same ? previous.climb : run.climb,to:run.climb,blend:blend,tail:tail,reduced:reduced)
        trail = same ? previous.trail.lag+(run.trail.lag-previous.trail.lag)*blend : run.trail.lag
        let ticks = Float(run.ticks)-1+blend, second = Climb.Tuning.ticksPerSecond
        (tree,wood,climbed) = (run.tree,run.seed,Float(run.metres/3))
        cameFrom = run.cameFrom
        finds = run.laid.filter {!run.taken.contains($0.id)}
        (dare,strung,touchdown) = (run.dare,run.taken,run.touchdown)
        if !reduced {
            let old = SIMD2(previous.sway.back,previous.sway.over), new = SIMD2(run.sway.back,run.sway.over)
            sway = old+(new-old)*blend
        }
        blaze = run.blaze(blend)
        broken = run.breaks.map {($0.limb,max(0,ticks-Float($0.tick))/second)}
        if !reduced {for hole in broken where hole.age < 0.4 {reaction += Self.burst(hole.age)}}
        // It stands there from the start of the climb.
        if let course = run.next, let angle = run.crossingAngle {next = (course,angle,1)}
        // The tick that leaves the bark is a piece of the climb up to the edge and a piece of the leap after it.
        // Drawn as the one or the other alone, it would be up to four centimetres too short.
        if let air = run.crossing {
            let over = air.shown(blend)
            var leap = air
            // It leaves from where it was as it came over the edge.
            let turned = air.turning*air.early*Climb.Tuning.dt, lag = run.trail.lag+turned
            leap.edge(turned:turned)
            // The way back to where the camera follows is measured from there as well.
            trail = over >= 0 ? lag : previous.trail.lag+(lag-previous.trail.lag)*blend/max(1e-3,1-air.early)
            if over >= 0 {
                crossing = (leap,min(1,over))
                angle = leap.launch.angle
            } else {
                let part = blend/max(1e-3,1-air.early)
                height = previous.climb.height+(run.climb.height-previous.climb.height)*part
                angle = previous.climb.angle+(leap.launch.angle-previous.climb.angle)*part
            }
        }
        if let fall = run.slip {
            slip = min(1,max(0,(Float(fall.tick)-1+blend)/Float(Slip.ticks)))
            // Whatever was in the air clutches at the bark, and lets go again at the end.
            func ease(_ x: Float) -> Float {let v = min(1,max(0,x)); return v*v*(3-2*v)}
            liftFactor = 1-ease(slip/0.10)*(1-ease((slip-0.90)/0.10))
        }
        if run.kind == .endless {
            light = Daylight(hour:Daylight.hour(metres:climbed)).under(rain:shaded)
        }
        if let landed = run.landedAt, !reduced {
            // Both hands take the weight, then the head comes up.
            let age = max(0,ticks-Float(landed))/second
            reaction += Self.settling(age)
        }
    }

    /// Counts the same half-cycle edges as the simulation's `.left` and `.right`.
    private static func landings(_ side: Float, _ stride: Float) -> Int {
        (Int(stride * 2) + (side < 0 ? 1 : 0)) / 2
    }

    /// A grip on the bark. Heights and lift use metres. Angles use radians.
    /// It stays on its hold while loaded, then swings to where the body will be at its next contact.
    typealias Grip = (angle: Float, height: Float, lift: Float)
    func paw(_ side: Float) -> Grip {
        let pair = grips()
        return side<0 ? pair.0 : pair.1
    }

    /// The reaching paw must stay on its side of a planted paw, even
    /// in a tight turn. Weight by the unscaled lift so stopping cannot
    /// pull either hand sideways while the tips close on the bark.
    func grips() -> (Grip,Grip) {
        let left = unrestrictedPaw(-1), right = unrestrictedPaw(1)
        let wl = left.lift*left.lift, wr = right.lift*right.lift
        let sum = max(1e-10,wl+wr)
        var a = Climb.Hold(height:left.height,angle:left.angle)
        var b = Climb.Hold(height:right.height,angle:right.angle)
        // Ease through five millimetres before either forearm reaches its limit.
        let x = 0.057 - (b.angle-a.angle)*Course.radius
        let band: Float = 0.005
        let fade = max(0,min(1,(x+band)/(2*band)))
        let gap = (band*fade*fade+max(0,x-band))/Course.radius
        a.angle -= gap*wl/sum
        b.angle += gap*wr/sum
        a = a.braced(-1,against:boughs,lift:left.lift)
        b = b.braced(1,against:boughs,lift:right.lift)
        return ((a.angle,a.height,left.lift*liftFactor),(b.angle,b.height,right.lift*liftFactor))
    }

    /// A paw of the bounding squirrel: on its hold while it bears weight, then through the air in the
    /// body's own frame to where it will meet the bark.
    func paw(_ paw: Climb.Paw, _ steps: Climb.Steps) -> Grip {
        let step = steps[paw]
        guard stride > step.released else {return (step.hold.angle,step.hold.height,0)}
        let t = min(1,(stride-step.released)/max(0.01,step.next-step.released))
        let to = paw.landing(bounding,lean:turning,speed:speed)
        let along = Climb.Step.path(step.from.height,to.height,t,bounding:bounding)
        let across = step.from.angle+(to.angle-step.from.angle)*Climb.Step.across(t)
        let high: Float = paw.isHand ? 0.012+0.003*bounding : 0.020+0.004*bounding
        return (angle+across,height+along,high*sin(.pi*t))
    }

    /// What the head takes from the bound: it sinks as the hands take the weight and rises in the
    /// flight. Metres off the bark and radians of pitch, small and round enough to be felt and not
    /// seen. The right hand lands on the whole stride, so that is the beat.
    var bob: SIMD2<Float> {
        guard steps != nil, !reduced, crossing == nil else {return .zero}
        // It has faded before the leap, and on a slip.
        let calm = liftFactor*(1-menu)*min(1,max(0,(course.length-height)/0.6))
        return SIMD2(-0.0032,0.0065)*(cos(2 * .pi*(stride-0.10))*bounding*calm)
    }

    private func unrestrictedPaw(_ side: Float) -> (angle: Float, height: Float, lift: Float) {
        if let steps {return paw(side < 0 ? .leftHand : .rightHand,steps)}
        let landings = Self.landings(side, stride), cycle = Climb.Tuning.strideLength
        let phase = stride + (side < 0 ? 0.5 : 0) - Float(landings)
        func landing(after distance: Float) -> Climb.Hold {
            Climb.Gait.landing(side, body: Climb.Hold(height: height, angle: angle), lean: turning * min(1, 2*stride), after: distance)
        }
        var hold = (side < 0 ? leftHold : rightHold) ?? landing(after: -cycle * phase)
        if leftHold == nil && rightHold == nil && landings == 0 {
            // A still from before this paw's first contact.
            let start = side < 0 ? Climb.Gait.leftStart : Climb.Gait.rightStart
            hold = Climb.Hold(height: start.height + height - cycle * stride, angle: start.angle + angle)
        }
        guard phase > Climb.Gait.loaded else { return (hold.angle, hold.height, 0) }

        // Both forearms are in their first swing while the
        // shoulders are still accelerating. Use the quicker opening
        // there, then ease lateral release after each full grip.
        let t = min(1, (phase - Climb.Gait.loaded) / (1 - Climb.Gait.loaded))
        func ease(_ w: Float) -> Float { w * w * (3 - 2 * w) }
        let along = ease(pow(t, 0.75)), arch = sin(.pi * t)
        let across = ease(landings==0 ? t.squareRoot() : pow(t,0.70))
        // The body's remaining travel shrinks to nothing at contact, so the paw meets still bark.
        let next = landing(after: cycle * (1 - phase))
        return (hold.angle + (next.angle - hold.angle) * across + side * arch * 0.005 / Course.radius,
                hold.height + (next.height - hold.height) * along, 0.012 * arch)
    }
}

typealias F4 = SIMD4<Float>
struct ForestFrame {
    var eyeTime: F4
    var rightX: F4
    var upY: F4
    var look: F4
    var light: F4
    var left: F4
    var right: F4
    /// Where the light looks, and how fast the run feels.
    var focus: F4
    var feedback: F4
    var grid: F4
    var rootLeft, rootRight: F4
    var sunX, sunY, breeze: F4
    /// The shift of the far forest, and how far both arms are stretched out in the air.
    var skyShift: F4
    /// The time of day: direct light with the strength of its disc, light from above with the
    /// share of night, light from below with the exposure.
    var sun, skylight, ground: F4
    /// Rain, wet and autumn, then 1 where leaves may fall. See Weather.swift.
    var weather = F4.zero
    /// How high the eye is above the forest floor, and the height at which the picture of the
    /// far forest is taken for it. That one was photographed from the ground and only reaches so far.
    var floor = F4.zero
    /// In a leap the seconds since the edge, and how little one weighs, 0...1. For the arms.
    var clear = F4.zero
    /// Where the traced maps of both hands and of the body lie, and how much each counts. See Tracing.swift.
    var lapLeft = F4.zero, lapRight = F4.zero, lapBody = F4.zero, laid = F4.zero
    /// How high the sun stands, how overcast the sky is, and the mist. See Daylight.swift.
    var air = F4.zero
    /// The light of the tree about the animal, as a corner of the trunk has it, and 0 once a limb is gone.
    var about = F4(1,0,0,1)
    /// Straight up as this frame has it, the way back into the straight space at the height of the squirrel, and for
    /// both trees the foot, the first knot of the line and the knots. See TrunkLine.swift.
    var zenith = F4(0,1,0,0), home = ForestFrame.straight
    var stems = (F4.zero,F4.zero), knots = (KnotTable(),KnotTable())
    /// The year and the weather as Season.swift packs them. See Winter.swift.
    var trees = Season.still.trees, falls = F4.zero, bark = F4.zero, blowing = F4.zero
    /// The layers of the crown's shade and the wood round about. See Dapple.swift.
    var veil = VeilSlots()
    var wood = F4.zero
    /// Drifts of snow and the prints in them. See Winter.swift.
    var snow = SnowMarks()
    /// The fire on the squirrel: heat, how burnt the coat is, embers and seconds since it caught, as `Blaze` has them.
    /// Then its middle in the space of this frame, and how strong its light is on what stands about.
    var fire = F4.zero, flame = F4.zero

    /// The floor stays where it is until the eye has climbed twenty metres and looks up the trunk. Only then
    /// does it follow, because in a leap the next tree's floor takes over. Every trunk is cut off where it
    /// meets this floor.
    static func floor(_ height: Float) -> F4 {
        F4(height < 20 ? height : 20+4*(1-exp((20-height)/4)),26*(1-exp(-height/26)),0,0)
    }
}

/// Where one draw belongs. Every tree and every find has its own foot, but the light, the wind
/// and the axes are shared.
struct Placement {
    /// Metres from the foot of the tree the eye is on. W is 1 when solid, less while it fades in.
    var origin = F4(0,0,0,1)
    /// Turn about the trunk, size, and for flying chips the seconds since the break.
    var spin = F4(0,1,0,0)
    /// 0 for trees, 1 and 2 for the paws, 3 for finds, 4 for chips. For a tree the second says which kind it
    /// is, from the fifth bit on, and its lowest bit is set for the packed corners of a trunk. The third says
    /// where the light that was traced for it begins.
    var part = SIMD4<UInt32>(0,0,0,0)
    /// The colour of this tree's bark, as a share of the scanned one, and how far its leaves
    /// have turned.
    var tone = F4(1,1,1,0)
    /// Which line it bends with: 0 none, 1 that of the tree the eye is on, 2 that of the other one. The second is 1
    /// for what is drawn in the straight space of the squirrel. See TrunkLine.swift.
    var grow = SIMD4<UInt32>(0,0,0,0)
    /// How far a tree is in leaf, its buds, how young its leaves are and how bare it is. See Winter.swift.
    var dress = F4(1,0,0,0)
    static func tree(_ course: Course, _ foot: SIMD3<Float> = .zero, _ shown: Float = 1, autumn: Float, dress: F4) -> Placement {
        var tone = course.tone
        tone.w = autumn
        return Placement(origin:F4(foot,shown),spin:course.habit.shown,part:[0,course.kind.rawValue<<4,0,0],tone:tone,
                         grow:[TrunkLine.on ? ForestFrame.line(foot) : 0,0,0,0],dress:dress)
    }
    /// Something that lies on the bark of one of the two trees.
    static func on(_ line: UInt32) -> Placement {Placement(grow:[TrunkLine.on ? line : 0,0,0,0])}
    static func paw(_ index: UInt32) -> Placement {Placement(part:[index,0,0,0])}
}

/// Expand every moving batch by the largest combined branch and blade swing.
struct SectionBounds {
    let slice: Range<Int>
    /// The solid limb these triangles grow from, or -1.
    let limb: Int
    let centre, half: SIMD3<Float>
    init(_ mesh: OakMesh, _ slice: Range<Int>, allowance:Float, limb: Int) {
        self.limb = limb
        var lo = SIMD3<Float>(repeating:Float.infinity), hi = -lo
        for index in mesh.indices[slice] {
            let p = mesh.vertices[Int(index)].position
            let q = SIMD3(p.x,p.y,p.z)
            lo = simd_min(lo,q)
            hi = simd_max(hi,q)
        }
        self.slice = slice
        centre = (hi+lo)*0.5
        half = (hi-lo)*0.5+SIMD3(repeating:allowance)
    }
}

struct ClipVolume {
    /// shadowReach and shadowPull of Common.h: how far the sun's map reaches, and how it is drawn in.
    static let sunReach: Float = 6.5, sunPull: Float = 0.30
    private typealias V = SIMD3<Float>
    private struct Plane {
        let axis, absolute: V
        let distance: Float
        init(_ axis: V, _ distance: Float = 0) {
            self.axis = axis
            absolute = abs(axis)
            self.distance = distance
        }
        func includes(_ offset: V, _ span: V) -> Bool {
            simd_dot(axis,offset)+simd_dot(absolute,span)+distance >= 0
        }
    }
    private let origin: V
    private let a,b,c,d,e,g: Plane
    /// Of a tree that is drawn in pieces, one on top of the other: the heights in the wood that this piece
    /// has, the height from which its boughs begin, and which of its limbs are whole within that.
    var low = -Float.infinity, high = Float.infinity, bare = -Float.infinity
    var limbs: LimbSet?
    /// The trunk that is climbed hides what lies behind it, up to this height. Zero when there is none.
    var hiding: Float = 0
    /// Only the piece counts and not the view, for the check of what is left out.
    var everywhere = false
    /// Both trees as they grew. What asks about a box gives it as the straight tree has it, and which tree that is.
    private let trunks: (TrunkStand,TrunkStand)
    init(_ f: ForestFrame, shadow: Bool) {
        func xyz(_ p: F4) -> V { V(p.x,p.y,p.z) }
        trunks = (f.trunk(1),f.trunk(2))
        if shadow {
            // Same basis as shadowNdc in Common.h.
            origin = xyz(f.focus)
            let z = xyz(f.light), x = simd_normalize(simd_cross(V(0,1,0),z))
            let y = simd_cross(z,x)
            a = Plane(x,Self.sunReach); b = Plane(-x,Self.sunReach)
            c = Plane(y,Self.sunReach); d = Plane(-y,Self.sunReach)
            e = Plane(z,0.5/0.071); g = Plane(-z,0.5/0.071)
        } else {
            origin = xyz(f.eyeTime)
            let z = xyz(f.look), x = xyz(f.rightX), y = xyz(f.upY)
            a = Plane(z*f.rightX.w+x); b = Plane(z*f.rightX.w-x)
            c = Plane(z*f.upY.w+y); d = Plane(z*f.upY.w-y)
            e = Plane(z); g = Plane(-z,40.1)
        }
    }
    /// One layer of the crown as the light sees it: what lies between two distances up the light. See Dapple.swift.
    init(light: SIMD3<Float>, about: SIMD3<Float>, reach: SIMD2<Float>, from: Float, to: Float) {
        origin = about
        // The layers are drawn from straight trees.
        trunks = (TrunkStand(.zero,KnotTable()),TrunkStand(.zero,KnotTable()))
        let x = simd_normalize(simd_cross(V(0,1,0),light)), y = simd_cross(light,x)
        let out = V(light.x,0,light.z)/max(1e-4,1-light.y*light.y)
        a = Plane(x,reach.x); b = Plane(-x,reach.x)
        c = Plane(y,reach.y); d = Plane(-y,reach.y)
        e = Plane(out,-from); g = Plane(-out,to)
    }
    func trunk(_ line: UInt32) -> TrunkStand {line == 2 ? trunks.1 : trunks.0}
    /// The eye as a thing at this height of that tree sees it, for all that goes by how far off a thing is.
    func home(_ eye: SIMD3<Float>, _ line: UInt32, at y: Float) -> SIMD3<Float> {line == 0 ? eye : trunk(line).home(eye,at:y)}
    func touches(_ box: SectionBounds, at foot: SIMD3<Float>, line: UInt32) -> Bool {
        if let limbs {
            let reach = SIMD2(abs(box.centre.x)+box.half.x,abs(box.centre.z)+box.half.z).max()
            if box.limb >= 0 ? !limbs.contains(box.limb) : reach > 0.7 && box.centre.y+foot.y-box.half.y < bare {return false}
        }
        return touches(box.centre+foot,box.half,line:line)
    }
    /// The same for a box of a tree, as that would have it if it were straight.
    func touches(_ centre: SIMD3<Float>, _ h: SIMD3<Float>, line: UInt32) -> Bool {
        if line == 0 {return touches(centre,h)}
        // The pieces of a tree are told apart by their place on it, before it bends.
        if centre.y+h.y < low || centre.y-h.y > high {return false}
        if everywhere {return true}
        let box = line == 2 ? trunks.1.box(centre,h) : trunks.0.box(centre,h)
        return sees(box.centre,box.half)
    }
    private func hidden(_ centre: SIMD3<Float>, _ h: SIMD3<Float>) -> Bool {screened(centre,h,by:1,below:hiding)}
    /// Seen from above, everything lies in the shadow that a trunk throws from the eye. A trunk is never
    /// thinner than this. `centre` and `h` are in the wood as it stands.
    func screened(_ centre: SIMD3<Float>, _ h: SIMD3<Float>, by line: UInt32, below top: Float) -> Bool {
        let post = trunk(line), eye = SIMD2(origin.x,origin.z), wide = hypotf(h.x,h.z)
        // Where the lines of sight pass the trunk. A first guess with the trunk at the height of the eye.
        let first = post.at(origin.y).place+SIMD2(post.foot.x,post.foot.z)
        let away = simd_distance(SIMD2(centre.x,centre.z),eye)
        guard away > wide+0.3 else {return false}
        // The post stands within this far of where the first guess has it, up to where they pass it.
        let share = min(1,(simd_distance(first,eye)+0.45)/(away-wide)), climb = max(abs(centre.y+h.y-origin.y),abs(centre.y-h.y-origin.y))*share
        let low = min(origin.y,origin.y+(centre.y-h.y-origin.y)*share), high = max(origin.y,origin.y+(centre.y+h.y-origin.y)*share)
        guard climb < 6 else {return false}
        // All of the posts between the two heights cover this much of the ground together.
        let middle = post.at((low+high)/2), spread = (high-low)/2*(simd_length(middle.tilt)+TrunkLine.kink*(high-low)/2)
        let core = 0.23-spread, axis = middle.place+SIMD2(post.foot.x,post.foot.z)
        guard core > 0.05 else {return false}
        let to = SIMD2(centre.x,centre.z)-axis, from = eye-axis, far = simd_length(to), own = simd_length(from)
        guard own > core, far > own+wide+core else {return false}
        // There it must still stand.
        guard max(origin.y,origin.y+(centre.y+h.y-origin.y)*(own+core)/(far-wide)) < top else {return false}
        let between = acos(min(1,max(-1,-simd_dot(to,from)/(far*own))))
        return between+asin(min(1,wide/far)) < asin(core/own)
    }
    /// From the eye, or in the sun's map from its middle, to the nearest of a box.
    func distance(_ centre: SIMD3<Float>, _ h: SIMD3<Float>) -> Float {
        simd_length(simd_max(abs(centre-origin)-h,.zero))
    }
    /// The same for a box of a tree, as that would have it if it were straight.
    func distance(_ centre: SIMD3<Float>, _ h: SIMD3<Float>, line: UInt32) -> Float {
        if line == 0 {return distance(centre,h)}
        let box = trunk(line).box(centre,h)
        return distance(box.centre,box.half)
    }
    func touches(_ centre: SIMD3<Float>, _ h: SIMD3<Float>) -> Bool {
        if centre.y+h.y < low || centre.y-h.y > high {return false}
        return everywhere || sees(centre,h)
    }
    private func sees(_ centre: V, _ h: V) -> Bool {
        // Most lies outside of the picture, which is quickly said. What the trunk hides takes more sums.
        let p = centre-origin
        return a.includes(p,h) && b.includes(p,h) && c.includes(p,h)
            && d.includes(p,h) && e.includes(p,h) && g.includes(p,h) && !(hiding > 0 && hidden(centre,h))
    }
}

/// Both command APIs consume the same mesh ranges and draw order. Only binding
/// resources and submitting the commands differ.
protocol ForestDrawing {
    func pipeline(_ state: MTLRenderPipelineState)
    func mesh(_ vertices: MTLBuffer, offset: Int, place: Placement, wind: MTLBuffer?)
    func indexed(_ buffer: MTLBuffer, count: Int, type: MTLIndexType, offset: Int, base: Int, instances: Int)
    func draw(_ type: MTLPrimitiveType, count: Int, instances: Int)
    func depth(_ state: MTLDepthStencilState)
    /// Groups of the object stage, for a pipeline of Clusters.swift.
    func clusters(_ vertices: MTLBuffer, _ batch: ClusterBatch, wind: MTLBuffer?, threads: Int)
}

#if PROFILE_SCENE
/// How many triangles each pipeline is given and how many samples of the picture it reaches. The cost tool
/// uses it to see what is drawn more than once.
final class SceneCount {
    let seen: MTLBuffer
    /// What the object stage lets through, which only the chip knows.
    let through: MTLBuffer
    private(set) var names: [String] = [], triangles: [Int] = [], draws: [Int] = []
    init(_ device: MTLDevice) {
        seen = device.makeBuffer(length:8*4096,options:.storageModeShared)!
        through = device.makeBuffer(length:4*4096,options:.storageModeShared)!
    }
    func begin() {(names,triangles,draws) = ([],[],[]);memset(seen.contents(),0,seen.length);memset(through.contents(),0,through.length)}
    var place: Int {max(0,min(4095,names.count-1))*4}
    func passed(_ i: Int) -> Int {Int(through.contents().load(fromByteOffset:min(4095,i)*4,as:UInt32.self))}
    /// The place in the buffer for all that follows.
    fileprivate func next(_ name: String) -> Int {names.append(name);triangles.append(0);draws.append(0);return min(4095,names.count-1)*8}
    fileprivate func add(_ count: Int) {if !triangles.isEmpty {triangles[triangles.count-1] += count;draws[draws.count-1] += 1}}
    func samples(_ i: Int) -> Int {Int(seen.contents().load(fromByteOffset:i*8,as:UInt64.self))}
}
#endif

struct MetalDrawing: ForestDrawing {
    let encoder: MTLRenderCommandEncoder
    var twins: PipelineTwins?
    #if PROFILE_SCENE
    var count: SceneCount?
    #endif
    func pipeline(_ state: MTLRenderPipelineState) {
        encoder.setRenderPipelineState(twins?[state] ?? state)
        #if PROFILE_SCENE
        if let count {encoder.setVisibilityResultMode(.counting,offset:count.next(state.label ?? "?"))}
        #endif
    }
    func depth(_ state: MTLDepthStencilState) { encoder.setDepthStencilState(state) }
    func mesh(_ vertices: MTLBuffer, offset: Int, place: Placement, wind: MTLBuffer?) {
        var place = place
        encoder.setVertexBuffer(vertices, offset: offset, index: 0)
        encoder.setVertexBytes(&place, length: MemoryLayout<Placement>.stride, index: 2)
        encoder.setFragmentBytes(&place, length: MemoryLayout<Placement>.stride, index: 2)
        if let wind {
            encoder.setVertexBuffer(wind, offset: 0, index: 4)
        } else {
            var still = OakBreeze.Weight.zero
            encoder.setVertexBytes(&still, length: MemoryLayout<OakBreeze.Weight>.stride, index: 4)
        }
    }
    func indexed(_ buffer: MTLBuffer, count: Int, type: MTLIndexType, offset: Int, base: Int, instances: Int) {
        guard count > 0, instances > 0 else {return}
        #if PROFILE_SCENE
        self.count?.add(count/3*instances)
        #endif
        encoder.drawIndexedPrimitives(type: .triangle, indexCount: count, indexType: type,
                                      indexBuffer: buffer, indexBufferOffset: offset,
                                      instanceCount: instances, baseVertex: base, baseInstance: 0)
    }
    func draw(_ type: MTLPrimitiveType, count: Int, instances: Int) {
        guard count > 0, instances > 0 else {return}
        #if PROFILE_SCENE
        self.count?.add((type == .triangle ? count/3 : count-2)*instances)
        #endif
        encoder.drawPrimitives(type: type, vertexStart: 0, vertexCount: count, instanceCount: instances)
    }
    func clusters(_ vertices: MTLBuffer, _ batch: ClusterBatch, wind: MTLBuffer?, threads: Int) {
        var still = OakBreeze.Weight.zero
        encoder.setObjectBuffer(vertices, offset: 0, index: 0)
        encoder.setMeshBuffer(vertices, offset: 0, index: 0)
        encoder.setObjectBuffer(batch.buffer, offset: batch.places, index: 2)
        encoder.setMeshBuffer(batch.buffer, offset: batch.places, index: 2)
        encoder.setFragmentBuffer(batch.buffer, offset: batch.places, index: 2)
        encoder.setObjectBuffer(batch.buffer, offset: batch.tasks, index: 5)
        if let wind {
            encoder.setObjectBuffer(wind, offset: 0, index: 4)
            encoder.setMeshBuffer(wind, offset: 0, index: 4)
        } else {
            encoder.setObjectBytes(&still, length: MemoryLayout<OakBreeze.Weight>.stride, index: 4)
            encoder.setMeshBytes(&still, length: MemoryLayout<OakBreeze.Weight>.stride, index: 4)
        }
        #if PROFILE_SCENE
        self.count?.add(0)
        if let count {encoder.setObjectBuffer(count.through, offset: count.place, index: 6)}
        #endif
        encoder.drawMeshThreadgroups(MTLSize(width: batch.groups, height: 1, depth: 1),
                                     threadsPerObjectThreadgroup: MTLSize(width: Clusters.size, height: 1, depth: 1),
                                     threadsPerMeshThreadgroup: MTLSize(width: threads, height: 1, depth: 1))
    }
}

extension ForestDrawing {
    /// The sun's maps are drawn with the vertex stage alone.
    func clusters(_ vertices: MTLBuffer, _ batch: ClusterBatch, wind: MTLBuffer?, threads: Int) {}
    func indexed(_ buffer: MTLBuffer, count: Int, type: MTLIndexType, offset: Int, base: Int) {
        indexed(buffer,count:count,type:type,offset:offset,base:base,instances:1)
    }
}

/// Draw the regular trunk in narrow strips. Every strip has the same
/// index pattern and starts at its own vertex in the full grid.
/// Lets through only what is drawn with some of the pipelines. The skin of an animal goes in before the
/// wood, which then need not be lit behind it; its shade and its hair have to wait for the wood.
private final class Sieve<Drawing: ForestDrawing>: ForestDrawing {
    private let to: Drawing
    private let wanted: (MTLRenderPipelineState) -> Bool
    private var open: Bool
    init(_ to: Drawing, open: Bool, wanted: @escaping (MTLRenderPipelineState) -> Bool) {
        self.to = to
        self.open = open
        self.wanted = wanted
    }
    func pipeline(_ state: MTLRenderPipelineState) {
        open = wanted(state)
        if open {to.pipeline(state)}
    }
    func depth(_ state: MTLDepthStencilState) {to.depth(state)}
    func mesh(_ vertices: MTLBuffer, offset: Int, place: Placement, wind: MTLBuffer?) {
        if open {to.mesh(vertices,offset:offset,place:place,wind:wind)}
    }
    func indexed(_ buffer: MTLBuffer, count: Int, type: MTLIndexType, offset: Int, base: Int, instances: Int) {
        if open {to.indexed(buffer,count:count,type:type,offset:offset,base:base,instances:instances)}
    }
    func draw(_ type: MTLPrimitiveType, count: Int, instances: Int) {
        if open {to.draw(type,count:count,instances:instances)}
    }
    func clusters(_ vertices: MTLBuffer, _ batch: ClusterBatch, wind: MTLBuffer?, threads: Int) {
        if open {to.clusters(vertices,batch,wind:wind,threads:threads)}
    }
}

private struct TrunkStrips {
    static let width = 16, rows = 432
    let upperEye: Float
    private let base: Float
    private let top: Int
    fileprivate let vertices: MTLBuffer
    private let indices: MTLBuffer
    /// What sky and lit wood send to each corner, after four words that stay empty. See Tracing.swift.
    fileprivate let light: MTLBuffer
    struct Band {
        let low, high:Int
        let core, edge, outer:Float
    }
    /// Rows that are kept or left out together, about a metre.
    private static let step = 48
    /// From here on, in metres, every other row and column will do, and then every fourth. Looking up a
    /// trunk its rows close up into slivers, which cost more than they show. The edge of every eighth is still
    /// within half a pixel of the round one.
    private static let half: Float = 3.5, quarter: Float = 9, eighth: Float = 17
    /// Where the indices of the strips with every row, every other, every fourth and every eighth begin.
    private static let starts = [1:0,2:rows*width*6,4:rows*width*6*5/4,8:rows*width*6*21/16]
    private let bands:[Band]
    private let centres:[Float]
    /// By blocks of so many rows, and in them by strips: does a burr or the scar of a limb reach in here? The bark of
    /// the others need not look for either.
    private static let block = 24
    private let marked:[Bool]
    /// The fine strips along the outline. See Rim.swift.
    fileprivate let rim: RimStrip

    /// `top` is the last row of wood. A broken trunk ends there.
    init(_ device: MTLDevice, _ radii: [Float], vertices grid: [OakVertex], bark: Bark, top: Int) throws {
        upperEye = bark.course.length + 0.1
        base = bark.grid.base
        let foot = base
        self.top = top
        let upperEye = upperEye
        let cols = Grove.trunkColumns, strideCount = cols+1
        precondition(cols.isMultiple(of:Self.width) && Self.rows*strideCount+Self.width<=Int(UInt16.max))
        var order = [UInt16]()
        order.reserveCapacity(Self.rows*Self.width*8)
        for step in [1,2,4,8] {
            for j in stride(from:0,to:Self.rows,by:step) {
                for k in stride(from:0,to:Self.width,by:step) {
                    let a = UInt16(j*strideCount+k), b = a+UInt16(step*strideCount), side = UInt16(step)
                    order.append(contentsOf:[a,a+side,b,b,a+side,b+side])
                }
            }
        }
        // Nothing above the rim is ever drawn.
        let count = min(grid.count,(top+1)*strideCount)
        guard let v = device.makeBuffer(length:count*MemoryLayout<TrunkVertex>.stride+count),
              let buf = device.makeBuffer(bytes:order,length:order.count*MemoryLayout<UInt16>.stride) else {
            throw Renderer.Failure.noBuffer
        }
        let packed = v.contents().bindMemory(to:TrunkVertex.self,capacity:count)
        for i in 0..<count {packed[i] = TrunkVertex(grid[i])}
        let across = cols/Self.width, blocks = (count/strideCount-1)/Self.block+1
        var marked = [Bool](repeating:false,count:blocks*across)
        // sceneLight sees a burr from 0.01 on, which is 2621 here.
        for i in 0..<count where packed[i].scar != .zero || packed[i].shade.y > 2500 {
            let row = i/strideCount, column = i%strideCount
            // A corner belongs to all that meet in it.
            for r in Set([max(0,row-1)/Self.block,min(blocks-1,row/Self.block)]) {
                for c in Set([max(0,column-1)/Self.width,min(across-1,column/Self.width)]) {marked[r*across+c] = true}
            }
        }
        self.marked = marked
        rim = RimStrip(bark:bark,top:top,count:count,into:v)
        guard let glow = device.makeBuffer(length:(count+4)*4) else {throw Renderer.Failure.noBuffer}
        glow.contents().bindMemory(to:UInt32.self,capacity:count+4).initialize(repeating:LightTracer.open,count:count+4)
        memset(glow.contents(),0,16)
        glow.label = "Light on the trunk"
        light = glow
        v.label = "Climbing oak"
        vertices = v
        buf.label = "Reusable oak strip"
        indices = buf
        let n = cols/Self.width
        centres = (0..<n).map {((Float($0)+0.5)/Float(n)-0.5)*2*Float.pi}
        bands = stride(from:0,to:top,by:Self.rows).map { base in
            let end = min(top,base+Self.rows)
            // An entire triangle lies outside the inscribed cylinder
            // through the two angular endpoints. Include all heights
            // between it and any position of the eye during the climb.
            let limit = Int(ceil((upperEye-foot)*TrunkGrid.perMetre))
            let stop = min(top,max(limit,end))
            let inner = radii.prefix((stop+1)*strideCount).min()!
            let core = inner*cos(.pi/Float(cols))-0.001
            let outer = radii[base*strideCount..<(end+1)*strideCount].max()!
            return Band(low:base,high:end,core:core,edge:acos(core/outer),outer:outer)
        }
    }

    var buffers: [MTLBuffer] { [vertices, indices, light] }

    /// The light on the trunk round one place, the mean of a patch as big as the animal.
    func about(_ angle: Float, _ height: Float) -> F4 {
        let cols = Grove.trunkColumns, words = light.contents().bindMemory(to:UInt32.self,capacity:light.length/4)
        let row = (height-base)*TrunkGrid.perMetre, column = (Climb.wrap(angle)/(2*Float.pi)+0.5)*Float(cols)
        var sum = F4.zero, all: Float = 0
        for j in Int(row)-7...Int(row)+8 where j >= 0 && j <= top {
            for k in stride(from:Int(column)-10,through:Int(column)+11,by:3) {
                // Less towards the edge, so that nothing jumps when a row comes in.
                let much = max(0,1-abs(Float(j)-row)/8)*max(0,1-abs(Float(k)-column)/11)
                let x = words[4+j*(cols+1)+(k+cols)%cols]
                sum += F4(Float(x & 255),Float(x>>8 & 255),Float(x>>16 & 255),Float(x>>24))*much
                all += much
            }
        }
        return all > 0 ? sum/(all*255) : F4(1,0,0,1)
    }

    #if CHECK_CULLING
    /// Every triangle of the grid, on the very vertices of play. What differs then was left out.
    func whole(_ e: some ForestDrawing, _ all: MTLBuffer, span: Range<Int>, place: Placement) {
        var packed = place
        packed.part.y |= 1
        packed.part.w = rim.corners
        e.mesh(vertices, offset: 0, place: packed, wind: nil)
        e.indexed(all, count: span.count, type: .uint32, offset: span.lowerBound*4, base: 0)
    }
    #endif

    /// `eye` is measured in the wood like the foot of the tree in `place`. What `volume` does not reach is
    /// left out. The coarser rows begin so many metres `sooner`. They are all far off, and `far` draws them last.
    /// What has neither burr nor scar goes to `clean`.
    func draw(_ e: some ForestDrawing, from bottom:Int, to top:Int, eye:F4, shadow:Bool, place:Placement, volume:ClipVolume?,
              hides:Bool = true, every:Bool = false, sooner:Float = 0, far:MTLRenderPipelineState? = nil,
              clean:MTLRenderPipelineState? = nil) {
        // Tells the vertex shaders of the wood that the vertices are packed.
        var packed = place
        packed.part.y |= 1
        packed.part.z = 4
        packed.part.w = shadow ? 0 : rim.corners
        e.mesh(vertices, offset: 0, place: packed, wind: light)
        let lowerEye = self.base + Float(bottom)/TrunkGrid.perMetre
        let eye = eye-F4(place.origin.x,place.origin.y,place.origin.z,0), foot = SIMD3(place.origin.x,place.origin.y,place.origin.z)
        let wide = 2*Float.pi/Float(centres.count)
        let theta = atan2(eye.x,eye.z)
        let radius = hypotf(eye.x,eye.z)
        // The same rows for all strips, or they would not meet.
        let level = (eye.y-base)*TrunkGrid.perMetre
        func reach(_ far: Float, _ side: Float) -> Int {
            max(0,Int(level+side*(max(0,far*far-radius*radius)).squareRoot()*TrunkGrid.perMetre)) & ~7
        }
        // One point of the sun's map is wider than a row, so there the coarser ones begin sooner.
        let half = shadow ? 1.2 : Self.half, quarter = shadow ? 4.5 : Self.quarter-sooner, eighth = Self.eighth-sooner
        let edges = [0,reach(eighth,-1),reach(quarter,-1),reach(half,-1),reach(half,1),reach(quarter,1),reach(eighth,1),Int.max]
        let zones = every ? [(step:1,low:0,high:Int.max)] : zip([8,4,2,1,2,4,8],zip(edges,edges.dropFirst())).map {(step:$0,low:$1.0,high:$1.1)}
        var later = [(count: Int, offset: Int, base: Int)](), smooth = later
        for band in bands {
            let first = max(band.low,bottom), end = min(top,band.high)
            if end<=first {continue}
            // Two tangents to the inner cylinder bound all visible
            // points. Beyond that angle the sightline crosses solid
            // trunk first. Keep one extra half-strip for the corners.
            let hide = hides && volume?.everywhere != true && !shadow && radius>band.core && eye.y<=upperEye && eye.y>=lowerEye
            let limit = hide ? acos(band.core/radius)+band.edge+Float.pi/Float(centres.count) : Float.pi
            // On a bent trunk each piece is asked for itself: is it on the far side, and so far round that no plate
            // on it looks over the edge? `deep` is what may stand out, and the more the trunk bends away between it
            // and the eye, the further round that shows.
            let bent = hide && place.grow.x > 0 ? volume?.trunk(place.grow.x) : nil
            var rings = [(middle: SIMD3<Float>, turn: simd_float3x3)](), hollow = [SIMD2<Float>]()
            if let bent {
                for row in sequence(first:first,next:{$0 < end ? min(end,$0+Self.step) : nil}) {
                    let y = foot.y+base+Float(row)/TrunkGrid.perMetre
                    rings.append(bent.stand(y))
                    hollow.append(bent.bending(y))
                }
            }
            let sight = SIMD3(eye.x,eye.y,eye.z)+foot, deep = band.outer-band.core+0.012
            func behind(_ row: Int, _ k: Int) -> Bool {
                let i = (row-first)/Self.step
                for j in i...min(i+1,rings.count-1) {
                    let ring = rings[j]
                    for side: Float in [-0.5,0.5] {
                        let out = Course.radial(centres[k]+side*wide), n = ring.turn*out, d = sight-ring.middle-n*band.core, far = simd_length(d)
                        let up = simd_dot(n,d)/far, aside = simd_dot(ring.turn*SIMD3(out.z,0,-out.x),d)/far
                        // The line of sight runs along the trunk for some metres, so its neighbours count as well.
                        let away = stride(from:max(0,j-4),through:min(hollow.count-1,j+4),by:2).reduce(Float(0)) {max($0,-simd_dot(hollow[$1],SIMD2(out.x,out.z)))}+0.004
                        guard up < 0, up*up > 2.6*deep*(away+aside*aside/band.core) else {return false}
                    }
                }
                return true
            }
            for k in centres.indices where !hide || bent != nil || abs(Climb.wrap(centres[k]-theta))<=limit {
                var from = first, to = end
                if let volume {
                    // The strip in the round, and the splinters of a broken rim.
                    let half = SIMD3(repeating:band.outer*sin(wide/2)+(band.outer-band.core)*0.5+band.outer*0.07+0.02)
                    let out = Course.radial(centres[k])*(band.outer+band.core)*0.5
                    func seen(_ row: Int) -> Bool {
                        let low = base+Float(row)/TrunkGrid.perMetre, high = base+Float(min(end,row+Self.step))/TrunkGrid.perMetre
                        if bent != nil && behind(row,k) {return false}
                        return volume.touches(foot+out+SIMD3(0,(low+high)/2,0),SIMD3(half.x,(high-low)/2+0.12,half.z),line:place.grow.x)
                    }
                    while from < to && !seen(from) {from = min(to,from+Self.step)}
                    while to > from {
                        let row = from+(to-from-1)/Self.step*Self.step
                        if seen(row) {break}
                        to = row
                    }
                    if to <= from {continue}
                }
                func send(_ low: Int, _ high: Int, _ step: Int) {
                    guard high > low else {return}
                    let part = (count:(high-low)/step*(Self.width/step)*6,offset:Self.starts[step]!*2,base:low*(Grove.trunkColumns+1)+k*Self.width)
                    if far != nil && step > 1 {later.append(part);return}
                    if clean != nil && step == 1 && !(low/Self.block...(high-1)/Self.block).contains(where:{marked[$0*centres.count+k]}) {smooth.append(part);return}
                    e.indexed(indices, count: part.count, type: .uint16, offset: part.offset, base: part.base)
                }
                for zone in zones where zone.low < to && zone.high > from {
                    var low = max(from,zone.low), high = min(to,zone.high)
                    if zone.step > 1 {
                        // It goes on for one row under the finer one, so that no light shows through the seam.
                        low = max(band.low,(low & ~(zone.step-1))-(low > from ? zone.step : 0))
                        high = min(to,high+(high < to ? zone.step : 0))
                    }
                    let whole = low+(high-low)/zone.step*zone.step
                    if clean != nil && zone.step == 1 {
                        // Runs of blocks that are alike.
                        var start = low, row = low
                        func plain(_ row: Int) -> Bool {!marked[row/Self.block*centres.count+k]}
                        while row < whole {
                            let next = min(whole,(row/Self.block+1)*Self.block)
                            if next >= whole || plain(next) != plain(row) {send(start,next,1);start = next}
                            row = next
                        }
                    } else {send(low,whole,zone.step)}
                    // What is left over at the rim is drawn as it is.
                    send(whole,high,1)
                }
            }
        }
        for (state,parts) in [(clean,smooth),(far,later)] {
            guard let state, !parts.isEmpty else {continue}
            e.pipeline(state)
            for part in parts {e.indexed(indices, count: part.count, type: .uint16, offset: part.offset, base: part.base)}
        }
    }
}

/// The index list of round wood with fewer sides and rings, for wood far off. The vertices stay the same.
/// Wherever a mesh is made of rings, as `Grove.tube` lays them, that shows in the order of its indices. All
/// other triangles are kept.
private struct CoarseWood {
    static let levels = 2
    /// Behind the indices of the mesh itself, and where in it each section has its own.
    private(set) var indices: [UInt32] = []
    private(set) var slices: [Range<Int>] = []
    private(set) var spans: [[Range<Int>]] = []
    private(set) var ends: [Int] = []

    /// Cuts `mesh` into sections of about `size` indices, never within a ring or across the end of a limb.
    init(_ mesh: OakMesh, size: Int, limbs: [Int]) {
        struct Tube {var from: Int, sides: Int, first: UInt32, rings: Int}
        var lists = [[UInt32]](repeating:[],count:Self.levels), cuts = [[Int]](repeating:[],count:Self.levels)
        mesh.indices.withUnsafeBufferPointer {all in
            /// The sides of a whole ring of quads that begins here, or nothing.
            func ring(_ i: Int, _ stop: Int) -> Int? {
                guard i+6 <= stop, all[i+2] > all[i]+3 else {return nil}
                let sides = Int(all[i+2]-all[i])-1
                guard sides <= 96, i+sides*6 <= stop else {return nil}
                for k in 0..<sides {
                    let q = i+k*6, m = all[i]+UInt32(k), b = m+UInt32(sides+1)
                    guard all[q] == m, all[q+1] == m+1, all[q+2] == b, all[q+3] == b, all[q+4] == m+1, all[q+5] == b+1 else {return nil}
                }
                return sides
            }
            func put(_ tube: Tube) {
                for level in 0..<Self.levels {
                    let some = min(tube.sides,max(level == 0 ? 4 : 3,(tube.sides+1)/(2<<level))), step = 1<<level
                    var low = 0
                    while low < tube.rings {
                        let high = min(tube.rings,low+step), row = UInt32(tube.sides+1)
                        for k in 0..<some {
                            let a = tube.first+UInt32(low)*row, b = tube.first+UInt32(high)*row
                            let x = UInt32((k*tube.sides+some/2)/some), y = UInt32(((k+1)*tube.sides+some/2)/some)
                            lists[level] += [a+x,a+y,b+x,b+x,a+y,b+y]
                        }
                        low = high
                    }
                }
            }
            var start = 0
            for (limb,end) in (limbs+[all.count]).enumerated() {
                while start < end {
                    let before = lists.map(\.count)
                    var i = start, tube: Tube?
                    while i < end && i-start < size {
                        if let sides = ring(i,end) {
                            if var on = tube, on.sides == sides, all[i] == on.first+UInt32(on.rings*(sides+1)) {
                                on.rings += 1
                                tube = on
                            } else {
                                if let done = tube {put(done)}
                                tube = Tube(from:i,sides:sides,first:all[i],rings:1)
                            }
                            i += sides*6
                        } else {
                            if let done = tube {put(done)}
                            tube = nil
                            for level in 0..<Self.levels {lists[level] += [all[i],all[i+1],all[i+2]]}
                            i += 3
                        }
                    }
                    if let done = tube {put(done)}
                    slices.append(start..<i)
                    ends.append(limb < limbs.count ? limb : -1)
                    for level in 0..<Self.levels {cuts[level].append(before[level])}
                    start = i
                }
            }
        }
        var base = mesh.indices.count
        for level in 0..<Self.levels {
            let edges = cuts[level]+[lists[level].count]
            spans.append(zip(edges,edges.dropFirst()).map {base+$0..<base+$1})
            indices += lists[level]
            base += lists[level].count
        }
    }
}

struct GpuMesh {
    private let sections: [SectionBounds]
    /// The same sections with half and a quarter of the sides, further down in `indices`. Empty without them.
    private let coarse: [[Range<Int>]]
    /// From here on, in metres, they are drawn. The outline moves by about a pixel at most.
    private static let half: Float = 5, quarter: Float = 11
    /// From here on no limb shows relief or grain, and the quicker pixels of far wood do. Its corners stay as they are.
    private static let plain: Float = 3.5
    let vertices: MTLBuffer
    let indices: MTLBuffer
    let count: Int
    fileprivate let movement: MTLBuffer?
    /// Where the traced light of the corners begins behind their wind, in words. 0 where there is none.
    fileprivate let lightStart: Int

    /// `limbs` holds the end of every solid limb in the index list, in order.
    init(_ device:MTLDevice,_ mesh:OakMesh,label:String,batchSize:Int = 0,
         wind:[OakBreeze.Weight] = [],limbs:[Int] = [],coarser:Bool = false) throws {
        if wind.isEmpty {
            movement = nil
            lightStart = 0
        } else {
            guard wind.count == mesh.vertices.count,
                  let data = device.makeBuffer(length:wind.count*(MemoryLayout<OakBreeze.Weight>.stride+4))
            else {throw Renderer.Failure.noBuffer}
            wind.withUnsafeBytes {data.contents().copyMemory(from:$0.baseAddress!,byteCount:$0.count)}
            lightStart = wind.count*4
            (data.contents()+lightStart*4).bindMemory(to:UInt32.self,capacity:wind.count).initialize(repeating:LightTracer.open,count:wind.count)
            data.label = label + " wind weights"
            movement = data
        }
        var order = mesh.indices
        if batchSize > 0 && coarser {
            let less = CoarseWood(mesh,size:batchSize*3,limbs:limbs)
            sections = zip(less.slices,less.ends).map {SectionBounds(mesh,$0,allowance:wind.isEmpty ? 0.02 : OakBreeze.extent,limb:$1)}
            coarse = less.spans
            order += less.indices
        } else if batchSize > 0 {
            coarse = []
            let strideCount = batchSize * 3
            // A section never spans two limbs, so that one can be left out.
            var list = [SectionBounds](), start = 0
            for (limb,end) in (limbs+[mesh.indices.count]).enumerated() {
                while start < end {
                    let stop = min(end,start+strideCount)
                    list.append(SectionBounds(mesh,start..<stop,allowance:wind.isEmpty ? 0.02 : OakBreeze.extent,
                                              limb:limb<limbs.count ? limb : -1))
                    start = stop
                }
            }
            sections = list
        } else {(sections,coarse) = ([],[])}
        guard let v = device.makeBuffer(bytes: mesh.vertices, length: mesh.vertices.count * MemoryLayout<OakVertex>.stride),
              let i = device.makeBuffer(bytes: order, length: order.count * MemoryLayout<UInt32>.stride) else {
            throw Renderer.Failure.noBuffer
        }
        v.label = label
        i.label = label + " indices"
        vertices = v
        indices = i
        count = mesh.indices.count
    }

    var buffers: [MTLBuffer] { [vertices, indices] + (movement.map { [$0] } ?? []) }

    func draw(_ e: some ForestDrawing, place: Placement, span: Range<Int>? = nil,
              volume: ClipVolume? = nil, without gone: [Int] = [], every: Bool = false, far: MTLRenderPipelineState? = nil) {
        var lit = place
        if lightStart > 0 {lit.part.z = UInt32(lightStart)}
        e.mesh(vertices, offset: 0, place: lit, wind: movement)
        let foot = SIMD3(place.origin.x,place.origin.y,place.origin.z)
        func send(_ slice: Range<Int>) {
            e.indexed(indices, count: slice.count, type: .uint32, offset: slice.lowerBound * 4, base: 0)
        }
        guard let volume, !sections.isEmpty else {send(span ?? 0..<count);return}
        // Keep submission order. Batch across short gaps so a tiny discarded
        // section cannot cost more in draw calls than it saves on screen.
        // Level by level, always in the same order: where two limbs meet at one depth the first drawn wins, and
        // that must not hang on what was left out.
        // The first two are both whole, near and further off.
        var runs = [(start: Int, end: Int)](repeating:(-1,0),count:2+coarse.count)
        var done = [[Range<Int>]](repeating:[],count:2+coarse.count)
        for (i,chunk) in sections.enumerated() where volume.touches(chunk,at:foot,line:place.grow.x) && !(chunk.limb>=0 && gone.contains(chunk.limb)) {
            var level = 0
            if !coarse.isEmpty && !every {
                let away = volume.distance(chunk.centre+foot,chunk.half,line:place.grow.x)
                level = away < Self.half ? (far == nil || away < Self.plain ? 0 : 1) : away < Self.quarter ? 2 : 3
            }
            let slice = level < 2 ? chunk.slice : coarse[level-2][i]
            if runs[level].start < 0 { runs[level].start = slice.lowerBound }
            // The coarse sections are short, so there a gap may be a limb that is not to be seen.
            else if slice.lowerBound-runs[level].end > (level < 2 ? 850 : 0) {
                done[level].append(runs[level].start..<runs[level].end)
                runs[level].start = slice.lowerBound
            }
            runs[level].end = slice.upperBound
        }
        for (level,run) in runs.enumerated() {
            // From the second on all is far off, so `far` may draw it.
            if level == 1, let far {e.pipeline(far)}
            done[level].forEach(send)
            if run.start >= 0 { send(run.start..<run.end) }
        }
    }
}

/// Every pipeline of the scene once more, for another number of samples. The parts go on naming the ones
/// they made, and the drawing looks up what stands for them.
struct PipelineTwins: @unchecked Sendable {
    let samples: Int
    fileprivate let list: [ObjectIdentifier:MTLRenderPipelineState]
    var all: [MTLRenderPipelineState] {Array(list.values)}
    subscript(_ state: MTLRenderPipelineState) -> MTLRenderPipelineState? {list[ObjectIdentifier(state)]}
}
/// Keeps how each pipeline was made. It is filled while the renderer comes up and only read after that.
final class PipelineBook: @unchecked Sendable {
    private var recipes: [(made: MTLRenderPipelineState, recipe: MTLRenderPipelineDescriptor)] = []
    func make(_ device: MTLDevice, _ recipe: MTLRenderPipelineDescriptor) throws -> MTLRenderPipelineState {
        let made = try device.makeRenderPipelineState(descriptor: recipe)
        // The sun's map has one sample whatever the picture has.
        if recipe.fragmentFunction != nil {recipes.append((made,recipe))}
        return made
    }
    private var clusters: [(made: MTLRenderPipelineState, recipe: MTLMeshRenderPipelineDescriptor)] = []
    func make(_ device: MTLDevice, _ recipe: MTLMeshRenderPipelineDescriptor) throws -> MTLRenderPipelineState {
        let made = try device.makeRenderPipelineState(descriptor: recipe, options: []).0
        clusters.append((made,recipe))
        return made
    }
    /// Takes a while, so ask for it away from the main thread.
    func twins(samples: Int) throws -> PipelineTwins {
        var list: [ObjectIdentifier:MTLRenderPipelineState] = [:]
        for (made,recipe) in clusters {
            let other = recipe.copy() as! MTLMeshRenderPipelineDescriptor
            other.rasterSampleCount = samples
            if samples == 1 {(other.isAlphaToCoverageEnabled,other.isAlphaToOneEnabled) = (false,false)}
            list[ObjectIdentifier(made)] = try made.device.makeRenderPipelineState(descriptor: other, options: []).0
        }
        for (made,recipe) in recipes {
            let other = recipe.copy() as! MTLRenderPipelineDescriptor
            other.rasterSampleCount = samples
            if samples == 1 {(other.isAlphaToCoverageEnabled,other.isAlphaToOneEnabled) = (false,false)}
            list[ObjectIdentifier(made)] = try made.device.makeRenderPipelineState(descriptor: other)
        }
        return PipelineTwins(samples:samples,list:list)
    }
}

/// What a part of the picture needs to set itself up.
struct SceneKit {
    let device: MTLDevice
    let library: MTLLibrary
    let bundle: Bundle
    let samples: Int
    let book: PipelineBook
    let tasks: ClusterTasks?
    /// Whether the alpha of these pixels says how much of them is covered. The others are solid.
    static func covers(_ pixel: String) -> Bool {
        !pixel.hasSuffix("olidPixel") && !["skyPixel","strandPixel","curlPixel","farBarkPixel","ringBarkPixel"].contains(pixel)
    }
    /// A pair of shader functions by name. `blended` is for things finer than a pixel, which cover
    /// only their share of it.
    func pipeline(_ vertex: String, _ pixel: String? = nil, blended: Bool = false) throws -> MTLRenderPipelineState {
        let desc = MTLRenderPipelineDescriptor()
        desc.label = pixel ?? vertex
        guard let v = library.makeFunction(name: vertex) else { throw Renderer.Failure.noShader }
        desc.vertexFunction = v
        if let name = pixel {
            guard let f = library.makeFunction(name: name) else { throw Renderer.Failure.noShader }
            desc.fragmentFunction = f
            desc.rasterSampleCount = samples
            desc.isAlphaToCoverageEnabled = samples > 1 && Self.covers(name)
            desc.isAlphaToOneEnabled = desc.isAlphaToCoverageEnabled
            desc.colorAttachments[0].pixelFormat = Lens.sceneFormat
            if blended {
                (desc.isAlphaToCoverageEnabled,desc.isAlphaToOneEnabled) = (false,false)
                let a = desc.colorAttachments[0]!
                a.isBlendingEnabled = true
                (a.sourceRGBBlendFactor,a.destinationRGBBlendFactor) = (.sourceAlpha,.oneMinusSourceAlpha)
                (a.sourceAlphaBlendFactor,a.destinationAlphaBlendFactor) = (.zero,.one)
            }
        }
        // Without a pixel function it is for the sun's map.
        desc.depthAttachmentPixelFormat = pixel == nil ? Renderer.shadowFormat : .depth32Float
        return try book.make(device, desc)
    }
    /// A KTX file from Tools/texture.sh, with all its levels and its own colour space.
    func texture(_ name: String) throws -> MTLTexture {
        try autoreleasepool {
            guard let url = bundle.url(forResource: name, withExtension: "ktx") else { throw Renderer.Failure.missingAsset(name) }
            let made = try MTKTextureLoader(device: device).newTexture(URL: url, options: [.textureUsage: MTLTextureUsage.shaderRead.rawValue])
            made.label = name
            return made
        }
    }
    func buffer<T: BitwiseCopyable>(_ list: [T], _ label: String) throws -> MTLBuffer {
        guard !list.isEmpty, let made = device.makeBuffer(bytes: list, length: list.count * MemoryLayout<T>.stride)
        else { throw Renderer.Failure.noBuffer }
        made.label = label
        return made
    }
}

/// A part of the picture with things of its own. Both command paths make them resident and bind
/// the textures at the slots given here, for the vertex and the pixel stage. Slots 0 to 9 belong
/// to the renderer, 10 to 12 to the leaves, 13 to 15 to the wood, 16 to 18 to the far wood and
/// 19 to 21 to the arms.
protocol ScenePart {
    var pipelines: [MTLRenderPipelineState] {get}
    var buffers: [MTLBuffer] {get}
    var textures: [Int:MTLTexture] {get}
}
extension ScenePart {
    var pipelines: [MTLRenderPipelineState] {[]}
    var buffers: [MTLBuffer] {[]}
    var textures: [Int:MTLTexture] {[:]}
}

/// Buffers that the graphics chip must have at hand.
enum Residency {
    /// Takes a while, so ask away from the main thread. They stay at hand until the answer is let go.
    static func ready(_ device: MTLDevice, _ list: [MTLBuffer]) -> AnyObject? {
        #if !targetEnvironment(simulator)
        if #available(iOS 18, macOS 15, tvOS 18, *), device.supportsFamily(.apple6),
           let set = try? device.makeResidencySet(descriptor:MTLResidencySetDescriptor()) {
            for buffer in list {set.addAllocation(buffer)}
            set.commit()
            set.requestResidency()
            return set
        }
        #endif
        return nil
    }
}

/// Everything the GPU needs of one tree. Built away from the main thread and never changed.
final class OakModel: @unchecked Sendable {
    let bark: Bark
    let radialSamples: MTLBuffer
    let wood: GpuMesh
    fileprivate let leaves: LeafMesh?, needles: NeedleMesh?
    let twigs: Twigs
    fileprivate let limbs: RimLimbs
    fileprivate let life: LifeMesh
    let robins: RobinPerches
    let bramble: Bramble
    let visitors: [Visitor.Place]
    fileprivate let strips: TrunkStrips
    fileprivate let trunkTop: Int
    private let mossBuffer: MTLBuffer
    private let bedStarts: [Int]
    /// Curls of paper on a birch, by height.
    let curls: MTLBuffer?
    let curlStarts: [Int]
    #if CHECK_CULLING
    fileprivate let trunk: GpuMesh
    #endif
    var course: Course {bark.course}
    /// Holds the buffers ready for the graphics chip for as long as the tree is kept. Asked for where the
    /// tree is built, because the first frame that draws it must not wait for a hundred megabytes.
    var residency: AnyObject?

    init(_ device: MTLDevice, bark: Bark) throws {
        self.bark = bark
        let grove = Grove(bark: bark)
        let samples = grove.trunk.vertices.map { hypotf($0.position.x,$0.position.z) }
        guard let radii = device.makeBuffer(bytes:samples,length:samples.count * MemoryLayout<Float>.stride) else {
            throw Renderer.Failure.noBuffer
        }
        radii.label = "Bark radii for claw placement"
        radialSamples = radii
        let bed = MossBeds(bark:bark,radii:samples)
        // A dry tree may have none at all, and a buffer cannot be empty.
        guard let fronds = device.makeBuffer(bytes:bed.shoots+[.init(root:.zero,picture:0,axis:.zero,across:.zero,shade:0)],length:(bed.shoots.count+1)*MemoryLayout<MossBeds.Shoot>.stride)
        else {throw Renderer.Failure.noBuffer}
        fronds.label = "Moss by height"
        mossBuffer = fronds
        bedStarts = bed.starts
        let paper = bark.course.birch ? BirchCurls(bark) : nil
        curls = paper.flatMap {device.makeBuffer(bytes:$0.list,length:$0.list.count*MemoryLayout<BirchCurl>.stride)}
        curls?.label = "Curls of birch bark"
        curlStarts = paper?.starts ?? []
        trunkTop = grove.trunkTop
        // The rim of a broken top is thinner and is left out. The flats of the coarsest rows lie a little further in.
        let rows = max(1,min(grove.trunkTop,Int((bark.course.length-0.6-bark.grid.base)*TrunkGrid.perMetre)))
        core = samples.prefix((rows+1)*(Grove.trunkColumns+1)).min()!*cos(8 * .pi/Float(Grove.trunkColumns))
        strips = try TrunkStrips(device,samples,vertices:grove.trunk.vertices,bark:bark,top:grove.trunkTop)
        #if CHECK_CULLING
        trunk = try GpuMesh(device, grove.trunk, label: "Reference oak")
        #endif
        wood = try GpuMesh(device, grove.wood, label: "Boughs", batchSize:384, wind:grove.woodWind,
                           limbs:grove.limbRanges.map(\.wood),coarser:true)
        limbs = RimLimbs(grove)
        leaves = grove.leaves.vertices.isEmpty ? nil : try LeafMesh(device, grove)
        needles = try NeedleMesh(device, grove)
        twigs = try Twigs(device, grove)
        if let tracer = LightTracer.shared(device), let sway = wood.movement {
            tracer.light(.init(trunk:strips.vertices,rows:grove.trunkTop,limbs:wood.vertices,order:wood.indices,
                               corners:grove.wood.vertices.count,triangles:grove.wood.indices.count/3,leaves:grove.leaves.vertices,sun:bark.sun,
                               low:bark.grid.base,high:bark.course.length),
                         trunk:(strips.light,4),limbs:(sway,wood.lightStart))
            // At the foot of a limb the two are one skin, and the light goes over it without a step.
            grove.weldLight(trunk:strips.light.contents().assumingMemoryBound(to:UInt32.self)+4,limbs:sway.contents().assumingMemoryBound(to:UInt32.self)+wood.lightStart)
        }
        life = try LifeMesh(device, grove)
        robins = try RobinPerches(device, grove)
        bramble = try Bramble(device, grove)
        visitors = Visitor.places(grove)
        residency = Residency.ready(device,buffers)
    }

    var buffers: [MTLBuffer] {
        let crown: [MTLBuffer] = (leaves?.buffers ?? [])+(needles?.buffers ?? [])+(curls.map {[$0]} ?? [])
        return strips.buffers+[mossBuffer,radialSamples]+wood.buffers+crown+life.buffers+robins.buffers+bramble.buffers+twigs.buffers
    }

    /// The trunk as something that hides, from the thinnest place of its wood. `below` the eye it is drawn for so many metres.
    func post(below: Float) -> TrunkPost {TrunkPost(core:core-0.006-(Rim.on ? Rim.room : 0),low:-below,top:bark.course.length-0.6)}
    private let core: Float

    fileprivate func moss(near height: Float, behind: Bool) -> (buffer: MTLBuffer, offset: Int, count: Int)? {
        let last = bedStarts.count-1
        let first = bedStarts[max(0,min(last,Int((height-(behind ? 0.8 : 0.16))*128)))]
        let end = bedStarts[max(0,min(last,Int((height+1.7)*128)))]
        return end > first ? (mossBuffer,first*MemoryLayout<MossBeds.Shoot>.stride,end-first) : nil
    }
}

final class Renderer {
    /// `busy` is no fault: the graphics chip has not yet finished the frames before this one.
    enum Failure: Error { case noDevice, noBuffer, noShader, missingAsset(String), encoding, busy }
    static let colourFormat: MTLPixelFormat = WideLight.on ? .rgba16Float : .bgra8Unorm_srgb
    /// 14 m of light way in steps of a quarter of a millimetre.
    static let shadowFormat: MTLPixelFormat = .depth16Unorm
    let device: MTLDevice
    let queue: MTLCommandQueue
    #if PROFILE_SCENE
    var stageCounters: MTLCounterSampleBuffer?
    /// Parts of the picture that Tests/CostChecks.swift leaves out, to see what each one costs.
    var without: Set<String> = []
    /// Counts the pass of the picture, or that of the sun's map.
    var count, shadowCount: SceneCount?
    var rayMarks: MTLCounterSampleBuffer? {
        get {contact?.marks}
        set {contact?.marks = newValue}
    }
    var raySkin: MTLBuffer? {contact?.skin}
    private func measure(_ descriptor: MTLRenderPassDescriptor, at base: Int) {
        guard let counters = stageCounters, let slot = descriptor.sampleBufferAttachments[0] else { return }
        slot.sampleBuffer = counters
        slot.startOfVertexSampleIndex = base
        slot.endOfVertexSampleIndex = base + 1
        slot.startOfFragmentSampleIndex = base + 2
        slot.endOfFragmentSampleIndex = base + 3
    }
    #endif
    private func draws(_ part: String) -> Bool {
        #if PROFILE_SCENE
        !without.contains(part)
        #else
        true
        #endif
    }
    /// The practice oak's bark. Other trees turn the same scans.
    let bark: Bark
    /// Trees ready to draw. The pose says which one the eye is on.
    private(set) var trees: [OakModel]
    /// What the pipelines were made for, and what the next picture is drawn with.
    let samples: Int
    private(set) var sampling: Int
    let book = PipelineBook()
    private let tasks: ClusterTasks?
    private var others: [Int:PipelineTwins] = [:]
    var twins: PipelineTwins? {sampling == samples ? nil : others[sampling]}
    /// Takes in pipelines made from `book`.
    func keep(_ twins: PipelineTwins) {others[twins.samples] = twins}
    /// False when there are no pipelines for so many samples yet.
    @discardableResult func sample(_ count: Int) -> Bool {
        guard count == samples || others[count] != nil else {return false}
        sampling = count
        return true
    }
    /// Frames under way may still use the layers of the other number, so both stay.
    private var layered: [Int:(colour: MTLTexture, depth: MTLTexture)] = [:]
    private let sky, main, whole, plants: MTLRenderPipelineState
    let shade: MTLRenderPipelineState
    let library: MTLLibrary
    let libraryName: String
    private let sprigs, cloudNoise: MTLTexture
    /// The shade of the crowns.
    private let veils: CrownVeils
    /// Solid things hide what is behind them. Soft ones lie over it and hide nothing.
    private let depthState, softState: MTLDepthStencilState
    static let shadowEdge: Float = 1536
    private var classicShadow: MTLTexture?
    private let chips: GpuMesh
    private let arms: ArmsModel
    private let bough: WoodModel
    private let foliage: FoliageModel
    private let farWood: FarWoodModel
    private let bodyShade: BodyShade
    /// Rays under the animal, where the chip has the hardware for them.
    private let contact: ContactTracer?
    /// Everything between the light of the wood and the screen.
    let lens: Lens?
    /// White maps for a chip that has not.
    private let blank: MTLTexture
    private let life: LifeModel
    let robin: RobinModel
    let bee: BeeModel
    private let kinds: KindModel
    private let birch: BirchModel
    private let rinds: RindModel
    /// Flames, their sparks and what they leave. See Fire.swift.
    private let fire: FireModel
    private let heavens: SkyModel
    private let snow: SnowModel
    private let rim: RimModel
    /// What stands behind the start screen. Without the camera there is none, and the wood is drawn as ever.
    private let stage: StageModel?
    /// Crowns whose twigs wait for the sky behind them.
    private var bareCrowns: [(twigs: Twigs, place: Placement, volume: ClipVolume?, gone: [Int])] = []
    private var partsOfScene: [any ScenePart] {[findLight,arms,bough,foliage,farWood,bodyShade,life,robin,bee,kinds,birch,rinds,visitor,heavens,snow,rim,fire]+(stage.map {[$0]} ?? [])}
    private let squirrel: SquirrelModel
    let visitor: VisitorModel
    /// Stands in for the camera of the start screen, so that tests can come close.
    var closeUp: MenuView?
    /// The height of the picture being drawn, in pixels: hairs are finer than one.
    var pixels = 2622
    private let finds: [GpuMesh]
    private let findLight: FindLight
    /// An acorn on a thread of gossamer.
    private let hung: GpuMesh
    private let showers: Showers
    private let textures: [Int:MTLTexture]

    private static func modernLibrary(device: MTLDevice, bundle: Bundle) -> MTLLibrary? {
        #if !targetEnvironment(simulator)
        if #available(iOS 27, macOS 27, tvOS 27, *), device.supportsFamily(.metal4),
           ProcessInfo.processInfo.environment["NUTTY_METAL"] != "legacy",
           let url = bundle.url(forResource: "Forest41", withExtension: "metallib") {
            return try? device.makeLibrary(URL: url)
        }
        #endif
        return nil
    }

    init(device: MTLDevice, bundle: Bundle = .main, colourSamples: Int? = nil, shaders:MTLLibrary? = nil,
         preferModernShaders: Bool = true, course: Course = .practice) throws {
        self.device = device
        guard let queue = device.makeCommandQueue() else { throw Failure.noDevice }
        self.queue = queue
        // A small repeatable noise tile drives three scales of cloud cover.
        // Only open sky uses it. No timer or texture uploads per frame.
        let tile = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.r8Unorm,width:128,height:128,mipmapped:false)
        tile.storageMode = .shared
        tile.usage = .shaderRead
        guard let cloud = device.makeTexture(descriptor:tile) else {throw Failure.noBuffer}
        var seed:UInt32 = 0x9a41be1
        let noise = (0..<16384).map { _ -> UInt8 in
            seed = seed &* 1664525 &+ 1013904223
            return UInt8(seed >> 24)
        }
        cloud.label = "High cloud"
        noise.withUnsafeBytes { cloud.replace(region:MTLRegionMake2D(0,0,128,128),mipmapLevel:0,withBytes:$0.baseAddress!,bytesPerRow:128) }
        cloudNoise = cloud
        // Four samples smooth leaves, twigs, claws and hair for about an eighth more time.
        #if targetEnvironment(simulator)
        let usual = 1
        #else
        let usual = 4
        #endif
        let requested = colourSamples ?? Int(ProcessInfo.processInfo.environment["NUTTY_SAMPLES"] ?? "") ?? usual
        let sampleCount = ([2,4].contains(requested) && device.supportsTextureSampleCount(requested)
                           && device.supportsFamily(.apple1)) ? requested : 1
        self.samples = sampleCount
        sampling = sampleCount
        // OS 27 devices get a separate MSL 4.1 library. Keep the deployment
        // target library for older systems, simulators and reference tests.
        let library: MTLLibrary
        if let shaders {
            library = shaders
            libraryName = "reference"
        } else if preferModernShaders, let modern = Self.modernLibrary(device: device, bundle: bundle) {
            library = modern
            libraryName = "Forest41"
        } else {
            library = try device.makeDefaultLibrary(bundle: bundle)
            libraryName = "default"
        }
        self.library = library
        LightTracer.prepare(library)
        tasks = ClusterTasks(device)
        let kit = SceneKit(device: device, library: library, bundle: bundle, samples: sampleCount, book: book, tasks: tasks)
        sky = try kit.pipeline("skyVertex", "skyPixel")
        main = try kit.pipeline("sceneVertex", "scenePixel")
        whole = try kit.pipeline("sceneVertex", "solidPixel")
        shade = try kit.pipeline("depthVertex")
        plants = try kit.pipeline("sprigVertex","sprigPixel")
        let ds = MTLDepthStencilDescriptor()
        ds.depthCompareFunction = .less
        ds.isDepthWriteEnabled = true
        guard let state = device.makeDepthStencilState(descriptor: ds) else { throw Failure.noBuffer }
        depthState = state
        ds.isDepthWriteEnabled = false
        guard let soft = device.makeDepthStencilState(descriptor: ds) else { throw Failure.noBuffer }
        softState = soft
        showers = try Showers(device,library,samples:sampleCount,book:book)
        // KTX files already contain all levels, the orientation and sRGB flag.
        textures = [0:try kit.texture("Bark"),1:try kit.texture("Grain"),2:try kit.texture("Detail"),
                    3:try kit.texture("Canopy"),5:try kit.texture("Coat")]
        sprigs = try kit.texture("Sprigs")
        veils = try CrownVeils(library,queue:queue)
        bark = Bark(bundle)
        guard bark.complete else { throw Failure.missingAsset("Height or Growth") }
        trees = [try OakModel(device,bark:Bark(bark,course:course))]
        hung = try GpuMesh(device,FindModels.hung(),label:"Acorn on a thread")
        finds = try Find.Kind.allCases.map {try GpuMesh(device,FindModels.mesh($0),label:"Find \($0)")}
        findLight = try FindLight(kit)
        chips = try GpuMesh(device,FindModels.chips(),label:"Torn wood")
        arms = try ArmsModel(kit)
        bough = try WoodModel(kit)
        foliage = try FoliageModel(kit)
        farWood = try FarWoodModel(kit)
        bodyShade = try BodyShade(kit)
        life = try LifeModel(kit)
        robin = try RobinModel(kit)
        bee = try BeeModel(kit)
        contact = ContactTracer(library)
        lens = try Lens(library)
        arms.ownShade = contact == nil
        let none = MTLTextureDescriptor()
        (none.textureType,none.arrayLength,none.pixelFormat) = (.type2DArray,3,.r8Unorm)
        guard let blank = device.makeTexture(descriptor:none) else {throw Failure.noBuffer}
        self.blank = blank
        kinds = try KindModel(kit)
        birch = try BirchModel(kit)
        heavens = try SkyModel(kit)
        snow = try SnowModel(kit)
        rim = try RimModel(kit)
        stage = lens == nil ? nil : try StageModel(kit)
        lens?.stage = stage
        rinds = try RindModel(kit)
        fire = try FireModel(kit)
        let coat = (skin:try kit.pipeline("squirrelVertex","squirrelSkin"),hair:try kit.pipeline("strandVertex","strandPixel"))
        squirrel = try SquirrelModel(device,bundle:bundle,pipelines:coat,clusters:kit.clusters("hair","strandObject","strandMesh","strandPixel"),tasks:tasks)
        visitor = try VisitorModel(kit,like:squirrel)
    }

    // MARK: Trees

    func model(_ course: Course) -> OakModel? {trees.first {$0.course == course}}
    /// Takes in a tree that was built elsewhere, and lets go of all but the ones named.
    /// They come back to the caller, who can throw them away where nobody waits for it.
    @discardableResult func keep(_ courses: [Course], adding model: OakModel? = nil) -> [OakModel] {
        if let model, !trees.contains(where:{$0 === model}) {trees.append(model)}
        let kept = trees.filter {courses.contains($0.course)}
        guard !kept.isEmpty else {return []}
        let gone = trees.filter {tree in !kept.contains {$0 === tree}}
        trees = kept
        return gone
    }
    /// The tree the eye is measured from, and any other with the place of its foot.
    private func standing(_ pose: ViewPose) -> (own: OakModel, other: (model: OakModel, place: Placement)?) {
        let own = model(pose.course) ?? trees[0]
        guard let next = pose.next, let there = model(next.course) else {return (own,nil)}
        let foot = Flight.offset(top:pose.course.length,angle:next.angle)
        if pose.crossing.map({$0.progress >= Flight.rebase}) == true {
            return (there,(own,.tree(pose.course,-foot,autumn:pose.autumn(pose.tree),dress:pose.dress(pose.tree))))
        }
        return (own,(there,.tree(next.course,foot,next.shown,autumn:pose.autumn(pose.tree+1),dress:pose.dress(pose.tree+1))))
    }

    /// One piece of the next tree: whose wood it borrows, where that stands, and what of it is drawn.
    private struct Part {
        let model: OakModel
        /// The kind of tree it is dressed as, which need not be that of the model.
        let kind: TreeKind
        let place: Placement
        let volume: ClipVolume?
        /// Heights in the wood.
        let low, high: Float
    }
    /// How far up the leaves of the lower trunk begin. As a leap ends one cannot see so far, so they are
    /// first met far off, like those of any other tree.
    private static let bare: Float = Crossing.landingHeight+42
    /// The next tree down to the floor beside the one that is climbed. Its own wood, made for the climb, begins
    /// far up. Below that it borrows the oak on which every run begins, which is always at hand, in its own
    /// colours. Until its own wood is ready that one also stands in for the rest.
    private func parts(_ pose: ViewPose, _ clip: ClipVolume?, _ frame: ForestFrame) -> [Part] {
        // On the start screen it is behind the blur. It is there before the camera has swung in, behind the trunk.
        guard pose.menu <= 0, let next = pose.next else {return []}
        let own = pose.course, foot = Flight.offset(top:own.length,angle:next.angle)
        let real = model(next.course), autumn = pose.autumn(pose.tree+1)
        guard let stand = model(Forest.opening(own.tempo)) ?? real, let upper = real ?? model(Forest.opening(own.tempo)) else {return []}
        let join = foot.y+upper.bark.grid.base+0.5, middle: Float = 90
        func part(_ model: OakModel, _ up: Float, _ low: Float, _ high: Float) -> Part {
            var volume = clip ?? {var all = ClipVolume(frame,shadow:false);all.everywhere = true;return all}()
            (volume.low,volume.high,volume.bare) = (low,high,max(low,Self.bare))
            if up != foot.y {
                let whole = max(low,Self.bare)+0.3..<max(high,Self.bare+0.4)-0.1
                volume.limbs = LimbSet(model.course.boughs.indices.filter {whole.contains(model.course.boughs[$0].height+up)})
            }
            var place = Placement.tree(next.course,SIMD3(foot.x,up,foot.z),autumn:autumn,dress:pose.dress(pose.tree+1))
            place.origin.w = 1
            // The paper of a pine begins far above its foot. What stands in for the trunk below that is all plates.
            if up != foot.y, next.course.kind == .pine {place.spin.w = 1e6}
            return Part(model:model,kind:next.course.kind,place:place,volume:volume,low:low,high:high)
        }
        var list = [part(upper,foot.y,-.infinity,.infinity)]
        // One piece rests on the floor and the other ends at its own wood. They meet half way.
        let down = -own.ground-stand.bark.grid.base, above = foot.y-3-stand.course.length
        list.append(part(stand,above,middle,join))
        list.append(part(stand,down,-.infinity,middle+0.5))
        return list
    }
    func flight(_ pose: ViewPose) -> Flight? {
        guard let air = pose.crossing else {return nil}
        func out(_ course: Course?, _ hold: Climb.Hold) -> Float {
            let bark = course.flatMap(model)?.bark ?? bark
            return bark.stance(hold.angle,hold.height)+ViewPose.eyeOffset
        }
        return Flight(air.leap,progress:air.progress,
                      out:(out(pose.course,air.leap.launch),out(pose.next?.course,air.leap.landing)),high:air.leap.bold.map {out(pose.next?.course,$0)},
                      slope:Flight.slope(model(pose.course)?.bark ?? bark,air.leap.launch),reduced:pose.reduced)
    }

    func parameters(_ pose: ViewPose, aspect: Float) -> ForestFrame {
        var pose = pose
        let flight = flight(pose), own = standing(pose).own, bark = own.bark
        if let flight, let leap = pose.crossing?.leap, flight.arrived {
            // The arms already reach for the holds of the landing.
            let holds = ViewPose(height:leap.goal.height,angle:leap.goal.angle,stride:0,time:pose.time)
            pose.height = holds.height
            pose.angle = holds.angle
            pose.stride = 0
            pose.turning = 0
            pose.leftHold = nil
            pose.rightHold = nil
            pose.boughs = pose.next?.course.boughs ?? []
            pose.steps = nil
        }
        let a = pose.angle
        let h = pose.height
        let radial = Course.radial(a), axis = SIMD3<Float>(0,1,0)
        // From behind, the bound belongs to the animal and not to the camera.
        let bob = pose.bob*(1-min(1,pose.chase))
        let shift = pose.reaction+SIMD4(0,0,bob.x,bob.y)
        let pitch = ViewPose.pitch + shift.w
        let forward = axis*cos(pitch) - radial*sin(pitch)
        let up = radial*cos(pitch) + axis*sin(pitch)
        // The view opens by two degrees up to full speed, and by three in a boost.
        var fov = ViewPose.projectionScale(aspect:aspect)*(1+0.04*min(1.6,pose.rush))
        let eyeRadius = bark.stance(a,h) + ViewPose.eyeOffset
        var eye = flight?.eye ?? radial * (eyeRadius+shift.z) + axis*(h+shift.y) + Course.tangent(a)*shift.x
        var look = flight?.forward ?? forward, right = flight?.right ?? Course.tangent(a), top = flight?.up ?? up
        let clear = flight.map {F4($0.seconds,$0.light,0,0)} ?? .zero
        if pose.chase > 0 {
            let view = ChaseView(pose,flight:flight,bark:bark,eye:eye,forward:look,up:top,right:right)
            (eye,look,top,right) = (view.eye,view.forward,view.up,view.right)
        }
        // The leap opens the view: the tree tops part and the floor lies far below.
        if let flight, !pose.reduced {fov *= 1+0.10*flight.swell}
        if pose.menu > 0 {
            let view = closeUp ?? MenuView(head:MenuView.head(pose,bark:bark),angle:a,aspect:aspect)
            (eye,look,top,right,fov) = view.towards((eye,look,top,right,fov),share:pose.menu,out:radial)
        }
        if pose.menu == 0, let view = closeUp {(eye,look,top,right,fov) = (view.eye,view.forward,view.up,view.right,view.fov)}
        var floor = ForestFrame.floor(max(0.05,eye.y+bark.course.ground))
        if let flight, let next = pose.next {
            // From one floor to the other, both far below.
            let foot = Flight.offset(top:pose.course.length,angle:next.angle).y
            let old = ForestFrame.floor(eye.y+(flight.arrived ? foot : 0)+pose.course.ground)
            let new = ForestFrame.floor(eye.y-(flight.arrived ? 0 : foot)+next.course.ground)
            // It changes while the eye still looks up over the edge. Once the floor is in view it stands still.
            let x = min(1,max(0,(pose.crossing?.progress ?? 1)/0.32))
            floor = old+(new-old)*(x*x*(3-2*x))
        }
        let grips = pose.grips(), waits = Squirrel.waitingHolds
        func paw(_ side: Float) -> F4 {
            var p = side<0 ? grips.0 : grips.1
            if pose.perch > 0.5 {
                let hold = side<0 ? waits.1 : waits.0
                p.angle = a-hold.x/Course.radius
                p.height = h+hold.y
                p.lift = 0
            }
            return F4(p.angle,p.height,bark.radius(p.angle,p.height),p.lift)
        }
        // In a narrow gap each arm can face a different root. Keep both
        // influences across the centre. Zero width disables that side.
        var left = F4.zero, rightRoot = F4.zero
        var leftGap:Float = 0.56, rightGap:Float = 0.56
        for limb in pose.boughs where abs(limb.height-h) < limb.radius + 0.28 {
            let offset = Climb.wrap(limb.angle-a)
            let gap = abs(offset)-limb.halfWidth
            if offset<0 {
                guard gap<leftGap else {continue}
                left = F4(a+offset,limb.height,limb.halfWidth,1/limb.radius)
                leftGap = gap
            } else if gap<rightGap {
                rightRoot = F4(a+offset,limb.height,limb.halfWidth,1/limb.radius)
                rightGap = gap
            }
        }
        let light = pose.light.way, across = simd_normalize(simd_cross(axis,light)), rise = simd_cross(light,across)
        // Move the shadow camera in whole light-plane pixels. This keeps
        // branch shadows on the same piece of bark between steps.
        let step = 2*ClipVolume.sunReach*ClipVolume.sunPull/(1+ClipVolume.sunPull) / (Self.shadowEdge*rise.y)
        var focus = axis * (round((h + 1.17)/step)*step)
        if let flight, let leap = pose.crossing?.leap {
            // In the air it goes with the eye, from its place on the old tree to that on the new one.
            let from = Course.radial(leap.launch.angle), to = Course.radial(flight.touch.angle)
            let out = bark.stance(flight.touch.angle,flight.touch.height)+ViewPose.eyeOffset
            focus = flight.eye+axis*1.17-simd_mix(from,to,SIMD3(repeating:flight.glide))*out
        }
        return ForestFrame(eyeTime:F4(eye,pose.time),rightX:F4(right,aspect*fov),
                           upY:F4(top,fov),look:F4(look,pose.menu),light:F4(light,0),
                           left:paw(-1),right:paw(1),focus:F4(focus,flight == nil && pose.menu == 0 ? pose.rush : 0),
                           feedback:F4(a,eyeRadius-ViewPose.eyeOffset,1/Course.radius,0),
                           // Above a broken rim the grid is folded away, and a paw finds no wood there.
                           grid:F4(Float(Grove.trunkColumns),Float(own.trunkTop),bark.grid.base,TrunkGrid.perMetre),rootLeft:left,rootRight:rightRoot,
                           sunX:F4(across,0),sunY:F4(rise,1/max(1e-4,1-light.y*light.y)),
                           breeze:OakBreeze.clock(pose.time*OakSun.wind)+pose.shiver,
                           skyShift:F4(FarView.aside(pose),flight?.reach ?? 0),
                           sun:pose.light.sun,skylight:pose.light.skylight,ground:pose.light.ground,
                           floor:floor,clear:clear)
    }

    #if CHECK_CULLING
    var checkAll = false
    /// Every row of a trunk however far off, as the full mesh has them.
    var everyRow = false
    private var marking = false
    func markCollars() {
        // Only used by the isolated visibility test after all colour frames.
        let wood = trees[0].wood
        let data = wood.vertices.contents().bindMemory(to:OakVertex.self,capacity:wood.vertices.length/MemoryLayout<OakVertex>.stride)
        for (index,collar) in Grove(bark:bark).collars.enumerated() {
            for j in collar.base..<(collar.base+(Grove.shoulderEnd+5)*(Grove.collarSides+1)) {
                data[j].normal.w = -Float(index+1)
            }
        }
        marking = true
    }
    #endif

    /// Resolve into the original full-resolution colour attachment.
    /// The per-sample colour and depth live only inside the render pass.
    /// Nothing with a single sample.
    func layers(for target: MTLTexture) throws -> (colour: MTLTexture, depth: MTLTexture)? {
        if sampling == 1 {return nil}
        if let there = layered[sampling], there.colour.width == target.width, there.colour.height == target.height {return there}
        func temporary(_ format: MTLPixelFormat) -> MTLTexture? {
            let desc = MTLTextureDescriptor()
            desc.textureType = .type2DMultisample
            desc.width = target.width
            desc.height = target.height
            desc.pixelFormat = format
            desc.sampleCount = sampling
            desc.usage = .renderTarget
            desc.storageMode = .memoryless
            return device.makeTexture(descriptor:desc)
        }
        guard let colour = temporary(Lens.sceneFormat), let depth = temporary(.depth32Float) else {throw Failure.noBuffer}
        layered[sampling] = (colour,depth)
        return (colour,depth)
    }
    private func antialiased(_ pass: MTLRenderPassDescriptor) throws -> MTLRenderPassDescriptor {
        guard let target = pass.colorAttachments[0].texture else {throw Failure.encoding}
        guard let layers = try layers(for:target) else {return pass}
        let ms = MTLRenderPassDescriptor()
        let attachment = ms.colorAttachments[0]!
        attachment.texture = layers.colour
        attachment.resolveTexture = target
        attachment.clearColor = pass.colorAttachments[0].clearColor
        attachment.loadAction = .clear
        attachment.storeAction = .multisampleResolve
        ms.depthAttachment.texture = layers.depth
        ms.depthAttachment.loadAction = .clear
        ms.depthAttachment.storeAction = .dontCare
        ms.depthAttachment.clearDepth = 1
        if pass.depthAttachment.storeAction == .store, let depth = pass.depthAttachment.texture {
            ms.depthAttachment.resolveTexture = depth
            ms.depthAttachment.depthResolveFilter = .min
            ms.depthAttachment.storeAction = .multisampleResolve
        }
        return ms
    }

    // A shadow map belongs to one command queue. Allocate the compatibility
    // queue's map only when that path is actually used.
    func makeShadow() throws -> MTLTexture {
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: Self.shadowFormat,
            width: Int(Self.shadowEdge), height: Int(Self.shadowEdge), mipmapped: false)
        d.usage = [.renderTarget, .shaderRead]
        d.storageMode = .private
        guard let shadow = device.makeTexture(descriptor: d) else { throw Failure.noBuffer }
        shadow.label = "Near sun"
        return shadow
    }

    /// Buffers that stay for as long as the renderer. Trees bring their own.
    var sceneBuffers: [MTLBuffer] {([chips,hung]+finds).flatMap(\.buffers)+squirrel.buffers+partsOfScene.flatMap(\.buffers)+(tasks.map {[$0.buffer]} ?? [])}
    var radialSamples: MTLBuffer {trees[0].radialSamples}
    /// The claws need the bark of the tree the eye is on.
    func radii(_ pose: ViewPose) -> MTLBuffer {standing(pose).own.radialSamples}
    var scenePipelines: [MTLRenderPipelineState] { [sky, main, whole, shade, plants, showers.rain, showers.fall, showers.air, showers.glow, showers.find, showers.puff, showers.glint] + squirrel.pipelines + partsOfScene.flatMap(\.pipelines) + (lens?.pipelines ?? []) }
    /// Room for the kinds of tree that are still to come. 26 to 30 are the birch, 31 and 32 the sky, 33 to 35 the snow, 36 and 37 the traced maps, 38 to 41 the barks, 42 the flames, 43 the moss mat, 44 the stage of the start screen, 45 the ice.
    /// GraphicsChecks asks whether everything fits in.
    static let textureSlots = 46
    func sceneTextures(shadowMap: MTLTexture) -> [(slot: Int, texture: MTLTexture)] {
        // Slot 4 is the table of the sky's colours.
        let own = textures.merging([6:shadowMap,7:sprigs,8:veils.map,9:cloudNoise]) {$1}
        return ([own,laps]+partsOfScene.map(\.textures)).flatMap {$0.compactMap {one in Self.place(one.key).map {(slot:$0,texture:one.value)}}}
    }
    /// A simulator knows only the slots 0 to 30. See HIGH in Common.h.
    private static func place(_ slot: Int) -> Int? {
        #if targetEnvironment(simulator)
        return slot < 22 ? slot : slot < 31 || slot > 39 ? nil : slot-9
        #else
        return slot
        #endif
    }
    /// The maps of the picture that was traced last. They change from one picture to the next.
    var laps: [Int:MTLTexture] {(contact?.textures ?? [36:blank,37:blank]).merging(fire.now) {$1}}
    /// How far from the eye the bark has relief, 1 as ever and 0 nowhere. A hot phone goes there by small steps.
    var relief: Float = 1
    /// How many rays go out for each picture, from 0 to ContactTracer.most.
    var rays: Int {
        get {contact?.step ?? ContactTracer.most}
        set {contact?.step = newValue}
    }
    var everyLap: [MTLTexture] {(contact?.all ?? [blank])+fire.all+(stage?.all ?? [])}

    /// The same for a queue of the other kind, which has to wait for `event` to reach the value given here. Where nothing
    /// is painted afresh, as while the squirrel hangs still, there is nothing to hand over and nothing to wait for.
    func trace(_ pose: ViewPose, frame: inout ForestFrame, signalling event: MTLSharedEvent) -> UInt64? {
        guard let command = queue.makeCommandBuffer() else {return nil}
        command.label = "Shade of the crown and under the animal"
        guard trace(pose,frame:&frame,into:command) else {return nil}
        traced += 1
        command.encodeSignalEvent(event,value:traced)
        Watch.ahead(command)
        command.commit()
        return traced
    }
    private var traced: UInt64 = 0

    /// Follows the light under the animal, ahead of the picture, and notes in `frame` where its maps lie. Says whether
    /// the command got anything to do.
    @discardableResult
    func trace(_ pose: ViewPose, frame: inout ForestFrame, into command: MTLCommandBuffer) -> Bool {
        var some = shadeCrown(pose,frame:&frame,into:command)
        if draws("fire"), fire.encode(command,pose:pose,frame:frame,flight:flight(pose),bark:standing(pose).own.bark,height:pixels) {some = true}
        if behindStage(pose,frame:frame,into:command) {some = true}
        guard let contact, draws("contact") else {return some}
        let shown = Self.shown(pose), own = standing(pose).own, flight = flight(pose)
        var skins = [ContactTracer.Skin](), laps = [ContactTracer.Lap]()
        let held = 1-max(0,min(1,frame.skyShift.w))
        if shown < 1, held > 0.01 {
            for (i,paw) in [frame.left,frame.right].enumerated() {
                laps.append(.init(layer:i,angle:paw.x,height:paw.y-0.036,across:0.046,along:0.082))
            }
            (frame.lapLeft,frame.lapRight) = (laps[0].place,laps[1].place)
            (frame.laid.x,frame.laid.y) = ((1-shown)*held,(1-shown)*held)
            skins += arms.skins(frame.near,coat:pose.coat,bark:own.bark)
        }
        if shown > 0 {
            let body = Squirrel.Body(pose,flight:flight,bark:own.bark)
            if body.air < 0.99 {
                // The lower the sun stands to the bark, the further off its shadow falls. The map goes with it.
                let light: SIMD3<Float> = pose.light.way, out: SIMD3<Float> = Course.radial(body.pose.angle)
                let open: Float = max(0.3,simd_dot(out,light)), across: Float = simd_dot(Course.tangent(body.pose.angle),light)
                let aside: Float = max(-0.065,min(0.065,-0.045*across/open))
                let down: Float = max(0,min(0.05,0.045*(light.y/open-0.5)))
                let lap = ContactTracer.Lap(layer:2,angle:body.pose.angle+aside/Course.radius,height:body.pose.height-0.070-down,across:0.172,along:0.236)
                laps.append(lap)
                frame.lapBody = lap.place
                frame.laid.z = shown*(1-body.air)
                skins.append(squirrel.skin(pose,flight:flight,bark:own.bark))
            }
        }
        return contact.encode(command,skins:skins,laps:laps,frame:frame.near,radii:own.radialSamples,crown:textures[3]!,dapple:veils.map) || some
    }

    /// The wood behind the start screen, small and out of focus. See Stage.swift.
    private func behindStage(_ pose: ViewPose, frame: ForestFrame, into command: MTLCommandBuffer) -> Bool {
        guard let stage, draws("far") else {return false}
        return stage.encode(command,pose,frame) { e in
            let both = Self.pair(frame)
            e.setVertexBytes(both,length:Self.frames,index:1)
            e.setFragmentBytes(both,length:Self.frames,index:1)
            e.setVertexBuffer(radii(pose),offset:0,index:3)
            // Nothing out there looks at the sun's map, which is not drawn yet.
            for (i,t) in sceneTextures(shadowMap:cloudNoise) where i != 6 && i != 44 {
                e.setFragmentTexture(t,index:i)
                e.setVertexTexture(t,index:i)
                if Clusters.on(device) {e.setMeshTexture(t,index:i)}
            }
            if Clusters.on(device) {
                e.setObjectBytes(both,length:Self.frames,index:1)
                e.setMeshBytes(both,length:Self.frames,index:1)
            }
            let drawing = MetalDrawing(encoder:e,twins:twins)
            drawing.depth(depthState)
            farWood.draw(drawing,pose:pose,frame:frame,post:.none) {
                drawing.pipeline(sky)
                drawing.draw(.triangle,count:3,instances:1)
            }
        }
    }

    /// Puts the trees and the eye where they are once the trunks have bent. `parameters` still has them straight.
    private func grow(_ frame: inout ForestFrame, _ pose: ViewPose) {
        let arrived = pose.crossing.map {$0.progress >= Flight.rebase} == true
        var own = pose.course, other: (TrunkLine?,SIMD3<Float>) = (nil,.zero), height = pose.height
        if let next = pose.next {
            let foot = Flight.offset(top:own.length,angle:next.angle)
            other = arrived ? (TrunkLine.of(own),-foot) : (TrunkLine.of(next.course),foot)
            if arrived {(own,height) = (next.course,pose.crossing!.leap.goal.height)}
        }
        frame.grow(own:TrunkLine.of(own),other:other,at:height,length:own.length,still:pose.reduced,flying:pose.crossing != nil || pose.menu > 0)
        frame.zenith.w = 1-relief
    }

    /// Draws the layers of the crown that have their turn, of the tree that is climbed and of the other one.
    private func shadeCrown(_ pose: ViewPose, frame: inout ForestFrame, into command: MTLCommandBuffer) -> Bool {
        let (own,other) = standing(pose), arrived = pose.crossing.map {$0.progress >= Flight.rebase} == true
        // The layers belong to straight trees, and so does the eye that asks for them.
        let straight = frame.near, gone = pose.broken.map(\.limb), eye = SIMD3(straight.eyeTime.x,straight.eyeTime.y,straight.eyeTime.z), view = frame
        // From the bark one looks up, so they lie about a place above the eye.
        let height = max(own.bark.grid.base+4,straight.eyeTime.y+2)
        func paint(_ e: CrownVeils.Drawing, _ model: OakModel, _ place: Placement, _ volume: ClipVolume, _ gone: [Int]) {
            var place = place
            place.grow = .zero
            e.pipeline(veils.wood)
            model.wood.draw(e,place:place,volume:volume,without:gone)
            if let leaves = model.leaves {foliage.veil(e,leaves,place:place,volume:volume,without:gone,eye:eye,with:veils.leaves)}
            if let needles = model.needles {kinds.needles.veil(e,needles,place:place,volume:volume,without:gone,with:veils.needles)}
        }
        var trees = [CrownVeils.Tree(number:pose.tree+(arrived ? 1 : 0),foot:.zero,began:own.bark.began,height:height) {e,volume in
            paint(e,own,Placement.tree(own.course,autumn:0,dress:pose.dress(pose.tree+(arrived ? 1 : 0))),volume,arrived ? [] : gone)
        }]
        if arrived, let other {
            let o = other.place.origin
            trees.append(.init(number:pose.tree,foot:SIMD3(o.x,o.y,o.z),began:other.model.bark.began,height:height) {e,volume in
                paint(e,other.model,other.place,volume,gone)
            })
        } else if let next = pose.next, pose.menu <= 0 {
            let foot = Flight.offset(top:own.course.length,angle:next.angle)
            // Its climb begins when the leap has landed.
            let began = own.bark.began+(own.course.length-Crossing.landingHeight)/3
            trees.append(.init(number:pose.tree+1,foot:foot,began:began,height:height) {[self] e,volume in
                for part in parts(pose,volume,view) {paint(e,part.model,part.place,part.volume ?? volume,[])}
            })
        }
        return veils.encode(command,trees:trees,leaping:pose.crossing != nil,metres:pose.climbed,frame:&frame)
    }
    /// What both command paths hand to the shaders: the wood, and behind it the same in the space of the squirrel.
    static let frames = 2*MemoryLayout<ForestFrame>.stride
    static func pair(_ frame: ForestFrame) -> [ForestFrame] {[frame,frame.near]}

    func uniforms(_ pose: ViewPose, aspect: Float) -> ForestFrame {
        var frame = parameters(pose,aspect:aspect)
        grow(&frame,pose)
        frame.weather = pose.sky
        if lens != nil {
            // The light itself comes right before the camera sees it.
            let light = pose.light.balanced(rain:frame.weather.x)
            (frame.sun,frame.skylight,frame.ground) = (light.sun,light.skylight,light.ground)
        }
        frame.dress(pose)
        frame.snow = snow.marks(pose)
        frame.fire = F4(pose.blaze.heat,pose.blaze.singe,pose.blaze.embers,pose.blaze.age)
        frame.air = pose.air
        // By day in the endless wood. The practice oak keeps its light.
        if pose.course.top == .broken, pose.menu <= 0 {
            PassingCloud.dim(&frame,by:PassingCloud.cover(time:pose.time,seed:pose.wood)*max(0,1-2*pose.light.skylight.w)*(1-pose.overcast))
        }
        if stage != nil {PassingCloud.dim(&frame,by:pose.cloudOnTheWay)}
        // Below zero the shaders hand on light, and the camera of Lens.h makes the picture of it. What it goes below
        // -1 is the haze that shows the rays of the sun.
        frame.laid.w = lens == nil ? 1 : -1-Lens.haze(pose,weather:frame.weather,air:frame.air,sun:frame.sun.w,night:frame.skylight.w)
        if draws("fire") {frame.flame = FireModel.light(pose,frame:frame,flight:flight(pose),bark:standing(pose).own.bark)}
        let flight = flight(pose), arrived = flight?.arrived == true, landing = pose.crossing?.leap.goal
        let place = arrived ? (landing?.angle ?? pose.angle,landing?.height ?? pose.height) : (pose.angle,pose.height)
        // In the air it stands in the open.
        let open = flight?.reach ?? 0
        frame.about = standing(pose).own.strips.about(place.0,place.1)*(1-open)+F4(1,0,0,1)*open
        // The shade of a limb that broke off is still on the trunk of its tree.
        frame.about.w = arrived || pose.broken.isEmpty ? 1 : 0
        // Without the wind's clock the drops and leaves would hang in the air.
        if pose.reduced {(frame.weather.x,frame.weather.w) = (0,0)}
        #if CHECK_CULLING
        frame.feedback.w = marking ? 1 : (sampling > 1 ? -Float(sampling) : 0)
        #else
        frame.feedback.w = sampling > 1 ? -Float(sampling) : 0
        #endif
        return frame
    }

    func drawWorld(_ encoder: some ForestDrawing, pose: ViewPose, frame: ForestFrame, near: Bool) {
        encoder.depth(depthState)
        let (own,other) = standing(pose)
        let wood = own.wood, strips = own.strips, rows = own.trunkTop
        let arrived = pose.crossing.map {$0.progress >= Flight.rebase} == true
        let ground = Placement.tree(own.course,autumn:pose.autumn(pose.tree+(arrived ? 1 : 0)),dress:pose.dress(pose.tree+(arrived ? 1 : 0))), gone = pose.broken.map(\.limb)
        // In the air the eye looks down as well, so nothing below it may be left out.
        // From behind, it looks up the trunk from further down.
        let floor = pose.crossing == nil ? pose.height - (pose.chase > 0 || pose.menu > 0 ? 0.7 : 0) : -10
        // The row that the forest floor hides. Nothing below it is drawn.
        let soil = frame.eyeTime.y-frame.floor.x
        // Where a trunk leans, its rows dip under the floor on one side.
        func rooted(_ foot: Float, _ base: Float) -> Int {max(0,Int(((soil-foot-base-(TrunkLine.on ? 0.12 : 0))*TrunkGrid.perMetre).rounded(.down)))}
        let bottom = max(near ? 0 : rooted(0,own.bark.grid.base),Int((floor - own.bark.grid.base - (near ? 2 : 0.2))*TrunkGrid.perMetre))
        let top = near && pose.crossing == nil ? min(rows,bottom+Int(7.4*TrunkGrid.perMetre)) : rows
        #if CHECK_CULLING
        if checkAll {
            // In the bark of its own kind, as in play.
            if !near {encoder.pipeline(kinds[own.course.kind]?.whole ?? whole)}
            if everyRow {
                let row = Grove.trunkColumns*6
                strips.whole(encoder,own.trunk.indices,span:bottom*row..<top*row,place:ground)
            } else {
                // The same rows and columns as in play, with nothing left out.
                strips.draw(encoder,from:bottom,to:top,eye:frame.eyeTime,shadow:near,place:ground,volume:nil,hides:false)
            }
            if !near {encoder.pipeline(main)}
        }
        let drawStrips = !checkAll
        // With everything drawn it still has to say where a bent tree stands.
        var view = ClipVolume(frame,shadow:near)
        view.everywhere = checkAll
        let clip: ClipVolume? = view
        let every = everyRow
        // Nothing is left out, but the limbs far off are as coarse as in play.
        var limbs = clip
        if checkAll && !everyRow {
            limbs = ClipVolume(frame,shadow:near)
            limbs!.everywhere = true
        }
        #else
        let every = false
        let drawStrips = true
        let clip: ClipVolume? = ClipVolume(frame,shadow:near), limbs = clip
        #endif
        // The outline of a trunk, behind its rough mesh, whose pixels it takes away. See Rim.swift.
        // Exactly nothing of rain, snow, frost and moon, so that nobody sees one pixel function follow the other.
        let day = KindModel.Day(frame), plain = day == .dry
        func rims(_ tree: OakModel, _ place: Placement, _ from: Int, _ to: Int, _ volume: ClipVolume?, without gone: [Int] = []) {
            guard !near, draws("rim") else {return}
            rim.draw(encoder,tree.strips.rim,vertices:tree.strips.vertices,light:tree.strips.light,kind:tree.course.kind,whole:place.origin.w >= 1 && frame.look.w <= 0,
                     from:from,to:to,place:place,frame:frame,volume:volume,dry:plain)
            if place.origin.w >= 1 && frame.look.w <= 0 {
                rim.draw(encoder,limbs:tree.limbs,vertices:tree.wood.vertices,wind:tree.wood.movement,light:tree.wood.lightStart,kind:tree.course.kind,place:place,volume:volume,without:gone,dry:plain)
            }
        }
        let post = near ? TrunkPost.none : post(pose)
        // The squirrel, its arms and what they touch are laid out on the straight trunk.
        let straight = frame.near
        // Wood that is there in full, with no blur of the lens over it, needs no holes.
        func wooden(_ shown: Float, _ kind: TreeKind, trunk: Bool = false) {
            if near {return}
            let all = shown >= 1 && frame.look.w <= 0
            encoder.pipeline((all && plain ? kinds.plain(kind,trunk:trunk,flat:relief <= 0) : all && trunk && draws("damp") ? kinds.trunk(kind,day) : nil) ?? (all ? kinds[kind]?.whole ?? whole : kinds[kind]?.open ?? main))
        }
        // And for a trunk without burrs or scars, as long as it has relief.
        func clean(_ shown: Float, _ kind: TreeKind) -> MTLRenderPipelineState? {
            !near && (plain || draws("damp")) && relief > 0 && shown >= 1 && frame.look.w <= 0 ? kinds.clean(kind,day) : nil
        }
        // The same for what is far off.
        func distant(_ shown: Float, _ kind: TreeKind, trunk: Bool = false) -> MTLRenderPipelineState? {
            !near && (plain || draws("damp")) && shown >= 1 && frame.look.w <= 0 ? kinds.far(kind,trunk:trunk,day) : nil
        }
        let shown = Self.shown(pose)
        func drawArms(_ e: some ForestDrawing) {
            guard shown < 1, draws("arms") else {return}
            arms.draw(e,pose:pose,frame:straight,bark:own.bark,height:pixels,shown:1-shown,colour:near ? nil : main,
                      solid:depthState,soft:softState)
        }
        let skins = [main,arms.pipelines[0],squirrel.pipelines[0]]
        func isSkin(_ state: MTLRenderPipelineState) -> Bool {skins.contains {$0 === state}}
        if !near {
            encoder.pipeline(main)
            drawArms(Sieve(encoder,open:true,wanted:isSkin))
            drawSquirrel(Sieve(encoder,open:false,wanted:isSkin),pose:pose,frame:straight,colour:main)
        }
        let here = other?.place.origin.w == 1 && pose.crossing.map({$0.progress >= Flight.rebase}) == true
        // Ivy goes before the bark that it hides, so that no pixel of bark is worked out under it.
        let sight = SIMD3(frame.eyeTime.x,frame.eyeTime.y,frame.eyeTime.z)
        if draws("life") {
            if near {life.shade(encoder,own.life,place:ground,volume:clip,without:here ? [] : gone,eye:sight,solid:shade)}
            else {life.draw(encoder,own.life,place:ground,volume:clip,without:here ? [] : gone,eye:sight,colour:main)}
        }
        wooden(1,own.course.kind,trunk:true)
        if drawStrips && draws("trunk") {
            strips.draw(encoder,from:bottom,to:top,eye:frame.eyeTime,shadow:near,place:ground,volume:clip,every:every,far:distant(1,own.course.kind,trunk:true),
                        clean:clean(1,own.course.kind))
        }
        if draws("trunk") {
            rims(own,ground,bottom,top,clip,without:here ? [] : gone)
            wooden(1,own.course.kind)
        }
        if draws("boughs") {
            wooden(1,own.course.kind)
            wood.draw(encoder,place:ground,volume:limbs,without:here ? [] : gone,every:every,far:distant(1,own.course.kind))
        }
        if !near {encoder.pipeline(main)}
        if !near && shown > 0 && contact == nil && draws("body shade") {
            encoder.depth(softState)
            bodyShade.draw(encoder,pose:pose,flight:flight(pose),bark:own.bark,shown:shown)
            encoder.depth(depthState)
            encoder.pipeline(main)
        }
        if near {drawArms(encoder)}
        else {
            drawArms(Sieve(encoder,open:false) {!isSkin($0)})
            encoder.pipeline(main)
        }
        if near {drawSquirrel(encoder,pose:pose,frame:straight,colour:nil)}
        if !draws("leaves") {} else {drawCrown(encoder,own,place:ground,volume:clip,without:here ? [] : gone,eye:sight,near:near,post:post)}
        if near && draws("moss") {
            birch.draw(encoder,own,near:here ? pose.crossing!.leap.goal.height : pose.height,place:ground,shade:true)
            if let (model,place) = other, pose.crossing != nil {
                birch.draw(encoder,model,near:here ? pose.course.length : pose.crossing!.leap.goal.height,place:place,shade:true)
            }
            encoder.pipeline(shade)
        }
        if !near && draws("life") {life.skins(encoder,own.life,place:ground,volume:clip,without:here ? [] : gone,colour:main)}
        if draws("robin") {
            let number = pose.tree+(arrived ? 1 : 0)
            var trees = [(own,number,SIMD3<Float>.zero)]
            if let other {trees.append((other.model,arrived ? pose.tree : pose.tree+1,SIMD3(other.place.origin.x,other.place.origin.y,other.place.origin.z)))}
            robin.draw(encoder,trees:trees.map {(perches:$0.0.robins,number:$0.1,foot:$0.2)},pose:pose,frame:frame,volume:clip,height:pixels,shadow:near,after:near ? shade : main)
            bee.draw(encoder,trees:trees.map {(bramble:$0.0.bramble,number:$0.1,foot:$0.2)},pose:pose,frame:frame,volume:clip,height:pixels,robin:robin,shadow:near,after:near ? shade : main)
        }
        if draws("visitor") {
            // Where the robin sits, nobody else comes.
            let number = pose.tree+(arrived ? 1 : 0), next = other?.model
            visitor.taken = {tree in
                guard let model = tree == number ? own : next else {return []}
                let here = tree == pose.tree
                let perch = Robin.resident(model.robins.list,tree:tree,wood:pose.wood) {
                    pose.climbed+($0.height-pose.height+(here ? 0 : pose.course.length))/3
                }
                return perch.map {[model.robins.list[$0].height]} ?? []
            }
            var trees = [(places:own.visitors,number:pose.tree+(arrived ? 1 : 0),foot:SIMD3<Float>.zero)]
            if let other, other.place.origin.w >= 1 {trees.append((other.model.visitors,arrived ? pose.tree : pose.tree+1,SIMD3(other.place.origin.x,other.place.origin.y,other.place.origin.z)))}
            visitor.draw(encoder,trees:trees,pose:pose,frame:frame,volume:clip,height:pixels,shadow:near,after:near ? shade : main,soft:softState,solid:depthState)
        }
        drawFinds(encoder,pose:pose,near:near)
        guard draws("next") else {return}
        if !arrived {
            var view: ClipVolume? = clip
            // From the bark it hides most of its neighbour. Over the edge the eye looks past it.
            if !near && pose.crossing == nil {view?.hiding = own.course.length}
            // Beside the climb no wood of it is nearer than five metres. On the way there the finer rows come back
            // evenly, so that nothing changes at the landing.
            let sooner = 3*(1-(pose.crossing?.progress ?? 0)/Flight.rebase)
            for part in parts(pose,view,frame) {
                let model = part.model, volume = part.volume
                var place = part.place
                place.part.z = UInt32(sooner*4/3*100)
                // Quick to tell for the whole piece: nothing of it reaches the view.
                if let volume {
                    let low = max(part.low,place.origin.y+model.bark.grid.base), high = min(part.high,place.origin.y+model.course.length+8)
                    guard high > low, volume.touches(SIMD3(place.origin.x,(low+high)/2,place.origin.z),SIMD3(8,(high-low)/2+2,8)) else {continue}
                }
                func row(_ height: Float) -> Int {
                    let row = ((height-place.origin.y-model.bark.grid.base)*TrunkGrid.perMetre).rounded(.down)
                    return Int(min(Float(model.trunkTop),max(0,row)))
                }
                if draws("life") {
                    if near {life.shade(encoder,model.life,place:place,volume:volume,without:[],eye:sight,solid:shade)}
                    else {life.draw(encoder,model.life,place:place,volume:volume,without:[],eye:sight,colour:main)}
                }
                wooden(1,part.kind,trunk:true)
                model.strips.draw(encoder,from:max(row(part.low),near ? 0 : rooted(place.origin.y,model.bark.grid.base)),to:row(part.high),
                                  eye:frame.eyeTime,shadow:near,place:place,volume:volume,sooner:sooner,far:distant(1,part.kind,trunk:true),
                                  clean:clean(1,part.kind))
                rims(model,place,max(row(part.low),near ? 0 : rooted(place.origin.y,model.bark.grid.base)),row(part.high),volume)
                wooden(1,part.kind)
                model.wood.draw(encoder,place:place,volume:volume,every:every,far:distant(1,part.kind))
                if !near {encoder.pipeline(main)}
                if draws("next leaves") {drawCrown(encoder,model,place:place,volume:volume,without:[],eye:sight,near:near,post:post)}
                if !near && draws("life") {life.skins(encoder,model.life,place:place,volume:volume,without:[],colour:main)}
            }
            return
        }
        guard let (model,place) = other else {return}
        if !near && draws("life") {life.draw(encoder,model.life,place:place,volume:clip,without:here ? gone : [],eye:sight,colour:main)}
        wooden(place.origin.w,model.course.kind,trunk:true)
        model.strips.draw(encoder,from:near ? 0 : rooted(place.origin.y,model.bark.grid.base),to:model.trunkTop,eye:frame.eyeTime,shadow:near,place:place,volume:clip,
                          far:distant(place.origin.w,model.course.kind,trunk:true),clean:clean(place.origin.w,model.course.kind))
        rims(model,place,near ? 0 : rooted(place.origin.y,model.bark.grid.base),model.trunkTop,clip,without:here ? gone : [])
        wooden(place.origin.w,model.course.kind)
        model.wood.draw(encoder,place:place,volume:clip,without:here ? gone : [],every:every,far:distant(place.origin.w,model.course.kind))
        if !near {encoder.pipeline(main)}
        guard draws("next leaves") else {return}
        drawCrown(encoder,model,place:place,volume:clip,without:here ? gone : [],eye:sight,near:near,post:post)
        if !near && draws("life") {life.skins(encoder,model.life,place:place,volume:clip,without:here ? gone : [],colour:main)}
    }

    /// The leaves of a tree, or its needles. `near` is for the sun's map.
    private func drawCrown(_ encoder: some ForestDrawing, _ tree: OakModel, place: Placement, volume: ClipVolume?, without gone: [Int],
                           eye: SIMD3<Float>, near: Bool, post: TrunkPost) {
        if !near {bareCrowns.append((tree.twigs,place,volume,gone))}
        if let leaves = tree.leaves {
            if near {foliage.shade(encoder,leaves,place:place,volume:volume,without:gone,eye:eye,solid:shade)}
            else {foliage.draw(encoder,leaves,place:place,volume:volume,without:gone,eye:eye,post:post,colour:main)}
        }
        if let needles = tree.needles {
            if near {kinds.needles.shade(encoder,needles,place:place,volume:volume,without:gone,eye:eye,then:shade)}
            else {kinds.needles.draw(encoder,needles,place:place,volume:volume,without:gone,eye:eye,post:post,then:main)}
        }
    }

    /// How much of the squirrel is drawn, from 0 in its own eyes to 1 from behind.
    private static func shown(_ pose: ViewPose) -> Float {
        pose.menu > 0 ? 1 : pose.chase > 0 ? ChaseView.shown(pose.chase) : 0
    }
    /// Its hair is finer than a pixel and lets through what lies behind, so that must be there first.
    private func drawSquirrel(_ encoder: some ForestDrawing, pose: ViewPose, frame: ForestFrame, colour: MTLRenderPipelineState?) {
        let shown = Self.shown(pose)
        guard shown > 0, draws("squirrel") else {return}
        squirrel.draw(encoder,pose:pose,flight:flight(pose),bark:standing(pose).own.bark,shown:shown,
                      eye:SIMD3(frame.eyeTime.x,frame.eyeTime.y,frame.eyeTime.z),fov:frame.upY.w,height:pixels,colour:colour)
    }

    /// The finds in sight, each on its place on the bark, on this tree and on the next.
    private func lying(_ pose: ViewPose) -> [FindLight.Lying] {
        guard pose.menu < 1, let own = model(pose.course) else {return []}
        let arrived = pose.crossing.map {$0.progress >= Flight.rebase} == true, scale = Float(pixels)/(2*ViewPose.projectionScale(aspect:0.46))
        var woods = [FindLight.Wood](), eye = pose.height
        if let next = pose.next, let there = model(next.course) {
            let foot = Flight.offset(top:pose.course.length,angle:next.angle)
            woods.append(.init(finds:next.course.finds+(pose.dare?.beyond ?? []),bark:there.bark,foot:arrived ? .zero : foot,line:arrived ? 1 : 2))
            if arrived {eye -= foot.y}
            woods.append(.init(finds:pose.finds,bark:own.bark,foot:arrived ? -foot : .zero,line:arrived ? 2 : 1))
        } else {woods.append(.init(finds:pose.finds,bark:own.bark,foot:.zero,line:1))}
        // From behind, the bark below the squirrel is in view too.
        var list = findLight.lying(woods,eye:eye,below:pose.crossing != nil ? 6 : pose.chase > 0 ? 0.8 : 0.25,scale:scale)
        for (kind,place) in string(pose) {
            list.append(.init(id:Int(place.spin.z),kind:kind,hangs:true,place:place,away:max(0,place.origin.y-eye)))
        }
        return list
    }

    /// Dust.h counts them.
    private static let puff = 16+22
    /// The dust and the crumbs of the last push off the old bark and of the first grip on the new.
    private func drawPuffs(_ encoder: some ForestDrawing, pose: ViewPose) {
        guard pose.crossing != nil || pose.cameFrom != nil && pose.height < 6, !pose.reduced, draws("showers") else {return}
        let bark = standing(pose).own.bark, flight = flight(pose)
        let leap = Squirrel.Leap(Squirrel.Body(pose,flight:flight,bark:bark))
        func puff(_ hold: Climb.Hold, _ age: Float, _ hard: Float, edge: Bool) {
            guard age > 0 && age < 1.15 else {return}
            let place = Course.radial(hold.angle)*(bark.radius(hold.angle,hold.height)+0.002)+SIMD3(0,hold.height,0)
            encoder.depth(softState)
            encoder.pipeline(showers.puff)
            encoder.mesh(finds[0].vertices,offset:0,place:Placement(origin:F4(place,1),spin:F4(hold.angle,age,Float(pose.tree%7)*3+(edge ? 1 : 0),hard),part:[6,edge ? 1 : 0,0,0]),wind:nil)
            encoder.draw(.triangleStrip,count:4,instances:Self.puff)
            encoder.depth(depthState)
        }
        if let rim = leap.rim, leap.time >= 0 {puff(.init(height:rim.height-0.05,angle:rim.angle),leap.time-0.012,0.8,edge:true)}
        if leap.clock > 0 {
            let bold = pose.crossing.map {$0.leap.goal != $0.leap.landing} ?? ((pose.touchdown?.speed ?? 0) > Ascent.landingSpeed)
            let place = pose.crossing?.leap.goal ?? pose.touchdown?.hold ?? .init(height:Crossing.landingHeight,angle:pose.cameFrom ?? pose.angle)
            if flight?.arrived ?? true {puff(.init(height:place.height+0.10,angle:place.angle),leap.clock-Squirrel.Leap.caught+0.01,bold ? 1.35 : 1,edge:false)}
        }
    }

    /// What is still there of the string that leads to a bolder landing: in the air, and on the bark of the next tree.
    private func string(_ pose: ViewPose) -> [(kind: Find.Kind, place: Placement)] {
        // Further below the edge they are smaller than a pixel or two.
        guard let dare = pose.dare, let next = pose.next, pose.height > pose.course.length-32, pose.menu <= 0,
              model(next.course) != nil else {return []}
        let foot = Flight.offset(top:pose.course.length,angle:next.angle), arrived = pose.crossing.map {$0.progress >= Flight.rebase} == true
        let own = arrived ? -foot : .zero
        var list: [(Find.Kind,Placement)] = []
        for (find,p) in zip(dare.flown,Flight.string(dare,top:pose.course.length,landing:.init(height:Crossing.landingHeight,angle:next.angle))) where !pose.strung.contains(find.id) {
            // They turn a little on their threads.
            let turn = 0.5*sin(pose.time*0.7+Float(find.id)*2.1)
            list.append((find.kind,Placement(origin:F4(p+own,1),spin:F4(find.angle+turn,find.kind == .acorn ? Dare.hanging : FindModels.size(find.kind),Float(find.id),0),part:[3,0,0,0])))
        }
        return list
    }
    private func drawFinds(_ encoder: some ForestDrawing, pose: ViewPose, near: Bool) {
        // The sun's map reaches no further than this.
        let list = draws("finds") ? lying(pose) : []
        if !near && pose.crossing == nil {
            let up = pose.cameFrom == nil ? 1 : max(0,min(1,(pose.height-Crossing.landingHeight)/2))
            findLight.lightBark(encoder,list,share:up*up*(3-2*up),then:main,soft:softState,solid:depthState)
        }
        for one in list where !near || one.away < ClipVolume.sunReach {
            (one.hangs ? hung : one.away > FindLight.plain ? findLight.far[one.kind.rawValue] : finds[one.kind.rawValue]).draw(encoder,place:one.place)
        }
        guard pose.crossing == nil, let own = model(pose.course) else {return}
        let bark = own.bark
        // A paw that lands hard now and then kicks a few crumbs of bark loose.
        if let steps = pose.steps, pose.bounding > 0.5, pose.slip == 0, !pose.reduced {
            for paw in [Climb.Paw.rightHand,.leftFoot] {
                let step = steps[paw], age = (pose.stride-step.landed)*pose.length/max(1,pose.speed)
                let luck = (step.beat*7+paw.rawValue*5+Int(own.course.seed%97))%5
                guard age >= 0 && age < 0.15 && luck < 2 else {continue}
                let place = Course.radial(step.hold.angle)*(bark.radius(step.hold.angle,step.hold.height)+0.002)+SIMD3(0,step.hold.height-0.01,0)
                let size = (0.10+0.03*Float(luck))*(1-age/0.15)
                chips.draw(encoder,place:Placement(origin:F4(place,1),spin:F4(step.hold.angle+0.7*Float(luck),size,0,age*2.2),part:[4,0,0,0],tone:own.course.tone,grow:Placement.on(1).grow))
            }
        }
        for hole in pose.broken where hole.age < 1.6 {
            let limb = pose.course.boughs[hole.limb]
            let place = Course.radial(limb.angle)*(Course.radius+0.05)+SIMD3(0,limb.height,0)
            chips.draw(encoder,place:Placement(origin:F4(place,1),spin:F4(limb.angle,1.4,0,hole.age),part:[4,1,0,0],tone:own.course.tone,grow:Placement.on(1).grow))
        }
    }

    /// How far the trunk of the tree that is climbed hides what lies behind it. Not while it is drawn with holes.
    private func post(_ pose: ViewPose) -> TrunkPost {
        guard pose.menu <= 0, closeUp == nil else {return .none}
        #if CHECK_CULLING
        if checkAll {return .none}
        #endif
        #if PROFILE_SCENE
        if !draws("trunk") {return .none}
        #endif
        return standing(pose).own.post(below:pose.crossing == nil ? (pose.chase > 0 ? 0.6 : 0.1) : 0)
    }

    func drawColour(_ encoder: some ForestDrawing, pose: ViewPose, frame: ForestFrame) {
        func heaven() {
            guard draws("sky") else {return}
            encoder.pipeline(sky)
            encoder.draw(.triangle, count: 3, instances: 1)
        }
        encoder.pipeline(main)
        bareCrowns = []
        slippery(true)
        drawWorld(encoder, pose: pose, frame: frame, near: false)
        slippery(false)
        func slippery(_ closed: Bool) {
            guard draws("snow") else {return}
            let (own,other) = standing(pose), view = ClipVolume(frame,shadow:false)
            snow.lay(encoder,own,foot:.zero,pose:pose,frame:frame,volume:view,soft:softState,solid:depthState,closed:closed)
            if let (model,place) = other {
                snow.lay(encoder,model,foot:SIMD3(place.origin.x,place.origin.y,place.origin.z),pose:pose,frame:frame,volume:view,soft:softState,solid:depthState,closed:closed)
            }
            if closed {encoder.pipeline(main)}
        }
        let arrived = pose.crossing.map {$0.progress >= Flight.rebase} == true
        if draws("fire") {fire.marks(encoder,pose:pose,soft:softState,solid:depthState)}
        if draws("moss"), let moss = standing(pose).own.moss(near:arrived ? pose.crossing!.leap.goal.height : pose.height,behind:pose.chase > 0) {
            encoder.pipeline(plants)
            encoder.mesh(moss.buffer, offset: moss.offset, place: .on(1), wind: nil)
            encoder.draw(.triangleStrip, count: 4, instances: moss.count)
        }
        if draws("moss") {
            let (own,other) = standing(pose)
            birch.draw(encoder,own,near:arrived ? pose.crossing!.leap.goal.height : pose.height,place:.on(1),shade:false)
            if let (model,place) = other, pose.crossing != nil {
                birch.draw(encoder,model,near:arrived ? pose.course.length : pose.crossing!.leap.goal.height,place:place,shade:false)
            }
        }
        // The sky comes after all that is solid, so that it is only worked out where it shows, and before
        // the soft things that lie over it.
        if let stage, StageModel.holds(pose) {stage.draw(encoder)}
        else if draws("far") {farWood.draw(encoder, pose: pose, frame: frame, post: post(pose), sky: heaven)} else {heaven()}
        if draws("twigs") {
            encoder.depth(softState)
            for crown in bareCrowns.reversed() {
                snow.crown(encoder,crown.twigs,place:crown.place,frame:frame,volume:crown.volume,without:crown.gone,post:post(pose))
            }
        }
        encoder.depth(depthState)
        drawSquirrel(Sieve(encoder,open:false) {[squirrel] in $0 !== squirrel.pipelines[0]}, pose: pose, frame: frame.near, colour: main)
        bee.wings(encoder)
        if draws("finds") {findLight.draw(encoder,lying(pose),pose:pose,air:showers.find,soft:softState,solid:depthState)}
        drawPuffs(encoder,pose:pose)
        if draws("fire") {fire.draw(encoder,pose:pose,flight:flight(pose),bark:standing(pose).own.bark,soft:softState,solid:depthState)}
        // Only when the sun stands in the picture or just outside it, and not on the start screen.
        let sunward = frame.sun.w > 0.1 && draws("glow") ? simd_dot(frame.look,frame.light)-frame.look.w*frame.light.w-pose.menu : 0
        if draws("showers") {showers.draw(encoder, sky: frame.weather, rush: frame.focus.w, sunward: sunward, haze: -1-frame.laid.w)}
        if draws("showers") {
            encoder.depth(softState)
            snow.fall(encoder,pose:pose,frame:frame)
        }
    }

    /// The camera needs the leaves' own shade for the rays in the air, and where the animal is.
    var shadeOfLeaves: MTLTexture {veils.map}
    var shadeOfWood: MTLTexture {textures[3]!}
    func look(_ pose: ViewPose, _ frame: ForestFrame, width: Int, height: Int) {
        guard let lens else {return}
        let body = Squirrel.Body(pose,flight:flight(pose),bark:standing(pose).own.bark), eye = SIMD3(frame.eyeTime.x,frame.eyeTime.y,frame.eyeTime.z)
        let chest = body.origin+body.back*0.03, paws = eye+SIMD3(frame.look.x,frame.look.y,frame.look.z)*0.2
        lens.see(pose,frame,chest:simd_mix(paws,chest,SIMD3(repeating:Self.shown(pose))),height:lens.tall(width,height),samples:sampling,
                 grown:lens.tall(width,height) != height)
    }

    /// Offscreen captures and the interactive view share the same two passes.
    func encode(_ pose: ViewPose, into pass: MTLRenderPassDescriptor, aspect: Float) throws -> MTLCommandBuffer {
        let pose = pose.staged
        guard let command = queue.makeCommandBuffer() else { throw Failure.encoding }
        command.label = "Climb"
        if let there = pass.colorAttachments[0].texture {pixels = lens?.tall(there.width,there.height) ?? there.height}
        let shadow = try classicShadow ?? makeShadow()
        if classicShadow == nil { classicShadow = shadow }
        var frame = uniforms(pose, aspect: aspect)
        trace(pose,frame:&frame,into:command)
        let marks = ClassicMarks.now(device)
        marks?.begin(command)
        let radii = radii(pose), both = Self.pair(frame)
        func bind(_ encoder: MTLRenderCommandEncoder) {
            encoder.setVertexBytes(both, length: Self.frames, index: 1)
            encoder.setVertexBuffer(radii, offset: 0, index: 3)
        }
        let depth = MTLRenderPassDescriptor()
        depth.depthAttachment.texture = shadow
        depth.depthAttachment.loadAction = .clear
        depth.depthAttachment.storeAction = .store
        depth.depthAttachment.clearDepth = 1
        #if PROFILE_SCENE
        measure(depth,at:0)
        shadowCount?.begin()
        if let shadowCount {depth.visibilityResultBuffer = shadowCount.seen}
        #endif
        marks?.measure(depth,"shadow",whole:true)
        guard let sun = command.makeRenderCommandEncoder(descriptor:depth) else { throw Failure.encoding }
        sun.label = "Contact and limb shadow"
        sun.setRenderPipelineState(shade)
        sun.setDepthBias(0.0001,slopeScale:1.2,clamp:0.002)
        bind(sun)
        var sunward = MetalDrawing(encoder: sun)
        #if PROFILE_SCENE
        sunward.count = shadowCount
        sunward.pipeline(shade)
        #endif
        if draws("shadow") {drawWorld(sunward, pose: pose, frame: frame, near: true)}
        sun.endEncoding()
        let output = pass.colorAttachments[0].texture
        let scenePass = try lens.map {lens in
            guard let output else {throw Failure.encoding}
            let there = try lens.prepare(output.width,output.height), into = MTLRenderPassDescriptor()
            into.colorAttachments[0].texture = there.scene
            into.colorAttachments[0].clearColor = pass.colorAttachments[0].clearColor
            into.colorAttachments[0].loadAction = .clear
            into.colorAttachments[0].storeAction = .store
            into.depthAttachment.texture = there.depth
            into.depthAttachment.loadAction = .clear
            into.depthAttachment.storeAction = .store
            into.depthAttachment.clearDepth = 1
            return into
        } ?? pass
        let colour = try antialiased(scenePass)
        #if PROFILE_SCENE
        measure(colour,at:4)
        count?.begin()
        if let count {colour.visibilityResultBuffer = count.seen}
        #endif
        marks?.measure(colour,"scene",whole:true)
        guard let render = command.makeRenderCommandEncoder(descriptor:colour) else { throw Failure.encoding }
        render.label = "Up the oak"
        render.setFragmentBytes(both,length:Self.frames,index:1)
        for (i, t) in sceneTextures(shadowMap: shadow) {
            render.setFragmentTexture(t, index: i)
            // The squirrel's fur is lit at its corners.
            render.setVertexTexture(t, index: i)
            if Clusters.on(device) {render.setMeshTexture(t, index: i)}
        }
        bind(render)
        if Clusters.on(device) {
            render.setObjectBytes(both,length:Self.frames,index:1)
            render.setMeshBytes(both,length:Self.frames,index:1)
        }
        var drawing = MetalDrawing(encoder: render, twins: twins)
        #if PROFILE_SCENE
        drawing.count = count
        #endif
        drawColour(drawing, pose: pose, frame: frame)
        if let state = lens?.resolve(samples:sampling) {
            render.setRenderPipelineState(state)
            render.dispatchThreadsPerTile(MTLSize(width:render.tileWidth,height:render.tileHeight,depth:1))
        }
        render.endEncoding()
        if let lens, let output {
            look(pose,frame,width:output.width,height:output.height)
            #if PROFILE_SCENE
            // The whole of the camera counts as one stage, from its kernels to its last pass.
            try lens.encode(command,output,shadow:shadow,dapple:veils.map,crown:shadeOfWood,forest:&frame) { [stageCounters] pass in
                guard let stageCounters, let slot = pass.sampleBufferAttachments[0] else {return}
                (slot.sampleBuffer,slot.startOfEncoderSampleIndex,slot.endOfEncoderSampleIndex) = (stageCounters,8,MTLCounterDontSample)
            } finish: { [stageCounters] pass in
                guard let stageCounters, let slot = pass.sampleBufferAttachments[0] else {return}
                slot.sampleBuffer = stageCounters
                (slot.startOfVertexSampleIndex,slot.endOfVertexSampleIndex) = (MTLCounterDontSample,MTLCounterDontSample)
                (slot.startOfFragmentSampleIndex,slot.endOfFragmentSampleIndex) = (MTLCounterDontSample,9)
            }
            #else
            try lens.encode(command,output,shadow:shadow,dapple:veils.map,crown:shadeOfWood,forest:&frame,
                            begin:{marks?.measure($0,"lens")},finish:{marks?.measure($0,"film")})
            #endif
        }
        return command
    }
}
