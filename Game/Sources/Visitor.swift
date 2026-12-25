import Foundation
import simd

/// Another red squirrel, and rarely a pine marten: where they are, when, and what they do.
///
/// All of it is a picture. The climb never asks for it. What they do in peace follows from the seed and
/// the clock alone; when they leave follows from how near the player's squirrel has come.
///
/// The camera looks steeply up the trunk, so whoever sits on top of a limb is hidden by it. The squirrel
/// therefore feeds or scolds head down on the flank of the trunk, as they do, and one sees its face. The
/// marten clings to the flank of a limb that rises steeply.
enum Visitor {
    typealias V = SIMD3<Float>
    typealias V2 = SIMD2<Float>
    typealias Rig = SquirrelRig
    typealias Segment = SquirrelRig.Segment
    enum Kind: Sendable {case squirrel, marten}

    static func draw(_ seed: UInt32, _ salt: Int) -> Float {Life.draw(seed,UInt32(truncatingIfNeeded:salt) &+ 9000)}
    static func ease(_ a: Float, _ b: Float, _ x: Float) -> Float {
        let t = min(1,max(0,(x-a)/(b-a)))
        return t*t*(3-2*t)
    }
    static func mix(_ a: Float, _ b: Float, _ t: Float) -> Float {a+(b-a)*t}

    // MARK: Ground

    /// The wood under an animal, unrolled: metres along it and metres round it from the place where the
    /// animal was first. Up the trunk and to the right, seen from outside, or out along a limb.
    struct Ground: Sendable {
        /// The wood itself, where a paw holds, and its broad form, over which the body rides.
        let skin, smooth: @Sendable (V2) -> V
        let out: @Sendable (V2) -> V
        /// Moves a place out of the wood by so much.
        let clear: @Sendable (V,Float) -> V
        /// How far the wind has carried it.
        let sway: @Sendable (Float) -> V
    }
    /// The trunk round a place. The broad form costs too much to be worked out in every picture, so it is
    /// laid down here once, in a table.
    static func trunk(_ bark: Bark, height: Float, angle: Float) -> Ground {
        let around = 48, low: Float = -0.7, step: Float = 0.06, rows = 44
        let table = (0..<rows).flatMap {j in
            (0..<around).map {i in bark.stance(Float(i)/Float(around)*2 * .pi,height+low+Float(j)*step)}
        }
        @Sendable func ride(_ a: Float, _ up: Float) -> Float {
            var turn = a/(2 * .pi)
            turn = (turn-floor(turn))*Float(around)
            let i = min(around-1,Int(turn)), f = turn-Float(i), k = (i+1)%around
            let y = min(Float(rows)-1.001,max(0,(up-low)/step)), j = Int(y), g = y-Float(j)
            let one = table[j*around+i]*(1-f)+table[j*around+k]*f, two = table[(j+1)*around+i]*(1-f)+table[(j+1)*around+k]*f
            return one*(1-g)+two*g
        }
        return Ground(skin:{p in
            let a = angle+p.y/Course.radius
            return Course.radial(a)*bark.radius(a,height+p.x)+V(0,height+p.x,0)
        },smooth:{p in
            let a = angle+p.y/Course.radius
            return Course.radial(a)*ride(a,p.x)+V(0,height+p.x,0)
        },out:{Course.radial(angle+$0.y/Course.radius)},clear:{p,room in
            let a = atan2(p.x,p.z), r = hypotf(p.x,p.z), floor = bark.radius(a,p.y)+room
            return r < floor ? p+Course.radial(a)*(floor-r) : p
        },sway:{_ in .zero})
    }
    /// A limb round the ring `ring` of its stem. `face` is the way its near flank looks.
    static func limb(_ stem: Life.Stem, ring: Float, face: V) -> Ground {
        // Its middle and how thick it is, every two centimetres.
        let step: Float = 0.02
        var line: [V] = [], wide: [Float] = [], back = 0, j = ring
        func thick(_ j: Float) -> Float {(0..<16).reduce(Float(0)) {$0+simd_distance(stem.skin(j,Float($1*4)),stem.centre(j))}/16}
        let last = Float(stem.middle.count)-2
        func along(_ j: Float, _ way: Float) -> Float {
            let pace = max(0.004,simd_distance(stem.centre(j+0.25),stem.centre(j-0.25))*2)
            return j+way*step/pace
        }
        while j > 13 && back < 25 {j = along(j,-1);back += 1}
        for _ in 0..<150 where j < last {line.append(stem.centre(j));wide.append(thick(j));j = along(j,1)}
        let start = Float(back), own = wide[min(back,wide.count-1)], count = line.count
        let points = line, widths = wide
        @Sendable func seat(_ u: Float) -> (V,V,Float) {
            let x = min(Float(count)-2.001,max(1,u/step+start)), i = Int(x), f = x-Float(i)
            let a = simd_normalize(points[min(count-1,i+2)]-points[i-1])
            return (points[i]*(1-f)+points[i+1]*f,a,widths[i]*(1-f)+widths[i+1]*f)
        }
        @Sendable func way(_ p: V2) -> V {
            let axis = seat(p.x).1, front = simd_normalize(face-axis*simd_dot(face,axis)), side = simd_cross(axis,front), a = p.y/own
            return front*cos(a)+side*sin(a)
        }
        let seated = points[min(count-1,back)]
        return Ground(skin:{p in let s = seat(p.x);return s.0+way(p)*s.2},smooth:{p in let s = seat(p.x);return s.0+way(p)*s.2},out:way,
            clear:{p,room in
                // The nearest place on the line, by the way along it from the seat.
                var best = 1, least = Float.infinity
                for i in stride(from:1,to:count-1,by:4) {
                    let d = simd_distance_squared(p,points[i])
                    if d < least {(best,least) = (i,d)}
                }
                let axis = simd_normalize(points[best+1]-points[best-1]), off = p-points[best], flat = off-axis*simd_dot(off,axis)
                let r = simd_length(flat), floor = widths[best]+room
                return r < floor ? p+flat*((floor-r)/max(0.001,r)) : p
            },sway:{OakBreeze.offset(OakBreeze.weight(seated),OakBreeze.clock($0*OakSun.wind))})
    }

