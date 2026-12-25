import Foundation
import simd

private typealias V = SIMD3<Float>
private let up = V(0,1,0)
private let turn = Float.pi*2

/// What sort of tree a course is dressed as. It changes how the wood looks and nothing that the rules know:
/// the trunk, the foot of every limb and all that lies on the bark stay where the course has them.
///
/// To add one: a case here with its share in `of`, its `Habit`, its limbs in `Grove.init`, pixel functions
/// with a KIND of their own in Kinds.h, and a line in `KindModel`.
enum TreeKind: UInt32, CaseIterable, Sendable {
    case oak = 0, pine = 1, birch = 2, cherry = 3, beech = 4

    /// The practice oak and the first tree of every run stay oaks. They alone stand on the floor of the wood.
    /// All others draw their kind from their own seed, which comes from that of the wood and their number.
    static func of(_ course: Course) -> TreeKind {
        guard course.top == .broken, course.ground > 1 else {return .oak}
        #if targetEnvironment(simulator)
        // It has no room for the pictures of the others. See HIGH in Common.h.
        return .oak
        #else
        if let forced {return forced}
        var x = course.seed ^ 0x3c6ef372
        x = (x ^ (x >> 16)) &* 0x7feb352d
        x = (x ^ (x >> 15)) &* 0x846ca68b
        let drawn = Float((x ^ (x >> 16)) >> 8)/16777216, share = shares[course.stand%shares.count]
        var sum: Float = 0
        for (kind,part) in share {
            sum += part
            if drawn < sum {return kind}
        }
        return .oak
        #endif
    }
    /// A wood is no lucky dip. Trees of a kind stand together for a stretch, where the ground or the light suits
    /// them: oaks most, then pines on sand, birches where a gap let the light in, and a cherry now and then.
    private static let shares: [[(TreeKind,Float)]] = [
        [(.cherry,0.10),(.beech,0.12),(.birch,0.07),(.pine,0.03)],
        [(.pine,0.76),(.birch,0.12)],
        [(.birch,0.62),(.cherry,0.14)]
    ]
    /// Which of these stretches tree `number` stands in, 0 to 2. Each is three to six trees long.
    static func stand(wood: UInt32, tree number: Int) -> Int {
        var end = 0, n: UInt32 = 0, last = 0
        while true {
            var x = (wood &+ n &* 0x9e3779b9) ^ 0x2545f491
            x = (x ^ (x >> 16)) &* 0x7feb352d
            x = (x ^ (x >> 15)) &* 0x846ca68b
            x ^= x >> 16
            let drawn = Int(x%100)
            // Never the same twice, so that a stretch of pines ends.
            var kind = drawn < 44 ? 0 : drawn < 74 ? 1 : 2
            if n > 0 && kind == last {kind = kind == 0 ? 1+Int(x>>8 & 1) : 0}
            end += 3+Int((x >> 10)%4)
            if number < end {return kind}
            (last,n) = (kind,n+1)
        }
    }
    /// NUTTY_KIND=pine dresses every tree after the first as one kind, to compare two in one place.
    private static let forced: TreeKind? = {
        guard let name = ProcessInfo.processInfo.environment["NUTTY_KIND"] else {return nil}
        return allCases.first {"\($0)" == name}
    }()
}
extension Course {
    var kind: TreeKind {TreeKind.of(self)}
    var birch: Bool {kind == .birch}
}

extension Habit {
    /// A Scots pine: rounder than an oak, with hardly any moss and never a lightning scar or a burr.
    init(pine course: Course) {
        self.init(0)
        var random = CanopySeed(seed:(course.seed ^ 0x51f2d0a7) &* 0x9e3779b1)
        _ = random.next()
        func between(_ a: Float, _ b: Float) -> Float {a+(b-a)*random.next()}
        grain = between(-0.05,0.05)
        // Two tiles round the trunk. More would make the plates of an old tree small.
        plates = 2
        moss = -0.45
        // Where the plates give way to paper, in metres up the tree. See pineTrunk in Bark.h. A real pine of
        // 25 m does so at a third of its height. Ours are far taller, but from the leap only their first
        // 25 m are seen, and there the tree has to be known by its orange top.
        crust = min(course.length*0.4,between(9,14))
        relief = 0.40
        figure = 0.38
        girth = 1
        twigs = 0
        stubs = 2+Int(random.next()*2)
    }
}

