import Foundation
import simd

/// The right forelimb of a red squirrel at rest, and the left one as its mirror: skin, claws and
/// coat. ArmsModel.swift bends it.
///
/// Everything here is in hand space, in millimetres of a small squirrel until `finished`, where it
/// grows by `Paws.scale`. The palm lies over the origin, the bark is the plane z = 0, +Z leaves the
/// bark, +Y runs up the trunk, and the thumb of the right hand is at -X.
///
/// Every triangle carries one material, so interpolating `position.w` is safe:
/// 2 skin under fur, 3 claw, 4 bare pad. `normal.w` is how open the place is. `uv.x` holds two bones
/// and the share of the second, `uv.y` runs 0 shoulder, 1 elbow, 2 wrist, 3 knuckles, 4 finger tip.
/// On skin `uvAux` is its place on the arm laid out straight, see `laid`.
/// On claws `uvAux.x` runs round and `uvAux.y` from root to point.
enum Paws {
    typealias V = SIMD3<Float>
    static let triangleLimit = 18_000
    /// Metres in a unit of this file.
    static let scale: Float = 0.00125

    // MARK: - Small maths

    static func ramp(_ a: Float, _ b: Float, _ v: Float) -> Float {
        let t = min(1,max(0,(v-a)/(b-a)))
        return t*t*(3-2*t)
    }
    static func mix(_ a: Float, _ b: Float, _ t: Float) -> Float {a+(b-a)*t}
    static func mix(_ a: V, _ b: V, _ t: Float) -> V {a+(b-a)*t}
    static func unit(_ v: V, _ other: V = V(0,1,0)) -> V {
        let l = simd_length(v)
        return l > 1e-7 ? v/l : other
    }
    private static func smin(_ a: Float, _ b: Float, _ k: Float) -> Float {
        let h = max(k-abs(a-b),0)/k
        return min(a,b)-h*h*k*0.25
    }
    private static func hash(_ x: Int32, _ y: Int32, _ z: Int32) -> Float {
        var h = UInt32(bitPattern: x &* 374_761_393 &+ y &* 668_265_263 &+ z &* 1_274_126_177)
        h = (h ^ (h >> 13)) &* 1_103_515_245
        h ^= h >> 16
        return Float(h & 0xFFFF)/65535
    }
    private static func noise(_ p: V) -> Float {
        let base = p.rounded(.down), f = p-base
        let u = f*f*(V(repeating:3)-2*f)
        let x = Int32(base.x), y = Int32(base.y), z = Int32(base.z)
        func c(_ i: Int32, _ j: Int32, _ k: Int32) -> Float {hash(x+i,y+j,z+k)*2-1}
        return mix(mix(mix(c(0,0,0),c(1,0,0),u.x),mix(c(0,1,0),c(1,1,0),u.x),u.y),
                   mix(mix(c(0,0,1),c(1,0,1),u.x),mix(c(0,1,1),c(1,1,1),u.x),u.y),u.z)
    }
    private struct Random {
        var state: UInt64
        mutating func next() -> Float {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            z ^= z >> 31
            return Float(z >> 40)/16_777_216
        }
        mutating func signed() -> Float {next()*2-1}
    }
    private static func sphere(_ p: V, _ c: V, _ r: Float) -> Float {simd_length(p-c)-r}
    private static func ellipsoid(_ p: V, _ c: V, _ r: V) -> Float {
        let q = p-c, k0 = simd_length(q/r), k1 = simd_length(q/(r*r))
        return k1 > 1e-9 ? k0*(k0-1)/k1 : -r.min()
    }
    private static func cone(_ p: V, _ a: V, _ b: V, _ ra: Float, _ rb: Float) -> Float {
        let ab = b-a, t = min(1,max(0,simd_dot(p-a,ab)/simd_length_squared(ab)))
        return simd_length(p-a-ab*t)-mix(ra,rb,t)
    }
    /// The middle joint of two bones. A reach beyond both stretches them a little.
    static func joint(_ root: V, _ end: V, _ one: Float, _ two: Float, towards pole: V) -> V {
        let line = end-root, d = max(1e-5,simd_length(line)), along = line/d
        let k = max(1,d/(one+two)*1.002), a = one*k, b = two*k
        let x = min(a,max(-a,(a*a-b*b+d*d)/(2*d)))
        return root+along*x+unit(pole-along*simd_dot(pole,along),V(0,0,1))*max(0,a*a-x*x).squareRoot()
    }