    // MARK: Path

    /// The way an animal goes over the unrolled wood, in steps of five millimetres. The whole body lies on
    /// it and follows the head round every bend.
    struct Path: Sendable {
        static let step: Float = 0.005
        private(set) var points: [V2] = [.zero]
        private(set) var ways: [Float]
        init(way: Float) {ways = [way]}
        /// Goes on for `long` metres and has turned to `way` by then.
        mutating func go(_ long: Float, to way: Float) {
            let count = max(1,Int((long/Self.step).rounded())), from = ways.last!
            for i in 1...count {
                let t = Float(i)/Float(count), now = from+(way-from)*(t*t*(3-2*t))
                points.append(points.last!+V2(cos(now),sin(now))*Self.step)
                ways.append(now)
            }
        }
        var long: Float {Float(points.count-1)*Self.step}
        func at(_ s: Float) -> (place: V2, way: Float) {
            if s <= 0 {return (points[0]+V2(cos(ways[0]),sin(ways[0]))*s,ways[0])}
            let x = s/Self.step, i = Int(x)
            guard i < points.count-1 else {
                let w = ways.last!
                return (points.last!+V2(cos(w),sin(w))*(s-long),w)
            }
            let f = x-Float(i)
            return (points[i]+(points[i+1]-points[i])*f,ways[i]+(ways[i+1]-ways[i])*f)
        }
    }

    // MARK: Where

    struct Place: Sendable {
        let kind: Kind
        let ground: Ground
        let path: Path
        /// In the space of the tree.
        let middle: V
        /// The limb it is on, or -1 for the trunk, and which way round it leaves.
        let limb: Int
        let hand: Float
        /// Metres of its way to where it is hidden. On the trunk that also depends on where the player is.
        let hidden: Float
        let seed: UInt32
        /// The way round the other side, for a player who comes by where it would have fled to.
        var back: Path?
        var otherWay: Place {
            guard let back else {return self}
            return Place(kind:kind,ground:ground,path:back,middle:middle,limb:limb,hand:-hand,hidden:hidden,seed:seed,back:path)
        }
        var height: Float {middle.y}
        var angle: Float {atan2(middle.x,middle.z)}
    }
    /// Open bark that a squirrel needs above and below, in metres.
    private static let below: Float = 0.75, above: Float = 1.15

