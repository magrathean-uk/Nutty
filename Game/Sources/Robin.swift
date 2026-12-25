import Foundation
import simd

/// A robin beside the way: where it sits, when it sings, what it does and how it leaves.
///
/// All of it is a picture. The climb never asks for it. What it does on its twig follows from the seed
/// and the clock alone; when it leaves follows from how near the squirrel has come.
enum Robin {
    typealias V = SIMD3<Float>
    typealias Body = RobinBody
    private static let up = V(0,1,0)

    static func draw(_ seed: UInt32, _ salt: Int) -> Float {
        var x = seed &+ UInt32(truncatingIfNeeded:salt) &* 0x9e3779b9
        x = (x ^ (x >> 16)) &* 0x85ebca6b
        x = (x ^ (x >> 13)) &* 0xc2b2ae35
        return Float((x ^ (x >> 16)) >> 8)/16777216
    }
    private static func ease(_ a: Float, _ b: Float, _ x: Float) -> Float {Body.ease(a,b,x)}

    // MARK: Where

    /// A thin dead twig on the flank of a side limb. A robin could sit on any of them.
    struct Perch: Sendable {
        let limb: Int
        /// From the bark of the limb to the tip, with the radius in w.
        let line: [SIMD4<Float>]
        /// Side twigs: the point of the line they grow from, and their own lines.
        let forks: [(from: Int, line: [SIMD4<Float>])]
        /// Where the feet are: the axis of the twig, the way along it and the way the breast looks.
        let place, across, ahead: V
        /// The share of the length at which it sits.
        let share: Float
        /// Below the limb, out of the rain.
        let sheltered: Bool
        /// How far round the trunk from where the squirrel is likely to come by, in radians.
        let aside: Float
        /// That place round the trunk, and from how many of five points on the way up it can be seen.
        let passing: Float, seen: Int
        let seed: UInt32
        var height: Float {place.y}
        var angle: Float {atan2(place.x,place.z)}
    }

    /// Every place on a tree that will do. Few of them are used.
    static func perches(_ grove: Grove) -> [Perch] {
        let course = grove.bark.course
        guard course.top == .broken else {return []}
        let first = course.limbs.count
        var found: [Perch] = []
        // Only limbs beside the way. The first of each row is the one to be read.
        for i in course.sideLimbs.indices where course.boughs[first+i].height > 14 && course.boughs[first+i].height < course.length-8 {
            let number = first+i, seed = course.seed &+ UInt32(number) &* 7919
            let stem = Life.stem(grove,number), row = course.limbs.min {abs($0.height-course.boughs[number].height) < abs($1.height-course.boughs[number].height)}!
            // On the flank towards the limb ahead, or one would hardly see it past the trunk.
            let limb = course.boughs[number], away: Float = Climb.wrap(limb.angle-row.angle) > 0 ? -1 : 1
            let sheltered = draw(seed,1) < 0.35
            let j = stem.at(0.98+0.22*draw(seed,2)), side = Course.tangent(limb.angle)*away
            let k = stem.side(j,towards:side+up*(sheltered ? -0.55 : 0.75)), foot = stem.skin(j,k), n = stem.normal(j,k)
            // Out from the bark, then level where the bird sits, and up again at the end.
            let far: Float = 0.25+0.4*draw(seed,3)
            var out = V(n.x,0,n.z)+side*0.5
            out += Course.radial(limb.angle)*far
            out = simd_normalize(out)
            let long: Float = 0.27+0.07*draw(seed,4), count = 24
            var line: [SIMD4<Float>] = [], at = foot-n*0.006
            for s in 0...count {
                let t = Float(s)/Float(count)
                var thick: Float = 0.0050*(1-t)+0.0012
                thick += 0.0035*exp(-t*22)+0.0004*sin(t*31+Float(seed%7))
                line.append(SIMD4(at,thick))
                let rise: Float = sheltered ? -0.75*exp(-t*7)+0.10+0.55*t*t : 0.95*exp(-t*5.5)+0.02+0.75*max(0,t-0.55)
                let level: Float = 0.55+0.45*min(1,t*4), leave: Float = 0.8*exp(-t*9)
                var way: V = out*level+up*rise
                way += n*leave
                // Crooked, with a knee at each old bud, but not where it is held.
                let calm = 1-ease(0.16,0.02,abs(t-0.60))
                let aside: Float = 0.22*sin(t*15+Float(seed%11))*calm, lift: Float = 0.16*sin(t*21+Float(seed%5))*calm
                way += simd_cross(out,up)*aside+up*lift
                at += simd_normalize(way)*(long/Float(count))
            }
            let seat = 14, p = V(line[seat].x,line[seat].y,line[seat].z), q = V(line[seat+1].x,line[seat+1].y,line[seat+1].z), o = V(line[seat-1].x,line[seat-1].y,line[seat-1].z)
            let across = simd_normalize(q-o), radial = simd_normalize(V(p.x,0,p.z))
            var ahead = simd_normalize(simd_cross(across,up))
            // The breast to the trunk, from where one sees it.
            if simd_dot(ahead,radial) > 0 {ahead = -ahead}
            // Out of the way of the climb, and in the open.
            guard hypotf(p.x,p.z) > Life.clearing+0.06, line.allSatisfy({hypotf($0.x,$0.z) > Life.clearing}) else {continue}
            let middle = p+up*0.05
            var near = 0
            for v in grove.leaves.vertices where simd_distance_squared(V(v.position.x,v.position.y,v.position.z),middle) < 0.010 {near += 1}
            guard near < 3 else {continue}
            var clear = true
            for (b,other) in course.boughs.enumerated() where b != number && abs(other.height-p.y) < 0.6 {
                if abs(Climb.wrap(other.angle-atan2(p.x,p.z))) < other.halfWidth+0.3 {clear = false}
            }
            // Where the squirrel is likely to pass: close by the limb ahead, on this side of it. Not over its head.
            let passing = row.angle-away*(row.halfWidth+Climb.Tuning.bodyHalfWidth+0.10), aside = abs(Climb.wrap(atan2(p.x,p.z)-passing))
            guard clear, aside > 0.40, aside < 1.30 else {continue}
            let seen = views(of:p+up*0.045,from:passing,grove)
            guard seen >= 2 else {continue}
            var forks: [(from: Int, line: [SIMD4<Float>])] = []
            for (k,from) in [6,18,21].enumerated() {
                let hand: Float = (k+Int(seed%2))%2 == 0 ? 1 : -1, one = line[from], size = one.w
                let climb: Float = 0.10+0.3*draw(seed,20+k)
                var here = V(one.x,one.y,one.z), way: V = across*0.75+simd_cross(across,up)*(hand*0.65)
                way = simd_normalize(way+up*climb)
                let reach: Float = (k == 0 ? 0.028 : 0.055)*(0.7+0.6*draw(seed,30+k))
                var list: [SIMD4<Float>] = []
                for s in 0...7 {
                    let t = Float(s)/7
                    list.append(SIMD4(here,size*0.62*(1-0.72*t)))
                    let bend: Float = 0.05+0.09*sin(t*9+Float(k))
                    way = simd_normalize(way+up*bend+across*0.03)
                    here += way*(reach/7)
                }
                forks.append((from,list))
            }
            found.append(Perch(limb:number,line:line,forks:forks,place:p,across:across,ahead:ahead,share:Float(seat)/Float(count),sheltered:sheltered,aside:aside,passing:passing,seen:seen,seed:seed))
        }
        return found.sorted {$0.height < $1.height}
    }