    // MARK: - Build

    struct Digit {
        /// Knuckle, middle joint, last joint, middle of the pad, and the claw's point.
        let knuckle, middle, last, pad, tip: V
        let heading: V
        let thick: Float
        let claw: (V,V,V,V)
        var lengths: (Float,Float) {(simd_distance(knuckle,middle),simd_distance(middle,last))}
        func clawAt(_ t: Float) -> V {
            let s = 1-t
            return claw.0*(s*s*s)+claw.1*(3*s*s*t)+claw.2*(3*s*t*t)+claw.3*(t*t*t)
        }
    }
    static let palmHigh: Float = 2.3
    static let wrist = V(0.6,-11.8,6.4)
    static let elbow = wrist+unit(V(0.20,-0.94,0.24))*46
    static let shoulder = elbow+unit(V(-0.52,-0.70,0.36))*45
    /// Behind the shoulder the arm runs back into the body, out of the picture.
    static let flank = shoulder+V(3,-30,3)
    static let girth: Float = 0.86
    static let thumb = (V(-3.9,-4.6,palmHigh-0.2),V(-6.6,-1.9,1.5))
    /// Where the four fingers leave the hand: the far end of its own bone.
    static let crown = V(0,4.2,palmHigh+1.1)
    /// Second to fifth digit. The fourth reaches furthest.
    static let digits: [Digit] = {
        let places: [(Float,Float,Float,Float)] = [(-3.9,3.0,-0.42,0.88),(-1.35,4.9,-0.12,1.0),(1.4,4.8,0.15,1.05),(4.0,2.5,0.47,0.85)]
        let slim: Float = 1.0, long: Float = 1.26
        return places.map {x,y,turn,size in
            let heading = V(sin(turn),cos(turn),0), r = 1.18*slim*(0.94+0.06*size)
            let knuckle = V(x,y,palmHigh+1.25-abs(x)*0.14)
            let one = 8.6*size*long, two = 5.8*size*long, three = 3.4*size
            let pad = V(knuckle.x,knuckle.y,0)+heading*((one+two+three)*0.945)+V(0,0,r*0.94)
            let last = pad-heading*(three*cos(0.46))+V(0,0,three*sin(0.46))
            let middle = joint(knuckle,last,one,two,towards:V(0,0,1))
            let c: Float = 1.18, start = pad-heading*0.35+V(0,0,r*0.62)
            let end = V(pad.x,pad.y,-0.2)+heading*(r+2.75*c)
            let c1 = start+heading*(2.5*c)+V(0,0,1.75*c), c2 = end+heading*0.55+V(0,0,2.5*c)
            return Digit(knuckle:knuckle,middle:middle,last:last,pad:pad,tip:end,heading:heading,thick:slim*(0.94+0.06*size),claw:(start,c1,c2,end))
        }
    }()

    // MARK: - Bones