    /// Every place on a tree that will do, a few of each. Hardly any of them is used.
    static func places(_ grove: Grove) -> [Place] {
        let bark = grove.bark, course = bark.course
        guard course.top == .broken, !course.limbs.isEmpty else {return []}
        var found: [Place] = []

        // Between two rows of limbs, on the flank as seen from where the player is likely to come by.
        var line: Float?
        var open: [(height: Float, angle: Float, hand: Float, seed: UInt32)] = []
        for i in course.limbs.indices {
            let next = course.limbs[i], reach = next.halfWidth+Climb.Tuning.bodyHalfWidth+0.10
            let row = course.sideLimbs.filter {abs($0.height-next.height) < 0.6}
            func free(_ a: Float) -> Bool {row.allSatisfy {abs(Climb.wrap($0.angle-a)) > $0.halfWidth+Climb.Tuning.bodyHalfWidth}}
            let ways = [next.angle-reach,next.angle+reach].filter(free)
            let from = line
            guard let way = ways.min(by:{abs(Climb.wrap($0-(from ?? next.angle))) < abs(Climb.wrap($1-(from ?? next.angle)))}) else {line = nil;continue}
            defer {line = way}
            guard i > 0, let from else {continue}
            let low = course.limbs[i-1].height, gap = next.height-low, seed = course.seed &+ UInt32(i) &* 6101
            // Nearer the row behind, so that nothing distracts from the one ahead.
            let height = low+0.30+Self.below+max(0,gap-0.6-Self.below-Self.above)*0.35*draw(seed,1)
            guard height > 14, height < course.length-7, gap > 0.6+Self.below+Self.above else {continue}
            let passing = from+Climb.wrap(way-from)*(height-low)/gap
            // On the side away from the way to the next opening.
            let hand: Float = Climb.wrap(way-from) > 0 ? -1 : 1
            let angle = Climb.wrap(passing+hand*(0.88+0.14*draw(seed,2)))
            guard course.finds.allSatisfy({abs($0.height-height) > 0.5 || abs(Climb.wrap($0.angle-angle)) > 0.6}) else {continue}
            open.append((height,angle,hand,seed))
        }
        // Three of them, spread over the tree.
        for k in 0..<3 where !open.isEmpty {
            let i = min(open.count-1,(open.count*(2*k+1))/6), one = open[i]
            if found.contains(where:{$0.seed == one.seed}) {continue}
            // Head down, leaning a little towards whoever comes. Then round and up, further than ever needed.
            var path = Path(way:one.hand*(.pi+0.30))
            path.go(0.17,to:one.hand*1.30)
            path.go(0.5,to:one.hand*1.15)
            path.go(2.2,to:one.hand*0.95)
            // It sits in the same way for both.
            var back = Path(way:one.hand*(0.30 - .pi))
            back.go(0.17,to:-one.hand*1.30)
            back.go(0.5,to:-one.hand*1.15)
            back.go(2.2,to:-one.hand*0.95)
            let ground = trunk(bark,height:one.height,angle:one.angle)
            found.append(Place(kind:.squirrel,ground:ground,path:path,middle:ground.skin(.zero),limb:-1,hand:one.hand,hidden:0.75,seed:one.seed,back:back))
        }

        // The marten wants a limb that rises steeply, beside the way and thick enough to hide behind.
        let stems = Life.limbs(grove), first = course.limbs.count
        var steep: [(rise: Float, number: Int, ring: Float)] = []
        for i in course.sideLimbs.indices {
            let limb = course.sideLimbs[i], stem = stems[first+i]
            guard limb.height > 14, limb.height < course.length-9 else {continue}
            let j = stem.at(1.02), k = stem.at(1.55)
            let rise = simd_normalize(stem.centre(k)-stem.centre(j)).y
            if rise > 0.55 {steep.append((rise,first+i,j))}
        }
        for (_,number,ring) in steep.sorted(by:{($0.rise,$0.number) > ($1.rise,$1.number)}).prefix(3) {
            let limb = course.boughs[number], stem = stems[number], seed = course.seed &+ UInt32(number) &* 7001
            let row = course.limbs.min {abs($0.height-limb.height) < abs($1.height-limb.height)}!
            let towards: Float = Climb.wrap(row.angle-limb.angle) > 0 ? 1 : -1
            let c = stem.centre(ring), axis = simd_normalize(stem.centre(ring+1)-stem.centre(ring-1))
            // The flank that shows from below on the side of the way, a little up from the underside.
            let from = Course.radial(limb.angle+towards*0.9)*0.7+V(0,limb.height-2.6,0), look = simd_normalize(from-c)
            let flank = Course.tangent(limb.angle)*towards
            var face = look*0.75+flank*0.85+V(0,0.15,0)
            face = simd_normalize(face-axis*simd_dot(face,axis))
            // Over the top to the far side, whichever way round that is.
            let hand: Float = simd_dot(simd_cross(axis,face),V(0,1,0)) > 0 ? 1 : -1
            var path = Path(way:hand*(.pi+0.12))
            path.go(0.36,to:hand*0.62)
            path.go(0.28,to:hand*0.35)
            path.go(0.25,to:0)
            path.go(1.4,to:0)
            let ground = Self.limb(stem,ring:ring,face:face)
            found.append(Place(kind:.marten,ground:ground,path:path,middle:ground.skin(.zero),limb:number,hand:hand,hidden:2.1,seed:seed))
        }
        return found
    }

    /// Who a tree of this wood really has, if anybody. `climbed` is the third of the metres at which the
    /// player gets there; hour and weather follow from it. `taken` are heights where some other animal is.
    static func resident(_ places: [Place], tree: Int, wood: UInt32, taken: [Float] = [], climbed: (Place) -> Float) -> Int? {
        let own = wood &* 37 &+ UInt32(truncatingIfNeeded:tree) &* 2_654_435_761
        // Nobody on the first tree. After that they come in at most one tree of three.
        guard tree > 0 else {return nil}
        let fit = places.indices.filter {i in
            let p = places[i], there = climbed(p), night = Daylight(hour:Daylight.hour(metres:there)).skylight.w
            guard taken.allSatisfy({abs($0-p.height) > 25}) else {return false}
            let rain = Weather.at(metres:there,seed:wood).rain, late = Weather.season(metres:there,seed:wood)
            switch p.kind {
            // By day, and more often when there is food to be hidden.
            case .squirrel: return night < 0.35 && rain < 0.3 && draw(own,1) < 0.24+0.14*late
            case .marten: return night > 0.40 && rain < 0.5 && draw(own,2) < 0.10
            }
        }
        return fit.isEmpty ? nil : fit[min(fit.count-1,Int(draw(own,3)*Float(fit.count)))]
    }

    // MARK: Body

    /// The measures of an animal, as large as it really is.
    struct Beast: Sendable {
        let kind: Kind
        let rest: [Segment]
        let spine: [V]
        let shoulder, hip: V
        let arm, leg: (Float,Float)
        let foot, palm, tailStep: Float
        /// Where a hand and a foot stand below the body: across, and along from the origin.
        let hand, toe: V2
        /// The middle of a stride of hand and foot, along from the origin.
        let mid: V2
        /// Metres to a bound, metres a second at full tilt, and how much the back arches in it.
        let bound, speed, arch: Float
        /// Against the size of its rig.
        let size: Float