    /// From how many points of the way up a place can be seen, with neither trunk, limb nor leaves before it
    /// and within the picture. Both cameras go about there; the one from behind stands lower and further out.
    private static func views(of place: V, from angle: Float, _ grove: Grove) -> Int {
        let course = grove.bark.course, radial = Course.radial(angle), tangent = Course.tangent(angle)
        let eyes = [4.2,3.4,2.8,2.3,1.9].map {(ahead: Float) -> V in radial*0.66+V(0,place.y-ahead,0)}
        // Straight ahead is up the trunk and a little into it.
        let ahead = up*cos(ViewPose.pitch)-radial*sin(ViewPose.pitch)
        var open = eyes.map {eye -> Bool in
            let way = place-eye, depth = simd_dot(way,ahead)
            guard depth > 0, abs(simd_dot(way,tangent)) < 0.40*depth else {return false}
            for k in 1..<40 {
                let p = eye+way*(Float(k)/40)
                if hypotf(p.x,p.z) < Course.radius+0.04 {return false}
            }
            return true
        }
        func block(_ p: V, _ size: Float) {
            for i in eyes.indices where open[i] {
                let way = place-eyes[i], t = simd_dot(p-eyes[i],way)/simd_length_squared(way)
                if t > 0, t < 0.98, simd_distance_squared(eyes[i]+way*t,p) < size*size {open[i] = false}
            }
        }
        for (i,limb) in course.boughs.enumerated() where limb.height > place.y-5.5 && limb.height < place.y+0.6 {
            let stem = Life.stem(grove,i)
            for j in stem.middle.indices {block(stem.middle[j],simd_distance(stem.ring[j][0],stem.middle[j])+0.03)}
        }
        for v in grove.leaves.vertices where v.position.y > place.y-4.4 && v.position.y < place.y+0.2 {
            block(V(v.position.x,v.position.y,v.position.z),0.06)
        }
        return open.count {$0}
    }

    /// The one that a tree of this wood really has, or none. `climbed` is the third of the metres at which
    /// the squirrel gets there; the hour and the weather follow from it.
    static func resident(_ perches: [Perch], tree: Int, wood: UInt32, climbed: (Perch) -> Float) -> Int? {
        let own = wood &* 31 &+ UInt32(truncatingIfNeeded:tree) &* 2_654_435_761
        // The first minute is most of the first two trees. One of them has it at most.
        let early = draw(wood,501)
        if tree == 0 ? early > 0.45 : tree == 1 ? early <= 0.45 || early > 0.80 : draw(own,1) > 0.62 {return nil}
        let fit = perches.indices.filter {i in
            let p = perches[i]
            if tree == 0 && p.height < 60 {return false}
            let there = climbed(p), hour = Daylight(hour:Daylight.hour(metres:there))
            // It sings on into the dusk, but not at night.
            guard hour.skylight.w < 0.6 else {return false}
            return Weather.at(metres:there,seed:wood).rain < 0.15 || p.sheltered
        }
        // One of the best seen third of them.
        let best = fit.sorted {(-perches[$0].seen,perches[$0].aside,$0) < (-perches[$1].seen,perches[$1].aside,$1)}.prefix(max(1,(fit.count+2)/3))
        return best.isEmpty ? nil : best[min(best.count-1,Int(draw(own,2)*Float(best.count)))]
    }