    static let bones = 16, upper = 0, fore = 1, hand = 2, chest = 15
    static func finger(_ digit: Int, _ part: Int) -> Int {3+digit*3+part}
    /// The resting skeleton of one side, in metres.
    static func rest(side: Float) -> [SquirrelRig.Segment] {
        let z = V(0,0,1)
        func at(_ p: V) -> V {V(p.x*side,p.y,p.z)*scale}
        var all = [SquirrelRig.Segment(a:at(shoulder),b:at(elbow),up:z),SquirrelRig.Segment(a:at(elbow),b:at(wrist),up:z),
                   SquirrelRig.Segment(a:at(wrist),b:at(crown),up:z)]
        for d in digits {
            all += [SquirrelRig.Segment(a:at(d.knuckle),b:at(d.middle),up:z),SquirrelRig.Segment(a:at(d.middle),b:at(d.last),up:z),
                    SquirrelRig.Segment(a:at(d.last),b:at(d.pad),up:z)]
        }
        all.append(SquirrelRig.Segment(a:at(flank),b:at(shoulder),up:z))
        return all
    }
    /// The nearest bone, how far along the arm it is there, and how much of its neighbour bends with it.
    private struct Place {var first = 0, second = 0; var share: Float = 0, along: Float = 0
        var packed: Float {Float(first+32*second)+min(1,max(0,share))*0.9}
    }
    private static let lines: [(a: V, b: V, r: Float, bone: Int, before: Int, after: Int, from: Float, to: Float, soft: (Float,Float))] = {
        var all: [(a: V, b: V, r: Float, bone: Int, before: Int, after: Int, from: Float, to: Float, soft: (Float,Float))] = [
            (flank,shoulder,7.4,chest,chest,upper,0,0,(1,8)),(shoulder,elbow,6,upper,chest,fore,0,1,(8,9)),(elbow,wrist,3.4,fore,upper,hand,1,2,(9,4.5))]
        for (i,d) in digits.enumerated() {
            let root = wrist+V(Float(i)*1.25-1.9,1.6,-0.2)
            all.append((root,d.knuckle,1.7,hand,fore,finger(i,0),2,3,(4.5,2.4)))
            all.append((d.knuckle,d.middle,1.25,finger(i,0),hand,finger(i,1),3,3.45,(2.4,1.7)))
            all.append((d.middle,d.last,1.05,finger(i,1),finger(i,0),finger(i,2),3.45,3.8,(1.7,1.3)))
            all.append((d.last,d.pad+d.heading*1.2,1,finger(i,2),finger(i,1),finger(i,2),3.8,4,(1.3,1)))
        }
        all.append((thumb.0,thumb.1,1.1,hand,hand,hand,2.5,3.2,(1,1)))
        return all
    }()
    private static func place(_ p: V) -> Place {
        var best = Float.infinity, found = 0, at: Float = 0
        for (i,l) in lines.enumerated() {
            let line = l.b-l.a, t = min(1,max(0,simd_dot(p-l.a,line)/simd_length_squared(line)))
            let d = simd_distance(p,l.a+line*t)-l.r
            if d < best {(best,found,at) = (d,i,t)}
        }
        let l = lines[found], long = simd_distance(l.a,l.b)
        var made = Place(first:l.bone,second:l.bone,share:0,along:mix(l.from,l.to,at))
        let near = at*long, far = (1-at)*long
        if near < l.soft.0 && l.before != l.bone && near <= far {
            (made.second,made.share) = (l.before,0.5*(1-ramp(0,l.soft.0,near)))
        } else if far < l.soft.1 && l.after != l.bone {
            (made.second,made.share) = (l.after,0.5*(1-ramp(0,l.soft.1,far)))
        }
        return made
    }

    /// The arm laid out straight, for the coat drawn on its skin: across, out of its back, and along
    /// from the shoulder to the finger tips. Neighbouring bones run into each other softly.
    private static let chart: [(a: V, b: V, way: V, side: V, from: V)] = {
        func bone(_ a: V, _ b: V, _ from: V) -> (a: V, b: V, way: V, side: V, from: V) {
            let way = unit(b-a)
            return (a,b,way,unit(simd_cross(way,V(0,0,1))),from)
        }
        let one = simd_distance(shoulder,elbow), two = one+simd_distance(elbow,wrist), three = two+simd_distance(wrist,crown)
        var all = [bone(flank,shoulder,V(0,0,-simd_distance(flank,shoulder))),bone(shoulder,elbow,.zero),bone(elbow,wrist,V(0,0,one)),
                   bone(wrist,crown,V(0,0,two))]
        for d in digits {all.append(bone(d.knuckle,d.knuckle+d.heading*18,V(d.knuckle.x,d.knuckle.z-crown.z,three+d.knuckle.y-crown.y)))}
        return all
    }()
    private static func laid(_ p: V) -> V {
        var sum = V.zero, all: Float = 0
        for l in chart {
            let line = l.b-l.a, t = min(1,max(0,simd_dot(p-l.a,line)/simd_length_squared(line)))
            let d = simd_length_squared(p-l.a-line*t)+0.4, w = 1/(d*d*d), q = p-l.a
            sum += (l.from+V(simd_dot(q,l.side),simd_dot(q,simd_cross(l.side,l.way)),simd_dot(q,l.way)))*w
            all += w
        }
        return sum/all
    }
    /// Two of its lengths in one number, a hundredth of a unit apart.
    private static func paired(_ q: V) -> Float {
        func step(_ v: Float) -> Float {min(4095,max(0,((v+20.48)*100).rounded()))}
        return step(q.x)+4096*step(q.y)
    }

