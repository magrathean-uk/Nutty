import Foundation
import simd

// Sculpts the squirrel of the app icon from signed distance shapes, meshes it with surface nets,
// colours and grooms it by functions of place, and writes Assets/Squirrel.bin.
// Run Tools/squirrel-bake.sh after any change here or in Sources/SquirrelRig.swift.

typealias V = SIMD3<Float>
typealias V2 = SIMD2<Float>
typealias Rig = SquirrelRig

// MARK: - Small maths

func ramp(_ a: Float, _ b: Float, _ v: Float) -> Float {
    let t = min(1,max(0,(v-a)/(b-a)))
    return t*t*(3-2*t)
}
func mix(_ a: Float, _ b: Float, _ t: Float) -> Float {a+(b-a)*t}
func mix(_ a: V, _ b: V, _ t: Float) -> V {a+(b-a)*t}
func unit(_ v: V, _ other: V = V(0,1,0)) -> V {
    let l = simd_length(v)
    return l > 1e-7 ? v/l : other
}
func smin(_ a: Float, _ b: Float, _ k: Float) -> Float {
    let h = max(k-abs(a-b),0)/k
    return min(a,b)-h*h*k*0.25
}
func smax(_ a: Float, _ b: Float, _ k: Float) -> Float {-smin(-a,-b,k)}

func hash(_ x: Int32, _ y: Int32, _ z: Int32) -> Float {
    var h = UInt32(bitPattern: x &* 374_761_393 &+ y &* 668_265_263 &+ z &* 1_274_126_177)
    h = (h ^ (h >> 13)) &* 1_103_515_245
    h ^= h >> 16
    return Float(h & 0xFFFF)/65535
}
func noise(_ p: V) -> Float {
    let base = p.rounded(.down), f = p-base
    let u = f*f*(V(repeating:3)-2*f)
    let x = Int32(base.x), y = Int32(base.y), z = Int32(base.z)
    func c(_ i: Int32, _ j: Int32, _ k: Int32) -> Float {hash(x+i,y+j,z+k)*2-1}
    return mix(mix(mix(c(0,0,0),c(1,0,0),u.x),mix(c(0,1,0),c(1,1,0),u.x),u.y),
               mix(mix(c(0,0,1),c(1,0,1),u.x),mix(c(0,1,1),c(1,1,1),u.x),u.y),u.z)
}