        static func squirrel(_ size: Float) -> Beast {
            Beast(kind:.squirrel,rest:Rig.rest,spine:Rig.spine.map {$0*size},shoulder:Rig.shoulder(1)*size,hip:Rig.hip(1)*size,
                  arm:(Rig.arm.0*size,Rig.arm.1*size),leg:(Rig.leg.0*size,Rig.leg.1*size),foot:0.0325*size,palm:0.0125*size,
                  tailStep:Rig.tailStep*size,hand:V2(0.036,0.112)*size,toe:V2(0.042,-0.044)*size,mid:V2(0.070,-0.034)*size,bound:0.27*size,speed:2.7,arch:1,size:size)
        }
        static func marten(_ size: Float) -> Beast {
            let k = MartenRig.scale*size
            return Beast(kind:.marten,rest:MartenRig.rest,spine:MartenRig.spine.map {$0*k},shoulder:MartenRig.shoulder(1)*k,hip:MartenRig.hip(1)*k,
                         arm:(MartenRig.arm.0*k,MartenRig.arm.1*k),leg:(MartenRig.leg.0*k,MartenRig.leg.1*k),foot:MartenRig.foot*k,palm:MartenRig.palmLong*k,
                         tailStep:MartenRig.tailStep*k,hand:V2(0.026,0.088)*k,toe:V2(0.029,-0.060)*k,mid:V2(0.058,-0.058)*k,bound:0.44*size,speed:1.7,arch:2.4,size:k)
        }
    }

    /// One run along its path.
    struct Leg: Equatable, Sendable {
        let start, from, to: Float
        func time(_ speed: Float) -> Float {max(0.05,to-from)/speed+0.16}
    }
    /// One moment. Everything is in the space of the tree.
    struct Moment {
        var time: Float
        /// The head of the player's squirrel, and seconds since it was noticed.
        var player: V
        var alarm: Float?
        var legs: [Leg] = []
        var still = false
        /// Something to eat in its paws. A squirrel in summer may only be cross.
        var fed = true
    }
    struct Pose {
        var bones: [Segment] = []
        /// What it eats: from the space of the nut, in metres with its point along y, to the tree's.
        var nut: simd_float4x4?
        var middle = V.zero
    }

    /// How far along its path it is.
    static func travelled(_ legs: [Leg], _ t: Float, speed: Float) -> Float {
        var s = legs.first?.from ?? 0
        for leg in legs where t > leg.start {
            // Quickly up to speed and quickly down from it.
            let x = min(1,(t-leg.start)/leg.time(speed)), a: Float = 0.22, b: Float = 0.20, top = 1/(1-(a+b)/2)
            let share = x < a ? top*x*x/(2*a) : x > 1-b ? 1-top*(1-x)*(1-x)/(2*b) : top*(x-a/2)
            s = leg.from+(leg.to-leg.from)*share
        }
        return s
    }

    /// Short pushes that come in bursts: 0 between them.
    private static func beats(_ seed: UInt32, _ t: Float, cycle: Float, gap: Float, count: Int, share: Float, _ long: Float) -> Float {
        let k = Int(floor(t/cycle))
        guard draw(seed,400+k) < share else {return 0}
        let into = t-Float(k)*cycle-0.1*cycle, i = Int(floor(into/gap))
        guard into > 0, i < count else {return 0}
        let u = (into-Float(i)*gap)/long
        return u < 1 ? sin(.pi*pow(u,0.55))*(0.7+0.3*draw(seed,500+k*7+i)) : 0
    }

    /// For the sound: when a cross squirrel barks between two moments, in the seconds of the forest clock. Its
    /// tail and chest jerk at the same times. It falls silent when it hears something.
    static func barks(_ place: Place, fed: Bool, from: Float, to: Float) -> [Float] {
        guard place.kind == .squirrel, !fed, to > from else {return []}
        return (Int(floor(from/3.1))...Int(floor(to/3.1))).flatMap {k -> [Float] in
            guard draw(place.seed,400+k) < 0.9 else {return []}
            return (0..<7).map {(Float(k)+0.1)*3.1+Float($0)*0.30}.filter {$0 >= from && $0 < to}
        }
    }