    // MARK: - Shape

    private static func fingers(_ p: V) -> Float {
        var d = Float.infinity
        for f in digits {
            let r = f.thick
            if simd_distance(p,f.middle) > 24 {continue}
            var t = cone(p,f.knuckle,f.middle,1.34*r,1.12*r)
            t = smin(t,cone(p,f.middle,f.last,1.12*r,0.96*r),0.6)
            t = smin(t,cone(p,f.last,f.pad,0.98*r,1.04*r),0.6)
            t = smin(t,sphere(p,f.middle+V(0,0,0.03),1.13*r),0.9)
            t = smin(t,ellipsoid(p,f.pad+V(0,0,-0.10),V(1.12,1.22,1.04)*r),0.6)
            d = min(d,t)
        }
        return d
    }
    private static func palm(_ p: V) -> Float {
        var d = Float.infinity
        for (i,f) in digits.enumerated() {
            let root = wrist+V(Float(i)*1.25-1.9,1.6,-0.2)
            let c = cone(p,root,f.knuckle,1.95,1.56)
            d = i == 0 ? c : smin(d,c,1.4)
        }
        d = smin(d,ellipsoid(p,V(0,-3.4,palmHigh),V(4.5,6.4,2.3)),1.6)
        for q in [V(-2.9,2.6,palmHigh-0.75),V(0,4.0,palmHigh-0.75),V(3.0,2.4,palmHigh-0.75),V(-2.5,-6.6,palmHigh),V(2.8,-7.2,palmHigh)] {
            d = smin(d,sphere(p,q,1.6),0.7)
        }
        return smin(d,cone(p,thumb.0,thumb.1,1.3,0.92),1.0)
    }
    private static func arm(_ p: V) -> Float {
        let way = unit(wrist-elbow), up = unit(elbow-shoulder), side = unit(simd_cross(way,V(0,0,1)))
        // Two bones side by side keep the wrist broader than deep; the muscle sits near the elbow.
        var d = cone(p,wrist+side*1.2,elbow+side*0.9,2.7*girth,4.5*girth)
        d = smin(d,cone(p,wrist-side*1.2,elbow-side*0.6,2.65*girth,4.3*girth),2)
        d = smin(d,ellipsoid(p,elbow+way*9.5-V(0,0,0.5),V(5.0,10.5,5.2)*girth),4)
        // The point of the elbow stands out behind.
        d = smin(d,sphere(p,elbow-way*1.8+up*0.8,4.0*girth),2.2)
        d = smin(d,cone(p,elbow,shoulder,4.9*girth,5.9*girth),4)
        return smin(d,cone(p,shoulder,flank,5.9*girth,6.6*girth),6)
    }
    private static func distance(_ p: V) -> Float {
        smin(smin(palm(p),fingers(p),0.9),arm(p),2.6)
    }
    private static func normal(_ p: V, _ e: Float = 0.15) -> V {
        let a = V(1,-1,-1), b = V(-1,-1,1), c = V(-1,1,-1), d = V(1,1,1)
        let g = a*distance(p+a*e)+b*distance(p+b*e)+c*distance(p+c*e)+d*distance(p+d*e)
        return unit(g,V(0,0,1))
    }
    /// Neighbouring fingers, the hand and the bark all close a place to the sky.
    private static func openness(_ p: V, _ n: V) -> Float {
        var shade: Float = 0
        for (reach,weight) in [(Float(0.9),Float(0.30)),(2.2,0.18),(5.0,0.08)] {
            let q = p+n*reach
            shade += max(0,reach-min(distance(q),q.z))*weight
        }
        return max(0.12,1-min(0.85,shade))
    }
    /// The way the coat lies: from the shoulder to the claws.
    private static func flow(_ p: V) -> V {
        var sum = V.zero
        for l in lines where l.bone != hand || l.to <= 3 {
            let line = l.b-l.a, t = min(1,max(0,simd_dot(p-l.a,line)/simd_length_squared(line)))
            let d = max(0.2,simd_distance(p,l.a+line*t)-l.r)
            sum += unit(line)/(d*d+0.3)
        }
        return unit(sum)
    }