    // MARK: Song

    /// The phrases that begin between two moments, in the seconds of the forest clock. One lasts two seconds or
    /// so. For the sound: a phrase that is under way when it takes fright breaks off within 60 ms.
    static func phrases(_ seed: UInt32, from: Float, to: Float) -> [(start: Float, length: Float)] {
        let cycle: Float = 7.2
        return (max(0,Int(from/cycle)-1)...max(0,Int(to/cycle)+1)).compactMap { k in
            // Now and then it leaves one out and only looks about.
            guard draw(seed,100+k*3) > 0.2 else {return nil}
            let start = (Float(k)+0.08+0.3*draw(seed,101+k*3))*cycle, length = 1.7+0.9*draw(seed,102+k*3)
            return start >= from && start < to ? (start,length) : nil
        }
    }
    /// How far the bill is open at a moment, 0...1, and how full the throat.
    static func voice(_ seed: UInt32, _ t: Float) -> (bill: Float, throat: Float) {
        guard let one = phrases(seed,from:t-3,to:t+0.001).last, t < one.start+one.length else {return (0,0)}
        let u = t-one.start, rate: Float = 11, k = Int(u*rate), f = u*rate-Float(k)
        // Quick notes of uneven weight, some of them drawn out.
        func note(_ k: Int) -> Float {0.25+0.75*draw(seed ^ UInt32(truncatingIfNeeded:Int(one.start*8)),200+k)}
        let open = (note(k)+(note(k+1)-note(k))*ease(0.6,1,f))*(0.62+0.38*sin(.pi*f))
        let edge = ease(0,0.08,u)*ease(one.length,one.length-0.12,u)
        return (open*edge,edge*(0.55+0.45*sin(u*31)))
    }

    // MARK: What it does

    /// One moment. `squirrel` is where the squirrel's head is; alarm and flight count seconds since they began.
    struct Moment {
        var time: Float
        var squirrel: V
        var alarm: Float?
        var flight: Float?
        var still = false
    }
    /// Lets the feet go this long after the fright. Before that it crouches.
    static let push: Float = 0.13
    /// From here on it is too small or too far off to be seen.
    static let gone: Float = 7

    struct Quill {
        /// Three points of the shaft with half the width, the kind and a number of its own, then the way
        /// its upper side looks at both ends, with the hand of its narrow vane and how dark its place is.
        var rows: (SIMD4<Float>,SIMD4<Float>,SIMD4<Float>,SIMD4<Float>,SIMD4<Float>)
    }
    struct Pose {
        var bones: [simd_float4x4] = []
        var quills: [Quill] = []
        /// How far the feathers stand off, 1 at rest, and how full the breast and the throat are, in metres.
        var puff: Float = 1, breath: Float = 0, throat: Float = 0
        /// How far the twig is out of its place where the bird sits, in the world.
        var twig = V.zero
        var middle = V.zero
        /// 0 with the wings shut, 1 with them spread.
        var spread: Float = 0
    }

    private static func rigid(_ q: simd_quatf, _ p: V) -> simd_float4x4 {
        var m = simd_float4x4(q)
        m.columns.3 = SIMD4(p,1)
        return m
    }
    private static func turn(_ yaw: Float, _ pitch: Float, _ roll: Float) -> simd_quatf {
        simd_quatf(angle:yaw,axis:V(0,1,0))*simd_quatf(angle:-pitch,axis:V(1,0,0))*simd_quatf(angle:roll,axis:V(0,0,1))
    }
    /// The head is still, then somewhere else within a twentieth of a second, and still again.
    private static func gaze(_ seed: UInt32, _ t: Float, _ calm: Float, towards way: V) -> simd_quatf {
        let cell: Float = 0.74
        func at(_ k: Int) -> Float {(Float(k)+0.75*draw(seed,1000+k*5))*cell}
        var k = Int(t/cell)
        if at(k) > t {k -= 1}
        func target(_ k: Int) -> simd_quatf {
            let kind = draw(seed,1001+k*5), a = draw(seed,1002+k*5), b = draw(seed,1003+k*5)
            if kind < 0.30 {return look(way,k%2 == 0 ? 1 : -1)}
            // Mostly small steps about a place that changes now and then.
            let home = (draw(seed,3000+k/4)-0.5)*1.9
            return turn(max(-1.25,min(1.25,home+(a-0.5)*0.9)),(b-0.42)*0.42,kind > 0.86 ? (a-0.5)*0.5 : (b-0.5)*0.14)
        }
        let s = ease(0,0.055,t-at(k))
        return simd_slerp(target(k-1),target(k),s)
    }
    /// One eye on a place: the bill points past it, for a bird sees best to the side.
    private static func look(_ way: V, _ eye: Float) -> simd_quatf {
        let yaw = atan2(way.x,way.z), level = hypotf(way.x,way.z), pitch = atan2(way.y,level)
        return turn(max(-1.5,min(1.5,yaw-eye*0.92)),pitch*0.25,-eye*pitch*0.26)
    }

