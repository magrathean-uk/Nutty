import Foundation
import simd

/// The robin at rest, sculpted from its measures. Lengths are millimetres here and metres in what comes
/// out. It stands level: x to its right, y up, z to where the bill points, with the middle of its body
/// at zero. Nothing in it comes from a picture of a bird.
struct RobinBody {
    typealias V = SIMD3<Float>

    // MARK: Skeleton

    enum Bone: Int, CaseIterable {
        case body, low, high, head, jaw, leftThigh, leftShank, leftFoot, rightThigh, rightShank, rightFoot
    }
    /// The way from the tail to the breast, and what is up on its back.
    static let lean: Float = 0.70
    static let along = V(0,sin(lean),cos(lean)), back = V(0,cos(lean),-sin(lean))
    static let neck = V(0,19,7), skull = V(0,33.5,16), hinge = V(0,30.2,27)
    /// The right leg. The left one is its mirror image.
    static let hip = V(8,-10,1), thigh: Float = 24, shank: Float = 24.5
    static let tailRoot = -along*33+back*0.5
    static let eye = V(11.0,35.6,23.3), eyeRadius: Float = 3.35
    /// Where the eye looks when the bill points ahead.
    static let eyeWay = simd_normalize(V(0.86,0.10,0.50))
    /// The twig its toes are bent for, from the axis to the bark.
    static let twig: Float = 3.1

    // MARK: What the graphics chip gets

    struct Strand {
        var root: SIMD3<Int16>, tip: SIMD3<Int16>
        var normal: SIMD2<Int8>, width: UInt16
        /// Two bones of four bits, the share of the second in seven, how open the place is in seven and
        /// a number of its own in eight.
        var bones: UInt32
        var near, far: UInt32
        /// Matches the packed layout in Robin.h.
        var words: [UInt32] {
            func pair(_ a: Int16, _ b: Int16) -> UInt32 {UInt32(UInt16(bitPattern:a)) | UInt32(UInt16(bitPattern:b)) << 16}
            let n = UInt16(UInt8(bitPattern:normal.x)) | UInt16(UInt8(bitPattern:normal.y)) << 8
            return [pair(root.x,root.y),UInt32(UInt16(bitPattern:root.z)) | UInt32(n) << 16,pair(tip.x,tip.y),
                    UInt32(UInt16(bitPattern:tip.z)) | UInt32(width) << 16,bones,near,far]
        }
    }
    struct Clump {
        var place, way: V
        /// The widest a barb of it is, in metres.
        var width: Float
        var bones: UInt32
    }
    static let clump = 64
    /// The reach of the packed numbers, in metres.
    static let rootReach: Float = 0.08, tipReach: Float = 0.02

    private(set) var mesh = OakMesh()
    /// The skin under the feathers comes first in the indices; what is bare follows.
    private(set) var bare = 0
    private(set) var strands: [UInt32] = []
    private(set) var clumps: [Clump] = []
    private var random = CanopySeed(seed:77_141)

    init() {
        skin()
        bare = mesh.indices.count
        eyes()
        bill()
        for side: Float in [-1,1] {leg(side)}
        plumage()
    }

    private mutating func between(_ a: Float, _ b: Float) -> Float {a+(b-a)*random.next()}
    static func ease(_ a: Float, _ b: Float, _ x: Float) -> Float {
        let t = min(1,max(0,(x-a)/(b-a)))
        return t*t*(3-2*t)
    }

    // MARK: Form