struct Random {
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

// MARK: - Distance shapes

func sphere(_ p: V, _ c: V, _ r: Float) -> Float {simd_length(p-c)-r}
func ellipsoid(_ p: V, _ c: V, _ r: V) -> Float {
    let q = p-c, k0 = simd_length(q/r), k1 = simd_length(q/(r*r))
    return k1 > 1e-9 ? k0*(k0-1)/k1 : -r.min()
}
/// A segment with a radius at each end.
func cone(_ p: V, _ a: V, _ b: V, _ ra: Float, _ rb: Float) -> Float {
    let ab = b-a, t = min(1,max(0,simd_dot(p-a,ab)/simd_length_squared(ab)))
    return simd_length(p-a-ab*t)-mix(ra,rb,t)
}
func polygon(_ p: V2, _ v: [V2]) -> Float {
    var d = simd_length_squared(p-v[0]), s: Float = 1
    var j = v.count-1
    for i in v.indices {
        let e = v[j]-v[i], w = p-v[i]
        let b = w-e*min(1,max(0,simd_dot(w,e)/simd_length_squared(e)))
        d = min(d,simd_length_squared(b))
        let c = (p.y >= v[i].y, p.y < v[j].y, e.x*w.y > e.y*w.x)
        if (c.0 && c.1 && c.2) || (!c.0 && !c.1 && !c.2) {s = -s}
        j = i
    }
    return s*d.squareRoot()
}

// MARK: - The head (head units)

/// Below this the front of the eye's opening; above one outside it.
func egg(_ dx: Float, _ dy: Float, _ side: Float) -> Float {
    // Tipped a little, the top outwards, and narrower at the top than at the foot.
    let tip: Float = 0.10*side
    let x = dx*cos(tip)-dy*sin(tip), y = dx*sin(tip)+dy*cos(tip)
    let a = Rig.opening.x*(1-0.10*y/Rig.opening.y), b = Rig.opening.y
    return ((x/a)*(x/a)+(y/b)*(y/b)).squareRoot()
}

/// The open smile: a flat top under the nose and a deep round foot.
let mouthShape: [V2] = {
    let points: [V2] = [V2(-0.285,-0.430),V2(-0.17,-0.500),V2(-0.05,-0.508),V2(0.06,-0.455),
        V2(0.17,-0.508),V2(0.29,-0.484),V2(0.395,-0.395),V2(0.375,-0.515),V2(0.305,-0.640),
        V2(0.20,-0.735),V2(0.07,-0.785),V2(-0.06,-0.765),V2(-0.165,-0.690),V2(-0.238,-0.580)]
    // Rounded once between the points.
    var all: [V2] = []
    for i in points.indices {
        let a = points[i], b = points[(i+1)%points.count]
        all.append(a*0.75+b*0.25)
        all.append(a*0.25+b*0.75)
    }
    // A touch wider and deeper than first drawn.
    return all.map {V2(0.05,-0.465)+($0-V2(0.05,-0.465))*V2(1.07,1.06)}
}()

func earDistance(_ p: V, _ s: Float) -> Float {
    let root = Rig.earRoot(s), tip = Rig.earTip(s)
    let along = unit(tip-root), front = unit(V(-s*0.18,0,1)-along*simd_dot(V(-s*0.18,0,1),along))
    let across = simd_cross(along,front)
    let q = p-root
    // Flattened front to back.
    let local = V(simd_dot(q,across),simd_dot(q,along),simd_dot(q,front))
    let long = simd_distance(tip,root)
    func shape(_ v: V, _ wide: Float, _ deep: Float, _ from: Float, _ to: Float) -> Float {
        let t = min(1,max(0,(v.y-from)/(to-from)))
        // Full at the foot and drawn to a point.
        let r = wide*(1-t*t*0.86)*(1-0.10*t)
        let x = v.x/max(0.02,r), z = v.z/max(0.02,deep*(1-t*0.7))
        let ring = ((x*x+z*z).squareRoot()-1)*min(r,deep*(1-t*0.7))
        let cap = max(from-0.12-v.y,v.y-to)
        return max(ring,cap)
    }
    let outer = shape(local,0.305,0.135,0,long)
    let inner = shape(local-V(0,0.04,0.135),0.205,0.085,0.02,long*0.88)
    return smax(outer,-inner,0.045)
}

/// Everything of the head but its ears.
func skullDistance(_ p: V) -> Float {
    var d = ellipsoid(p,V(0,0.02,-0.40),V(0.82,0.735,0.70))
    for s: Float in [-1,1] {
        // Wide full cheeks.
        d = smin(d,ellipsoid(p,V(s*0.485+0.035,-0.47,-0.20),V(0.525,0.415,0.46)),0.22)
        // The bridge of the face between the eyes and the muzzle.
        d = smin(d,ellipsoid(p,V(s*0.10+0.04,-0.34,0.22),V(0.28,0.22,0.29)),0.14)
        // Puffed whisker pads.
        d = smin(d,ellipsoid(p,V(s*0.192+0.060,-0.385,0.385),V(0.255,0.200,0.265)),0.018)
        // Brows.
        let inner = V(s*0.20,0.29,0.175), top = V(s*0.47,0.375,0.225), outer = V(s*0.75,0.24,0.05)
        d = smin(d,min(cone(p,inner,top,0.055,0.080),cone(p,top,outer,0.080,0.045)),0.16)
    }
    d = smin(d,cone(p,V(0.02,0.16,0.14),V(0.05,-0.20,0.46),0.13,0.115),0.15)
    // Jaw, chin and the lower lip.
    d = smin(d,ellipsoid(p,V(0.05,-0.66,-0.16),V(0.50,0.35,0.48)),0.20)
    d = smin(d,ellipsoid(p,V(0.05,-0.745,0.13),V(0.295,0.185,0.285)),0.13)
    d = smin(d,cone(p,V(-0.12,-0.815,0.345),V(0.21,-0.820,0.345),0.052,0.052),0.075)
    return d
}

func lipBand(_ p: V, _ flat: Float) -> Float {
    let band = (flat-0.036)/0.034
    return exp(-band*band)*ramp(-0.60,-0.74,p.y)*ramp(0.36,0.20,abs(p.x-0.05))*ramp(0.10,0.24,p.z)
}

func headDistance(_ p: V) -> Float {
    var d = skullDistance(p)
    for s: Float in [-1,1] {d = smin(d,earDistance(p,s),0.075)}
    // Eyes: a lid hugging the ball, then the opening cut through it.
    for s: Float in [-1,1] {
        let c = V(s*Rig.eye.x,Rig.eye.y,Rig.eye.z)
        let q = p-c, r = simd_length(q)
        d = smin(d,r-Rig.eyeRadius*1.11,0.085)
        let k = egg(q.x,q.y,s)
        let flat = (k-1)*Rig.opening.x
        // Only in front of the ball's middle, widening outwards.
        let cut = max(flat-max(0,q.z-0.26)*0.25,0.02-q.z)
        d = smax(d,-cut,0.020)
        d = max(d,-(r-Rig.eyeRadius*0.985))
    }
    // The mouth, hollowed from the front.
    let flat = polygon(V2(p.x,p.y),mouthShape)
    let cut = max(flat-max(0,p.z-0.40)*0.12,0.13-p.z)
    d = smax(d,-cut,0.048)
    // A soft full lower lip round the foot of the opening, its corners tucking into the cheeks.
    d -= 0.010*lipBand(p,flat)
    // A short split from the nose to the lip.
    let groove = cone(p,V(0.068,-0.29,0.625),V(0.060,-0.470,0.600),0.014,0.012)
    d = smax(d,-groove,0.030)
    return d
}

// MARK: - Surface nets

struct Surface {
    var points: [V] = []
    var normals: [V] = []
    var indices: [UInt32] = []
}

func gradient(_ f: (V) -> Float, _ p: V, _ e: Float) -> V {
    V(f(p+V(e,0,0))-f(p-V(e,0,0)),f(p+V(0,e,0))-f(p-V(0,e,0)),f(p+V(0,0,e))-f(p-V(0,0,e)))
}

func surfaceNet(_ lowest: V, _ highest: V, _ step: Float, _ f: @Sendable (V) -> Float) -> Surface {
    // Two cells to spare all round: a shape that reaches into the outermost cell is left open.
    let low = lowest-V(repeating:2*step), high = highest+V(repeating:2*step)
    let n = SIMD3<Int>(Int(((high.x-low.x)/step).rounded(.up))+1,Int(((high.y-low.y)/step).rounded(.up))+1,
                       Int(((high.z-low.z)/step).rounded(.up))+1)
    var field = [Float](repeating:0,count:n.x*n.y*n.z)
    field.withUnsafeMutableBufferPointer { out in
        nonisolated(unsafe) let out = out
        DispatchQueue.concurrentPerform(iterations:n.z) { z in
            for y in 0..<n.y {
                for x in 0..<n.x {out[x+n.x*(y+n.y*z)] = f(low+V(Float(x),Float(y),Float(z))*step)}
            }
        }
    }
    var surface = Surface()
    var cell = [Int32](repeating:-1,count:n.x*n.y*n.z)
    for z in 0..<n.z-1 {
        for y in 0..<n.y-1 {
            for x in 0..<n.x-1 {
                var values = [Float](repeating:0,count:8)
                var inside = 0
                for c in 0..<8 {
                    let v = field[x+(c&1)+n.x*(y+((c>>1)&1)+n.y*(z+((c>>2)&1)))]
                    values[c] = v
                    if v < 0 {inside += 1}
                }
                if inside == 0 || inside == 8 {continue}
                var sum = V.zero, count: Float = 0
                for c in 0..<8 {
                    for bit in [1,2,4] where c & bit == 0 {
                        let a = values[c], b = values[c|bit]
                        if (a < 0) == (b < 0) {continue}
                        let p = V(Float(c&1),Float((c>>1)&1),Float((c>>2)&1))
                        let q = V(Float((c|bit)&1),Float(((c|bit)>>1)&1),Float(((c|bit)>>2)&1))
                        sum += p+(q-p)*(a/(a-b))
                        count += 1
                    }
                }
                cell[x+n.x*(y+n.y*z)] = Int32(surface.points.count)
                surface.points.append(low+(V(Float(x),Float(y),Float(z))+sum/count)*step)
            }
        }
    }
    let steps = [1,n.x,n.x*n.y]
    for z in 1..<n.z-1 {
        for y in 1..<n.y-1 {
            for x in 1..<n.x-1 {
                let i = x+n.x*(y+n.y*z)
                for axis in 0..<3 {
                    let a = field[i] < 0, b = field[i+steps[axis]] < 0
                    if a == b {continue}
                    let u = steps[(axis+1)%3], v = steps[(axis+2)%3]
                    var q = [cell[i-u-v],cell[i-v],cell[i],cell[i-u]].map {UInt32($0)}
                    if !a {q.reverse()}
                    surface.indices += [q[0],q[1],q[2],q[0],q[2],q[3]]
                }
            }
        }
    }
    // Ease out the steps of the grid and settle back on to the shape.
    var around = [[UInt32]](repeating:[],count:surface.points.count)
    for t in stride(from:0,to:surface.indices.count,by:3) {
        for k in 0..<3 {
            around[Int(surface.indices[t+k])].append(surface.indices[t+(k+1)%3])
            around[Int(surface.indices[t+k])].append(surface.indices[t+(k+2)%3])
        }
    }
    for _ in 0..<2 {
        let old = surface.points
        for i in old.indices where !around[i].isEmpty {
            var sum = V.zero
            for j in around[i] {sum += old[Int(j)]}
            var p = mix(old[i],sum/Float(around[i].count),0.6)
            let g = gradient(f,p,step*0.3), l = simd_length_squared(g)
            if l > 1e-12 {
                // Never further than a cell: at a crease the slope all but vanishes.
                let move = g*f(p)*(2*step*0.3)/l, long = simd_length(move)
                p -= long > step*0.5 ? move*(step*0.5/long) : move
            }
            surface.points[i] = p
        }
    }
    surface.normals = surface.points.map {unit(gradient(f,$0,step*0.6))}
    return surface
}

// MARK: - Output

/// What a place on the animal looks like and how its hair lies.
struct Look {
    var colour: V          // sRGB 0...1
    var length: Float = 0  // metres
    var flow = V(0,-1,0)   // body space
    var cell: Float = 0.6  // millimetres between hairs
    var kind: Float = 20
}

struct Vertex {var p, n, uv: SIMD4<Float>}

func pack(colour c: V) -> Float {
    let q = simd_clamp(c,V.zero,V(repeating:1))*255
    return Float(Int(q.x.rounded())+Int(q.y.rounded())*256+Int(q.z.rounded())*65536)
}
func pack(way d: V) -> Float {
    var p = V2(d.x,d.y)/(abs(d.x)+abs(d.y)+abs(d.z))
    if d.z < 0 {p = V2((1-abs(p.y))*(p.x < 0 ? -1 : 1),(1-abs(p.x))*(p.y < 0 ? -1 : 1))}
    let q = simd_clamp(p*0.5+V2(repeating:0.5),V2.zero,V2(repeating:1))*4095
    return Float(Int(q.x.rounded())+Int(q.y.rounded())*4096)
}
/// Two bones and the share of the second.
struct Skin {
    var a, b: Int
    var w: Float
    static func one(_ a: Int) -> Skin {Skin(a:a,b:a,w:0)}
    var packed: Float {Float(a+32*b)+min(1,max(0,w))*0.9}
}

struct Model {
    var vertices: [Vertex] = []
    var indices: [[UInt32]] = Rig.Part.allCases.map {_ in []}