    /// `perch` is where the feet are and which way it sits.
    static func pose(_ m: Moment, on perch: Perch, model: Shape) -> Pose {
        var out = Pose()
        let seed = perch.seed, t = m.time, flown = m.flight.map {$0-push} ?? -1
        // The perch as axes: x along the twig, z ahead.
        let level = simd_normalize(simd_cross(up,perch.ahead)), hand: Float = simd_dot(perch.across,level) > 0 ? 1 : -1
        let slope = asin(max(-0.5,min(0.5,perch.across.y*hand)))
        let seat = simd_float3x3(level,up,simd_normalize(simd_cross(level,up)))
        // Alarm: the song stops, it draws itself up thin and keeps an eye on what comes.
        let alarm = m.alarm.map {ease(0,0.16,$0)} ?? 0
        let away = seat.transpose*(m.squirrel-perch.place)

        // The nod of a robin, down on its legs and up, often twice, with a flick of tail and wings.
        func beats(_ salt: Int, _ cycle: Float, _ shape: (Float) -> Float) -> Float {
            let k = Int(t/cycle)
            var sum: Float = 0
            for j in max(0,k-1)...k {
                let start = (Float(j)+0.7*draw(seed,salt+j*3))*cycle
                sum += shape(t-start)*(0.6+0.4*draw(seed,salt+1+j*3))
                if draw(seed,salt+2+j*3) < 0.45 {sum += shape(t-start-0.34)*0.8}
            }
            return sum
        }
        func bump(_ rise: Float, _ fall: Float) -> (Float) -> Float {{u in u <= 0 ? 0 : u < rise ? ease(0,rise,u) : ease(rise+fall,rise,u)}}
        // An alarmed one nods more. That comes over the calm nods and does not cut them off.
        func nods(_ rise: Float, _ fall: Float) -> Float {
            if m.still {return 0}
            let calm = beats(4000,4.3,bump(rise,fall))
            return alarm > 0 ? max(calm,alarm*beats(6000,1.1,bump(rise,fall))) : calm
        }
        let quick: Float = nods(0.085,0.17)
        let flick: Float = nods(0.055,0.24)+(m.still ? 0 : beats(5000,5.7,bump(0.05,0.20)))
        let call = alarm > 0.2 || m.still ? (bill:Float(0),throat:Float(0)) : Self.voice(seed,t)
        let singing = min(1,call.throat*1.6)

        // Before it leaves it goes down on its legs and leans the way it will go.
        let crouch = m.flight.map {ease(0,0.075,$0)*(1-ease(0.085,push,$0))} ?? 0
        let launch = m.flight.map {ease(0.075,push+0.02,$0)} ?? 0
        var pitch: Float = -0.05*singing+0.38*quick-0.10*alarm
        pitch += 0.42*crouch+0.30*launch
        pitch += 0.02*sin(t*0.7+Float(seed%9))
        let dip: Float = 9.5*quick+10*crouch-3.5*alarm-9*launch
        let sway: Float = 1.0*sin(t*0.53+Float(seed%5))
        let stand = V(sway,43.5-dip,-1.5+7*launch+2*crouch)*0.001
        var place: V = seat*stand+perch.place
        let slow: Float = 0.16*sin(t*0.11+Float(seed%6))
        var frame = simd_quatf(seat)*simd_quatf(angle:slope*0.4,axis:V(0,0,1))
        frame = frame*simd_quatf(angle:slow,axis:V(0,1,0))
        frame = frame*simd_quatf(angle:pitch,axis:V(1,0,0))

        // The twig gives under it, and springs back when it is gone.
        var give: Float = -0.0045-0.0025*quick-0.004*crouch-0.009*launch
        if !m.still {give += 0.0006*sin(t*5.1)*OakBreeze.gust(time:t,at:perch.place)}
        place.y += give
        if flown > 0 {
            let swing: Float = 2 * .pi*6.3*flown
            give = -0.0135*exp(-4.2*flown)*cos(swing)
        }
        let sag = V(0,give,0)
        out.twig = sag

        var beat = WingBeat(up:0,fold:1,spread:0)
        if flown > 0 {
            let path = Self.path(flown,from:place,ahead:seat*V(0,0,1),perch:perch)
            place = path.place
            // Upright at first, then level and along the way it goes, leaning into the turn.
            let along = simd_normalize(path.speed+up*(1.6*exp(-flown*5)))
            let right = simd_normalize(simd_cross(up,along)), top = simd_cross(along,right)
            let tilt: Float = Body.lean-0.22*exp(-flown*3.5)
            var level = simd_quatf(simd_float3x3(right,top,along))*simd_quatf(angle:-path.bank,axis:V(0,0,1))
            level = level*simd_quatf(angle:tilt,axis:V(1,0,0))
            frame = simd_slerp(frame,level,ease(0,0.13,flown))
            beat = Self.wings(flown,seed)
        } else if launch > 0 || crouch > 0 {
            beat = WingBeat(up:0.95*launch,fold:1-0.9*launch,spread:launch)
        } else {
            // The tips of the wings give a start as it nods.
            beat.spread = 0.05*min(1,flick)*(0.5+0.5*draw(seed,Int(t/2)))
        }
        out.spread = beat.spread
        out.middle = place
        let body = rigid(frame,place)

        // The head keeps its place in the world while the body moves below it.
        var gaze = Self.gaze(seed,t,1-alarm,towards:away+V(0,-0.06,0))
        if alarm > 0 {
            // One eye, then the other.
            let turns = Int((m.alarm ?? 0)/0.42), eye: Float = (turns+Int(seed%2))%2 == 0 ? 1 : -1, u = (m.alarm ?? 0)-Float(turns)*0.42
            let sharp = simd_slerp(turns == 0 ? gaze : look(away,-eye),look(away,eye),ease(0,0.055,u))
            gaze = simd_slerp(gaze,sharp,alarm)
        }
        gaze = gaze*simd_quatf(angle:-0.16*singing,axis:V(1,0,0))
        let world = simd_quatf(seat)*gaze
        var nod = frame.inverse*world
        // In the air it looks where it goes.
        if m.flight != nil {
            let ahead: Float = flown > 0 ? -pitch+(0.12-Body.lean+pitch)*ease(0,0.13,flown) : -pitch
            nod = simd_slerp(nod,simd_quatf(angle:ahead,axis:V(1,0,0)),max(crouch,launch))
        }
        // It cannot turn further than its neck.
        if nod.real < 0 {nod = simd_quatf(vector:-nod.vector)}
        let most: Float = 1.95
        if nod.angle > most {nod = simd_quatf(angle:most,axis:nod.axis)}
        var held = frame.inverse.act(V(0,1,0))*(dip*0.70)
        held.y += 1.6*singing+3.0*alarm
        held *= 1-ease(0,0.13,flown)
        func neck(_ share: Float) -> simd_float4x4 {
            let q = simd_slerp(simd_quatf(ix:0,iy:0,iz:0,r:1),nod,share), pivot = Body.neck
            return rigid(q,(pivot-q.act(pivot)+held*share)*0.001)
        }
        let head = body*neck(1)
        let gape = simd_quatf(angle:0.40*call.bill,axis:V(1,0,0))
        let jaw = head*rigid(gape,(Body.hinge-gape.act(Body.hinge))*0.001)
        out.bones = [body,body*neck(1/3),body*neck(2/3),head,jaw]
        out.puff = 1.0+0.12*sin(t*0.17+2)
        out.puff -= 0.42*alarm+0.45*launch
        out.breath = m.still ? 0 : 0.00045*(sin(t*10.7)*(1-alarm)+1.5*sin(t*19)*alarm)
        out.throat = 0.0013*call.throat

        legs(&out,body:body,perch:perch,seat:seat,sag:sag,launch:launch,flown:flown)
        quills(&out,body:body,beat:beat,flick:min(1.3,flick),launch:launch,flown:flown,singing:singing,t:t,model:model)
        return out
    }