    private static func ball(_ p: V, _ c: V, _ r: V, _ turned: Bool = false) -> Float {
        let q = p-c, l = turned ? V(q.x,simd_dot(q,back),simd_dot(q,along)) : q
        let k = simd_length(l/r), g = simd_length(l/(r*r))
        return g < 1e-6 ? -r.min() : k*(k-1)/g
    }
    private static func join(_ a: Float, _ b: Float, _ k: Float) -> Float {
        let h = max(0,k-abs(a-b))/k
        return min(a,b)-h*h*k*0.25
    }
    /// The distance to the outside of the plumage, less than nothing within it.
    static func form(_ point: V) -> Float {
        let p = V(abs(point.x),point.y,point.z)
        // A round body, deepest at the breast, drawn out towards the vent and the rump.
        var d = ball(p,V(0,-1,-1),V(23.0,23.6,29),true)
        d = join(d,ball(p,V(0,3.5,8.5),V(22.6,22.4,20.5)),9)
        d = join(d,ball(p,V(0,-13,-11),V(17.5,14,19),true),10)
        d = join(d,ball(p,-along*27-back*0.5,V(9.5,8.2,15),true),11)
        // Hardly any neck: the head sits on the shoulders.
        d = join(d,ball(p,V(0,22,8),V(16.5,15,16)),10)
        d = join(d,ball(p,V(0,34.0,15.5),V(14.4,13.6,15.2)),9)
        d = join(d,ball(p,V(4.6,29.5,20.5),V(8.8,8.2,9.0)),6)
        // The face runs out into the bill.
        d = join(d,ball(p,V(0,31.9,28.2),V(5.2,4.7,7.6)),6)
        return d
    }
    /// The eye lies in a shallow hollow.
    private static func hollow(_ p: V) -> Float {
        let q = V(abs(p.x),p.y,p.z)-eye
        return 0.9*exp(-simd_length_squared(q)/14)
    }
    static func normal(_ p: V) -> V {
        let e: Float = 0.25
        return simd_normalize(V(form(p+V(e,0,0))-form(p-V(e,0,0)),form(p+V(0,e,0))-form(p-V(0,e,0)),form(p+V(0,0,e))-form(p-V(0,0,e))))
    }
    /// From inside outwards to the plumage. The whole of it can be seen from `heart`.
    static let heart = V(0,13,3)
    static func reach(_ from: V, _ way: V) -> V {
        var low: Float = 0, high: Float = 75
        for _ in 0..<18 {
            let mid = (low+high)/2
            if form(from+way*mid) < 0 {low = mid} else {high = mid}
        }
        return from+way*low
    }

    // MARK: Bones of a place

    /// The neck turns in four steps, so that nothing creases as the head goes round.
    static func bones(_ p: V) -> (a: Int, b: Int, share: Float) {
        let up = simd_dot(p-V(0,14,3),simd_normalize(V(0,1,0.30)))
        let x = min(2.999,max(0,3*ease(-1,17,up))), whole = Int(x)
        return (whole,whole+1,x-Float(whole))
    }
    private static func packed(_ b: (a: Int, b: Int, share: Float)) -> UInt32 {
        UInt32(b.a) | UInt32(b.b) << 4 | UInt32((b.share*127).rounded()) << 8
    }
    static func colour(_ c: V) -> UInt32 {
        let q = (simd_clamp(c,V(repeating:0),V(repeating:255))).rounded(.toNearestOrEven)
        return UInt32(q.x) | UInt32(q.y) << 8 | UInt32(q.z) << 16
    }

    // MARK: Colours