    mutating func add(_ p: V, _ n: V, _ open: Float, _ look: Look, _ skin: Skin) -> UInt32 {
        let w = look.kind+min(0.99,look.length/0.03)
        vertices.append(Vertex(p:SIMD4(p,w),n:SIMD4(n,open),
                               uv:SIMD4(skin.packed,pack(colour:look.colour),pack(way:unit(look.flow)),look.cell)))
        return UInt32(vertices.count-1)
    }

    /// Adds a meshed surface, given in the space of its own distance field.
    mutating func add(_ surface: Surface, to part: Rig.Part, field: (V) -> Float, reach: Float,
                      place: (V) -> V, way: (V) -> V, look: (V,V) -> Look, skin: (V) -> Skin) {
        let first = UInt32(vertices.count)
        for (p,n) in zip(surface.points,surface.normals) {
            // How open the sky is: how soon the shape comes back along the normal.
            var shut: Float = 0
            for (k,d) in [Float(0.2),0.45,0.8,1.3,2.0].enumerated() {
                let far = d*reach
                shut += max(0,far-field(p+n*far))/far*[0.28,0.24,0.20,0.16,0.12][k]
            }
            _ = add(place(p),unit(way(n)),max(0.15,1-shut*0.95),look(p,n),skin(p))
        }
        indices[part.rawValue] += surface.indices.map {$0+first}
    }

    /// A closed shape drawn from a function of two turns, for the hard small things.
    mutating func shape(_ around: Int, _ along: Int, to part: Rig.Part = .solid, skin: Skin,
                        look: (Float,Float,V) -> Look, open: (Float,Float) -> Float = {_,_ in 1},
                        _ point: (Float,Float) -> V) {
        let first = UInt32(vertices.count)
        for j in 0...along {
            let v = Float(j)/Float(along)
            for i in 0...around {
                let u = Float(i)/Float(around)
                let p = point(u,v)
                let du = point(u+0.002,v)-point(u-0.002,v)
                let dv = point(u,min(0.998,max(0.002,v))+0.002)-point(u,min(0.998,max(0.002,v))-0.002)
                var n = simd_cross(du,dv)
                // These shapes are small, so their products are far below unit()'s floor.
                if simd_length(n) < 1e-13 {n = p-point(u,0.5)}
                _ = add(p,simd_normalize(n),open(u,v),look(u,v,p),skin)
            }
        }
        for j in 0..<along {
            for i in 0..<around {
                let a = first+UInt32(j*(around+1)+i), b = a+UInt32(around+1)
                indices[part.rawValue] += [a,a+1,b+1,a,b+1,b]
            }
        }
    }

    /// A tapering hair along a curve, turned to face the eye as it is drawn.
    mutating func strand(_ part: Rig.Part, _ points: [V], width: Float, colour: V, tip: V,
                         root: V, skins: [Skin], outline: Bool, kind: Float = 28) {
        let first = UInt32(vertices.count)
        let count = points.count
        for (i,p) in points.enumerated() {
            let t = Float(i)/Float(count-1)
            let along = unit(points[min(count-1,i+1)]-points[max(0,i-1)])
            let half = width*0.5*(1-t*0.92)
            let c = mix(colour,tip,t)
            for side: Float in [-1,1] {
                vertices.append(Vertex(p:SIMD4(p,kind+t*0.99),n:SIMD4(along,outline ? 1 : 0),
                                       uv:SIMD4(skins[i].packed,pack(colour:c),side*half,pack(way:unit(root)))))
            }
        }
        for i in 0..<count-1 {
            let a = first+UInt32(i*2)
            indices[part.rawValue] += [a,a+1,a+3,a,a+3,a+2]
        }
    }