/// The end of a shoot with all its needles, 48 bytes. The graphics card grows the needles out of it, as
/// many as its distance calls for. Pine.h reads the same numbers.
struct Tuft {
    private var x: Float = 0, y: Float = 0, z: Float = 0
    var root: SIMD3<Float> {
        get {SIMD3(x,y,z)}
        set {(x,y,z) = (newValue.x,newValue.y,newValue.z)}
    }
    /// The length of the shoot in metres.
    var length: Float = 0
    /// Turns across, along and up out of the shoot into the tree.
    var pose = SIMD4<Float>(0,0,0,1)
    /// The length of a needle in metres.
    var needle: Float = 0.055
    /// Four shares each: sun, sky, age and a number of its own, then how it bends up, how brown it is
    /// at the foot, how full it is and how thick the shoot.
    var light: UInt32 = 0, look: UInt32 = 0
    /// The limb it grows on.
    var limb: UInt32 = 0

    static func pack(_ a: Float, _ b: Float, _ c: Float, _ d: Float) -> UInt32 {
        func byte(_ x: Float) -> UInt32 {UInt32((max(0,min(1,x))*255).rounded())}
        return byte(a) | byte(b)<<8 | byte(c)<<16 | byte(d)<<24
    }
    static func open(_ x: UInt32) -> SIMD4<Float> {
        SIMD4(Float(x & 255),Float(x>>8 & 255),Float(x>>16 & 255),Float(x>>24))/255
    }
    var heading: SIMD3<Float> {simd_quatf(vector:pose).act(SIMD3(0,1,0))}
    /// No needle reaches further from `middle` than this, wind and widening left out.
    var middle: SIMD3<Float> {root+heading*(length*0.5)}
    var reach: Float {length*0.62+needle}
}

/// How a Scots pine carries its limbs: bent and bare within, with flat clouds of shoots at the ends, which
/// turn up to the light. The sky shows between one cloud and the next.
extension Grove {
    /// No needle comes nearer to the axis of the trunk than this, so that nothing hangs in the way of the
    /// climb or of the camera behind it.
    static let needleClear: Float = 0.92