    private static func legs(_ out: inout Pose, body: simd_float4x4, perch: Perch, seat: simd_float3x3, sag: V, launch: Float, flown: Float) {
        let level = seat*V(1,0,0), hand: Float = simd_dot(perch.across,level) > 0 ? 1 : -1
        let x = perch.across*hand, y = simd_normalize(simd_cross(perch.ahead,x)), z = simd_cross(x,y)
        for side: Float in [-1,1] {
            func whole(_ p: V) -> V {let q = body*SIMD4(p*0.001,1);return V(q.x,q.y,q.z)}
            func way(_ d: V) -> V {let q = body*SIMD4(d,0);return V(q.x,q.y,q.z)}
            let hip = whole(V(Body.hip.x*side,Body.hip.y,Body.hip.z))
            // On the twig, each foot half a finger from the middle.
            let grip = perch.place+sag+x*(side*0.0078)+z*(side*0.0008)
            var foot = simd_float3x3(x,y,z), ankle = grip+y*0.0060-z*0.0010
            let tuck = flown > 0 ? ease(0,0.20,flown) : 0
            if tuck > 0 {
                // They trail for a moment, then are drawn up into the feathers of the belly.
                let tucked = simd_mix(whole(V(7*side,-24,-16)),whole(V(6.5*side,-19,-7)),V(repeating:ease(0.08,0.35,flown)))
                ankle = simd_mix(whole(V(7.5*side,-44,-8)),tucked,V(repeating:tuck))
                let q = simd_slerp(simd_quatf(foot),simd_quatf(simd_float3x3(way(V(1,0,0)),way(Body.along),-way(Body.back))),tuck)
                foot = simd_float3x3(q)
            }
            // Drawn up, the knee goes inwards, or it would show through the flank.
            let outward: Float = side*(0.25-0.60*tuck)
            let knee = Squirrel.joint(hip,ankle,0.016,Body.shank*0.001,towards:way(V(outward,-0.2,0)-Body.along))
            func bone(_ a: V, _ b: V) -> simd_float4x4 {
                let d = simd_normalize(b-a)
                var f = way(V(0,0,1))
                f = simd_normalize(f-d*simd_dot(f,d))
                return simd_float4x4(SIMD4(simd_cross(d,f),0),SIMD4(d,0),SIMD4(f,0),SIMD4(a,1))
            }
            out.bones += [bone(hip,knee),bone(knee,ankle)]
            let c = ankle-foot*V(0,0.0060,-0.0010)
            out.bones.append(simd_float4x4(SIMD4(foot.columns.0,0),SIMD4(foot.columns.1,0),SIMD4(foot.columns.2,0),SIMD4(c,1)))
        }
    }