    private struct Net {var points: [V] = [], normals: [V] = [], indices: [UInt32] = []}
    /// Surface nets on a regular grid, eased on to the shape.
    private static func net(_ low: V, _ high: V, _ step: Float, _ f: (V) -> Float) -> Net {
        let n = SIMD3<Int>(Int((high.x-low.x)/step)+2,Int((high.y-low.y)/step)+2,Int((high.z-low.z)/step)+2)
        var field = [Float](repeating:1e9,count:n.x*n.y*n.z), cell = [Int32](repeating:-1,count:n.x*n.y*n.z)
        // Blocks that the surface cannot reach are passed over after one look.
        let block = 5
        for z0 in stride(from:0,to:n.z,by:block) {for y0 in stride(from:0,to:n.y,by:block) {for x0 in stride(from:0,to:n.x,by:block) {
            let middle = low+(V(Float(x0),Float(y0),Float(z0))+V(repeating:Float(block-1)/2))*step, d = f(middle)
            let far = abs(d) > Float(block)*step*1.15+0.4
            for z in z0..<min(n.z,z0+block) {for y in y0..<min(n.y,y0+block) {for x in x0..<min(n.x,x0+block) {
                field[x+n.x*(y+n.y*z)] = far ? d : f(low+V(Float(x),Float(y),Float(z))*step)
            }}}
        }}}
        var made = Net()
        let steps = [1,n.x,n.x*n.y]
        for z in 0..<n.z-1 {for y in 0..<n.y-1 {for x in 0..<n.x-1 {
            let i = x+n.x*(y+n.y*z)
            var sum = V.zero, count: Float = 0
            for c in 0..<8 {
                let from = i+(c&1)+((c>>1)&1)*n.x+(c>>2)*n.x*n.y, a = field[from]
                for k in 0..<3 where c & (1<<k) == 0 {
                    let b = field[from+steps[k]]
                    if (a < 0) == (b < 0) {continue}
                    var p = V(Float(c&1),Float((c>>1)&1),Float(c>>2))
                    p[k] += a/(a-b)
                    sum += p
                    count += 1
                }
            }
            if count == 0 {continue}
            cell[i] = Int32(made.points.count)
            made.points.append(low+(V(Float(x),Float(y),Float(z))+sum/count)*step)
        }}}
        for z in 1..<n.z-1 {for y in 1..<n.y-1 {for x in 1..<n.x-1 {
            let i = x+n.x*(y+n.y*z)
            for k in 0..<3 {
                let a = field[i] < 0
                if a == (field[i+steps[k]] < 0) {continue}
                let u = steps[(k+1)%3], v = steps[(k+2)%3]
                let ring = [cell[i-u-v],cell[i-v],cell[i],cell[i-u]]
                guard ring.allSatisfy({$0 >= 0}) else {continue}
                let q = (a ? ring : ring.reversed()).map {UInt32($0)}
                made.indices += [q[0],q[1],q[2],q[0],q[2],q[3]]
            }
        }}}
        for i in made.points.indices {
            for _ in 0..<2 {
                let p = made.points[i]
                made.points[i] = p-normal(p)*max(-0.4*step,min(0.4*step,distance(p)))
            }
        }
        made.normals = made.points.map {normal($0)}
        return made
    }
    /// Skin of both the coarse arm and the fine hand. Hair grows from it.
    private static let skin: Net = {
        let cut: Float = -14
        var all = Net()
        let low = simd_min(shoulder,elbow)-V(30,40,12), high = simd_max(shoulder,elbow)+V(12,0,28)
        let parts = [net(V(low.x,low.y,-1),V(high.x,cut+3,high.z),1.5) {max(distance($0),$0.y-(cut+0.8))},
                     net(V(-17,cut-1.5,-0.9),V(18,27,wrist.z+6),0.60) {max(distance($0),cut-$0.y)}]
        for part in parts {
            let first = UInt32(all.points.count)
            all.points += part.points
            all.normals += part.normals
            all.indices += part.indices.map {$0+first}
        }
        return all
    }()
    private static func bare(_ p: V, _ n: V, _ along: Float) -> Bool {
        if along > 2.05 && n.z < -0.62 && p.z < 3.0 && simd_distance(p,thumb.1) > 3 {return true}
        return digits.contains {simd_distance(p,$0.clawAt(0.08)) < 0.95*$0.thick}
    }