    static func pose(_ m: Moment, at place: Place, _ beast: Beast) -> Pose {
        let t = m.time, size = beast.size, seed = place.seed, ground = place.ground, path = place.path, marten = beast.kind == .marten
        let sway = m.still ? .zero : ground.sway(t)
        let leg = m.legs.last {$0.start <= t}
        func travel(_ t: Float) -> Float {travelled(m.legs,t,speed:beast.speed)}
        let s = travel(t), pivot = beast.spine[2].y
        // 1 while it sits in its place, 0 once it is on its way.
        let seated = 1-ease(0.02*size,0.16*size,s)
        let alarm = m.alarm.map {ease(0,marten ? 0.35 : 0.10,$0)} ?? 0
        let eats = m.fed && !marten, feeding = eats ? seated : 0

        // MARK: Its own space, laid on the wood: x to its right, y ahead along its path and z off the wood.
        func laid(_ x: Float, _ y: Float, _ s: Float) -> V2 {
            let (p,way) = path.at(s+y-pivot)
            return p+V2(-sin(way),cos(way))*x
        }
        func at(_ p: V, _ s: Float) -> V {
            let q = laid(p.x,p.y,s)
            return ground.smooth(q)+ground.out(q)*p.z+sway
        }
        func axes(_ y: Float, _ s: Float) -> (right: V, ahead: V, up: V) {
            let up = ground.out(laid(0,y,s)), raw = ground.smooth(laid(0,y+0.02*size,s))-ground.smooth(laid(0,y-0.02*size,s))
            let ahead = simd_normalize(raw-up*simd_dot(raw,up))
            return (simd_cross(ahead,up),ahead,up)
        }

        // MARK: Spine
        let phase = leg.map {(s-$0.from)/beast.bound} ?? 0
        let moving = leg.map {ease(0,0.22*beast.bound,s-$0.from)*ease(0,0.22*beast.bound,$0.to-s)} ?? 0
        let breath = sin(t*(marten ? 4.1 : 7.4))*(m.still ? 0 : 1)*(1-0.8*alarm)*(1-moving)
        // A cross squirrel jerks forward with every bark, and so does its tail.
        func jerk(_ t: Float) -> Float {
            if m.still || marten {return 0}
            let calm = beats(seed,t,cycle:3.1,gap:0.30,count:eats ? 2 : 7,share:eats ? 0.55 : 0.9,0.24)
            return calm*(1-alarm*0.6)
        }
        let push = jerk(t)*seated
        var spine = beast.spine
        // Hanging by its hind feet to eat, the back rounds out from the wood; otherwise it props itself up
        // on both arms and lifts its head to look.
        let hang: [V2] = [V2(0,-0.004),V2(0.001,0.004),V2(-0.001,0.016),V2(-0.008,0.031),V2(-0.016,0.043)]
        let prop: [V2] = marten ? [V2(0,-0.002),V2(0,0),V2(0,0.003),V2(-0.004,0.010),V2(-0.014,0.022)]
                                : [V2(0,-0.004),V2(0,-0.001),V2(0,0.004),V2(-0.003,0.013),V2(-0.010,0.026)]
        let raised: [Float] = [0,0.001,0.002,0.003,0.003], forward: [Float] = [0,0.001,0.003,0.004,0.005]
        for i in 0..<5 {
            let one: V2 = hang[i]*feeding+prop[i]*(seated-feeding)
            spine[i] += V(0,one.x,one.y)*size
            let ribs: Float = i == 1 || i == 2 ? 0.0007 : 0.0002
            spine[i].z += (breath*ribs+push*raised[i])*size
            spine[i].y += push*forward[i]*size
        }
        // It gathers as the hind feet land and stretches out in the flight.
        func wave(_ peak: Float) -> Float {cos(2 * .pi*(phase-peak))}
        let gather = wave(0.62), hop = 0.004+0.006*wave(0.86)
        let along: [Float] = [0.013,0.007,0,-0.007,-0.009], arch: [Float] = [-0.001,0.009,0.011,0.003,0]
        for i in 0..<5 {
            let y: Float = along[i]*gather*min(1.5,beast.arch), z: Float = arch[i]*gather*beast.arch*0.8+hop
            spine[i] += V(0,y,z)*(moving*size)
        }
        var world = (0..<5).map {at(spine[$0],s)}
        // Round a thin limb a back that stands off the wood would be pulled long. From the loins outwards every
        // piece keeps its length, but for a little give.
        let loose = world[0]
        for (i,from) in [(1,2),(0,1),(3,2),(4,3)] {
            let way = at(spine[i],s)-at(spine[from],s), far = simd_length(way), own = simd_distance(beast.spine[i],beast.spine[from])
            world[i] = world[from]+way/far*min(own*1.10,max(own*0.88,far))
        }
        let drawn = world[0]-loose
        let backs = (0..<4).map {axes((spine[$0].y+spine[$0+1].y)/2,s)}
        func segment(_ a: V, _ b: V, _ up: V) -> Segment {Segment(a:a,b:b,up:up,wide:size)}
        var all = (0..<3).map {segment(world[$0],world[$0+1],backs[$0].up)}

        // MARK: Head
        let chest = axes(spine[3].y,s), head = world[4]
        func local(_ d: V) -> V {V(simd_dot(d,chest.right),simd_dot(d,chest.ahead),simd_dot(d,chest.up))}
        // From one stillness to the next, never drifting.
        func still(_ salt: Int, _ cell: Float) -> V {
            func one(_ k: Int) -> V {V(draw(seed,salt+k*3)-0.5,draw(seed,salt+1+k*3)-0.5,draw(seed,salt+2+k*3)-0.5)}
            let k = Int(floor(t/cell)), u = t/cell-Float(k)
            return one(k)+(one(k+1)-one(k))*ease(marten ? 0.70 : 0.88,1,u)
        }
        let to = local(simd_normalize(m.player-head)), aside: Float = marten ? 0 : 0.42*(to.x > 0 ? -1 : 1)
        // To each eye its own side: a squirrel looks at a thing past its nose, a marten straight at it.
        let widest: Float = marten ? 0.95 : 1.35
        let watchYaw = max(-widest,min(widest,atan2(to.x,max(0.05,to.y))+aside)), watchPitch = max(marten ? -0.10 : -0.35,min(1.15,asin(max(-1,min(1,to.z)))+0.10))
        let idle = m.still ? V.zero : still(700,marten ? 2.9 : 1.7)
        // Now and then it stops eating and looks up.
        let meal = t/4.7, bout = Int(floor(meal)), into = meal-floor(meal)
        let pause = eats && !m.still && draw(seed,900+bout) < 0.6 ? ease(0.55,0.58,into)*(1-ease(0.80,0.84,into)) : 0
        let gnaw = feeding*(1-pause)*(1-alarm)
        let lifted: Float = marten ? 0.42 : mix(0.75,0.42,gnaw)
        var yaw: Float = idle.x*mix(1.6,0.35,gnaw), pitch: Float = lifted+idle.y*mix(0.5,0.16,gnaw), roll: Float = idle.z*0.35
        if !m.still {pitch += gnaw*0.020*sin(t*31)*(0.6+0.4*sin(t*3.1))}
        yaw = mix(yaw,watchYaw,alarm);pitch = mix(pitch,watchPitch,alarm);roll = mix(roll,(marten ? 0.10 : 0.16)*(to.x > 0 ? 1 : -1),alarm)
        // On its way it looks where it goes. The marten looks back for the first steps.
        let going = marten ? ease(0.10,0.55,s) : 1-seated
        yaw *= 1-going;roll *= 1-going
        pitch = mix(pitch,0.10-0.12*moving*gather,going)
        let level: V = chest.right*sin(yaw)+chest.ahead*cos(yaw), face: V = level*cos(pitch)+chest.up*sin(pitch)
        let crown0: V = chest.up*cos(pitch)-level*sin(pitch), crown: V = crown0*cos(roll)+simd_cross(face,crown0)*sin(roll)
        let long = beast.spine[5]-beast.spine[4]
        let nape = segment(head,head+face*long.y+crown*long.z,crown)
        // Half of the turn is the neck's.
        all.append(segment(world[3],head,simd_normalize(backs[3].up+crown*0.8)))
        all.append(nape)
        let skull = nape.matrix*beast.rest[Rig.head].matrix.inverse
        func onHead(_ p: V) -> V {let q = skull*SIMD4(p,1);return V(q.x,q.y,q.z)}
        func headWay(_ d: V) -> V {let q = skull*SIMD4(d,0);return simd_normalize(V(q.x,q.y,q.z))}
        for (i,side) in [Float(-1),1].enumerated() {
            let ear = beast.rest[Rig.ears+i], flick = m.still ? 0 : pow(max(0,sin(t*1.7+side*1.9+Float(seed%7))),50)
            // Pricked while it listens, laid back on the run.
            let tip = ear.b+V(side*0.004*flick,-0.004*flick-0.007*(1-seated)+0.002*alarm,-0.003*(1-seated))
            all.append(segment(onHead(ear.a),onHead(tip),headWay(V(0,1,0))))
        }

        // MARK: Paws
        /// Where a paw holds: its place on the unrolled wood and which way it points there.
        struct Hold {var place: V2, way: Float}
        func hold(_ x: Float, _ y: Float, _ s: Float, _ turned: Float) -> Hold {Hold(place:laid(x,y,s),way:path.at(s+y-pivot).way+turned)}
        /// The hold of a paw, how high it is over it, and how far it has come from the one before.
        func step(_ side: Float, front: Bool) -> (hold: Hold, lift: Float, left: Float) {
            let own = front ? beast.hand : beast.toe, splay: Float = side*(front ? 0.14 : 0.50)
            // Head down it hangs by its hind feet, which turn right round at the heel.
            let sat = front ? hold(side*own.x*1.05,own.y-0.004*size,0,splay)
                            : hold(side*own.x*1.12,own.y-(marten ? 0.070 : 0.050)*size,0,side*2.55)
            guard let leg, s > leg.from else {
                if s <= 0 {return (sat,0,0)}
                return (hold(side*own.x,own.y,s,splay),0,1)
            }
            let start = leg.from <= 0 ? sat : hold(side*own.x,own.y,leg.from,splay), stride = beast.bound, duty: Float = 0.34
            let off: Float = front ? (side > 0 ? 0.20 : 0.12) : (side > 0 ? 0.58 : 0.62)
            var before = (land:leg.from,hold:start,first:true), k: Float = 0
            while true {
                let ends = leg.from+(off+k)*stride > leg.to-0.35*stride
                let land = ends ? leg.to : leg.from+(off+k)*stride
                let next = hold(side*own.x,ends ? own.y : (front ? beast.mid.x : beast.mid.y)+duty*stride*0.5,land,splay)
                if s < land || ends {
                    let lift = max(before.land,land-(1-duty)*stride), x = min(1,max(0,(s-lift)/max(0.001,land-lift))), e = x*x*(3-2*x)
                    let high = (front ? 0.013 : 0.020)*size*sin(.pi*x)
                    if before.first && !front && leg.from <= 0 {
                        // As it wheels about, the foot first comes round with the hip and only then reaches
                        // on. Straight to its next place it would pass under the body.
                        let carried = hold(side*own.x,own.y,s,splay), u = min(1,x/0.4), k = u*u*(3-2*u), v = max(0,(x-0.55)/0.45), on = v*v*(3-2*v)
                        let place = before.hold.place+(carried.place-before.hold.place)*k, way = before.hold.way+Climb.wrap(carried.way-before.hold.way)*k
                        return (Hold(place:place+(next.place-place)*on,way:way+Climb.wrap(next.way-way)*on),high,e)
                    }
                    return (Hold(place:before.hold.place+(next.place-before.hold.place)*e,way:before.hold.way+(next.way-before.hold.way)*e),high,before.first ? e : 1)
                }
                before = (land,next,false)
                k += 1
            }
        }
        /// Where the body carries a shoulder or a hip.
        func rooted(_ joint: V, _ side: Float, _ k: Int) -> V {
            let ahead = simd_normalize(world[k+1]-world[k]), up = simd_normalize(backs[k].up-ahead*simd_dot(backs[k].up,ahead)), off = joint-beast.spine[k]
            return world[k]+simd_cross(ahead,up)*(off.x*side)+ahead*off.y+up*off.z
        }
        /// The blade glides after a long reach.
        func gliding(_ root: V, _ end: V, _ long: Float, _ most: Float) -> V {
            let way = end-root, far = simd_length(way), over = far-long*0.95
            return over > 0 ? root+way/far*(most*tanh(over/most)) : root
        }
        // The nut stands before its mouth. It turns it a little further every second or so.
        let turned: Float = {
            if m.still {return 0}
            // It stops as soon as it has heard something.
            let x = (t-(m.alarm ?? 0))/0.9, k = floor(x)
            return (k+ease(0.72,1,x-k))*1.15
        }()
        let bite = V(0,0,0.0008)*(gnaw*sin(t*31))
        // On the run it has it between its teeth.
        let nutPlace = Rig.body(fromHead:V(0,mix(-12.5,-15.5,seated),mix(21.0,24.5,seated))), nut = onHead(nutPlace+bite)
        for side: Float in [-1,1] {
            let now = step(side,front:true)
            let up = ground.out(now.hold.place), way = now.hold.way
            let there = ground.skin(now.hold.place)+up*(0.0035*size+now.lift)+sway
            let next = now.hold.place+V2(cos(way),sin(way))*0.02
            var line = simd_normalize(ground.smooth(next)-ground.smooth(now.hold.place)), palm = there, back = up
            line = simd_normalize(line-up*simd_dot(line,up))
            if feeding > 0 || (eats && now.left < 1) {
                // Held against the nut from both sides, the fingers round it.
                let holds = eats ? 1-now.left : 0, tap = m.still ? 0 : 0.0012*sin(t*5.3+side)*gnaw
                let cup = onHead(Rig.body(fromHead:V(-side*9.2,-17.5,20.0))+V(0,tap,0))
                palm = there+(cup-there)*holds
                let hold = headWay(Rig.body(headWay:V(side*0.42,0.35,0.85)))
                line = simd_normalize(line*(1-holds)+hold*holds)
                back = simd_normalize(up*(1-holds)+headWay(Rig.body(headWay:V(-side*0.92,0.05,0.38)))*holds)
            }
            var wrist = palm-line*beast.palm+back*(0.0052*size)
            let root = gliding(rooted(beast.shoulder,side,2),wrist,beast.arm.0+beast.arm.1,0.026*size)
            // A paw in the air goes no further than the arm.
            let far = simd_distance(wrist,root), most = (beast.arm.0+beast.arm.1)*1.04
            if far > most && (now.lift > 0 || now.left < 1) && now.left > 0 {
                let short = (root-wrist)*(1-most/far)
                (wrist,palm) = (wrist+short,palm+short)
            }
            var pole: V = backs[2].right*(side*(1-0.25*feeding))-backs[2].ahead*0.7
            pole -= backs[2].up*(0.10+0.8*feeding)
            let elbow = ground.clear(Squirrel.joint(root,wrist,beast.arm.0,beast.arm.1,towards:pole)-sway,0.006*size)+sway
            all += [segment(root,elbow,backs[2].up),segment(elbow,wrist,back),segment(wrist,palm,back)]
        }
        for side: Float in [-1,1] {
            let now = step(side,front:false), up = ground.out(now.hold.place), way = now.hold.way
            let toe = ground.skin(now.hold.place)+up*(0.0035*size+now.lift)+sway
            let next = now.hold.place+V2(cos(way),sin(way))*0.02
            var line = simd_normalize(ground.smooth(next)-ground.smooth(now.hold.place))
            line = simd_normalize(line-up*simd_dot(line,up))
            let heel = toe-line*beast.foot+up*(0.0095*size)
            let root = gliding(rooted(beast.hip,side,0),heel,beast.leg.0+beast.leg.1,0.018*size)
            var pole: V = backs[0].right*(side*0.9)+backs[0].ahead*0.95
            pole -= backs[0].up*0.45
            let knee = ground.clear(Squirrel.joint(root,heel,beast.leg.0,beast.leg.1,towards:pole)-sway,0.008*size)+sway
            all += [segment(root,knee,backs[0].up),segment(knee,heel,up),segment(heel,toe,up)]
        }

        // MARK: Tail
        func root(_ t: Float) -> V {
            let s = travel(t), p = jerk(t)*(1-ease(0.02,0.16,s))
            return at(spine[0]+V(0,p*0.004*size,p*0.006*size),s)+drawn
        }
        func shape(_ t: Float) -> [V] {
            let s = travel(t), a = axes(spine[0].y,s), sat = 1-ease(0.02*size,0.20*size,s), p = jerk(t)*sat
            let lazy = m.still ? 0 : sin(t*0.7+Float(seed%5))
            return (0..<Rig.tailBones).map {i in
                let f = Float(i+1)/Float(Rig.tailBones)
                // At rest a squirrel carries it over its back with the end turned out again. A marten lets it lie.
                var high: Float = 0.10+0.16*f
                if !marten {high = eats ? 0.55+1.35*ease(0,0.55,f)-0.75*ease(0.6,1,f) : 0.75+1.75*ease(0,0.6,f)-1.1*ease(0.6,1,f)}
                let rise = mix(0.24-0.18*f,high+p*(0.5+0.9*f),sat)
                var side: Float = marten ? 0.20*sin(f*3+lazy) : 0.22*sin(f*2.6+lazy*0.8)
                if !marten {side += p*0.5*sin(f*4)}
                side = mix(0.10*sin(s*14-f*3),side,sat)
                let back: V = a.up*sin(rise)-a.ahead*cos(rise)
                return simd_normalize(back+a.right*side)
            }
        }
        let start = root(t)
        let line = Tail.hang(from:start,rest:shape(t),at:t,still:m.still,weight:marten ? 1 : 0.75,stream:.zero,stiff:marten ? 1.1 : 1.5,long:beast.tailStep,
                             moving:m.still ? nil : {shape(t-$0)},root:{root(t-$0)},clear:{ground.clear($0-sway,0.016*size)+sway})
        let up = axes(spine[0].y,s).up, wide = backs[0].right
        for i in 0..<Rig.tailBones {
            let d = simd_normalize(line[i+1]-line[i])
            // Its flat side stays across as it curls over.
            all.append(segment(line[i],line[i+1],simd_length(simd_cross(d,wide)) > 0.2 ? simd_cross(d,wide) : up))
        }

        var out = Pose(bones:all,middle:(world[1]+world[3])/2)
        if eats {
            let x = headWay(V(1,0,0)), z = headWay(V(0,1,0)), y = simd_cross(z,x)
            // Its long way lies across the mouth, tilted, and it turns about that.
            let axis = simd_normalize(x*0.88+y*0.38+z*0.28), side = simd_normalize(simd_cross(axis,z)), other = simd_cross(side,axis)
            let a = side*cos(turned)+other*sin(turned), b = other*cos(turned)-side*sin(turned)
            out.nut = simd_float4x4(SIMD4(a*size,0),SIMD4(axis*size,0),SIMD4(b*size,0),SIMD4(nut,1))
        }
        return out
    }
}