    /// `number` is the place of the limb in the course. It starts exactly as an oak's does, for that part is
    /// what a claw can graze.
    mutating func pineLimb(_ limb: Limb, _ number: Int, first: Bool) {
        let r = Course.radial(limb.angle), tangent = Course.tangent(limb.angle), sign: Float = limb.angle >= 0 ? 1 : -1
        let base = up*limb.height+r*(Course.radius-0.095)
        let axis = simd_normalize(r+tangent*(0.15*sign)+up*0.18), side = simd_normalize(simd_cross(axis,up))
        var own = CanopySeed(seed:(bark.course.seed ^ 0x2c9277b5) &+ UInt32(number)&*0x9e3779b9)
        _ = own.next()
        func between(_ a: Float, _ b: Float) -> Float {a+(b-a)*own.next()}
        let phase = own.next()*turn, samples = 32, length: Float = 2.85, high = limb.height/bark.course.length
        var points = [V](), widths = [Float]()
        for j in 0...6 {
            let t = Float(j)/Float(samples), k = length*t
            points.append(base+axis*k+up*(length*0.29*t*t)+side*((t*0.12*sign+0.016*sin(t*9+phase))*k))
            widths.append(limb.radius*(1-0.82*t+0.21*exp(-t*17)))
        }
        // From the shoulder on it goes its own way: level or drooping where it is old, steeper further up,
        // with an elbow at every place where it once lost its leader, and up again at the end.
        let long = between(2.7,3.9)*(first ? 1 : 0.86), step = long/Float(samples-6)
        let rise = between(-0.28,0.30)+0.42*high, lift = between(0.35,0.95), sweep = between(-0.5,0.5)
        var way = simd_normalize(points[6]-points[5]), kink = V.zero, sites = [Int]()
        let gap = 3+Int(own.next()*2)
        for j in 7...samples {
            let f = Float(j-6)/Float(samples-6)
            if (j-7)%gap == 0 && j > 8 {
                let a = own.next()*turn
                kink = (side*cos(a)+up*(0.7*sin(a)))*between(0.18,0.46)
                sites.append(j)
            }
            let out = V(points[j-1].x,0,points[j-1].z)/max(0.1,hypotf(points[j-1].x,points[j-1].z))
            let wish = simd_normalize(out+simd_cross(up,out)*(sweep*f)+up*(rise+lift*f*f)+kink)
            way = simd_normalize(way+(wish-way)*0.42)
            points.append(points[j-1]+way*step)
            // The shoulder that a claw can graze is the same on every tree.
            let slim = 1-f
            var width = widths[6]*(0.10+0.90*pow(slim,1.35))*(1+0.05*sin(phase+Float(j)*1.7))
            if let last = sites.last, last == j {width *= 1.10}
            widths.append(max(0.010,width))
        }
        points = points.map(underLeap)
        tube(points:points,widths:widths,sides:Self.collarSides,elevation:limb.height,shade:1,collar:limb)

        // Dead limbs between the living ones: grey stubs without bark, on the shaded inner part.
        for n in 0..<bark.habit.stubs {
            let at = 9+(n*4+Int(phase*3))%11
            let a = phase+Float(n)*2.3, along = simd_normalize(points[at+1]-points[at])
            var out = simd_normalize(side*cos(a)+up*(sin(a)-0.25)+along*0.35)
            let away = simd_dot(out,V(points[at].x,0,points[at].z))
            if away < 0 {out -= simd_normalize(V(points[at].x,0,points[at].z))*(away*1.6/max(0.1,hypotf(points[at].x,points[at].z)))}
            stub(points[at]+out*(widths[at]*0.7),simd_normalize(out),between(0.10,0.52),widths[at]*between(0.16,0.30),&own)
        }
        // The living branches: a loose fan to both sides from the outer half on, and the end itself.
        var hand: Float = own.next() < 0.5 ? -1 : 1
        for at in sites where at > 13 {
            for k in 0..<(own.next() < 0.45 ? 2 : 1) {
                hand = -hand
                let along = simd_normalize(points[at]-points[at-1]), flat = simd_normalize(simd_cross(up,along))
                let f = Float(at-6)/Float(samples-6)
                let aim = simd_normalize(along*between(0.35,0.9)+flat*(hand*between(0.7,1.1))+up*between(0.0,0.5))
                pineBranch(points[at],aim,min(widths[at]*0.62,0.034),between(0.80,1.45)*(1.15-0.45*f)*(k == 0 ? 1 : 0.7),number,&own)
            }
        }
        whorl(points[samples],simd_normalize(points[samples]-points[samples-1]),0.010,between(0.5,0.75),number,&own)
        // Pines that grow in a wood keep a few living shoots along the limb as well.
        for _ in 0..<2 {
            let at = 17+Int(own.next()*12), a = own.next()*turn
            let along = simd_normalize(points[at]-points[at-1])
            pineShoot(points[at],simd_normalize(along*0.5+side*cos(a)+up*(0.45+0.5*abs(sin(a)))),0.006,between(0.16,0.34),number,&own)
        }
    }

    /// Several branches from one point, as a pine makes them each year out of the buds round the last.
    private mutating func whorl(_ foot: V, _ way: V, _ radius: Float, _ long: Float, _ limb: Int, _ own: inout CanopySeed) {
        pineBranch(foot,way,radius,long,limb,&own)
        let e = simd_normalize(simd_cross(way,up)), f = simd_cross(e,way), a0 = own.next()*turn
        for k in 0..<3 {
            let a = a0+(Float(k)+0.5*own.next())*turn/3
            pineShoot(foot,simd_normalize(way*0.8+e*cos(a)+f*sin(a)+up*0.25),radius*0.7,long*(0.35+0.25*own.next()),limb,&own)
        }
    }