    // MARK: Flight

    struct WingBeat {
        /// Radians above level, how far the wrist is bent, 0...1, and how far the wing is open at all.
        var up, fold, spread: Float
        var twist: Float = 0
    }
    /// Three strong beats, then short bursts with the wings shut between them, as small birds fly.
    private static func wings(_ t: Float, _ seed: UInt32) -> WingBeat {
        let rate: Float = 15.5, burst = t < 0.46 ? 0 : (t-0.46)/0.40, u = burst-burst.rounded(.down)
        // The first burst is a long one.
        let shut = t < 0.46 ? 0 : ease(0.50,0.62,u)*(1-ease(0.90,1,u))
        let phase = t*rate, f = phase-phase.rounded(.down)
        // The way down takes a little longer than the way up, and only on the way up is the wrist bent.
        let down: Float = 0.56, high: Float = 1.15, low: Float = -0.62
        var beat = WingBeat(up:0,fold:0,spread:1)
        if f < down {
            let s = ease(0,down,f)
            beat.up = high+(low-high)*s
            beat.twist = 0.42*sin(.pi*f/down)
        } else {
            let s = (f-down)/(1-down)
            beat.up = low+(high-low)*ease(0,1,s)
            beat.fold = 0.85*sin(.pi*s)
            beat.twist = -0.55*sin(.pi*s)
        }
        beat.spread = 1-shut
        beat.up *= 1-shut
        beat.fold = max(beat.fold,shut)
        return beat
    }

    /// Off the twig, out from the trunk and round to its far side, then on through the wood.
    static func path(_ t: Float, from start: V, ahead: V, perch: Perch) -> (place: V, speed: V, bank: Float) {
        let radial = simd_normalize(V(perch.place.x,0,perch.place.z))
        // Round the trunk on the side of the limb where it sits.
        let hand: Float = simd_dot(perch.across,Course.tangent(perch.angle)) > 0 ? 1 : -1
        let round = Course.tangent(perch.angle)*hand
        func way(_ t: Float) -> V {
            let leave = ease(0,0.32,t), cover = ease(0.45,2.4,t)
            let off: V = ahead*0.45+round*0.9+up*0.75, past: V = round+radial*0.55+up*0.10, behind: V = round*0.45-radial*0.85-up*0.10
            var d = simd_mix(off,past,V(repeating:leave))
            d = simd_mix(d,behind,V(repeating:cover))
            // It sinks while the wings are shut.
            let wave: Float = 0.10*sin(max(0,t-0.4)*2 * .pi/0.40)*leave
            d += up*wave
            return simd_normalize(d)
        }
        func fast(_ t: Float) -> Float {1.9+5.4*(1-exp(-t*2.6))}
        let step: Float = 1/120, count = Int(t/step)
        var p = start
        for i in 0..<count {p += way((Float(i)+0.5)*step)*fast((Float(i)+0.5)*step)*step}
        let rest = t-Float(count)*step
        p += way(t)*fast(t)*rest
        let a = way(t), b = way(t+0.05), curve = simd_dot(simd_cross(a,b),up)/0.05
        return (p,a*fast(t),max(-0.9,min(0.9,curve*0.45)))
    }

    // MARK: Wing and tail

    /// Where every long feather lies on the resting bird. Worked out once.
    struct Shape {
        struct Folded {
            var a, b, c: V
            var n0, n1: V
        }
        enum Kind: Float {case hand = 0, arm = 1, inner = 2, cover = 3, small = 4, tail = 5, lining = 6}
        struct Feather {
            var kind: Kind, index: Int, count: Int
            var half, own, outer: Float
            var rest: Folded
        }
        /// The right wing. The left one mirrors it.
        var wing: [Feather] = []