/// When a visitor first took notice and how it left. It is worked out from the height and the pace at the
/// moment the player came too near, so that every rate of pictures shows the same. That it has gone must
/// be remembered: the player may stop below it, or go round the trunk after it.
struct VisitorWatch {
    typealias V = SIMD3<Float>
    struct Visit {
        var place: Int?
        var alarm: Float?
        var legs: [Visitor.Leg] = []
        /// It went round the other way.
        var other = false
        var time, height: Float
    }
    private var visits: [Int:Visit] = [:]
    private var wood: UInt32 = 0

    /// How far below it the player is when it stops to listen and when it leaves. A fast one sends it off sooner.
    static func reach(_ kind: Visitor.Kind, speed: Float) -> (alarm: Float, leaves: Float) {
        kind == .marten ? (3.2+0.75*speed,1.5+0.22*speed) : (1.5+0.72*speed,1.0+0.36*speed)
    }
    /// How far it must go to be behind the trunk for a player at `angle`.
    private static func goal(_ place: Visitor.Place, _ angle: Float) -> Float {
        guard place.limb < 0 else {return place.hidden}
        var s: Float = 0.25
        // Well past the outline of the trunk, body and brush.
        while s < place.path.long-0.1 {
            let gone = (place.path.at(s).place.y*place.hand)/Course.radius+Climb.wrap(place.angle-angle)*place.hand
            if gone > 2.55 {break}
            s += 0.02
        }
        return s
    }