    // MARK: - Skin and claws

    static func make(side: Float) -> OakMesh {
        var mesh = OakMesh()
        let net = skin
        func place(_ v: V) -> V {V(v.x*side,v.y,v.z)}
        var known = [Int:UInt32]()
        func vertex(_ i: Int, _ pad: Bool) -> UInt32 {
            if let made = known[i*2+(pad ? 1 : 0)] {return made}
            let p = net.points[i], n = net.normals[i], at = Self.place(p)
            let made = UInt32(mesh.vertices.count), flat = laid(p)
            mesh.vertices.append(OakVertex(place(p)*scale,place(n),SIMD2(at.packed,at.along),material:pad ? 4 : 2,
                                           occlusion:openness(p,n),aux:SIMD2(paired(flat),flat.z)))
            known[i*2+(pad ? 1 : 0)] = made
            return made
        }
        for t in stride(from:0,to:net.indices.count,by:3) {
            let i = (0..<3).map {Int(net.indices[t+$0])}
            let p = (net.points[i[0]]+net.points[i[1]]+net.points[i[2]])/3, n = unit(net.normals[i[0]]+net.normals[i[1]]+net.normals[i[2]])
            let pad = bare(p,n,Self.place(p).along)
            let face = simd_cross(net.points[i[1]]-net.points[i[0]],net.points[i[2]]-net.points[i[0]])
            let turned = (simd_dot(face,n) < 0) != (side < 0)
            mesh.indices += turned ? [vertex(i[0],pad),vertex(i[2],pad),vertex(i[1],pad)] : [vertex(i[0],pad),vertex(i[1],pad),vertex(i[2],pad)]
        }
        // Claws: flattened from side to side, deep at the root, drawn to a point.
        for (index,d) in digits.enumerated() {
            let rings = 14, sides = 10, across = unit(simd_cross(d.heading,V(0,0,1))), first = UInt32(mesh.vertices.count)
            let bone = Float(finger(index,2)*33)
            for j in 0..<rings {
                let t = Float(j)/Float(rings), c = d.clawAt(t), way = unit(d.clawAt(min(1,t+0.02))-d.clawAt(max(0,t-0.02)))
                let up = unit(simd_cross(across,way)), taper = pow(1-t,0.66)*min(1,0.72+t*3)
                let wide = 0.54*taper*d.thick+0.01, deep = 0.98*taper*d.thick+0.01
                for k in 0..<sides {
                    let u = Float(k)/Float(sides)*2 * .pi, x = cos(u), y = sin(u)
                    let p = c+across*(x*wide*(1-0.38*max(0,y)))+up*(y*deep*(y < 0 ? 0.84 : 1))
                    mesh.vertices.append(OakVertex(place(p)*scale,place(unit(across*(x/wide)+up*(y/deep))),SIMD2(bone,4),material:3,
                                                   occlusion:mix(0.55,1,ramp(0,0.3,t)),aux:SIMD2(abs(Float(k)/Float(sides)*2-1),t)))
                }
            }
            mesh.vertices.append(OakVertex(place(d.tip)*scale,place(d.heading),SIMD2(bone,4),material:3,occlusion:0.6,aux:SIMD2(0.5,1)))
            let point = UInt32(mesh.vertices.count-1)
            for j in 0..<rings {for k in 0..<sides {
                let a = first+UInt32(j*sides+k), b = first+UInt32(j*sides+(k+1)%sides), c = a+UInt32(sides), e = b+UInt32(sides)
                let list = j == rings-1 ? [a,b,point] : [a,b,e,a,e,c]
                mesh.indices += side > 0 ? list : Array(list.reversed())
            }}
        }
        return mesh
    }