    private static func hash(_ x: Int, _ y: Int, _ z: Int) -> Float {
        var h = UInt32(truncatingIfNeeded:x &* 374761393 &+ y &* 668265263 &+ z &* 2147483647)
        h = (h ^ (h >> 13)) &* 1274126177
        return Float((h ^ (h >> 16)) & 0xffff)/65535
    }
    static func noise(_ p: V) -> Float {
        let i = p.rounded(.down), f = p-i, u = f*f*(3-2*f)
        let (x,y,z) = (Int(i.x),Int(i.y),Int(i.z))
        func row(_ dy: Int, _ dz: Int) -> Float {hash(x,y+dy,z+dz)+(hash(x+1,y+dy,z+dz)-hash(x,y+dy,z+dz))*u.x}
        let a = row(0,0)+(row(1,0)-row(0,0))*u.y, b = row(0,1)+(row(1,1)-row(0,1))*u.y
        return a+(b-a)*u.z
    }
    /// How far within the red a place lies, in millimetres, less than nothing outside. It covers the
    /// face to just behind the eye, the throat and the breast.
    static func red(_ p: V) -> Float {
        let x = abs(p.x)
        func blob(_ c: V, _ r: V) -> Float {
            let q = (V(x,p.y,p.z)-c)/r, k = simd_length(q)
            return (1-k)*min(r.x,min(r.y,r.z))
        }
        let face = blob(V(0,31,27),V(17.0,p.y > 31 ? 11.6 : 17,p.z < 27 ? 12.0 : 20))
        let breast = blob(V(0,11,20),V(20.5,24,21))
        return -join(-face,-breast,7)
    }
    /// The colour of a feather that grows at `p`, in sRGB of 255.
    static func plume(_ p: V, _ own: Float) -> V {
        let n = normal(p), s = simd_dot(p,along), b = simd_dot(p,back)
        let olive = V(108,96,76), crown = V(101,86,64), rump = V(114,102,80), white = V(232,224,210), buff = V(184,162,130)
        let grey = V(136,145,150), orange = V(188,99,50), deep = V(171,82,40)
        // The back is olive brown, the belly nearly white, and the flank between them a warm buff.
        let under = ease(0.30,-0.42,simd_dot(n,V(0,0.86,-0.5))+0.012*(b-2))
        var c: V = simd_mix(olive,crown,V(repeating:ease(24,36,p.y)))
        c = simd_mix(c,rump,V(repeating:ease(-10,-26,s)))
        var low = simd_mix(buff,white,V(repeating:ease(17,9.5,abs(p.x)+0.25*(noise(p*0.4)*6-3))))
        low = simd_mix(low,V(206,190,160),V(repeating:0.7*ease(-20,-30,s)))
        c = simd_mix(c,low,V(repeating:under))
        // A border of soft blue grey between the red and the brown, widest at the side of the breast. It
        // is gone where the red meets the belly.
        let ragged: Float = (noise(p*0.32+V(9,4,2))-0.5)*3.0+(own-0.5)*1.8
        let into: Float = red(p)+ragged
        let side = 1-0.92*ease(12,3,abs(p.x))*ease(8,-2,p.y)
        let wide: Float = p.y > 28 ? 4.2 : 7.5
        let band: Float = ease(-wide,-wide*0.35,into)*side*(p.y > 40 ? 0.75 : 0.95)
        c = simd_mix(c,grey,V(repeating:band*(1-0.35*under*ease(2,-10,p.y))))
        let warm = simd_mix(orange,deep,V(repeating:0.5*ease(25,34,p.y)+0.3*noise(p*0.25)))
        return simd_mix(c,warm,V(repeating:ease(-0.9,1.1,into)))
    }

    // MARK: Skin

    private mutating func add(_ p: V, _ n: V, kind: Float, bones: (a: Int, b: Int, share: Float), colour: V, open: Float = 1, _ u: Float = 0, _ v: Float = 0) {
        var vertex = OakVertex(p*0.001,n,SIMD2(Float(Self.packed(bones)),Float(Self.colour(colour))),occlusion:open,aux:SIMD2(u,v))
        vertex.position.w = kind
        mesh.vertices.append(vertex)
    }

    private mutating func skin() {
        // The six sides of a box blown up to a ball, then out to the form.
        let n = 30
        let faces: [(V,V,V)] = [([1,0,0],[0,1,0],[0,0,1]),([-1,0,0],[0,0,1],[0,1,0]),([0,1,0],[0,0,1],[1,0,0]),
                                ([0,-1,0],[1,0,0],[0,0,1]),([0,0,1],[1,0,0],[0,1,0]),([0,0,-1],[0,1,0],[1,0,0])]
        for (out,right,up) in faces {
            let base = UInt32(mesh.vertices.count)
            for j in 0...n {for i in 0...n {
                let u = tan((Float(i)/Float(n)-0.5) * .pi/2), v = tan((Float(j)/Float(n)-0.5) * .pi/2)
                let p = Self.reach(Self.heart,simd_normalize(out+right*u+up*v)), normal = Self.normal(p)
                // Below the tips of the feathers.
                let deep: Float = 1.0+0.9*Self.ease(24,0,p.y)
                add(p-normal*(deep+Self.hollow(p)),normal,kind:20,bones:Self.bones(p),colour:Self.plume(p,0.5),open:Self.openness(p,normal))
            }}
            for j in 0..<n {for i in 0..<n {
                let a = base+UInt32(j*(n+1)+i), b = a+1, c = a+UInt32(n+1), d = c+1
                mesh.indices += [a,b,d,a,d,c]
            }}
        }
    }
    /// How much of the sky a place on the plumage sees past the rest of the bird.
    static func openness(_ p: V, _ n: V) -> Float {
        var sum: Float = 0
        for r: Float in [3,7,13] {sum += min(1,max(0,form(p+n*r)/r))}
        return 0.35+0.65*sum/3
    }