        init() {
            func add(_ kind: Kind, _ i: Int, _ n: Int, half: Float, from: (Float,Float), to: (Float,Float), lift: Float, bow: Float = 0) {
                // No two lie quite alike.
                let stray: Float = kind.rawValue < 2.5 ? 0.3 : 1, u: Float = (Robin.draw(912,wing.count)-0.5)*3.4*stray, w: Float = (Robin.draw(913,wing.count)-0.5)*4.5*stray
                let to = (to.0+u,to.1+w), lift = lift*0.75
                let (a,n0) = Body.seat(from.0,from.1,lift), (c,n1) = Body.seat(to.0,to.1,lift+0.3)
                let (m,_) = Body.seat((from.0+to.0)/2,(from.1+to.1)/2+bow,lift+0.35)
                let own = Robin.draw(911,wing.count)
                wing.append(Feather(kind:kind,index:i,count:n,half:half,own:own,outer:-1,rest:Folded(a:a,b:m*2-(a+c)/2,c:c,n0:n0,n1:n1)))
            }
            for i in 0..<9 {
                let f = Float(i), tip: Float = [50,53,56.5,60,63.5,66.5,68.5,67.5,63][i]
                add(.hand,i,9,half:4.4,from:(8,-9-0.8*f),to:(tip,52-3.6*f),lift:1.0+0.13*(8-f),bow:-5)
            }
            for i in 0..<6 {
                let f = Float(i)
                add(.arm,i,6,half:5.2,from:(9+1.6*f,-4+5.5*f),to:(49-0.8*f,49+3.2*f),lift:2.1+0.14*f,bow:-3)
            }
            for i in 0..<3 {
                let f = Float(i)
                add(.inner,i,3,half:6.2-0.5*f,from:(12+f,30+7*f),to:(45-6.5*f,64+4*f),lift:3.0+0.18*f,bow:1)
            }
            for i in 0..<5 {
                let f = Float(i)
                add(.cover,20+i,5,half:3.4,from:(4,-13+1.6*f),to:(23+1.2*f,-10+3.6*f),lift:2.7+0.12*f)
            }
            for i in 0..<9 {
                let f = Float(i)
                add(.cover,i,9,half:4.5,from:(6+0.9*f,-8+7.2*f),to:(25.5+0.5*f,3+7.4*f),lift:3.1+0.11*f)
            }
            for i in 0..<9 {
                let f = Float(i)
                add(.small,i,9,half:4.1,from:(1+0.7*f,-10+8.4*f),to:(14.5+0.6*f,-3+8.6*f),lift:3.7+0.07*f)
            }
            for i in 0..<9 {
                let f = Float(i)
                add(.small,10+i,9,half:4.0,from:(-4.5+0.5*f,-10+9*f),to:(7.5+0.5*f,-6+9*f),lift:3.9+0.07*f)
            }
            for i in 0..<9 {
                // The lining of the wing, seen only in flight.
                let f = Float(i)
                add(.lining,i,9,half:4.4,from:(6,10+2*f),to:(20,14+2*f),lift:-3.5)
            }
        }
    }