    /// A branch as long as an arm. It ends in a fan of shoots that lie side by side in one flat cloud.
    private mutating func pineBranch(_ foot: V, _ aim: V, _ radius: Float, _ long: Float, _ limb: Int, _ own: inout CanopySeed) {
        func between(_ a: Float, _ b: Float) -> Float {a+(b-a)*own.next()}
        let samples = 8, step = long/Float(samples), phase = own.next()*turn, lift = between(0.02,0.13)
        var points = [foot], widths = [radius*1.25], way = aim
        for j in 1...samples {
            let f = Float(j)/Float(samples), flat = simd_normalize(simd_cross(up,way))
            way = simd_normalize(way+up*(lift*(1-max(0,way.y)))+flat*(0.24*sin(phase+Float(j)*2.4))+up*(0.12*sin(phase*2+Float(j)*1.9)))
            points.append(underLeap(points[j-1]+way*step))
            widths.append(max(0.0042,radius*(1-0.78*f)))
        }
        guard points.allSatisfy({hypotf($0.x,$0.z) > Self.needleClear}) else {return}
        tube(points:points,widths:widths,sides:7,elevation:foot.y,shade:1)
        var hand: Float = own.next() < 0.5 ? -1 : 1
        for (j,twin) in (2...samples).flatMap({[($0,false),($0,true)]}) {
            if own.next() < (twin ? 0.38 : 0.08) {continue}
            hand = -hand
            let along = simd_normalize(points[j]-points[j-1]), flat = simd_normalize(simd_cross(up,along))
            let f = Float(j)/Float(samples)
            pineShoot(points[j],simd_normalize(along*between(0.5,1.0)+flat*(hand*between(0.5,1.0))+up*between(0.0,0.65)),
                      widths[j]*0.8,between(0.20,0.40)*(1.2-0.5*f)*min(1,long*1.3),limb,&own)
        }
        let end = simd_normalize(points[samples]-points[samples-1])
        pineShoot(points[samples],simd_normalize(end+up*0.2),0.0042,between(0.14,0.24),limb,&own)
        // Cones hang where last year's shoot began.
        if own.next() < 0.30 {cone(points[samples-2],simd_normalize(V(own.next()-0.5,-0.9,own.next()-0.5)),between(0.017,0.023),&own)}
    }

    /// A twig of the last two years. Its needles stand at the end and in tufts to both sides.
    private mutating func pineShoot(_ foot: V, _ aim: V, _ radius: Float, _ long: Float, _ limb: Int, _ own: inout CanopySeed) {
        func between(_ a: Float, _ b: Float) -> Float {a+(b-a)*own.next()}
        let bend = simd_normalize(aim+up*0.35), end = underLeap(foot+aim*(long*0.55)+bend*(long*0.45)), mid = underLeap(foot+aim*(long*0.55))
        guard min(hypotf(end.x,end.z),hypotf(mid.x,mid.z)) > Self.needleClear+0.10 else {return}
        tube(points:[foot,mid,end],widths:[min(0.0062,max(0.0035,radius)),0.0036,0.0028],sides:4,elevation:foot.y,shade:1)
        let age = own.next()
        let flat = simd_normalize(simd_cross(up,aim)+V(0.001,0,0))
        // The whorl at the tip: one straight on and two or three round it, this year's growth.
        tuft(end,bend,between(0.12,0.19),between(0.055,0.072),0.15+0.3*age,0,limb,&own)
        let round = 2+Int(own.next()*1.7), a0 = own.next()*turn
        for k in 0..<round {
            let a = a0+Float(k)*turn/Float(round), e = simd_cross(flat,bend)
            tuft(end-bend*0.004,simd_normalize(bend*0.75+flat*cos(a)+e*(0.7*sin(a))+up*0.22),between(0.08,0.14),between(0.048,0.066),0.2+0.3*age,0,limb,&own)
        }
        // Older needles further in, looser and browner.
        let inner = max(1,Int(long*6))
        for k in 0..<inner {
            let t = 0.35+0.55*(Float(k)+own.next()*0.7)/Float(inner), hand: Float = k%2 == 0 ? 1 : -1
            let p = t < 0.55 ? foot+(mid-foot)*(t/0.55) : mid+(end-mid)*((t-0.55)/0.45)
            tuft(p,simd_normalize(aim*0.8+flat*(hand*between(0.5,1.0))+up*between(0.1,0.6)),between(0.08,0.15),between(0.045,0.062),0.55+0.4*age,
                 own.next() < 0.3 ? between(0.15,0.6) : 0.05,limb,&own)
        }
    }