    /// A tube along `line` with a radius across and one up at each point. `up` is the way of the second.
    private mutating func tube(_ line: [V], _ size: [SIMD2<Float>], up: (Int) -> V, sides: Int, kind: Float, bone: (Int) -> Int, colour: (Int) -> V, open: (Int) -> Float = {_ in 1}) {
        let base = UInt32(mesh.vertices.count)
        var far: Float = 0
        for (i,p) in line.enumerated() {
            let before = line[max(0,i-1)], after = line[min(line.count-1,i+1)], t = simd_normalize(after-before)
            var top = up(i)
            top = simd_normalize(top-t*simd_dot(top,t))
            let right = simd_cross(top,t)
            if i > 0 {far += simd_distance(p,line[i-1])}
            for k in 0...sides {
                let a = 2 * .pi*Float(k)/Float(sides), s = size[i]
                let n = simd_normalize(right*(cos(a)/max(s.x,0.01))+top*(sin(a)/max(s.y,0.01)))
                add(p+right*(cos(a)*s.x)+top*(sin(a)*s.y),n,kind:kind,bones:(bone(i),bone(i),0),colour:colour(i),open:open(i),Float(k)/Float(sides),far)
            }
        }
        for i in 0..<line.count-1 {for k in 0..<sides {
            let a = base+UInt32(i*(sides+1)+k), b = a+1, c = a+UInt32(sides+1), d = c+1
            mesh.indices += [a,b,d,a,d,c]
        }}
    }

    private mutating func eyes() {
        for side: Float in [-1,1] {
            let g = V(Self.eyeWay.x*side,Self.eyeWay.y,Self.eyeWay.z), c = V(Self.eye.x*side,Self.eye.y,Self.eye.z)
            let right = simd_normalize(simd_cross(V(0,1,0),g)), up = simd_cross(g,right)
            let base = UInt32(mesh.vertices.count), rings = 12, sides = 28
            // A little more than half the ball. Its middle lies under the skin.
            for j in 0...rings {
                let a = Float(j)/Float(rings)*1.62
                for k in 0...sides {
                    let b = 2 * .pi*Float(k)/Float(sides), q = V(sin(a)*cos(b),sin(a)*sin(b),cos(a))
                    let n = right*q.x+up*q.y+g*q.z
                    add(c-g*1.15+n*Self.eyeRadius,n,kind:22,bones:(3,3,0),colour:V(12,9,8),q.x*side,q.y)
                }
            }
            for j in 0..<rings {for k in 0..<sides {
                let a = base+UInt32(j*(sides+1)+k), b = a+1, c = a+UInt32(sides+1), d = c+1
                mesh.indices += [a,b,d,a,d,c]
            }}
            // The thin pale rim of the lids, drawn out to a point in front and behind.
            let count = 30, outline = (0...count).map {k -> V in
                let b = 2 * .pi*Float(k)/Float(count)
                let x = cos(b)*3.12, y = sin(b)*2.86*(1-0.05*cos(2*b))
                let z = (max(0,Self.eyeRadius*Self.eyeRadius-x*x-y*y)).squareRoot()
                return c-g*1.15+right*x+up*y+g*(z+0.02)
            }
            tube(outline,outline.map {_ in SIMD2(0.36,0.40)},up:{_ in g},sides:6,kind:21,bone:{_ in 3},colour:{_ in V(148,122,92)})
        }
    }