    func write(to url: URL) throws {
        var data = Data()
        func put<T>(_ v: T) {withUnsafeBytes(of:v) {data.append(contentsOf:$0)}}
        put(UInt32(0x31_52_51_53))
        put(UInt32(vertices.count))
        for part in indices {put(UInt32(part.count))}
        vertices.withUnsafeBytes {data.append(contentsOf:$0)}
        for part in indices {part.withUnsafeBytes {data.append(contentsOf:$0)}}
        try data.write(to:url)
        print("Vertices",vertices.count,"triangles by part",indices.map {$0.count/3},"bytes",data.count)
    }
}

// MARK: - Coat

func rgb(_ r: Float, _ g: Float, _ b: Float) -> V {V(r,g,b)/255}
// Albedos in sRGB. The light in Forest.metal brings them to the colours of the icon.
let orange = rgb(180,72,24), deep = rgb(108,32,12), bright = rgb(222,118,44)
let cream = rgb(230,166,98), pale = rgb(247,212,164)

let noseTip = V(0.072,-0.23,0.70)

func headLook(_ p: V, _ n: V) -> Look {
    var colour = orange
    var length: Float = 0.0024
    var cellSize: Float = 0.50
    // Broad soft mottling, and fine flecks along the fur.
    let mottle = noise(p*5.5)*0.6+noise(p*13)*0.4
    // Deeper down the bridge of the nose and over the crown.
    let crown = ramp(0.25,0.7,p.y)*(1-ramp(0.45,0.85,abs(p.x)))
    let bridge = ramp(0.19,0.03,abs(p.x-0.03-0.03*p.y))*ramp(-0.22,0.0,p.y)*ramp(0.0,0.2,p.z)
    colour = mix(colour,deep,max(crown*0.62,bridge*0.70))
    colour = mix(colour,bright,ramp(0.35,0.75,abs(p.x))*ramp(-0.2,0.2,p.y)*(1-ramp(0.3,0.6,p.y))*0.4)
    // The back of the head is a darker russet.
    colour = mix(colour,deep,ramp(-0.3,-0.9,p.z)*0.6)

    // The cream of the muzzle, cheeks and chin, bounded by a soft line that runs under the
    // eyes and rises over the bridge of the nose.
    let x = p.x-0.05, ax = abs(x)
    var line = -0.175-0.19*ramp(0.10,0.36,ax)+0.08*ramp(0.45,0.70,ax)-0.20*ramp(0.72,0.95,ax)
    line += noise(p*9)*0.028+noise(p*23)*0.014
    var light = ramp(line+0.055,line-0.075,p.y)*ramp(-0.55,-0.12,p.z+0.10*ramp(-0.5,-1.0,p.y))
    // The patches that sweep up round each eye and over the brow.
    for s: Float in [-1,1] {
        let q = V2(p.x-s*0.452,p.y-0.085)
        let lean: Float = -s*0.33
        let r = V2(q.x*cos(lean)-q.y*sin(lean),q.x*sin(lean)+q.y*cos(lean))
        let k = simd_length(r/V2(0.305,0.415))+noise(p*11)*0.055
        light = max(light,ramp(1.10,0.86,k)*ramp(-0.15,0.1,p.z)*0.94)
    }
    var under = mix(cream,pale,max(max(ramp(0.40,0.55,p.z)*ramp(-0.62,-0.45,p.y)*0.5,ramp(0.32,0.60,p.z)*ramp(-0.58,-0.40,p.y)),ramp(-0.66,-0.84,p.y)*0.6))
    // Warmer towards the edge of the cheek.
    under = mix(under,rgb(222,136,64),ramp(0.40,0.88,ax)*0.8)
    for s: Float in [-1,1] {
        let k = simd_length((p-V(s*0.19+0.06,-0.385,0.50))*V(1/0.27,1/0.19,1/0.26))
        under = mix(under,rgb(246,208,160),ramp(1.15,0.65,k))
    }
    colour = mix(colour,under,light)
    colour *= 1+mottle*0.075*(1-light*0.8)

    // Short and close on the face, longer out on the cheeks and behind.
    length = mix(0.0016,0.0030,ramp(0.25,0.7,abs(p.x)))
    length = mix(length,0.0052,ramp(0.55,0.95,abs(p.x))*ramp(0.0,-0.45,p.y))
    length = mix(length,0.0048,ramp(-0.2,-0.8,p.z))
    let nearNose = simd_length((p-V(0.06,-0.32,0.55))*V(1,1.2,1))
    length *= mix(0.42,1,ramp(0.12,0.42,nearNose))
    for s: Float in [-1,1] {
        let c = V(s*Rig.eye.x,Rig.eye.y,Rig.eye.z), q = p-c
        let k = egg(q.x,q.y,s)
        if q.z > 0 {
            length *= mix(0.12,1,ramp(1.04,1.55,k))
            // A dark line round the opening, thick above and fine below, with a soft shade over it.
            let above = ramp(-0.1,0.16,q.y)
            let wide = mix(0.085,0.225,above)
            let lash = ramp(1+wide+0.05,1+wide-0.04,k)
            colour = mix(colour,mix(rgb(128,58,24),rgb(84,32,14),above),lash*mix(0.55,0.8,above))
            colour = mix(colour,rgb(120,50,18),ramp(1.60,1.22,k)*above*0.45*(1-lash))
            if lash > 0.5 {length = 0.0002}
        }
    }
    // Lips, mouth and the bare rim of the mouth.
    let flat = polygon(V2(p.x,p.y),mouthShape)
    if p.z > 0.02 {
        let within = flat < 0.012 && skullDistance(p) < -0.012
        if within {
            let deepIn = ramp(0.5,0.18,p.z)
            colour = mix(rgb(168,52,44),rgb(84,18,16),deepIn)
            return Look(colour:colour,length:0,cell:0.6,kind:26)
        }
        let lip = ramp(0.040,0.012,flat)
        colour = mix(colour,rgb(140,58,40),lip*ramp(0.22,0.36,p.z)*0.8)
        let lower = lipBand(p,flat)
        colour = mix(colour,rgb(178,92,66),ramp(0.35,0.9,lower)*0.45)
        length *= mix(1,0.05,max(lip,ramp(0.2,0.7,lower)))
    }
    if p.z > 0.4 && p.y < -0.29 && p.y > -0.47 {
        colour = mix(colour,rgb(150,86,56),ramp(0.022,0.004,abs(p.x-0.064))*0.75)
    }
    // Dark roots of the whiskers.
    for s: Float in [-1,1] {
        for row in 0..<3 {
            for k in 0..<4 {
                let at = V2(0.06+s*(0.15+0.050*Float(k)+0.012*Float(row%2)),-0.315-0.042*Float(row)-0.012*Float(k))
                if p.z > 0.3 && simd_distance(V2(p.x,p.y),at) < 0.0105 {colour = mix(colour,rgb(150,100,66),0.40)}
            }
        }
    }

    // The pale inside of the ears.
    for s: Float in [-1,1] {
        let root = Rig.earRoot(s), tip = Rig.earTip(s)
        let t = simd_dot(p-root,tip-root)/simd_length_squared(tip-root)
        if t > -0.05 && earDistance(p,s) < 0.04 && skullDistance(p) > 0.03 {
            let along = unit(tip-root), front = unit(V(-s*0.18,0,1)-along*simd_dot(V(-s*0.18,0,1),along))
            let across = simd_cross(along,front)
            let w = abs(simd_dot(p-root,across))
            let inner = ramp(0.0,0.5,simd_dot(n,front))*ramp(0.205,0.13,w/max(0.2,1-t*t*0.8))*ramp(1.0,0.8,t)
            colour = mix(orange,deep,ramp(0.30,0.95,t))
            colour = mix(colour,mix(rgb(222,160,112),rgb(238,196,150),ramp(0.1,0.5,t)),inner)
            length = mix(0.0028,0.0022,inner)
        }
    }

    // Hair lies away from the nose, round the eyes and up the ears.
    var flow = unit(p-noseTip,V(0,-1,0))
    flow.z -= 0.25
    for s: Float in [-1,1] {
        let c = V(s*Rig.eye.x,Rig.eye.y,Rig.eye.z), q = p-c
        let near = ramp(0.58,0.30,simd_length(V2(q.x,q.y)))*ramp(0,0.1,q.z)
        flow = unit(mix(flow,unit(V(q.x,q.y,0))+V(s*0.35,0.25,0),near))
        let root = Rig.earRoot(s), tip = Rig.earTip(s)
        let t = simd_dot(p-root,tip-root)/simd_length_squared(tip-root)
        if t > 0 && skullDistance(p) > 0.05 {flow = unit(mix(flow,unit(tip-root),ramp(0,0.3,t)))}
    }
    flow = unit(flow+V(noise(p*7),noise(p*7+V(3,1,2)),noise(p*7+V(5,9,4)))*0.22)
    cellSize = mix(0.46,0.62,ramp(0.002,0.005,length))
    return Look(colour:colour,length:length,flow:Rig.body(headWay:flow),cell:cellSize)
}

// MARK: - Body

let U = Rig.unit

func torsoDistance(_ p: V) -> Float {
    var d = cone(p,V(0,-0.064,0.049),V(0,-0.032,0.050),0.031,0.038)
    d = smin(d,cone(p,V(0,-0.032,0.050),V(0,0.010,0.050),0.038,0.031),0.012)
    d = smin(d,cone(p,V(0,0.010,0.050),V(0,0.050,0.051),0.031,0.031),0.012)
    d = smin(d,cone(p,V(0,0.050,0.051),V(0,0.092,0.062),0.031,0.022),0.014)
    // A tuft of rump where the tail starts.
    d = smin(d,sphere(p,V(0,-0.068,0.052),0.022),0.014)
    return d
}

func torsoLook(_ p: V, _ n: V) -> Look {
    let mottle = noise(p*140)*0.6+noise(p*330)*0.4
    var colour = mix(orange,bright,ramp(0.75,0.20,n.z)*ramp(0.014,0.030,abs(p.x))*0.70)
    colour = mix(colour,deep,ramp(0.35,0.95,n.z)*(1-ramp(0.010,0.031,abs(p.x)+noise(p*170)*0.004)))
    // The pale front, from the chin down the chest and belly.
    let front = ramp(0.12,-0.42,n.z+noise(p*120)*0.14)*(1-ramp(0.017,0.030,abs(p.x)+noise(p*260)*0.003))
    let hem = ramp(0.34,0.06,n.z)*ramp(-0.30,-0.02,n.z)*ramp(0.014,0.028,abs(p.x))
    colour = mix(colour,cream,hem*0.45)
    colour = mix(colour,mix(cream,rgb(232,166,96),ramp(-0.01,-0.06,p.y)),front)
    colour *= 1+mottle*0.09*(1-front*0.4)
    let ruff = ramp(0.015,0.05,p.y)*ramp(0.10,0.07,p.y)
    let length = mix(0.0052,0.0085,ruff*(0.4+0.6*front))
    let flow = unit(V(p.x*5,-1,(p.z-0.05)*4-0.1))
    return Look(colour:colour,length:length,flow:flow,cell:0.72)
}

func share(_ t: Float, _ middles: [Float], _ first: Int) -> Skin {
    if t <= middles[0] {return .one(first)}
    for i in 1..<middles.count where t <= middles[i] {
        return Skin(a:first+i-1,b:first+i,w:(t-middles[i-1])/(middles[i]-middles[i-1]))
    }
    return .one(first+middles.count-1)
}
func torsoSkin(_ p: V) -> Skin {
    share(p.y,[-0.053,-0.010,0.034,0.069],Rig.pelvis)
}

/// Where a place lies along a chain of joints: 0 at the first, 1 at the second and so on.
func along(_ p: V, _ joints: [V]) -> (at: Float, distance: Float) {
    var best = (at:Float(0),distance:Float.infinity)
    for i in 0..<joints.count-1 {
        let a = joints[i], b = joints[i+1]-a
        let t = min(1,max(0,simd_dot(p-a,b)/simd_length_squared(b)))
        let d = simd_distance(p,a+b*t)
        if d < best.distance {best = (Float(i)+t,d)}
    }
    return best
}

struct Paw {
    let palm: V
    let toes: [(V,V,V,Float)]
    let thick: Float
    func distance(_ p: V) -> Float {
        var d = ellipsoid(p,palm+V(0,-0.0030,0.0012),V(0.0112,0.0108,0.0080)*thick)
        for (a,b,c,r) in toes {
            let toe = smin(cone(p,a,b,r*1.04,r),cone(p,b,c,r,r*0.82),0.0014)
            d = smin(d,toe,0.0016)
        }
        return d
    }
}

/// Four chubby fingers in front, five toes behind.
func paw(_ s: Float, front: Bool) -> Paw {
    let palm = front ? Rig.palm(s) : Rig.ball(s)
    let count = front ? 4 : 5
    var toes: [(V,V,V,Float)] = []
    for k in 0..<count {
        let f = Float(k)-Float(count-1)/2
        let gap: Float = front ? 0.0060 : 0.0050
        let lean = s*(front ? 0.0012 : 0.003)
        let a = palm+V(f*gap,0.002,0.001)
        let b = palm+V(f*gap*1.10+lean,0.0085-abs(f)*0.0007,0.0048)
        let c = palm+V(f*gap*1.20+lean*2,0.0140-abs(f)*0.0014,front ? -0.0030 : 0.0004)
        toes.append((a,b,c,front ? 0.0039 : 0.0034))
    }
    return Paw(palm:palm,toes:toes,thick:front ? 1.05 : 0.9)
}

func limbLook(_ p: V, _ n: V, pale: Float, length: Float, flow: V, dark: Float) -> Look {
    var colour = mix(orange,deep,dark)
    colour = mix(colour,cream,pale)
    colour *= 1+(noise(p*190)*0.6+noise(p*420)*0.4)*0.08
    return Look(colour:colour,length:length,flow:flow,cell:mix(0.55,0.7,ramp(0.003,0.007,length)))
}

func build() -> Model {
    var model = Model()
    sculpt(&model,coarse:1)
    sculpt(&model,coarse:2.4)
    return model
}

/// The fine pass makes everything; the coarse one only the skin that grows fur.
func sculpt(_ model: inout Model, coarse: Float) {
    var random = Random(state:0x5_C1F_FE12)
    let fine = coarse == 1
    let coat: Rig.Part = fine ? .coat : .farCoat, brushPart: Rig.Part = fine ? .tail : .farTail

    // MARK: Head
    let skull = surfaceNet(V(-1.22,-1.15,-1.22),V(1.22,1.32,0.82),0.035*coarse,headDistance)
    model.add(skull,to:coat,field:headDistance,reach:0.13,place:Rig.body(fromHead:),way:Rig.body(headWay:),
              look:headLook) { p in
        for (i,s) in [Float(-1),1].enumerated() {
            let root = Rig.earRoot(s), tip = Rig.earTip(s)
            let t = simd_dot(p-root,tip-root)/simd_length_squared(tip-root)
            if t > -0.1 && skullDistance(p) > 0 && earDistance(p,s) < 0.08 {
                return Skin(a:Rig.head,b:Rig.ears+i,w:ramp(0.02,0.38,t))
            }
        }
        return .one(Rig.head)
    }

    // MARK: Trunk
    let torso = surfaceNet(V(-0.052,-0.108,0.002),V(0.052,0.118,0.102),0.0028*coarse,torsoDistance)
    model.add(torso,to:coat,field:torsoDistance,reach:0.010,place:{$0},way:{$0},look:torsoLook,skin:torsoSkin)

    // MARK: Limbs
    for (i,s) in [Float(-1),1].enumerated() {
        let arm = Rig.arms+i*3, leg = Rig.legs+i*3
        // Arms from deep in the chest to the wrist.
        let shoulder = Rig.shoulder(s), elbow = Rig.elbow(s), wrist = Rig.wrist(s)
        let armField: @Sendable (V) -> Float = {p in
            smin(cone(p,Rig.shoulder(s),Rig.elbow(s),0.0185,0.0122),
                 cone(p,Rig.elbow(s),Rig.wrist(s)+V(0,0.003,0),0.0128,0.0098),0.006)
        }
        let upper = surfaceNet(V(min(shoulder.x,elbow.x,wrist.x),0.010,0.000)-V(0.024,0,0),
                               V(max(shoulder.x,elbow.x,wrist.x)+0.024,0.090,0.066),0.0023*coarse,armField)
        model.add(upper,to:coat,field:armField,reach:0.006,place:{$0},way:{$0},look:{p,n in
            let a = along(p,[shoulder,elbow,wrist])
            let pale = ramp(-0.3,-0.9,n.z)*ramp(1.1,0.2,a.at)*0.45
            return limbLook(p,n,pale:pale,length:mix(0.0050,0.0022,ramp(1.2,2.0,a.at)),
                            flow:unit(a.at < 1 ? shoulder-elbow : elbow-wrist),dark:0.22*ramp(1.1,2.1,a.at))
        },skin:{p in
            let t = along(p,[shoulder,elbow,wrist]).at
            if t < 0.35 {return Skin(a:Rig.chest,b:arm,w:ramp(-0.10,0.20,t)*0.2+0.8)}
            return share(t,[0.75,1.25],arm)
        })
        // Legs: the round of the thigh, the shin and the long foot.
        let hip = Rig.hip(s), knee = Rig.knee(s), ankle = Rig.ankle(s), ball = Rig.ball(s)
        let legField: @Sendable (V) -> Float = {p in
            var d = smin(cone(p,Rig.hip(s),Rig.knee(s),0.0250,0.0145),
                         cone(p,Rig.knee(s),Rig.ankle(s),0.0138,0.0090),0.006)
            d = smin(d,cone(p,Rig.ankle(s),Rig.ball(s),0.0095,0.0090),0.006)
            return d
        }
        let lower = surfaceNet(V(min(hip.x,knee.x,ankle.x)-0.030,-0.092,-0.010),
                               V(max(hip.x,knee.x,ankle.x)+0.030,-0.004,0.072),0.0028*coarse,legField)
        model.add(lower,to:coat,field:legField,reach:0.008,place:{$0},way:{$0},look:{p,n in
            let a = along(p,[hip,knee,ankle,ball])
            let pale = ramp(-0.35,-0.9,n.z)*0.6
            return limbLook(p,n,pale:pale,length:mix(0.0062,0.0022,ramp(1.1,2.3,a.at)),
                            flow:unit(a.at < 1 ? hip-knee : a.at < 2 ? knee-ankle : ankle-ball),dark:0.62*ramp(1.3,2.4,a.at))
        },skin:{p in
            let t = along(p,[hip,knee,ankle,ball]).at
            if t < 0.3 {return Skin(a:Rig.pelvis,b:leg,w:ramp(-0.1,0.3,t)*0.4+0.6)}
            return share(t,[0.75,1.25,1.85,2.15].enumerated().filter {$0.offset < 3}.map {$0.element},leg)
        })
        // Hands and feet.
        for front in [true,false] {
            let hand = paw(s,front:front)
            let bone = front ? arm+2 : leg+2
            let field: @Sendable (V) -> Float = {p in paw(s,front:front).distance(p)}
            let mesh = surfaceNet(hand.palm+V(-0.024,-0.018,-0.012),hand.palm+V(0.024,0.028,0.014),
                                  (front ? 0.0011 : 0.0015)*coarse,field)
            model.add(mesh,to:coat,field:field,reach:0.0028,place:{$0},way:{$0},look:{p,n in
                var look = limbLook(p,n,pale:ramp(-0.5,-0.95,n.z)*0.3,length:0.0017,flow:V(0,-1,0.1),
                                    dark:front ? ramp(0.004,0.018,p.y-hand.palm.y)*0.65 : 0.62+ramp(0.004,0.016,p.y-hand.palm.y)*0.3)
                look.cell = 0.42
                var near: (Float,Float) = (1,1)
                for (a,b,c,_) in hand.toes {
                    let d = min(cone(p,a,b,0,0),cone(p,b,c,0,0))
                    if d < near.0 {near = (d,near.0)} else if d < near.1 {near.1 = d}
                }
                look.colour *= 1-0.42*ramp(0.0016,0.0002,near.1-near.0)*ramp(-0.002,0.006,p.y-hand.palm.y)
                return look
            },skin:{_ in .one(bone)})
            // Curved dark claws at the finger ends.
            for (_,b,c,r) in hand.toes where fine {
                let way = unit(c-b)
                let grown: Float = front ? 1 : 0.58
                let p0 = c+way*r*0.45+V(-r*0.2,0,r*0.40)
                let p1 = p0+V(way.x*0.0040-0.0012,0.0052,0.0016)*grown
                let p2 = p0+V(way.x*0.0048-0.0062,0.0058,-0.0040)*grown
                model.shape(8,8,skin:.one(bone),look:{_,v,_ in
                    Look(colour:mix(rgb(78,40,26),rgb(30,16,12),v),kind:27)
                }) { u,v in
                    let t = min(1,max(0,v)), m = 1-t
                    let centre = p0*(m*m)+p1*(2*m*t)+p2*(t*t)
                    let dir = unit((p1-p0)*m+(p2-p1)*t)
                    let side = unit(simd_cross(dir,V(0,0,1)),V(1,0,0)), top = simd_cross(side,dir)
                    let wide = r*0.72*pow(1-t,0.7)*min(1,0.35+t*4)+0.00006
                    let turn = u*2 * .pi
                    return centre+side*cos(turn)*wide-top*sin(turn)*wide*1.15
                }
            }
        }
    }

    // MARK: Tail
    let step = Rig.tailStep
    func tailPoint(_ t: Float) -> V {Rig.tailRoot-V(0,t*step*Float(Rig.tailBones),0)}
    let tailField: @Sendable (V) -> Float = {p in
        let radii: [(Float,Float)] = [(0,0.011),(0.14,0.017),(0.34,0.025),(0.60,0.029),(0.82,0.023),(1,0.004)]
        var d = Float.infinity
        let long = Rig.tailStep*Float(Rig.tailBones)
        for i in 1..<radii.count {
            d = smin(d,cone(p,Rig.tailRoot-V(0,radii[i-1].0*long,0),Rig.tailRoot-V(0,radii[i].0*long,0),
                            radii[i-1].1,radii[i].1),0.010)
        }
        return d
    }
    func tailSkin(_ t: Float) -> Skin {
        let f = t*Float(Rig.tailBones)-0.5
        return share(f,(0..<Rig.tailBones).map {Float($0)},Rig.tail)
    }
    let long = step*Float(Rig.tailBones)
    let brush = surfaceNet(V(-0.034,Rig.tailRoot.y-long-0.01,Rig.tailRoot.z-0.034),
                           V(0.034,Rig.tailRoot.y+0.016,Rig.tailRoot.z+0.034),0.0040*min(coarse,1.9),tailField)
    func tailColour(_ t: Float, _ p: V) -> V {
        var colour = mix(mix(orange,deep,0.62),bright,ramp(0.45,1,t)*0.55)
        colour = mix(colour,deep,max(0,sin(t*17+noise(p*120)*2))*0.05+ramp(0.3,0,t)*0.3)
        return colour*(1+(noise(p*130)*0.6+noise(p*300)*0.4)*0.14)
    }
    model.add(brush,to:brushPart,field:tailField,reach:0.012,place:{$0},way:{$0},look:{p,n in
        let t = (Rig.tailRoot.y-p.y)/long
        let out = unit(V(p.x,0,p.z-Rig.tailRoot.z),V(0,0,1))
        let flow = unit(V(0,-1,0)+out*0.26+V(noise(p*90),0,noise(p*90+V(5,1,2)))*0.22)
        return Look(colour:tailColour(t,p),length:mix(0.008,0.0170,ramp(0.05,0.35,t))*(1-0.3*ramp(0.85,1,t)),
                    flow:flow,cell:0.80,kind:21)
    },skin:{p in tailSkin((Rig.tailRoot.y-p.y)/long)})

    // MARK: Loose hair
    /// Hairs spread evenly over a meshed part, for a soft outline with light through it.
    func fringe(_ part: Rig.Part, _ count: Int, range: Range<Int>? = nil, _ grow: (Vertex) -> (Float,Float)) {
        let list = model.indices[part.rawValue]
        var areas: [Float] = []
        var total: Float = 0
        func at(_ i: UInt32) -> V {let p = model.vertices[Int(i)].p;return V(p.x,p.y,p.z)}
        for t in stride(from:0,to:list.count,by:3) {
            let a = at(list[t]), b = at(list[t+1]), c = at(list[t+2])
            let v = model.vertices[Int(list[t])]
            let (length,weight) = grow(v)
            total += simd_length(simd_cross(b-a,c-a))*0.5*(length > 0 ? weight : 0)
            areas.append(total)
        }
        var t = 0
        for i in 0..<count {
            let target = (Float(i)+random.next())/Float(count)*total
            while t < areas.count-1 && areas[t] < target {t += 1}
            let ia = Int(list[t*3]), ib = Int(list[t*3+1]), ic = Int(list[t*3+2])
            let s = random.next().squareRoot(), r = random.next()
            let wa = 1-s, wb = s*(1-r), wc = s*r
            let va = model.vertices[ia], vb = model.vertices[ib], vc = model.vertices[ic]
            let p4 = va.p*wa+vb.p*wb+vc.p*wc, n4 = va.n*wa+vb.n*wb+vc.n*wc
            let p = V(p4.x,p4.y,p4.z), n = unit(V(n4.x,n4.y,n4.z))
            let lead = wa > max(wb,wc) ? va : wb > wc ? vb : vc
            let (length,_) = grow(lead)
            if length <= 0 {continue}
            let c = lead.uv.y
            let colour = V(Float(Int(c)%256),Float((Int(c)/256)%256),Float(Int(c)/65536))/255
            // Unpack the groom.
            let q = lead.uv.z
            var e = V2(Float(Int(q)%4096),Float(Int(q)/4096))/4095*2-V2(repeating:1)
            let z = 1-abs(e.x)-abs(e.y)
            if z < 0 {e = V2((1-abs(e.y))*(e.x < 0 ? -1 : 1),(1-abs(e.x))*(e.y < 0 ? -1 : 1))}
            var flow = unit(V(e.x,e.y,z))
            flow = unit(flow-n*simd_dot(flow,n),flow)
            let stray = V(random.signed(),random.signed(),random.signed())*0.20
            let grown = length*(0.7+0.7*random.next())
            let lift = 0.55+0.5*random.next()
            let start = p+n*length*0.15
            let middle = start+unit(flow*(1-lift*0.5)+n*lift+stray)*grown*0.6
            let end = middle+unit(flow+n*lift*0.45+stray)*grown*0.6
            let skin = Skin.from(lead.uv.x)
            let warm = mix(colour,part == .tail ? rgb(255,206,132) : rgb(255,178,92),(part == .tail ? 0.28 : 0.06)+0.16*random.next())
            model.strand(.fuzz,[start,middle,end],width:part == .tail ? 0.00030 : 0.00022,
                         colour:colour,tip:warm,root:n,skins:[skin,skin,skin],outline:true)
        }
    }
    if fine {
    fringe(.coat,3200) { v in
        let kind = v.p.w.rounded(.down), length = (v.p.w-kind)*0.03
        return (kind == 20 && length > 0.0009 ? length*1.18 : 0,1)
    }
    fringe(.tail,2800) { v in
        let length = (v.p.w-v.p.w.rounded(.down))*0.03
        return (length*1.35,1)
    }
    }

    // The long soft tuft that falls over the forehead: locks of meshed fur, hair loose about them.
    func bez(_ a: V, _ b: V, _ c: V, _ d: V, _ t: Float) -> V {
        let m = 1-t
        return a*(m*m*m)+b*(3*m*m*t)+c*(3*m*t*t)+d*(t*t*t)
    }
    // One fine sweep that rises off the brow, falls to the right and curls up at its tip,
    // with a small forelock under it.
    let locks: [(V,V,V,V,Float,Int)] = [
        (V(-0.20,0.55,0.04),V(-0.12,0.98,0.30),V(0.34,0.50,0.54),V(0.66,0.74,0.38),0.082,460),
        (V(0.02,0.62,0.08),V(0.16,0.86,0.40),V(0.40,0.66,0.50),V(0.46,0.48,0.47),0.050,120)
    ]
    for (number,(a,b,c,d,wide,count)) in locks.enumerated() {
        let path = (0...16).map {bez(a,b,c,d,Float($0)/16)}
        let radius: @Sendable (Float) -> Float = {t in wide*(1-t*t*0.93)*(0.75+0.25*min(1,t*4))}
        let field: @Sendable (V) -> Float = {p in
            var best = Float.infinity
            for i in 0..<16 {
                best = smin(best,cone(p,path[i],path[i+1],radius(Float(i)/16),radius(Float(i+1)/16)),0.02)
            }
            return best
        }
        var low = path[0], high = path[0]
        for p in path {low = simd_min(low,p);high = simd_max(high,p)}
        let mesh = surfaceNet(low-V(repeating:wide+0.06),high+V(repeating:wide+0.06),0.030*coarse,field)
        model.add(mesh,to:coat,field:field,reach:0.05,place:Rig.body(fromHead:),way:Rig.body(headWay:),look:{p,n in
            var nearest = 0
            for i in path.indices where simd_distance(p,path[i]) < simd_distance(p,path[nearest]) {nearest = i}
            let t = Float(nearest)/16
            var colour = mix(mix(orange,deep,0.45),bright,ramp(0.35,0.98,t)*0.80)
            colour = mix(colour,deep,ramp(0.1,-0.6,n.y)*0.5)
            colour *= 1+noise(p*V(9,22,22)+V(repeating:Float(number)*3))*0.16
            let flow = unit(path[min(16,nearest+1)]-path[max(0,nearest-1)])
            return Look(colour:colour,length:0.0036,flow:Rig.body(headWay:flow),cell:0.55)
        },skin:{_ in .one(Rig.head)})
        for _ in 0..<count {
            let spread = V(random.signed(),random.signed()*0.7,random.signed())*wide*1.05
            let long = 0.55+0.55*random.next()*random.next()+0.10*random.next()
            var points: [V] = []
            for i in 0...6 {
                let t = Float(i)/6*long
                var q = bez(a,b,c,d,t)+spread*max(0.1,1-t*0.85)
                q += V(random.signed(),random.signed(),random.signed())*0.012*t
                points.append(Rig.body(fromHead:q))
            }
            let shade = random.next()
            let colour = mix(mix(deep,orange,min(1,shade*1.6)),bright,max(0,shade-0.6)*2)
            model.strand(.hair,points,width:0.00026,colour:mix(colour,deep,0.2),
                         tip:mix(colour,rgb(255,160,70),0.4),root:Rig.body(headWay:unit(V(0,1,0.4))),
                         skins:[Skin](repeating:.one(Rig.head),count:7),outline:false)
        }
    }
    if !fine {return}
    // Tall ears end in pointed pencils of hair, and pale hair guards their hollows.
    for (i,s) in [Float(-1),1].enumerated() {
        let root = Rig.earRoot(s), tip = Rig.earTip(s), way = unit(tip-root)
        let bone = Skin.one(Rig.ears+i)
        for _ in 0..<150 {
            let back = random.next()*0.16
            let from = tip-way*(back+0.02)+V(random.signed(),random.signed()*0.2,random.signed())*(0.02+back*0.35)
            let lean = unit(way+V(random.signed()*0.28,random.signed()*0.1,random.signed()*0.28)+V(s*0.06,0,0))
            let length = 0.07+0.17*random.next()*random.next()
            let points = [from,from+lean*length*0.5,from+unit(lean+V(s*0.10,0,0))*length]
            model.strand(.hair,points.map(Rig.body(fromHead:)),width:0.00032,colour:deep,tip:orange,
                         root:Rig.body(headWay:way),skins:[bone,bone,bone],outline:false)
        }
        let along = way, front = unit(V(-s*0.18,0,1)-along*simd_dot(V(-s*0.18,0,1),along))
        let across = simd_cross(along,front)
        for _ in 0..<130 {
            let t = random.next()*0.45
            let side: Float = random.next() < 0.5 ? -1 : 1
            let from = root+way*(t*simd_distance(root,tip)+0.04)+across*side*(0.19-t*0.20)*(0.6+0.4*random.next())+front*0.07
            let lean = unit(way*1.0-across*side*0.30+front*0.25+V(random.signed(),random.signed(),random.signed())*0.15)
            let length = 0.10+0.13*random.next()
            let skin = Skin(a:Rig.head,b:Rig.ears+i,w:ramp(0.02,0.38,t))
            let points = [from,from+lean*length*0.55,from+unit(lean+way*0.4)*length]
            model.strand(.hair,points.map(Rig.body(fromHead:)),width:0.00026,colour:rgb(226,170,120),
                         tip:rgb(252,226,190),root:Rig.body(headWay:front),skins:[skin,skin,skin],outline:false)
        }
    }
    // Long pale whiskers from the pads.
    let whiskers: [(Float,V,V,V)] = [
        (-1,V(-0.14,-0.33,0.55),V(-0.52,-0.12,0.66),V(-1.12,0.10,0.38)),
        (-1,V(-0.17,-0.36,0.55),V(-0.60,-0.26,0.68),V(-1.22,-0.12,0.36)),
        (-1,V(-0.16,-0.40,0.54),V(-0.56,-0.38,0.66),V(-1.14,-0.36,0.36)),
        (-1,V(-0.13,-0.43,0.53),V(-0.42,-0.48,0.64),V(-0.86,-0.55,0.42)),
        (1,V(0.27,-0.34,0.55),V(0.62,-0.30,0.66),V(1.10,-0.48,0.36)),
        (1,V(0.29,-0.37,0.55),V(0.66,-0.42,0.66),V(1.08,-0.66,0.36)),
        (1,V(0.27,-0.41,0.54),V(0.58,-0.52,0.66),V(0.92,-0.84,0.40)),
        (1,V(0.23,-0.44,0.53),V(0.44,-0.58,0.64),V(0.62,-0.88,0.46))
    ]
    for (_,a,b,c) in whiskers {
        var points: [V] = []
        for i in 0...9 {
            let t = Float(i)/9, m = 1-t
            points.append(Rig.body(fromHead:a*(m*m)+b*(2*m*t)+c*(t*t)))
        }
        model.strand(.hair,points,width:0.00040,colour:rgb(250,214,170),tip:rgb(255,240,214),
                     root:Rig.body(headWay:V(0,0,1)),skins:[Skin](repeating:.one(Rig.head),count:10),outline:false,kind:29)
    }

    // MARK: Face
    let headBone = Skin.one(Rig.head)
    // Eyes. The shader paints them; the mesh only says where the ball is.
    for s: Float in [-1,1] {
        let centre = V(s*Rig.eye.x,Rig.eye.y,Rig.eye.z)
        model.shape(56,40,skin:headBone,look:{_,_,_ in Look(colour:rgb(240,236,230),kind:22)}) { u,v in
            let turn = u*2 * .pi, rise = (v-0.5) * .pi
            // Poles up and down, out of sight.
            let n = V(cos(rise)*sin(turn),sin(rise),cos(rise)*cos(turn))
            return Rig.body(fromHead:centre+n*Rig.eyeRadius)
        }
    }
    func power(_ v: Float, _ e: Float) -> Float {(v < 0 ? -1 : 1)*pow(abs(v),e)}
    /// A rounded block or ball: `square` below one squares it off.
    func block(_ u: Float, _ v: Float, _ half: V, _ square: Float) -> V {
        let turn = u*2 * .pi, rise = (min(1,max(0,v))-0.5) * .pi
        return V(power(cos(rise),square)*power(sin(turn),square)*half.x,power(sin(rise),square)*half.y,
                 power(cos(rise),square)*power(cos(turn),square)*half.z)
    }
    // The broad leathery nose.
    let nose = V(0.064,-0.248,0.618)
    // Set a little against the tilt of the head, as on the icon.
    let noseRoll: Float = 0.13
    model.shape(64,44,skin:headBone,look:{_,_,p in
        let h = V(-p.x,p.z,p.y)
        let set = (h-V(-Rig.headOrigin.x,Rig.headOrigin.z,Rig.headOrigin.y))/U-nose
        // Back to how it was sculpted, so that the dark lies in the nostrils.
        let local = V(set.x*cos(noseRoll)+set.y*sin(noseRoll),set.y*cos(noseRoll)-set.x*sin(noseRoll),set.z)
        var colour = mix(rgb(138,60,42),rgb(182,92,66),ramp(-0.05,0.09,local.y))
        for s: Float in [-1,1] {
            let q = V2(local.x-s*0.104,local.y+0.040)
            let d = simd_length(V2(q.x*0.8+q.y*s*0.6,(q.y*0.8-q.x*s*0.6)*2.2))
            colour = mix(colour,rgb(58,18,12),ramp(0.042,0.020,d))
        }
        colour = mix(colour,rgb(104,42,28),ramp(0.010,0.003,abs(local.x))*ramp(-0.01,-0.06,local.y))
        return Look(colour:colour,kind:23)
    }) { u,v in
        var q = block(u,v,V(0.188,0.122,0.108),0.92)
        // Broad above, drawn in below.
        q.x *= 1+0.30*q.y/0.103
        for s: Float in [-1,1] {
            let o = V2(q.x-s*0.104,q.y+0.040)
            let d = simd_length(V2(o.x*0.8+o.y*s*0.6,(o.y*0.8-o.x*s*0.6)*2.2))
            q.z -= 0.018*ramp(0.058,0.018,d)*ramp(0,0.05,q.z)
        }
        return Rig.body(fromHead:nose+V(q.x*cos(noseRoll)-q.y*sin(noseRoll),q.x*sin(noseRoll)+q.y*cos(noseRoll),q.z))
    }
    // The soft lower lip: a smooth roll laid along the foot of the opening, from corner to corner.
    let rim = (Array(mouthShape[12...])+[mouthShape[0]]).map { q -> V in
        let at = q+simd_normalize(q-V2(0.05,-0.52))*0.008
        var near: Float = 1.1, far: Float = 0
        while near > 0 && skullDistance(V(at.x,at.y,near)) > 0 {near -= 0.02}
        far = near
        near += 0.02
        for _ in 0..<10 {
            let z = (near+far)/2
            if skullDistance(V(at.x,at.y,z)) > 0 {near = z} else {far = z}
        }
        return V(at.x,at.y,far-0.006)
    }
    func rimAt(_ t: Float) -> V {
        let f = min(0.9999,max(0,t))*Float(rim.count-1), i = Int(f), s = f-Float(i)
        let a = rim[max(0,i-1)], b = rim[i], c = rim[i+1], d = rim[min(rim.count-1,i+2)]
        let one: V = (c-a)*s, two: V = (a*2-b*5+c*4-d)*(s*s), three: V = (b*3-a-c*3+d)*(s*s*s)
        return b+(one+two+three)*0.5
    }
    model.shape(12,96,skin:headBone,look:{_,v,_ in
        Look(colour:mix(rgb(214,140,94),rgb(188,100,76),ramp(0,0.3,min(v,1-v))),kind:25)
    }) { u,v in
        let dir = unit(rimAt(v+0.01)-rimAt(v-0.01))
        let side = unit(simd_cross(dir,V(0,0,1)),V(1,0,0)), top = simd_cross(side,dir)
        let thick = 0.005+0.014*ramp(0,0.35,min(v,1-v))
        let turn = u*2 * .pi
        return Rig.body(fromHead:rimAt(v)+side*cos(turn)*thick-top*sin(turn)*thick)
    }
    // Two broad upper teeth.
    for s: Float in [-1,1] {
        let centre = V(0.078+s*0.056,-0.525,0.490)
        model.shape(32,24,skin:headBone,look:{_,v,_ in
            Look(colour:mix(rgb(232,218,190),rgb(252,247,234),ramp(0.95,0.45,v)),kind:24)
        },open:{_,v in mix(1,0.45,ramp(0.65,0.95,v))}) { u,v in
            var q = block(u,v,V(0.054,0.092,0.030),0.42)
            q.x *= 1-0.08*max(0,-q.y/0.092)
            q.z -= q.y*0.10+q.x*q.x*1.6
            let lean: Float = s*0.035
            return Rig.body(fromHead:centre+V(q.x-q.y*lean,q.y,q.z))
        }
    }
    // The tongue, lying forward in the foot of the mouth.
    let tongue = V(0.005,-0.715,0.185)
    model.shape(40,28,skin:headBone,look:{_,_,p in
        let h = V(-p.x,p.z-Rig.headOrigin.z,p.y-Rig.headOrigin.y)/U+V(Rig.headOrigin.x,0,0)-tongue
        var colour = mix(rgb(150,46,52),rgb(226,112,108),ramp(-0.10,0.16,h.z))
        colour = mix(colour,rgb(150,48,54),ramp(0.022,0.004,abs(h.x))*0.6)
        return Look(colour:colour,kind:25)
    },open:{_,v in mix(0.6,1,ramp(0.3,0.8,v))}) { u,v in
        var q = block(u,v,V(0.205,0.082,0.190),0.9)
        q.y -= 0.030*exp(-q.x*q.x*500)*max(0,q.y)/0.082
        q.y += q.z*0.20-q.x*q.x*0.9
        return Rig.body(fromHead:tongue+q)
    }
}

extension Skin {
    static func from(_ packed: Float) -> Skin {
        let whole = Int(packed)
        return Skin(a:whole%32,b:whole/32,w:(packed-Float(whole))/0.9)
    }
}

@main
struct SquirrelBake {
    static func main() throws {
        let began = Date()
        let model = build()
        try model.write(to:URL(fileURLWithPath:CommandLine.arguments[1]))
        print("Sculpted in",-began.timeIntervalSinceNow,"s")
    }
}