    // MARK: - Coat

    private static func srgb(_ r: Float, _ g: Float, _ b: Float) -> V {V(r,g,b)/255}
    /// Small tufts that stand out of the coat, as `Strand` in Fur.h has them. The coat itself is drawn on
    /// the skin (Coat.ktx); a tuft is a narrow strip of Locks.ktx, some fifteen hairs wide. They give the
    /// coat its depth and break its outline. `long` ones lie on the arm and have more joints than those of
    /// the hand and the fingers.
    struct Coat {var short: [SquirrelRig.Strand] = [], long: [SquirrelRig.Strand] = []}
    /// The widest tuft, in metres: ArmCorner in Arms.h.
    static let widest: Float = 0.0016
    static func coat(side: Float) -> Coat {
        let net = skin
        var random = Random(state:side > 0 ? 0x5C1_0B5 : 0xA11_CE5)
        let places = net.points.map {place($0)}
        // Tufts to a square unit from shoulder to finger tip.
        func table(_ v: [Float], _ a: Float) -> Float {
            let x = min(3.999,max(0,a)), i = Int(x)
            return mix(v[i],v[i+1],x-Float(i))
        }
        var sums: [Float] = [], total: Float = 0
        for t in stride(from:0,to:net.indices.count,by:3) {
            let a = Int(net.indices[t]), b = Int(net.indices[t+1]), c = Int(net.indices[t+2])
            let area = simd_length(simd_cross(net.points[b]-net.points[a],net.points[c]-net.points[a]))*0.5
            let along = (places[a].along+places[b].along+places[c].along)/3
            // The cut faces where the two nets meet lie inside the arm.
            let middle = (net.points[a]+net.points[b]+net.points[c])/3
            let inside = distance(middle) < -0.3
            total += inside ? 0 : area*table([0.60,1.05,1.9,3.0,3.6],along)*(along < 0.01 ? 0.5 : 1)
            sums.append(total)
        }
        struct Lock {var strand: SquirrelRig.Strand; var along: Float}
        var short: [Lock] = [], long: [Lock] = []
        let count = Int(total)
        var t = 0
        for i in 0..<count {
            let target = (Float(i)+random.next())/Float(count)*total
            while t < sums.count-1 && sums[t] < target {t += 1}
            let ia = Int(net.indices[t*3]), ib = Int(net.indices[t*3+1]), ic = Int(net.indices[t*3+2])
            let q = random.next().squareRoot(), r = random.next(), wa = 1-q, wb = q*(1-r), wc = q*r
            let p = net.points[ia]*wa+net.points[ib]*wb+net.points[ic]*wc
            let n = unit(net.normals[ia]*wa+net.normals[ib]*wb+net.normals[ic]*wc)
            let at = place(p), a = at.along
            if bare(p,n,a) {continue}
            let f = flow(p), way = unit(f-n*simd_dot(f,n),f), across = simd_cross(n,way)
            // Length and lean change over a few millimetres, not from tuft to tuft.
            let swirl = noise(p*0.21+V(7,3,1)), long_ = noise(p*0.27+V(1,9,4)), up = noise(p*0.33+V(5,2,8))
            let stray = random.next() > 0.92
            var reach = table([4.6,4.4,2.7,1.6,1.05],a)*(1+0.28*long_)*(0.86+0.28*random.next())
            // Longer and looser behind the elbow, and a small ruffle where the wrist bends.
            let elbow_ = exp(-(a-0.95)*(a-0.95)*18), wrist_ = exp(-(a-2)*(a-2)*60)
            reach *= 1+0.30*elbow_+0.12*wrist_
            if stray {reach *= 1.25}
            let lift = table([0.17,0.16,0.13,0.13,0.15],a)*(1+0.75*up+0.7*elbow_+0.6*wrist_)*(0.7+0.6*random.next())*(stray ? 1.7 : 1)
            let lean = unit(way+n*lift+across*(swirl*0.26+random.signed()*0.09))
            var tip = lean*reach
            // Hair is pressed flat along the bark. It does not grow into it.
            let end = p+tip
            if end.z < 0.15 {tip.z += min(0.15-end.z,reach*0.8)}

            let (root,far) = dye(a,across:n.z)
            let shade = 1+random.signed()*0.10
            let o = octahedron(V(n.x*side,n.y,n.z))
            let foot = V((p.x-n.x*0.10)*side,p.y-n.y*0.10,p.z-n.z*0.10)*scale/SquirrelRig.room
            let way_ = V(tip.x*side,tip.y,tip.z)*scale/SquirrelRig.reach
            func whole(_ v: Float) -> Int16 {Int16((min(1,max(-1,v))*32767).rounded())}
            func byte(_ v: Float) -> UInt32 {UInt32(min(255,max(0,(v*255).rounded())))}
            func turn(_ v: Float) -> UInt16 {UInt16(UInt8(bitPattern:Int8((min(1,max(-1,v))*127).rounded())))}
            let width = table([0.66,0.62,0.48,0.37,0.28],a)*(0.80+0.40*random.next())*scale
            let arch = reach*(0.03+0.05*random.next())*scale
            // A hair near a joint takes the bend of the skin its tip lies on.
            let there = place(p+tip)
            let tipShare = there.first == at.first && there.second == at.second ? there.share
                : there.first == at.second ? 1-(there.second == at.first ? there.share : 0) : at.share
            let strand = SquirrelRig.Strand(x:whole(foot.x),y:whole(foot.y),z:whole(foot.z),normal:turn(o.x)|turn(o.y)<<8,
                tipX:whole(way_.x),tipY:whole(way_.y),tipZ:whole(way_.z),width:UInt16(min(65535,max(0,width/widest*65535))),
                bones:UInt32(at.first)|UInt32(at.second)<<5|(byte(at.share)>>1)<<10|(byte(tipShare)>>1)<<17|(byte(arch/SquirrelRig.highest)>>3)<<24|(stray ? 1 : 0)<<30,
                root:byte(root.x*shade)|byte(root.y*shade)<<8|byte(root.z*shade)<<16|byte(openness(p,n))<<24,
                tip:byte(far.x*shade)|byte(far.y*shade)<<8|byte(far.z*shade)<<16|byte(random.next())<<24)
            if a < 2.05 {long.append(Lock(strand:strand,along:a))} else {short.append(Lock(strand:strand,along:a))}
        }
        // From the claws back to the shoulder: each hair lies over the ones before it.
        func ordered(_ list: [Lock]) -> [SquirrelRig.Strand] {
            list.enumerated().sorted {($0.element.along,$0.offset) > ($1.element.along,$1.offset)}.map(\.element.strand)
        }
        return Coat(short:ordered(short),long:ordered(long))
    }
    /// The hair's colour near the root and further out: red-brown on the arm, browner and darker towards the
    /// claws, paler on the inner side. armDye in Arms.h is the same for the coat on the skin.
    private static func dye(_ a: Float, across: Float) -> (V,V) {
        let hand = ramp(1.75,3.3,a)
        let root = mix(srgb(66,47,38),srgb(48,38,33),hand)
        var far = mix(srgb(140,88,64),srgb(92,68,55),hand)
        far = mix(far,srgb(168,142,116),0.55*ramp(-0.15,-0.8,across)*ramp(2.0,0.9,a))
        return (root,far)
    }
    private static func octahedron(_ d: V) -> SIMD2<Float> {
        var p = SIMD2(d.x,d.y)/(abs(d.x)+abs(d.y)+abs(d.z))
        if d.z < 0 {p = SIMD2((1-abs(p.y))*(p.x < 0 ? -1 : 1),(1-abs(p.x))*(p.y < 0 ? -1 : 1))}
        return p
    }
}