    private mutating func bill() {
        func half(_ upper: Bool) {
            let rings = 14, across = 10, base = UInt32(mesh.vertices.count), bone = upper ? 3 : 4
            for i in 0...rings {
                let t = Float(i)/Float(rings), long: Float = upper ? 17.0 : 15.6
                // Broad at the gape, slim from half way, and the upper one bends down over the lower at the tip.
                let z: Float = 27.2+long*t, wide: Float = (2.75*pow(1-t,0.80)+0.24)*(1-0.10*sin(.pi*t))
                let seam: Float = 30.75+0.35*t-(upper ? 0.9*pow(t,5) : 0)
                let high: Float = upper ? 2.35*pow(1-t,0.72)+0.22 : -(1.55*pow(1-t,0.66)+0.16)
                for k in 0...across {
                    let a = .pi*Float(k)/Float(across), ridge = pow(sin(a),0.86)
                    let p = V(cos(a)*wide,seam+high*ridge,z)
                    let n = simd_normalize(V(cos(a)/max(0.2,wide),sin(a)/high,upper ? 0.05+0.06*t : 0.03))
                    let c = simd_mix(V(62,51,45),V(33,28,27),V(repeating:Self.ease(0,0.5,t)))
                    add(p,n,kind:23,bones:(bone,bone,0),colour:c,open:0.72+0.28*Self.ease(0.02,0.2,t),t,sin(a))
                }
                // Its inner side, seen when it sings.
                for k in 0...3 {
                    let x = (1-2*Float(k)/3)*wide*0.93
                    add(V(x,seam+(upper ? 0.12 : -0.12),z),V(0,upper ? -1 : 1,0),kind:24,bones:(bone,bone,0),
                        colour:simd_mix(V(196,112,66),V(70,48,40),V(repeating:Self.ease(0.45,0.8,t))),open:0.25+0.6*t,t,0)
                }
            }
            let row = UInt32(across+1+4)
            for i in 0..<UInt32(rings) {
                for k in 0..<UInt32(across+4) where k != UInt32(across) {
                    let a = base+i*row+k, b = a+1, c = a+row, d = c+1
                    mesh.indices += [a,b,d,a,d,c]
                }
            }
        }
        half(true)
        half(false)
    }

    /// Thigh, shank and toes, each in the space of its own bone. A bone points along y from its joint,
    /// but a foot stands level over the middle of the twig: x along it and z ahead.
    private mutating func leg(_ side: Float) {
        let first = side < 0 ? Bone.leftThigh.rawValue : Bone.rightThigh.rawValue
        let skin = V(112,80,60), dark = V(80,55,41)
        // The feathered thigh, which hardly shows below the belly.
        tube((0...5).map {V(0,Self.thigh*Float($0)/5,0)},[4.4,4.9,4.2,3.1,2.0,1.1].map {SIMD2($0,$0)},up:{_ in V(0,0,1)},sides:10,kind:20,
             bone:{_ in first},colour:{_ in V(166,140,106)},open:{_ in 0.6})
        // The shank is thin and flat from side to side, with a knob at both ends.
        let n = 12
        tube((0...n).map {V(0,Self.shank*Float($0)/Float(n),0)},(0...n).map {i in
            let t = Float(i)/Float(n), top = (t-0.02)/0.07, end = (t-0.98)/0.06
            let knob: Float = 0.42*exp(-top*top)+0.26*exp(-end*end)
            return SIMD2(0.62+knob*0.8,0.86+knob)
        },up:{_ in V(0,0,1)},sides:10,kind:25,bone:{_ in first+1},colour:{i in simd_mix(dark,skin,V(repeating:Float(i)/Float(n)))})
        // Three toes ahead and a strong one behind, bent round the twig, joint by joint.
        let toes: [(turn: Float, spread: Float, thick: Float, way: Float)] = [(1.95,3.4*side,0.62,1),(2.25,0.5*side,0.68,1),(2.0,-2.6*side,0.60,1),(1.75,0.2*side,0.74,-1)]
        for toe in toes {
            let steps = 16, claw = 5
            var line: [V] = [], size: [SIMD2<Float>] = []
            for i in 0...steps {
                let t = Float(i)/Float(steps), a = toe.way*(0.02+toe.turn*t)
                // Pads swell between the joints.
                let swell: Float = 1+0.13*cos(t*8 * .pi)
                let r: Float = toe.thick*(1.06-0.30*t)*swell
                let out: Float = Self.twig+r*0.92+1.1*exp(-t*9)
                line.append(V(toe.spread*Self.ease(0,0.75,t),out*cos(a),out*sin(a)))
                size.append(SIMD2(r,r*1.05))
            }
            let last = line[steps], way = simd_normalize(last-line[steps-1])
            let out = simd_normalize(V(0,last.y,last.z))
            for i in 1...claw {
                // The claw starts level, then hooks into the bark.
                let t = Float(i)/Float(claw), long: Float = toe.way < 0 ? 5.6 : 4.0
                let hook: Float = 0.45*sin(t*2.6)-0.75*t*t
                line.append(last+way*(long*t)+out*hook)
                size.append(SIMD2(repeating:0.46*(1-t)+0.05))
            }
            tube(line,size,up:{i in simd_normalize(V(0,line[i].y,line[i].z))},sides:8,kind:25,bone:{_ in first+2},
                 colour:{i in i > steps ? V(58,42,34) : simd_mix(skin,dark,V(repeating:0.4*Float(i)/Float(steps)))})
        }
        // What joins the toes to the shank.
        tube([V(0,Self.twig+3.0,-1.0),V(0,Self.twig+1.7,-0.5),V(0,Self.twig+0.6,0)],[SIMD2(0.9,1.0),SIMD2(1.35,1.2),SIMD2(1.0,0.9)],up:{_ in V(0,0,1)},
             sides:8,kind:25,bone:{_ in first+2},colour:{_ in skin})
    }