    private static func quills(_ out: inout Pose, body: simd_float4x4, beat: WingBeat, flick: Float, launch: Float, flown: Float, singing: Float, t: Float, model: Shape) {
        let turned = simd_float3x3(V(body.columns.0.x,body.columns.0.y,body.columns.0.z),V(body.columns.1.x,body.columns.1.y,body.columns.1.z),V(body.columns.2.x,body.columns.2.y,body.columns.2.z))
        let origin = V(body.columns.3.x,body.columns.3.y,body.columns.3.z)
        let along = Body.along, back = Body.back
        func add(_ a: V, _ b: V, _ c: V, _ n0: V, _ n1: V, half: Float, kind: Shape.Kind, own: Float, outer: Float, dark: Float) {
            func w(_ p: V) -> V {origin+turned*(p*0.001)}
            out.quills.append(Quill(rows:(SIMD4(w(a),half*0.001),SIMD4(w(b),kind.rawValue),SIMD4(w(c),own),SIMD4(turned*n0,outer),SIMD4(turned*n1,dark))))
        }
        // The rump is hidden by the wings, so the tail goes first in the list and last in depth.
        let fan: Float = 0.75*launch*(flown > 0 ? exp(-flown*1.6) : 1)
        let open: Float = max(0.16*min(1,flick),fan)+0.18*ease(0,0.2,flown)
        let raise: Float = 0.10+0.42*flick-0.30*launch+0.05*sin(t*0.9)-0.12*singing
        for i in 0..<12 {
            let f = Float(i)-5.5, order = abs(f)
            let spread = f*(0.016+0.085*open), rise = raise+(0.05-raise)*ease(0,0.15,flown)
            let d: V = simd_normalize(back*sin(rise)-along*cos(rise)+V(spread,0,0))
            var root = Body.tailRoot+V(f*0.42,0,0)
            root += back*(0.9-0.17*order)
            let long: Float = 56-1.3*max(0,order-3)-1.2*max(0,2-order)
            let n: V = simd_normalize(back*cos(rise)+along*sin(rise)+V(f*0.035,0,0))
            let tip = root+d*long-n*0.9
            add(root,root+d*(long*0.5)+n*0.7,tip,n,n,half:order < 1 ? 5.2 : 4.7,kind:.tail,own:draw(37,i),outer:f > 0 ? -1 : 1,dark:min(1,order/6))
        }
        let e = beat.spread
        for side: Float in [-1,1] {
            let mirror = V(side,1,1)
            // The open wing: a plane through the shoulder that turns about the length of the body.
            let phi = beat.up, reach = V(cos(phi),0,0)+back*sin(phi), top = V(-sin(phi),0,0)+back*cos(phi)
            let fore = along*cos(beat.twist)-top*sin(beat.twist), above = simd_cross(fore,reach)
            let shoulder = along*12+back*9+V(13,0,0), bent = beat.fold
            func plane(_ s: Float, _ c: Float, _ h: Float = 0) -> V {
                // Flight bends the outer part of the wing up on the way down.
                let lift: Float = h+s*s*0.0016*(beat.twist > 0 ? 1 : -0.6)
                return shoulder+reach*s+fore*c+above*lift
            }
            let elbow = SIMD2(10-2*bent,-7-2*bent), wrist = SIMD2(29-9*bent,6+3*bent), end = SIMD2(43-15*bent,4-5*bent)
            for feather in model.wing {
                let f = feather.count > 1 ? Float(feather.index%10)/Float(feather.count-1) : 0
                var a = feather.rest.a, b = feather.rest.b, c = feather.rest.c, n0 = feather.rest.n0, n1 = feather.rest.n1, half = feather.half
                if e > 0 {
                    var root = SIMD2<Float>.zero, angle: Float = 0, long: Float = 0, lift: Float = 0
                    switch feather.kind {
                    case .hand:
                        root = wrist+(end-wrist)*f
                        angle = (1.32-1.20*pow(f,0.85))+bent*(0.55+0.35*f)
                        long = [50,51.5,53,55,57,58.5,59,57,50][feather.index]
                        lift = -0.12*Float(feather.index)
                    case .arm:
                        root = wrist+(elbow-wrist)*(f*0.92)
                        angle = 1.42+0.24*f+bent*0.35
                        long = 49-3*f
                        lift = 0.2+0.10*Float(feather.index)
                    case .inner:
                        root = elbow*(1-0.55*f)
                        angle = 1.70+0.12*f+bent*0.2
                        long = 42-7*f
                        lift = 0.9+0.12*Float(feather.index)
                    case .cover:
                        if feather.index >= 20 {
                            root = wrist+(end-wrist)*(0.15+0.8*f)+SIMD2(0,1)
                            angle = 1.20-0.85*f+bent*0.5
                            long = 21
                        } else {
                            root = wrist+(elbow-wrist)*(f*1.1)+SIMD2(0,1.5)
                            angle = 1.40+0.28*f+bent*0.35
                            long = 21
                        }
                        lift = 1.0+0.08*Float(feather.index%10)
                    case .small, .lining:
                        let first = feather.index >= 10 || feather.kind == .lining, u = f
                        // Along the whole arm, from the hand to the shoulder.
                        root = u < 0.35 ? end+(wrist-end)*(u/0.35) : u < 0.75 ? wrist+(elbow-wrist)*((u-0.35)/0.4) : elbow*(1-(u-0.75)/0.25)
                        root += SIMD2(0,first ? 6.0 : 3.5)*(1-0.4*abs(u-0.5))
                        angle = 1.15+0.55*u+bent*0.4
                        // The lining ends in a ragged edge.
                        long = feather.kind == .lining ? 11+8*feather.own : first ? 11 : 14
                        lift = feather.kind == .lining ? -1.4 : first ? 1.9 : 1.5
                    case .tail: break
                    }
                    let d = SIMD2(cos(angle),-sin(angle)), tip = root+d*long
                    // Air bends the long ones back against the stroke.
                    let give = (feather.kind == .hand ? 5.5 : 2)*(beat.twist > 0 ? 1 : -0.7)*abs(sin(beat.twist*2.2))
                    let oa = plane(root.x,root.y,lift), oc = plane(tip.x,tip.y,lift*0.6+give), om = plane(root.x+d.x*long*0.5,root.y+d.y*long*0.5,lift*0.9+give*0.2-0.5)
                    let s = ease(0,1,e)
                    a += (oa-a)*s
                    b += (om-b)*s
                    c += (oc-c)*s
                    n0 = simd_normalize(simd_mix(n0,above,V(repeating:s)))
                    n1 = simd_normalize(simd_mix(n1,above,V(repeating:s)))
                    half *= 1+0.22*s
                } else if feather.kind == .lining {continue}
                if feather.kind == .lining {half *= max(0.05,e)}
                add(a*mirror,b*mirror,c*mirror,n0*mirror,n1*mirror,half:half,kind:feather.kind,own:feather.own,outer:feather.outer*side,
                    dark:feather.kind == .hand ? 0 : f)
            }
        }
    }
}

extension Life {
    /// One limb as it is drawn, for whoever wants to sit on it.
    static func stem(_ grove: Grove, _ number: Int) -> Stem {
        let row = Stem.sides+1, first = Int(grove.wood.indices[number == 0 ? 0 : grove.limbRanges[number-1].wood])
        let ring = (0..<Stem.rings).map { j in
            (0..<Stem.sides).map { k -> SIMD3<Float> in
                let p = grove.wood.vertices[first+j*row+k].position
                return SIMD3(p.x,p.y,p.z)
            }
        }
        return Stem(ring:ring,middle:ring.map {$0.reduce(.zero,+)/Float(Stem.sides)})
    }
}