    private mutating func tuft(_ root: V, _ way: V, _ long: Float, _ needle: Float, _ age: Float, _ brown: Float, _ limb: Int, _ own: inout CanopySeed) {
        var one = Tuft()
        let pull = up-way*way.y, bend = simd_length(pull) < 0.05 ? V(1,0,0)-way*way.x : pull, z = simd_normalize(bend)
        one.root = root
        one.length = long
        one.needle = needle
        one.pose = simd_quatf(simd_float3x3(columns:(simd_cross(way,z),way,z))).vector
        one.light = Tuft.pack(1,1,age,own.next())
        one.look = Tuft.pack(0.1+0.5*own.next(),brown,0.75+0.25*own.next(),0.5)
        one.limb = UInt32(limb)
        let middle = one.middle, roof = roofOver(middle)
        guard hypotf(middle.x,middle.z)-one.reach > Self.needleClear, middle.y+one.reach < roof else {return}
        tufts.append(one)
        tuftWind.append(OakBreeze.stalk(root))
    }
    /// Beside a broken top the squirrel leaps off, and nothing may stand in its way.
    private func roofOver(_ p: V) -> Float {
        guard bark.course.top == .broken else {return .infinity}
        let out = hypotf(p.x,p.z), far = max(0,out-3.4)
        return out < 6.5 ? bark.course.length-0.25-0.12*out-0.9*far*far : .infinity
    }

    /// Dead wood: grey, crooked, without bark, broken off short.
    private mutating func stub(_ foot: V, _ way: V, _ long: Float, _ radius: Float, _ own: inout CanopySeed) {
        let e = simd_normalize(simd_cross(way,abs(way.y) < 0.9 ? up : V(1,0,0))), f = simd_cross(e,way), a = own.next()*turn
        let sway = (e*cos(a)+f*sin(a))*(long*0.13), first = wood.vertices.count
        let points = [foot,foot+way*(long*0.12),foot+way*(long*0.45)+sway,foot+way*(long*0.78)+sway*0.4-up*(long*0.05),foot+way*long+sway*0.9-up*(long*0.10)]
        guard points.allSatisfy({hypotf($0.x,$0.z) > 0.80}) else {return}
        tube(points:points.map(underLeap),widths:[radius*1.75,radius*1.15,radius*0.86,radius*0.66,radius*(0.20+0.3*own.next())],sides:8,elevation:foot.y,shade:0.9)
        for i in first..<wood.vertices.count {
            // Past the collar of living bark. See pineLimb in Bark.h.
            wood.vertices[i].uvAux.w = i-first < 9 ? 0 : -1
        }
    }

    /// A cone of last year, open, with its scales in spirals. The pixel works out the scales.
    private mutating func cone(_ stalk: V, _ way: V, _ radius: Float, _ own: inout CanopySeed) {
        guard hypotf(stalk.x,stalk.z) > Self.needleClear+0.05 else {return}
        let profile: [SIMD2<Float>] = [[0,0.15],[0.06,0.62],[0.22,1.0],[0.42,0.98],[0.62,0.78],[0.82,0.48],[0.95,0.22],[1,0.02]]
        let e = simd_normalize(simd_cross(way,abs(way.y) < 0.9 ? up : V(1,0,0))), f = simd_cross(e,way), long = radius*2.5
        let weight = OakBreeze.weight(stalk), sides = 10, first = wood.vertices.count, spin = own.next()
        for (j,row) in profile.enumerated() {
            for k in 0...sides {
                let u = Float(k)/Float(sides), a = Float(k%sides)/Float(sides)*turn, n = e*cos(a)+f*sin(a)
                let slope = 0.9*(row.x-0.35)
                wood.vertices.append(OakVertex(underLeap(stalk)+way*(0.006+row.x*long)+n*(row.y*radius),simd_normalize(n+way*slope),[u+spin,row.x],
                                               material:1,occlusion:0.9,aux:[radius,-2]))
                woodWind.append(weight)
                if j == 0 || k == 0 {continue}
                let id = UInt32(first+j*(sides+1)+k), below = id-UInt32(sides+1)
                wood.indices += [below-1,below,id-1,id-1,below,id]
            }
        }
    }
}