    // MARK: Feathers of the body

    /// A place on the shut right wing: `u` millimetres back from the wrist, `degrees` up from level round the
    /// body, `lift` out from the plumage. And the way it looks there.
    static func seat(_ u: Float, _ degrees: Float, _ lift: Float) -> (V,V) {
        let phi = degrees * .pi/180, axis = along*(16-u), d = V(cos(phi),0,0)+back*sin(phi)
        // Behind the body the wings draw together over the tail.
        let own: Float = 23.6-14.7*ease(16,74,u)
        let skin: Float = form(axis) < 0 ? simd_distance(axis,reach(axis,d)) : 0
        let k: Float = 5, h = max(0,k-abs(own-skin))/k
        let r: Float = max(own,skin)+h*h*k*0.25
        let slant: Float = -0.10-0.25*ease(20,60,u)
        return (axis+d*(r+lift),simd_normalize(d+along*slant))
    }

    /// The way feathers lie: from the bill over the head and on to the tail.
    static func flow(_ p: V, _ n: V) -> V {
        let bill = V(0,31.5,31), from = simd_normalize(p-bill)
        let inward: Float = p.x > 0 ? -0.10 : 0.10
        let down = simd_normalize(V(inward,-0.12,0)-along)
        var d = simd_mix(down,from,V(repeating:ease(16,30,p.y)))
        // Round the eye they part.
        let e = V(eye.x*(p.x > 0 ? 1 : -1),eye.y,eye.z), away = p-e
        d += simd_normalize(away)*(1.2*exp(-simd_length_squared(away)/20))
        d -= n*simd_dot(d,n)
        return simd_normalize(d)
    }
    /// The length of a feather there: tiny about the bill and the eye, long and loose at the flank and the vent.
    static func length(_ p: V) -> Float {
        let s = simd_dot(p,along)
        var l = 3.0+5.0*ease(6,26,simd_distance(p,V(0,31.5,30)))
        l += 3.6*ease(26,8,p.y)
        l += 2.6*ease(-6,-24,s)
        let e = V(eye.x*(p.x > 0 ? 1 : -1),eye.y,eye.z)
        return min(l,1.5+0.55*max(0,simd_distance(p,e)-2.6))
    }