    mutating func visit(_ places: [Visitor.Place], tree: Int, pose: ViewPose, taken: [Float]) -> Visit {
        if pose.wood != wood {(visits,wood) = ([:],pose.wood)}
        let here = tree == pose.tree
        var visit = visits[tree]
        // Another run, or a picture from anywhere: begin afresh.
        if let old = visit, pose.time < old.time-0.001 || pose.time > old.time+1.5 || (here && pose.height < old.height-1) {visit = nil}
        var now = visit ?? Visit(place:Visitor.resident(places,tree:tree,wood:pose.wood,taken:taken) {place in
            pose.climbed+(here ? place.height-pose.height : place.height+pose.course.length-pose.height)/3
        },time:pose.time,height:pose.height)
        now.time = pose.time
        if here {
            now.height = pose.height
            if let i = now.place {
                let place = now.other ? places[i].otherWay : places[i], speed = max(0.5,pose.speed), gap = place.height-pose.height, reach = Self.reach(place.kind,speed:speed)
                if now.alarm == nil && gap < reach.alarm {now.alarm = pose.time-(reach.alarm-gap)/speed}
                if let last = now.legs.last {
                    // Whoever goes round after it finds it gone further round.
                    let to = Self.goal(place,pose.angle), quick = place.kind == .marten ? 1.7 : Float(2.7)
                    if to > last.to+0.12, abs(gap) < 2.5, pose.time > last.start+last.time(quick) {
                        now.legs.append(.init(start:pose.time,from:last.to,to:min(place.path.long,to+0.10)))
                    }
                } else if gap < reach.leaves {
                    // Never across the bark in front of whoever comes.
                    now.other = place.back != nil && Climb.wrap(pose.angle-place.angle)*place.hand > 0
                    now.legs = [.init(start:pose.time-(reach.leaves-gap)/speed,from:0,to:Self.goal(now.other ? place.otherWay : place,pose.angle))]
                }
            }
        }
        visits[tree] = now
        if visits.count > 6 {visits = visits.filter {abs($0.key-pose.tree) < 3}}
        return now
    }
}