    private mutating func plumage() {
        struct Feather {var p, n, d: V; var long, own: Float}
        var all: [Feather] = []
        // Thrown one by one, each as far from the others as its length asks for. A grid finds the neighbours.
        var grid: [SIMD3<Int32>:[Int]] = [:]
        let cell: Float = 4
        var missed = 0
        while missed < 260 && all.count < 3400 {
            let z = between(-1,1), a = between(-.pi,.pi), r = (1-z*z).squareRoot()
            let p = Self.reach(Self.heart,V(r*cos(a),r*sin(a),z)), long = Self.length(p), gap = max(0.62,0.215*long)
            let e = V(Self.eye.x*(p.x > 0 ? 1 : -1),Self.eye.y,Self.eye.z)
            if simd_distance(p,e) < 3.5 || (p.z > 33.5 && simd_distance(V(0,p.y,0),V(0,31,0)) < 4) {continue}
            let k = SIMD3<Int32>((p/cell).rounded(.down))
            var free = true
            for x in -1...1 {for y in -1...1 {for w in -1...1 where free {
                for i in grid[k &+ SIMD3(Int32(x),Int32(y),Int32(w))] ?? [] where simd_distance(all[i].p,p) < gap {free = false;break}
            }}}
            if !free {missed += 1;continue}
            missed = 0
            let n = Self.normal(p)
            grid[k,default:[]].append(all.count)
            all.append(Feather(p:p,n:n,d:Self.flow(p,n),long:long*between(0.88,1.12),own:random.next()))
        }
        // The feathers of shoulder, breast and flank that lie over the rims of the shut wing and sink it into the coat.
        for side: Float in [-1,1] {
            func over(_ count: Int, u: (Float,Float), turn: (Float,Float), lift: (Float,Float), long: (Float,Float)) {
                for _ in 0..<count {
                    let (q,m) = Self.seat(between(u.0,u.1),between(turn.0,turn.1),between(lift.0,lift.1))
                    let p = V(q.x*side,q.y,q.z), n = V(m.x*side,m.y,m.z), d = Self.flow(p,n)
                    all.append(Feather(p:p,n:n,d:d,long:between(long.0,long.1),own:random.next()))
                }
            }
            over(74,u:(-7,17),turn:(54,86),lift:(1.6,3.6),long:(9,12))
            over(46,u:(-12,-3.5),turn:(-22,50),lift:(1.2,3.2),long:(8,10))
            over(46,u:(-4,26),turn:(-31,-17),lift:(0.6,1.8),long:(10,13))
        }
        // Neighbours go together, three feathers of twenty barbs to a clump.
        all.sort {a,b in
            func key(_ f: Feather) -> (Int,Int,Float) {
                let row = Int(((f.p.y+40)/9).rounded(.down)), t = atan2(f.p.x,f.p.z)
                return (row,Int(((t + .pi)/0.42).rounded(.down)),f.p.y)
            }
            return key(a) < key(b)
        }
        func put(_ list: [(root: V, tip: V, n: V, near: V, far: V, width: Float, own: Float)], _ bone: (V) -> (a: Int, b: Int, share: Float)) {
            guard let one = list.first else {return}
            var middle = V.zero, way = V.zero, widest: Float = 0
            // Barbs of all its feathers come early in the list, so that a part of it still covers the whole.
            let order = list.indices.sorted {($0*7919)%list.count < ($1*7919)%list.count}
            for i in 0..<Self.clump {
                guard i < order.count else {
                    strands += [UInt32](repeating:0,count:7)
                    continue
                }
                let s = list[order[i]], b = bone(s.root)
                func whole(_ v: V, _ reach: Float) -> SIMD3<Int16> {
                    SIMD3<Int16>(simd_clamp(v*(0.001/reach*32767),V(repeating:-32767),V(repeating:32767)))
                }
                let n = s.n/(abs(s.n.x)+abs(s.n.y)+abs(s.n.z))
                var q = SIMD2(n.x,n.y)
                if n.z < 0 {q = SIMD2((1-abs(n.y))*(n.x < 0 ? -1 : 1),(1-abs(n.x))*(n.y < 0 ? -1 : 1))}
                let open = UInt32((Self.openness(s.root,s.n)*127).rounded())
                let packed = UInt32(b.a) | UInt32(b.b) << 4 | UInt32((b.share*127).rounded()) << 8 | open << 15 | UInt32((s.own*255).rounded()) << 22
                strands += Strand(root:whole(s.root,Self.rootReach),tip:whole(s.tip-s.root,Self.tipReach),normal:SIMD2<Int8>(q*127),
                                  width:UInt16(s.width/2*65535),bones:packed,near:Self.colour(s.near),far:Self.colour(s.far)).words
                middle += s.root
                way += s.n
                widest = max(widest,s.width)
            }
            let b = bone(one.root)
            clumps.append(Clump(place:middle/Float(min(Self.clump,list.count))*0.001,way:way/Float(min(Self.clump,list.count)),width:widest*0.001,bones:Self.packed(b)))
        }
        var pile: [(root: V, tip: V, n: V, near: V, far: V, width: Float, own: Float)] = [], last = Int.min
        for f in all {
            let row = Int(((f.p.y+40)/9).rounded(.down))
            if pile.count > Self.clump-20 || row != last {
                put(pile,Self.bones)
                pile = []
            }
            last = row
            let side = simd_normalize(simd_cross(f.n,f.d)), c = Self.plume(f.p,f.own), face = Self.ease(24,30,f.p.y)
            // Each feather a shade of its own, dark and downy at the root, a little paler at the rim.
            let tone = 0.90+0.20*f.own, down = V(86,82,80)
            let stand = 0.20+0.10*f.own
            for k in 0..<20 {
                let t = (Float(k/2)+0.5+between(-0.35,0.35))/10, hand: Float = k%2 == 0 ? -1 : 1
                // Where the barb leaves the shaft, and how it bends towards the tip.
                let from = 0.06+0.66*t, open = 0.95-0.72*t
                let high: Float = f.long*stand*(from-0.72*from*from)-0.9
                var root: V = f.p+f.d*(f.long*from)
                root += f.n*high
                let reach: Float = f.long*(0.44-0.10*t)*between(0.88,1.1)
                var way = f.d*cos(open*0.62)+side*(hand*sin(open*0.62))
                way += V(between(-1,1),between(-1,1),between(-1,1))*0.10
                let rise: Float = reach*(0.10+0.10*between(-1,1))
                let tip: V = root+simd_normalize(way)*reach+f.n*rise
                let own = random.next(), pale = 0.94+0.16*own
                let clean: Float = max(face,0.45+0.55*Self.ease(0.0,0.5,t))
                let near: V = simd_mix(down,c*0.88,V(repeating:clean))*tone
                let width: Float = (0.34+0.20*Self.ease(4,10,f.long))*between(0.85,1.15), far: V = c*(tone*pale)
                pile.append((root,tip,f.n,near,far,width,own))
            }
        }
        put(pile,Self.bones)
        // The feathers of the thigh, in the space of its bone.
        for side in 0..<2 {
            let bone = side == 0 ? Bone.leftThigh.rawValue : Bone.rightThigh.rawValue
            for _ in 0..<3 {
                var list: [(root: V, tip: V, n: V, near: V, far: V, width: Float, own: Float)] = []
                for _ in 0..<Self.clump {
                    let t = between(0.1,0.92), a = between(-.pi,.pi), n = V(cos(a),0.1,sin(a)), r = 4.6*(1-0.72*t*t)
                    let root = V(n.x*r,Self.thigh*t,n.z*r), long = 4.5-2.4*t, own = random.next()
                    let tip: V = root+simd_normalize(V(n.x*0.32,1,n.z*0.32))*long, far: V = V(176,150,114)*(0.85+0.3*own)
                    list.append((root,tip,simd_normalize(n),V(112,96,76),far,0.5,own))
                }
                put(list) {_ in (bone,bone,0)}
            }
        }
        // A few bristles at the gape.
        var bristles: [(root: V, tip: V, n: V, near: V, far: V, width: Float, own: Float)] = []
        for side: Float in [-1,1] {for k in 0..<6 {
            let root = V(side*(3.0+0.25*Float(k)),31.2+0.5*Float(k%3),29.6-0.7*Float(k))
            let way = V(side*(1.5+0.2*Float(k)),-0.6-0.3*Float(k%3),4.0-0.25*Float(k)), black = V(40,30,26)
            bristles.append((root,root+way,V(side,0,0.2),black,black,0.11,0.5))
        }}
        put(bristles) {_ in (3,3,0)}
    }
}
