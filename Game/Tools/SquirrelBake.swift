import Foundation
import simd

// Sculpts a red squirrel from signed distance shapes, meshes its skin with surface nets, grows
// its coat hair by hair, and writes Assets/Squirrel.bin.
// Run Tools/squirrel-bake.sh after any change here or in Sources/SquirrelRig.swift.

typealias V = SIMD3<Float>
typealias V2 = SIMD2<Float>
typealias Rig = SquirrelRig
/// The bones of the game's own poses, three rows each, so that hair can be sown where skin will stretch.
nonisolated(unsafe) var posed: [[SIMD4<Float>]] = []
func loadPoses(_ path: String) {
    guard let d = try? Data(contentsOf:URL(fileURLWithPath:path)) else {return}
    let f = d.withUnsafeBytes {b in (0..<d.count/4).map {b.loadUnaligned(fromByteOffset:$0*4,as:Float.self)}}
    let one = SquirrelRig.bones*12
    posed = (0..<f.count/one).map {k in (0..<SquirrelRig.bones*3).map {i in
        let j = k*one+i*4
        return SIMD4(f[j],f[j+1],f[j+2],f[j+3])
    }}
}
func tinted(_ c: V) -> V {
    var c = c*0.93
    c = mix(c,V(repeating:simd_dot(c,V(0.3,0.59,0.11))),0.20*ramp(0.02,0.14,c.x-c.z))
    let red = 0.25*ramp(0.02,0.14,c.x-c.z)
    return c*V(1+0.10*red,1-0.02*red,1-0.12*red)
}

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

// MARK: - The head (millimetres)

func inEye(_ p: V, _ s: Float) -> V {
    let g = Rig.gaze(s), up = unit(V(0,1,0)-g*g.y), side = simd_cross(up,g), d = p-Rig.eye(s)
    return V(simd_dot(d,side),simd_dot(d,up),simd_dot(d,g))
}
let lidW: Float = 3.5, lidH: Float = 3.1
/// Below one inside the opening between the lids, a slight almond that points at the nose.
func opening(_ q: V, _ s: Float) -> Float {
    let c: Float = cos(0.20), n = sin(0.20)*s
    let x = q.x*c-q.y*n, y = q.x*n+q.y*c
    let wide: Float = lidW, high: Float = lidH
    return ((x/wide)*(x/wide)+(y/high)*(y/high)).squareRoot()
}

/// Places on an ear: across it, along it from the root, and out of its hollow.
func inEar(_ p: V, _ s: Float) -> V {
    let root = Rig.earRoot(s), way = unit(Rig.earTip(s)-root)
    let lean = V(s*0.62,0,0.78), front = unit(lean-way*simd_dot(lean,way)), across = simd_cross(way,front)
    let q = p-root
    return V(simd_dot(q,across),simd_dot(q,way),simd_dot(q,front))
}
let earW = V(6.0,5.6,1.45)
let earLong: Float = simd_distance(Rig.earRoot(1),Rig.earTip(1))
func earWide(_ y: Float) -> Float {
    let t = min(1,max(0,y/earLong))
    // Broad where it leaves the head, broadest a third of the way up, then drawn in to a blunt point.
    return mix(earW.x,earW.y,ramp(0,0.34,t))*(max(0,1-pow(max(0,(t-0.30)/0.72),earW.z))).squareRoot()
}
func earDistance(_ p: V, _ s: Float) -> Float {
    let q = inEar(p,s), wide = max(0.3,earWide(q.y))
    // A leaf with its edges drawn forward, close to a funnel at the foot.
    let cup = mix(0.105,0.040,ramp(0,18,q.y))
    let sheet = abs(q.z-cup*q.x*q.x+1.6)*0.82-mix(1.15,0.70,ramp(4,20,q.y))
    return smax(smax(sheet,(abs(q.x)-wide)*0.9,0.9),max(-3.5-q.y,q.y-earLong),0.9)
}

let crownC = V(0,0,-13.0), crownR = V(12.0,10.2,15.0), browC = V(0,-1.2,-1.0), browR = V(8.2,8.2,13.5)
let snoutB = V(0,-7.8,15.8), snoutR = V(6.4,4.5,0), cheekC = V(7.6,-5.6,-9.0), cheekR = V(6.4,6.4,10.2)
let padC = V(3.7,-10.0,12.8), padR = V(4.1,3.5,5.8), jawB = V(0,-13.0,10.6), jawR = V(5.8,3.0,0)
/// Everything of the head but its ears, eyes and nose, without the coat.
func skullDistance(_ p: V) -> Float {
    // The braincase and the long, all but straight line from the crown to the nose.
    var d = ellipsoid(p,crownC,crownR)
    d = smin(d,ellipsoid(p,browC,browR),6)
    d = smin(d,cone(p,V(0,-3.8,5.0),snoutB,snoutR.x,snoutR.y),6)
    for s: Float in [-1,1] {
        // Cheeks, widest behind and below the eyes.
        d = smin(d,ellipsoid(p,V(s*cheekC.x,cheekC.y,cheekC.z),cheekR),5)
        // The pads that carry the whiskers.
        d = smin(d,ellipsoid(p,V(s*padC.x,padC.y,padC.z),padR),3.0)
    }
    // A short lower jaw, set well back.
    return smin(d,cone(p,V(0,-11.4,-7.0),jawB,jawR.x,jawR.y),3.4)
}
let mouthLine: [V] = [V(0,-11.7,18.6),V(1.8,-12.4,16.6),V(3.6,-12.5,12.8),V(4.9,-11.7,8.8),V(5.6,-10.4,6.2)]
func mouthDistance(_ p: V) -> Float {
    let q = V(abs(p.x),p.y,p.z)
    var d = cone(q,V(0,-9.6,21.6),mouthLine[0],0,0)
    for i in 1..<mouthLine.count {d = min(d,cone(q,mouthLine[i-1],mouthLine[i],0,0))}
    return d
}
func headDistance(_ p: V) -> Float {
    var d = skullDistance(p)
    for s: Float in [-1,1] {
        // The eye stands proud in a rim of skin.
        d = smin(d,simd_distance(p,Rig.eye(s))-Rig.eyeRadius-0.45,4.0)
        d = smin(d,earDistance(p,s),2.6)
    }
    for s: Float in [-1,1] {
        let q = inEye(p,s), r = simd_length(q)
        let cut = max((opening(q,s)-1)*3.3,0.4-q.z)
        d = smax(d,-cut,0.5)
        d = max(d,-(r-Rig.eyeRadius*0.985))
    }
    return smax(d,-(mouthDistance(p)-0.24),0.7)
}
/// The nose is drawn at one size and then made as broad as the muzzle asks: how much wider, higher and longer, and how far out.
let noseBy = V(1.26,1.14,1.0), noseOut = V(0,0,0.10), noseCleft = V(0.40,0.28,0)
func inNose(_ p: V) -> V {let c = V(0,-8.4,18.9);return (p-c-noseOut)/noseBy+c}
func noseDistance(_ p: V) -> Float {noseShape(inNose(p))*noseBy.min()}
func noseShape(_ p: V) -> Float {
    let q = V(abs(p.x),p.y,p.z)
    var d = ellipsoid(p,V(0,-7.7,18.9),V(2.1,1.25,1.8))
    d = smin(d,ellipsoid(q,V(1.55,-8.4,18.7),V(1.25,1.1,1.8)),1.3)
    d = smin(d,cone(p,V(0,-8.8,19.6),V(0,-10.8,19.0),noseCleft.x,noseCleft.y),0.9)
    // Commas: open to the front, drawn out to the sides.
    let nostril = min(cone(q,V(1.35,-8.65,21.3),V(1.75,-8.5,19.0),0.60,0.38),
                      cone(q,V(1.6,-8.45,20.6),V(3.2,-7.7,19.3),0.42,0.22))
    d = smax(d,-nostril,0.5)
    return smax(d,-cone(p,V(0,-8.4,21.3),V(0,-11.0,20.1),0.20,0.20),0.35)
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

struct Vertex {var p, n, uv: SIMD4<Float>}

func byte(_ v: Float) -> UInt32 {UInt32(min(255,max(0,(v*255).rounded())))}
func short(_ v: Float) -> Int16 {Int16((min(1,max(-1,v))*32767).rounded())}
func pack(colour c: V) -> Float {
    let q = simd_clamp(c,V.zero,V(repeating:1))*255
    return Float(Int(q.x.rounded())+Int(q.y.rounded())*256+Int(q.z.rounded())*65536)
}
func octahedron(_ d: V) -> V2 {
    var p = V2(d.x,d.y)/(abs(d.x)+abs(d.y)+abs(d.z))
    if d.z < 0 {p = V2((1-abs(p.y))*(p.x < 0 ? -1 : 1),(1-abs(p.x))*(p.y < 0 ? -1 : 1))}
    return p
}
func pack(way d: V) -> Float {
    let q = simd_clamp(octahedron(d)*0.5+V2(repeating:0.5),V2.zero,V2(repeating:1))*4095
    return Float(Int(q.x.rounded())+Int(q.y.rounded())*4096)
}
/// Two bones and the share of the second.
struct Skin {
    var a, b: Int
    var w: Float
    static func one(_ a: Int) -> Skin {Skin(a:a,b:a,w:0)}
    var packed: Float {Float(a+32*b)+min(1,max(0,w))*0.9}
}

/// One hair before it is packed, in body space.
struct Hair {
    var root, normal, tip: V
    var skin: Skin
    /// The share of the second bone at the tip, so that a hair follows skin that bends.
    var tipShare: Float? = nil
    var width: Float
    /// How far it arches out of the straight line, in metres.
    var arch: Float = 0
    var colour, end: V
    var open: Float = 1
    /// Whiskers are drawn from every side.
    var lone = false
    /// Hairs of a tuft are drawn in this order, the lowest first.
    var order: Float = 0
    /// One of the long hairs that stand over the rest and catch the light. Its number says so to the shader.
    var guardian = false

    func strand(_ number: Float) -> Rig.Strand {
        let o = octahedron(normal), t = tip/Rig.reach, p = root/Rig.room
        func turn(_ v: Float) -> UInt16 {UInt16(UInt8(bitPattern:Int8((min(1,max(-1,v))*127).rounded())))}
        return Rig.Strand(x:short(p.x),y:short(p.y),z:short(p.z),normal:turn(o.x)|turn(o.y)<<8,tipX:short(t.x),tipY:short(t.y),tipZ:short(t.z),
            width:UInt16(min(65535,max(0,width/Rig.widest*65535))),
            bones:UInt32(skin.a)|UInt32(skin.b)<<5|(byte(skin.w)>>1)<<10|(byte(tipShare ?? skin.w)>>1)<<17|(byte(arch/Rig.highest)>>3)<<24|(lone ? 1 : 0)<<29,
            root:byte(colour.x)|byte(colour.y)<<8|byte(colour.z)<<16|byte(open)<<24,
            tip:byte(end.x)|byte(end.y)<<8|byte(end.z)<<16|byte(guardian ? 0.92+0.08*number : number*0.90)<<24)
    }
}

/// How the coat grows at one place.
struct Coat {
    /// Colours in sRGB: the skin and roots, and the middle and tip of the hair.
    var root, end: V
    /// Metres.
    var length: Float
    /// The way it lies along the skin.
    var flow: V
    /// 0 flat on the skin, 1 on end.
    var lift: Float = 0.24
    var width: Float = 0.00012
    /// How many hairs lie over each other.
    var thick: Float = 2.6
    /// How far apart its locks are, in metres, and how closely hairs keep to them.
    var lock: Float = 0.0024
    var hold: Float = 0.62
    /// How much a hair may differ from its neighbour.
    var stray: Float = 0.10
    /// Shares of hairs with a dark tip and with a pale one.
    var dark: Float = 0.16
    var pale: Float = 0.12
    /// What the pale ones end in.
    var light = rgb(186,142,102)
    /// Share of guard hairs, which stand out of the woolly coat.
    var guards: Float = 0
}

struct Model {
    var vertices: [Vertex] = []
    var indices: [[UInt32]] = Rig.Part.allCases.map {_ in []}
    var hairs: [[Hair]] = Rig.Tuft.allCases.map {_ in []}

    mutating func add(_ p: V, _ n: V, _ open: Float, colour: V, flow: V = V(0,-1,0), kind: Float, end: V? = nil, _ skin: Skin) -> UInt32 {
        vertices.append(Vertex(p:SIMD4(p,kind),n:SIMD4(n,open),uv:SIMD4(skin.packed,pack(colour:colour),pack(way:unit(flow)),pack(colour:end ?? colour))))
        return UInt32(vertices.count-1)
    }

    /// A bare or shading surface.
    mutating func add(_ surface: Surface, to part: Rig.Part, kind: Float, place: (V) -> V = {$0}, way: (V) -> V = {$0},
                      open: (V,V) -> Float = {_,_ in 1}, colour: (V,V) -> V = {_,_ in V(repeating:0.5)}, skin: (V) -> Skin) {
        let first = UInt32(vertices.count)
        for (p,n) in zip(surface.points,surface.normals) {
            _ = add(place(p),unit(way(n)),open(p,n),colour:colour(p,n),kind:kind,skin(p))
        }
        indices[part.rawValue] += surface.indices.map {$0+first}
    }

    /// Skin with its coat. `coat` is asked at every corner and again at the root of every hair.
    /// `field` is in the space of the surface, a metre there `scale` units. `hidden` says where
    /// another part of the body lies over the skin, in body space.
    mutating func grow(_ surface: Surface, _ tuft: (V) -> Rig.Tuft, field: @escaping @Sendable (V) -> Float, scale: Float, reach: Float,
                       place: @escaping @Sendable (V) -> V, way: @escaping @Sendable (V) -> V, hidden: (V) -> Bool,
                       coat: (V,V) -> Coat?, order: (V) -> Float, skin: (V) -> Skin, seed: UInt64?) {
        let first = UInt32(vertices.count)
        func open(_ p: V, _ n: V) -> Float {
            // How soon the shape comes back along the normal.
            var shut: Float = 0
            for (k,d) in [Float(0.2),0.45,0.8,1.3,2.0].enumerated() {
                let far = d*reach
                shut += max(0,far-field(p+n*far))/far*[0.28,0.24,0.20,0.16,0.12][k]
            }
            return max(0.62,1-shut*0.55)
        }
        var opens: [Float] = [], thick: [Float] = []
        for (p,n) in zip(surface.points,surface.normals) {
            let here = coat(p,n), o = open(p,n)
            opens.append(o)
            // So many hairs to a square centimetre that they lie `thick` deep.
            thick.append(here.map {$0.length > 0.0002 ? $0.thick*1e-4/(max(0.0022,$0.length)*$0.width*0.66) : 0} ?? 0)
            _ = add(place(p),unit(way(n)),o,colour:tinted(here?.root ?? rgb(46,31,27)),flow:here.map {way($0.flow)} ?? V(0,-1,0),kind:20,end:tinted(here?.end ?? rgb(58,40,34)),skin(p))
        }
        indices[(seed == nil ? Rig.Part.far : .coat).rawValue] += surface.indices.map {$0+first}
        // The coarse skin takes the hair of the fine one.
        guard let seed else {return}

        var random = Random(state:seed), areas: [Float] = [], total: Float = 0
        let list = surface.indices
        // The most each triangle is ever pulled out, over all poses.
        var pulled = [Float](repeating:1,count:list.count/3)
        do {
            let at = surface.points.map(place), skins = surface.points.map(skin)
            func area(_ q: [V], _ t: Int) -> Float {
                let a = q[Int(list[t])], b = q[Int(list[t+1])], c = q[Int(list[t+2])]
                return simd_length(simd_cross((b-a)*1000,(c-a)*1000))
            }
            for rows in posed {
                let moved = zip(at,skins).map {p,s -> V in
                    let w = min(1,max(0,s.w)), h = SIMD4(p,1)
                    func row(_ k: Int) -> Float {
                        let r = rows[s.a*3+k]*(1-w)+rows[s.b*3+k]*w, m = r*h
                        return m.x+m.y+m.z+m.w
                    }
                    return V(row(0),row(1),row(2))
                }
                for t in pulled.indices {pulled[t] = max(pulled[t],min(8,area(moved,t*3)/max(1e-4,area(at,t*3))))}
            }
        }
        for t in stride(from:0,to:list.count,by:3) {
            let a = Int(list[t]), b = Int(list[t+1]), c = Int(list[t+2])
            let area = simd_length(simd_cross(surface.points[b]-surface.points[a],surface.points[c]-surface.points[a]))*0.5
            total += area/(scale*scale)*1e4*(thick[a]+thick[b]+thick[c])/3*pow(pulled[t/3],0.9)
            areas.append(total)
        }
        var t = 0
        let count = Int(total)
        for i in 0..<count {
            let target = (Float(i)+random.next())/Float(count)*total
            while t < areas.count-1 && areas[t] < target {t += 1}
            let ia = Int(list[t*3]), ib = Int(list[t*3+1]), ic = Int(list[t*3+2])
            let s = random.next().squareRoot(), r = random.next(), wa = 1-s, wb = s*(1-r), wc = s*r
            let p = surface.points[ia]*wa+surface.points[ib]*wb+surface.points[ic]*wc
            let n = unit(surface.normals[ia]*wa+surface.normals[ib]*wb+surface.normals[ic]*wc)
            let at = place(p)
            guard let c = coat(p,n), c.length > 0.0002, !hidden(at) else {continue}
            let up = unit(way(n)), flow = way(c.flow)
            var hair = Hair.lying(at,up,flow,c,skin:skin(p),open:opens[ia]*wa+opens[ib]*wb+opens[ic]*wc,order:order(p),&random)
            if scale == 1 {
                let a = hair.skin, b = skin(p+hair.tip)
                hair.tipShare = a.a == b.a && a.b == b.b ? b.w : b.a == a.b ? 1 : b.b == a.a ? 0 : a.w
            }
            hairs[tuft(p).rawValue].append(hair)
        }
    }

    /// A closed shape drawn from a function of two turns, for the hard small things.
    mutating func shape(_ around: Int, _ along: Int, skin: Skin, kind: Float, colour: (Float,Float,V) -> V, _ point: (Float,Float) -> V) {
        let first = UInt32(vertices.count)
        for j in 0...along {
            let v = Float(j)/Float(along)
            for i in 0...around {
                let u = Float(i)/Float(around), p = point(u,v), w = min(0.998,max(0.002,v))
                var n = simd_cross(point(u+0.002,v)-point(u-0.002,v),point(u,w+0.002)-point(u,w-0.002))
                // These shapes are small, so their products are far below unit()'s floor.
                if simd_length(n) < 1e-13 {n = p-point(u,0.5)}
                _ = add(p,simd_normalize(n),1,colour:colour(u,v,p),kind:kind,skin)
            }
        }
        for j in 0..<along {
            for i in 0..<around {
                let a = first+UInt32(j*(around+1)+i), b = a+UInt32(around+1)
                indices[Rig.Part.bare.rawValue] += [a,a+1,b+1,a,b+1,b]
            }
        }
    }

    func write(to url: URL) throws {
        var data = Data(), random = Random(state:77)
        func put<T>(_ v: T) {withUnsafeBytes(of:v) {data.append(contentsOf:$0)}}
        put(UInt32(0x33_52_51_53))
        put(UInt32(vertices.count))
        for part in indices {put(UInt32(part.count))}
        let clumps = hairs.map {Clumps.of($0)}
        for tuft in clumps {put(UInt32(tuft.count))}
        vertices.withUnsafeBytes {data.append(contentsOf:$0)}
        for part in indices {part.withUnsafeBytes {data.append(contentsOf:$0)}}
        var heads: [Rig.Clump] = []
        for (kind,tuft) in clumps.enumerated() {
            for clump in tuft {
                heads.append(Clumps.head(clump,kind))
                // In no order at all, so that the first few of them are a thinner coat of the same place.
                var packed = clump.map {($0,random.next())}.sorted {$0.1 < $1.1}.map {$0.0.strand(random.next())}
                while packed.count < Rig.clump {packed.append(Rig.Strand(x:0,y:0,z:0,normal:0,tipX:0,tipY:0,tipZ:0,width:0,bones:0,root:0,tip:0))}
                packed.withUnsafeBytes {data.append(contentsOf:$0)}
            }
        }
        heads.withUnsafeBytes {data.append(contentsOf:$0)}
        try data.write(to:url)
        print("Vertices",vertices.count,"triangles",indices.map {$0.count/3},"hairs",hairs.map(\.count),
              hairs.map(\.count).reduce(0,+),"bytes",data.count)
    }
}

/// Hairs that grow side by side and face the same way, so that the game can pass over all of them at once.
enum Clumps {
    static func of(_ hairs: [Hair]) -> [[Hair]] {
        guard !hairs.isEmpty else {return []}
        // Where it grows, in millimetres, and which way it looks.
        let keys = hairs.map {h -> [Float] in
            let p = h.root*1000, n = h.normal*7
            return [p.x,p.y,p.z,n.x,n.y,n.z]
        }
        var out: [[Hair]] = []
        func split(_ list: [Int]) {
            if list.count <= Rig.clump {out.append(list.map {hairs[$0]});return}
            var axis = 0, widest: Float = -1
            for k in 0..<6 {
                var low = Float.infinity, high = -Float.infinity
                for i in list {low = min(low,keys[i][k]);high = max(high,keys[i][k])}
                if high-low > widest {widest = high-low;axis = k}
            }
            let sorted = list.sorted {keys[$0][axis] < keys[$1][axis]}
            // Whole clumps on the one side, so that only the last is left with room in it.
            let half = (list.count/Rig.clump+1)/2*Rig.clump
            split(Array(sorted[..<half]));split(Array(sorted[half...]))
        }
        split(Array(hairs.indices))
        return out
    }
    static func head(_ hairs: [Hair], _ kind: Int) -> Rig.Clump {
        let n = Float(hairs.count), way = unit(hairs.reduce(V.zero) {$0+$1.normal})
        let middle = hairs.reduce(V.zero) {$0+$1.root}/n
        // The bones of the hair nearest to the middle.
        let near = hairs.min {simd_distance($0.root,middle) < simd_distance($1.root,middle)}!
        return Rig.Clump(place:SIMD4(middle,near.skin.packed),
                         way:SIMD4(way,hairs.map {simd_dot($0.normal,way)}.min()!),
                         size:SIMD4(hairs.reduce(0) {$0+$1.width}/n,hairs.reduce(0) {$0+simd_length($1.tip)}/n,Float(kind),n))
    }
}

extension Hair {
    /// A hair of a coat: it leans with its neighbours towards the middle of their lock.
    static func lying(_ at: V, _ up: V, _ way: V, _ c: Coat, skin: Skin, open: Float, order: Float, _ random: inout Random) -> Hair {
        let flow = unit(way-up*simd_dot(way,up),V(0,-1,0))
        // The nearest of a loose lattice of locks.
        let lockSize = c.lock*0.62
        let q = at/lockSize, base = q.rounded(.down)
        var nearest = V.zero, best = Float.infinity, own: Float = 0
        for x in -1...1 {for y in -1...1 {for z in -1...1 {
            let cell = base+V(Float(x),Float(y),Float(z)), i = Int32(cell.x), j = Int32(cell.y), k = Int32(cell.z)
            let middle = cell+V(hash(i,j,k),hash(i &+ 91,j,k),hash(i,j &+ 57,k))
            let d = simd_length_squared(middle-q)
            if d < best {best = d;nearest = middle;own = hash(i,j,k &+ 33)}
        }}}
        let i = Int32(nearest.x*7), j = Int32(nearest.y*7), k = Int32(nearest.z*7)
        let bent = V(hash(i,j,k)-0.5,hash(i &+ 5,j,k)-0.5,hash(i,j &+ 5,k)-0.5)
        var pull = (nearest-q)*lockSize
        pull -= up*simd_dot(pull,up)
        let long = c.length*0.984*(0.62+0.50*random.next())*(0.88+0.24*own)
        let lift = c.lift*0.976*(0.55+0.9*random.next())
        let stray = V(random.signed(),random.signed(),random.signed())*c.stray*0.982
        let lean = unit(flow+up*lift+bent*0.42+stray)
        var hair = Hair(root:at-up*min(0.0004,c.length*0.05),normal:up,tip:lean*long+pull*(c.hold*0.80),skin:skin,
                        width:c.width*(0.75+0.5*random.next()),arch:long*0.10*(0.5+random.next()),
                        colour:c.root,end:c.end,open:open,order:order)
        let shade = 1+(own-0.5)*0.26+random.signed()*0.12, pick = random.next()
        hair.colour = c.root*shade
        hair.end = pick < c.dark ? mix(c.end,c.root,0.42)*shade : pick > 1-c.pale ? mix(c.end,c.light,0.42) : c.end*shade
        if random.next() < c.guards {
            // Longer, stiffer and straighter than the wool, with a dark band and a light end.
            hair.guardian = true
            hair.tip = unit(flow+up*(lift+0.05)+bent*0.20+stray)*(c.length*(1.10+0.40*random.next()))
            hair.width *= 1.25;hair.arch *= 0.7
            hair.colour = mix(c.root,c.end,0.35)*shade;hair.end = mix(c.end,c.light,0.30+0.35*random.next())*shade
        }
        hair.colour = tinted(hair.colour);hair.end = tinted(hair.end)
        return hair
    }
}

// MARK: - Colours, sRGB as seen in photographs of the red coat

func rgb(_ r: Float, _ g: Float, _ b: Float) -> V {V(r,g,b)/255}
let slate = rgb(74,50,40), russet = rgb(132,84,62), rust = rgb(140,89,65), fox = rgb(146,97,72)
let cream = rgb(216,194,166), creamRoot = rgb(152,128,106)
let umber = rgb(66,42,31)
let wristRoot = rgb(76,53,43), wristEnd = rgb(124,82,60)

/// The hair in the hollow of the ear: its length, how far it stands and how thick it is.
let earBack = V(0.0036,0.0080,0), hollowBy = V(0.0026,0.40,0.80), rimBy = V(3.0,6.0,0.35)
func headCoat(_ p: V, _ n: V) -> Coat? {
    let ax = abs(p.x), s: Float = p.x < 0 ? -1 : 1
    let q = inEye(p,s), k = opening(q,s)
    // The bare rim of the eye and the line of the lips.
    if q.z > 0 && k < 1.05 {return nil}
    let lips = mouthDistance(p)
    if lips < 0.34 && p.z > 5 {return nil}
    if noseDistance(p) < 0.10 {return nil}
    // Nor may hair show through the nostrils.
    let nose = inNose(p), open = V(abs(nose.x),nose.y,nose.z)
    if cone(open,V(1.35,-8.65,21.3),V(1.70,-8.5,16.0),0.62,0.55) < 0 {return nil}

    let ear = inEar(p,s)
    if ear.y > 1 && earDistance(p,s) < 0.5 && skullDistance(p) > 1.2 {
        let t = ear.y/earLong, inside = simd_dot(n,unit(V(s*0.62,0,0.78))) > 0.2 && abs(ear.x) < earWide(ear.y)-0.9
        let way = unit(Rig.earTip(s)-Rig.earRoot(s)), out = unit(V(n.x,0,n.z))
        if inside {
            return Coat(root:rgb(84,60,49),end:mix(rgb(138,104,82),rgb(104,74,58),ramp(0.45,1.0,t)),length:hollowBy.x,flow:way+out*0.45,lift:hollowBy.y,width:0.00007,thick:hollowBy.z,lock:0.0018,hold:0.45,stray:0.2)
        }
        // Long dark hair up the back of the ear, longer and longer to the tuft.
        return Coat(root:umber,end:mix(rgb(132,83,57),rgb(112,71,51),t),length:mix(earBack.x,earBack.y,ramp(0.45,1.0,t)),flow:way,
                    lift:0.16,width:0.00012,thick:2.2,lock:0.0024,hold:0.5,stray:0.12,dark:0.35,pale:0.05)
    }

    // The lie of the hair: away from the nose, parting round the eye.
    var flow = unit(p-V(0,-6,24),V(0,0,-1))
    flow = unit(flow+V(0,0,-0.55))
    if q.z > -2 {
        let g = Rig.gaze(s), up = unit(V(0,1,0)-g*g.y), side = simd_cross(up,g)
        let round = unit(side*q.x+up*q.y,flow)
        flow = unit(mix(flow,round,ramp(2.2,1.05,k)*0.75))
    }
    flow = unit(flow+V(noise(p*0.19),noise(p*0.19+V(3,1,2)),noise(p*0.19+V(5,9,4)))*0.22)

    let mottle = noise(p*0.33)*0.6+noise(p*0.8)*0.4
    // Greyer and finer on the muzzle, warm on the crown and cheeks.
    let fore = ramp(3,17,p.z), crown = ramp(1,8,p.y)
    var end = mix(rgb(144,101,74),rgb(150,88,56),crown)
    end = mix(end,rgb(138,108,89),fore*0.85)
    end = mix(end,rgb(164,106,72),ramp(7,12,ax)*(1-fore)*0.85)
    var root = mix(rgb(76,52,40),rgb(92,72,62),fore)
    var pale: Float = 0.30, dark: Float = 0.28
    var length: Float = mix(0.0046,0.0022,ramp(-4,17,p.z))
    length = mix(length,0.0072,ramp(-8,-22,p.z))
    length = mix(length,0.0048,ramp(9,13,ax)*ramp(4,-6,p.z))
    // Cream from the chin back under the jaw.
    let edge = noise(p*0.35)*1.5+noise(p*0.9)*0.8+noise(p*3.1)*1.6
    let under = ramp(-9.6,-17.0,p.y+edge-0.10*(p.z-4)*ramp(4,14,p.z)+ramp(6,12,ax)*0.8)
    end = mix(end,cream,under);root = mix(root,creamRoot,under)
    length = mix(length,chinBy.x,under)
    pale *= 1-under;dark *= 1-0.8*under
    // Paler wherever the cheek looks down, as on most wild animals: it takes the weight out of the shade there.
    let below = ramp(0.10,-0.60,n.y+noise(p*0.6)*0.12)*(1-under)
    end = mix(end,rgb(222,190,158),below*0.60);root = mix(root,rgb(150,122,100),below*0.60)
    dark *= 1-below
    // Pale upper lips either side of the nose.
    let lip = ramp(3.4,1.2,lips)*ramp(8,14,p.z)
    end = mix(end,rgb(212,184,154),lip*0.7);root = mix(root,rgb(120,98,84),lip*0.7)
    // A ring of short pale hair round the eye, open towards the nose and the ear.
    if q.z > -1.5 {
        let ring = ramp(1.72,1.34,k)*ramp(1.03,1.10,k)*0.60
        end = mix(end,rgb(192,154,118),ring);root = mix(root,rgb(104,78,62),ring)
        length = mix(length,0.0017,ramp(2.0,1.15,k))
        dark *= 1-ring
    }
    // Dark in the corner in front of the eye.
    let corner = simd_distance(p,Rig.eye(s)+V(-s*2.2,-1.6,5.2))
    end = mix(end,rgb(112,79,61),ramp(3.0,1.0,corner)*0.25)
    end *= 1+mottle*0.16
    let fine = ramp(0.0050,0.0012,length)
    // Under the jaw it would lie straight into the throat. There it hangs down over the seam.
    let seam = ramp(0.0070,0.0005,trunkDistance(Rig.body(fromHead:p)))*under
    length *= 1+chinBy.y*seam
    return Coat(root:root,end:end,length:length,flow:flow,lift:mix(0.26,0.32,fore)+chinBy.z*seam,width:mix(0.000080,0.000060,fine),
                thick:mix(2.7,2.3,fine),lock:mix(0.0018,0.0009,fine),hold:0.45,stray:mix(0.17,0.34,under),dark:dark,pale:pale)
}

// MARK: - The body (metres)

func trunkDistance(_ p: V) -> Float {trunkShape(p)-(1.017-1)*0.020}
/// One long drop: the neck runs on into the shoulders as wide as the head, and nothing is drawn in at the waist.
let trunkPath: [(V,Float)] = {
    let r: [Float] = [0.0150,0.0205,0.0198,0.0186,0.0172,0.0138,0.0102], z: [Float] = [0.0440,0.0438,0.0452,0.0450,0.0448,0.0466,0.0496]
    return zip([-0.062,-0.038,-0.008,0.022,0.044,0.067,0.088] as [Float],zip(z,r)).map {(V(0,$0,$1.0),$1.1)}
}()
let flankSide = V(1.10,0.05,0), padAt = V(0.0128,0.041,0.0430), padBy = V(0.0098,0.0185,0.0145)
let ridgeAt = V(0.0098,0.038,0.0545), ridgeBy = V(0.0050,0.0150,0.0080)
let hipAt = V(0.0150,-0.0400,0.0430), hipBy = V(0.0125,0.0225,0.0170)
let throatBy = V(0.0120,0.0100,0)
func trunkShape(_ p: V) -> Float {
    let path = trunkPath
    // Rather deeper than wide. The thickness of the woolly undercoat is part of it.
    // Loose skin fills the flanks between ribs and haunches, or the stretched animal would look laced in.
    let flank = ramp(-0.030,-0.004,p.y)*ramp(0.046,0.020,p.y), q = V(p.x*(flankSide.x-flankSide.y*flank),p.y,p.z)
    var d = Float.infinity
    for i in 1..<path.count {
        d = smin(d,cone(q,V(0,path[i-1].0.y,path[i-1].0.z),V(0,path[i].0.y,path[i].0.z),path[i-1].1,path[i].1),0.010)
    }
    // A full throat, so that no edge shows where the jaw meets the neck as the head turns and lifts.
    d = smin(d,cone(p,V(0,0.066,0.040),V(0,0.092,0.0435),throatBy.x,throatBy.y),0.008)
    for s: Float in [-1,1] {
        // Shoulder blades and haunches.
        d = smin(d,ellipsoid(p,V(s*padAt.x,padAt.y,padAt.z),padBy),0.008)
        d = smin(d,ellipsoid(p,V(s*ridgeAt.x,ridgeAt.y,ridgeAt.z),ridgeBy),0.007)
        d = smin(d,ellipsoid(p,V(s*hipAt.x,hipAt.y,hipAt.z),hipBy),0.010)
    }
    return d
}

/// 1 on the cream front, 0 on the russet. There is no line between them: across a centimetre
/// cream hairs stand among russet ones, fewer and fewer, in uneven tongues.
let bibBy = V(0.0165,0.0130,0.0045), bibEdge: Float = 0.0018, bibTurn = V(0.16,-0.24,0)
func front(_ p: V, _ n: V) -> Float {
    let ragged = noise(p*85)*0.0042+noise(p*210)*0.0024
    let single = noise(p*2600)*0.0052
    // Wide on the chest and throat, narrower between the legs.
    let half = mix(bibBy.x,bibBy.y,ramp(0.034,0.006,p.y))+0.0015*ramp(0.050,0.072,p.y)-bibBy.z*ramp(0.004,-0.030,p.y)
    // Round the throat it reaches higher, so that chest and jaw meet in one colour when the head turns.
    let throat = 0.18*ramp(0.050,0.070,p.y)
    return ramp(bibEdge,-bibEdge,abs(p.x)-half+ragged+single)*ramp(bibTurn.x+throat,bibTurn.y+throat,n.z+noise(p*160)*0.14+noise(p*2300)*0.20)
}
/// How long the hair is on the shoulders, the rump, the nape, the belly and the throat.
let furBy: [Float] = [0.0098,0.0125,0.0066,0.0084,0.0135]
let chinBy = V(0.0044,1.5,0.45)
func trunkCoat(_ p: V, _ n: V, bib: Float = 1) -> Coat? {
    let mottle = noise(p*95)*0.6+noise(p*240)*0.4
    // The rump looks backwards and not up, and is as russet as the back.
    let back = max(ramp(0.10,0.92,n.z),ramp(0.10,0.60,-n.y)*ramp(-0.020,-0.044,p.y)*ramp(-0.75,-0.30,n.z))
    var end = mix(rgb(139,107,86),mix(russet,rgb(138,98,76),0.25),back)
    // The middle of the back is a little darker. It has no edge.
    end = mix(end,rgb(92,56,41),ramp(0.012,0.000,abs(p.x)+noise(p*130)*0.005)*back*0.20)
    end = mix(end,rgb(146,95,69),ramp(0.050,0.092,p.y)*0.45)
    // It is seen from below, where little light falls, and carries longer and paler ends.
    let rump = ramp(0.0,0.60,-n.y)*ramp(-0.014,-0.044,p.y)
    end = mix(end,rust,0.55*rump)*(1+0.24*rump)
    end *= 1+mottle*0.20
    let light = front(p,n)*bib
    let root = mix(slate,creamRoot,light)
    end = mix(end,cream,light)
    var length = mix(furBy[0],furBy[1],ramp(0.04,-0.05,p.y))*mix(0.86,1,back)
    length = mix(length,furBy[2],ramp(0.040,0.092,p.y))
    length = mix(length,furBy[3],light)
    // Longer and looser over the throat, to run on over the line of the jaw.
    length = mix(length,furBy[4],light*ramp(0.060,0.078,p.y))
    // Back along the body, falling away to the sides, whorled a little on the chest.
    var flow = V(p.x*7,-1,-0.18*(1-back))
    flow += V(noise(p*60),0,noise(p*60+V(4,2,7)))*0.28
    return Coat(root:root,end:end,length:length,flow:unit(flow),lift:mix(0.13,0.20,back)*(1+0.5*noise(p*70)),width:0.000124,
                thick:mix(2.14,1.95,light),lock:mix(0.0024,0.0028,light),hold:mix(0.52,0.60,light),stray:0.07,
                dark:0.12*(1-light),pale:0.10*(1-light),guards:mix(0.05,0.10,back)*(1-light))
}

func share(_ t: Float, _ middles: [Float], _ first: Int) -> Skin {
    if t <= middles[0] {return .one(first)}
    for i in 1..<middles.count where t <= middles[i] {
        return Skin(a:first+i-1,b:first+i,w:(t-middles[i-1])/(middles[i]-middles[i-1]))
    }
    return .one(first+middles.count-1)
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

func armDistance(_ p: V, _ s: Float) -> Float {
    // The undercoat thins out towards the wrist, so that no cuff stands over the hand.
    let g: Float = 0.00135*ramp(1.95,1.2,along(p,armJoints(s)).at)
    return armShape(p,s)-g
}
/// Upper arm at the shoulder and the elbow, its muscle, then the forearm down to the wrist.
let armR: [Float] = [0.0098,0.0066,0.0098,0.0090,0.0086,0.0058,0.0055,0.0055,0.0028]
func armShape(_ p: V, _ s: Float) -> Float {
    let a = Rig.shoulder(s), b = Rig.elbow(s), c = Rig.wrist(s), up = unit(b-a), fore = unit(c-b)
    var d = cone(p,a,b,armR[0],armR[1])
    d = smin(d,ellipsoid(p,a+(b-a)*0.55,V(armR[2],armR[3],armR[4])),0.006)
    // Muscle below the elbow, sinew above the wrist.
    d = smin(d,cone(p,b-up*0.001,b+fore*0.013,armR[5],armR[6]),0.005)
    return smin(d,cone(p,b+fore*0.010,c-fore*0.001,armR[7],armR[8]),0.005)
}
func legDistance(_ p: V, _ s: Float) -> Float {
    let g: Float = 0.0004
    return legShape(p,s)-g
}
/// The thigh, its bulk, and the shank from the knee to the heel.
let legR: [Float] = [0.0170,0.0118,0.0158,0.0215,0.0148,0.0102,0.0076,0.0042]
func legShape(_ p: V, _ s: Float) -> Float {
    let a = Rig.hip(s), b = Rig.knee(s), c = Rig.ankle(s), e = Rig.ball(s), shin = unit(c-b)
    var d = cone(p,a,b,legR[0],legR[1])
    d = smin(d,ellipsoid(p,mix(a,b,0.45)+V(0,-0.005,0),V(legR[2],legR[3],legR[4])),0.010)
    // The great muscle in front of the thigh and the one behind it, with a hollow between.
    d = smin(d,ellipsoid(p,mix(a,b,0.60)+V(s*0.0030,0.0060,0.0020),V(0.0105,0.0095,0.0115)),0.006)
    d = smin(d,ellipsoid(p,mix(a,b,0.52)+V(s*0.0010,-0.0125,0.0000),V(0.0115,0.0085,0.0105)),0.007)
    d = smin(d,cone(p,b,b+shin*0.020,legR[5],legR[6]),0.008)
    d = smin(d,cone(p,b+shin*0.016,c,legR[6],legR[7]),0.006)
    return smin(d,cone(p,c,e,0.0048,0.0046),0.003)
}

struct Paw {
    let palm: V
    let toes: [(V,V,V,V,Float)]
    let half: V
    /// The way the fingers point, and across them.
    let ahead, across: V
    func local(_ p: V) -> V {let q = p-palm;return V(simd_dot(q,across),simd_dot(q,ahead),q.z)}
    func place(_ q: V) -> V {palm+across*q.x+ahead*q.y+V(0,0,q.z)}
    func distance(_ body: V) -> Float {
        let p = local(body)
        var d = smin(ellipsoid(p,V(0,-0.0010,0.0008),half),cone(p,V(0,-0.002,0.0014),V(0,-0.0125,0.0050),0.0038,0.0029),0.003)
        for (a,b,c,e,r) in toes {
            // Two joints and a pad under the end.
            var toe = smin(cone(p,a,b,r*1.12,r),cone(p,b,c,r,r*0.90),0.0008)
            toe = smin(toe,cone(p,c,e,r*0.90,r*0.98),0.0008)
            d = smin(d,toe,0.0011)
        }
        return d
    }
}
/// Four long fingers in front, five toes behind.
func paw(_ s: Float, front: Bool) -> Paw {
    let count = front ? 4 : 5, ahead = front ? V(0,1,0) : Rig.toes(s)
    let toes = (0..<count).map { k -> (V,V,V,V,Float) in
        let f = Float(k)-Float(count-1)/2, outer = abs(f)/(Float(count-1)/2)
        let fan: Float = (front ? 0.30 : 0.22)*1.428, long: Float = (front ? 0.0140 : 0.0165)*0.948*(1-0.24*outer*outer)
        let way = unit(V(f*fan/1.5+(front ? s*0.05 : s*0.08),1,0))
        let a = V(f*(front ? 0.0027 : 0.0024),front ? 0.0030 : 0.0040,0.0010)
        return (a,a+way*long*0.42+V(0,0,0.0034),a+way*long*0.80+V(0,0,0.0018),a+way*long+V(0,0,-0.0016),(front ? 0.00125 : 0.00135)*1.019)
    }
    return Paw(palm:front ? Rig.palm(s) : Rig.ball(s),toes:toes,half:front ? V(0.0046,0.0060,0.0032) : V(0.0050,0.0085,0.0034),
               ahead:ahead,across:simd_cross(ahead,V(0,0,1)))
}

func limbCoat(_ p: V, _ n: V, light: Float, length: Float, flow: V, dark: Float) -> Coat {
    var end = mix(rust,rgb(138,95,72),dark)
    end *= 1+(noise(p*130)*0.6+noise(p*330)*0.4)*0.10
    let fine = ramp(0.009,0.002,length)
    return Coat(root:mix(slate,creamRoot,light),end:mix(end,cream,light),length:length,flow:flow+V(noise(p*80),noise(p*80+V(2,5,1)),0)*0.18,
                lift:0.21,width:mix(0.000112,0.000088,fine),thick:mix(2.36,2.0,fine),lock:mix(0.0026,0.0011,fine),hold:mix(0.6,0.35,fine),
                stray:0.11,dark:0.18*(1-light),pale:0.10*(1-light))
}

func low(_ joints: [V], _ room: Float) -> V {joints.reduce(joints[0],simd_min)-V(repeating:room)}
func high(_ joints: [V], _ room: Float) -> V {joints.reduce(joints[0],simd_max)+V(repeating:room)}

func armJoints(_ s: Float) -> [V] {[Rig.shoulder(s),Rig.elbow(s),Rig.wrist(s)]}
func legJoints(_ s: Float) -> [V] {[Rig.hip(s),Rig.knee(s),Rig.ankle(s),Rig.ball(s)]}
let limbBlend = V(0.0230,0.0190,0)
func bodyDistance(_ p: V) -> Float {
    let s: Float = p.x < 0 ? -1 : 1
    return smin(smin(trunkDistance(p),armDistance(p,s),limbBlend.x),legDistance(p,s),limbBlend.y)
}
/// The limb nearest to a place, how far along it that lies, and how much it belongs to it
/// rather than to the trunk.
func limb(_ p: V) -> (front: Bool, at: Float, share: Float) {
    let s: Float = p.x < 0 ? -1 : 1, front = armDistance(p,s) < legDistance(p,s)
    let at = along(p,front ? armJoints(s) : legJoints(s)).at
    let near = front ? armDistance(p,s) : legDistance(p,s)
    return (front,at,ramp(0.004,-0.004,near-trunkDistance(p))*ramp(0.10,0.60,at))
}
/// How far the first bone of the limb has taken over from the body: gradually, over the crease. It leaves the
/// middle of the back and of the belly to the spine. On the shoulder it begins higher up, so that the blade
/// slides under the skin as the arm swings.
func owned(_ p: V) -> Float {
    let l = limb(p), s: Float = p.x < 0 ? -1 : 1, near = l.front ? armDistance(p,s) : legDistance(p,s), over = trunkDistance(p)-near
    let aside = ramp(0.006,0.020,abs(p.x))
    if !l.front {return ramp(-0.016,0.010,over)*ramp(-0.10,0.75,l.at)*aside}
    return ramp(-0.020,0.008,over)*mix(0.30,1,ramp(0,0.70,l.at))*aside*besideNeck(p)
}
/// The arm keeps off the neck, but not beyond the width of it.
func besideNeck(_ p: V) -> Float {max(ramp(0.076,0.052,p.y),ramp(0.020,0.028,abs(p.x)))}
/// Where a place lies along the spine, counted in bones. Before a limb takes over, its share has settled on the
/// bone that the limb hangs from. Both limbs are always asked: when only the nearer one was, the share jumped
/// from one bone to the next in a ring round the waist, and with every bend of the back a step ran across it.
func spineAt(_ p: V) -> Float {
    let middles: [Float] = [-0.044,-0.006,0.033,0.067,0.108], s: Float = p.x < 0 ? -1 : 1, t = trunkDistance(p)
    var c: Float = p.y <= middles[0] ? 0 : 4
    for i in 1..<middles.count where p.y > middles[i-1] && p.y <= middles[i] {c = Float(i-1)+(p.y-middles[i-1])/(middles[i]-middles[i-1])}
    // How far it still is to the skin that each limb takes. Between the two it goes over by the nearer one.
    let toLeg = max(0,legDistance(p,s)-t-0.0140), toArm = max(0,armDistance(p,s)-t-0.0175)+0.03*(1-besideNeck(p))
    let between = Float(Rig.chest)*toLeg/max(1e-5,toLeg+toArm)
    return mix(c,between,ramp(0.020,0,min(toLeg,toArm))*ramp(0,0.0065,abs(p.x)))
}
/// Across the wrist the skin of forearm and hand turns gradually from one bone to the other. If either
/// kept to its own, the light would break off in a ring.
func wristSkin(_ p: V, _ s: Float, _ first: Int) -> Skin {
    Skin(a:first+1,b:first+2,w:ramp(1.80,2.42,along(p,armJoints(s)+[Rig.palm(s)]).at))
}
func bodySkin(_ p: V) -> Skin {
    let l = limb(p), i = p.x < 0 ? 0 : 1, first = (l.front ? Rig.arms : Rig.legs)+i*3, s: Float = p.x < 0 ? -1 : 1
    let own = owned(p)
    if own < 0.02 {
        let c = spineAt(p), k = min(3,Int(c))
        return Skin(a:k,b:k+1,w:c-Float(k))
    }
    if own < 0.98 {return Skin(a:l.front ? Rig.chest : Rig.pelvis,b:first,w:own)}
    return l.front && l.at > 1.5 ? wristSkin(p,s,first) : share(l.at,l.front ? [0.74,1.26] : [0.74,1.26,2.0],first)
}
/// The pale inside of the limbs: where it begins and is whole, by the way the skin looks, and how far down it goes. Arm, leg.
let innerBy: [Float] = [-0.35,-0.70,1.10,-0.45,-0.80,1.30]
let furArm = V(0.0074,0.0030,0.0021), furLeg = V(0.0112,0.0034,0.75)
func bodyCoat(_ p: V, _ n: V) -> Coat? {
    let l = limb(p), s: Float = p.x < 0 ? -1 : 1
    // The cream of the belly does not run on to the thigh.
    guard var c = trunkCoat(p,n,bib:l.front ? 1 : 1-ramp(0,0.22,l.share)) else {return nil}
    // Skin that opens out as a limb moves carries more and longer hair.
    let own = owned(p), fold = ramp(0.0,0.25,own)*ramp(1.0,0.75,own)
    func full(_ c: Coat) -> Coat {
        var c = c
        c.thick *= 1+1.0*fold
        c.length *= 1+0.20*fold
        // Skin that is pulled out sideways would swallow hair that lies flat on it.
        c.lift += 0.10*fold
        return c
    }
    if l.share <= 0 {return full(c)}
    var other: Coat
    if l.front {
        let j = armJoints(s), inner = ramp(innerBy[0],innerBy[1],n.z*0.95+noise(p*200)*0.10+noise(p*2300)*0.12)*ramp(innerBy[2],innerBy[2]-0.5,l.at)
        other = limbCoat(p,n,light:inner,length:mix(mix(furArm.x,furArm.y,ramp(0.2,1.3,l.at)),furArm.z,ramp(1.4,1.95,l.at)),
                         flow:mix(unit(V(s*0.40*(1-ramp(0.0,0.6,n.z)),-0.85,-0.60+0.40*ramp(0.0,0.6,n.z))),unit(j[2]-j[1]),ramp(0.55,1.25,l.at)),dark:0.35*ramp(1.0,2.0,l.at))
        // It darkens towards the hand and meets it in one colour, or the wrist would wear a cuff.
        let near = ramp(0.95,1.80,l.at)*(1-0.8*inner)
        other.end = mix(other.end,wristEnd,near);other.root = mix(other.root,wristRoot,near)
    } else {
        // Over the haunch it runs back and down as on the flank, then along the shank.
        let j = legJoints(s), shank = unit(j[2]-j[1]), foot = unit(j[3]-j[2])
        let inner = ramp(innerBy[3],innerBy[4],n.z*0.95+noise(p*200)*0.10+noise(p*2300)*0.12)*ramp(innerBy[5],innerBy[5]-0.5,l.at)
        let way = l.at < 1.6 ? mix(unit(V(s*0.35,-0.95,-0.35)),shank,ramp(0.5,1.2,l.at)) : mix(shank,foot,ramp(1.75,2.15,l.at))
        other = limbCoat(p,n,light:inner,length:mix(furLeg.x,furLeg.y,ramp(furLeg.z,2.1,l.at)),flow:way,dark:0.45*ramp(1.5,2.5,l.at))
        other.end = mix(other.end,rgb(118,80,59),ramp(1.35,2.3,l.at)*0.8*(1-inner))
    }
    let k = l.share
    // Its colour changes over a longer way than its lie, or a line would show where the haunch begins.
    let dyed = k*(l.front ? ramp(0.05,0.70,l.at) : ramp(0.15,1.0,l.at))
    c.root = mix(c.root,other.root,dyed);c.end = mix(c.end,other.end,dyed)
    c.length = mix(c.length,other.length,k);c.flow = unit(mix(unit(c.flow),unit(other.flow),k))
    c.lift = mix(c.lift,other.lift,k);c.width = mix(c.width,other.width,k);c.thick = mix(c.thick,other.thick,k)
    c.hold = mix(c.hold,other.hold,k);c.stray = mix(c.stray,other.stray,k)
    c.guards = mix(c.guards,0.06*ramp(1.6,0.8,l.at),k)
    if k > 0.5 {c.lock = other.lock}
    return full(c)
}

/// The brush: its share of the full width at the root, how flat it is parted, the length of its hair at the root and
/// from the middle on, the share of that at the rump and on its back, and how far it stands out on its back and to the sides.
let tailBy: [Float] = [0.55,0.46,0.0260,0.0400,0.62,0.66,0.26,0.80]
/// Hairs of a tuft, how far they reach, and those of the rim.
let tuftBy: [Float] = [800,3,12,4,1300]
func build() -> Model {
    var model = Model()
    let still: @Sendable (V) -> V = {$0}

    // MARK: Head
    let toBody: @Sendable (V) -> V = {Rig.body(fromHead:$0)}, wayOut: @Sendable (V) -> V = {Rig.body(headWay:$0)}
    func headSkin(_ p: V) -> Skin {
        for (i,s) in [Float(-1),1].enumerated() {
            let ear = inEar(p,s)
            if ear.y > -1 && earDistance(p,s) < 1.5 {return Skin(a:Rig.head,b:Rig.ears+i,w:ramp(0,10,ear.y))}
        }
        return .one(Rig.head)
    }
    for (step,seed) in [(Float(0.60),UInt64(0x5C1F_FE12)),(1.15,nil)] as [(Float,UInt64?)] {
    let skull = surfaceNet(V(-32,-19,-35),V(32,40,26),step,headDistance)
    model.grow(skull,{_ in .head},field:headDistance,scale:1000,reach:3.5,place:toBody,way:wayOut,hidden:{p in
        // The neck takes over at the nape. Under the jaw the coat goes on, for when the head turns.
        trunkDistance(p) < -0.0160 && p.z > 0.052
    },coat:headCoat,order:{p in
        let ear = inEar(p,p.x < 0 ? -1 : 1)
        // The ears first, from the tip down, then from the nape to the nose.
        return ear.y > 1 && skullDistance(p) > 1.2 ? -100-ear.y : p.z
    },skin:headSkin,seed:seed)
    }
    let pad = surfaceNet(V(-7,-13.5,14),V(7,-3,26),0.20,noseDistance)
    model.add(pad,to:.bare,kind:23,place:toBody,way:wayOut,open:{p,n in
        var shut: Float = 0
        for far: Float in [0.3,0.7,1.2] {shut += max(0,far-noseDistance(p+n*far))/far/3}
        return max(0.05,1-shut*1.1)
    },colour:{p,_ in
        mix(rgb(82,57,47),rgb(58,40,34),ramp(-7.0,-9.6,p.y)+noise(p*2.2)*0.2)
    },skin:{_ in .one(Rig.head)})
    // Eyes. The shader paints them; the mesh only says where the ball is.
    for s: Float in [-1,1] {
        model.shape(48,32,skin:.one(Rig.head),kind:22,colour:{_,_,_ in rgb(20,12,8)}) { u,v in
            let turn = u*2 * .pi, rise = (v-0.5) * .pi
            return Rig.body(fromHead:Rig.eye(s)+V(cos(rise)*sin(turn),sin(rise),cos(rise)*cos(turn))*Rig.eyeRadius)
        }
    }

    // MARK: Trunk and limbs
    // One skin, so that shoulders and haunches flow out of the body.
    for (step,seed) in [(Float(0.0025),UInt64(0xA11CE)),(0.0032,nil)] as [(Float,UInt64?)] {
    let body = surfaceNet(V(-0.094,-0.080,-0.018),V(0.094,0.106,0.082),step,bodyDistance)
    model.grow(body,{p in
        let l = limb(p)
        guard l.share > 0.5 else {return .trunk}
        return l.front ? (p.x < 0 ? .leftArm : .rightArm) : (p.x < 0 ? .leftLeg : .rightLeg)
    },field:bodyDistance,scale:1,reach:0.008,place:still,way:still,hidden:{p in
        skullDistance(V(-p.x,p.z-Rig.headOrigin.z,p.y-Rig.headOrigin.y)/Rig.unit) < -11.0 && p.z > 0.052
    },coat:bodyCoat,order:{p in
        let l = limb(p)
        return l.share > 0.5 ? -l.at : p.y
    },skin:bodySkin,seed:seed)
    }

    for (i,s) in [Float(-1),1].enumerated() {
        let arm = Rig.arms+i*3, leg = Rig.legs+i*3
        let armTuft: Rig.Tuft = i == 0 ? .leftArm : .rightArm, legTuft: Rig.Tuft = i == 0 ? .leftLeg : .rightLeg
        // Hands and feet.
        for front in [true,false] {
            let hand = paw(s,front:front), bone = front ? arm+2 : leg+2
            let field: @Sendable (V) -> Float = {paw(s,front:front).distance($0)}
            for step: Float in [0.00082,0.0013] {
            let mesh = surfaceNet(hand.palm+V(-0.030,-0.030,-0.006),hand.palm+V(0.030,0.030,0.012),step,field)
            model.grow(mesh,{_ in front ? armTuft : legTuft},field:field,scale:1,reach:0.0022,place:still,way:still,hidden:{_ in false},coat:{p,n in
                let out = hand.local(p).y
                // The soles and the pads are bare.
                if n.z < -0.45 {return nil}
                // On the wrist it still lies as on the forearm.
                let j = armJoints(s), lie = front ? mix(unit(j[2]-j[1]),hand.ahead+V(0,0,0.05),ramp(1.85,2.75,along(p,j+[Rig.palm(s)]).at)) : hand.ahead+V(0,0,0.05)
                var c = limbCoat(p,n,light:0,length:mix(0.0032,0.0013,ramp(-0.004,0.012,out)),flow:lie,dark:mix(0.35,0.95,ramp(0,0.014,out)))
                c.lift = 0.20
                c.root = front ? wristRoot : rgb(78,55,46)
                c.end = front ? mix(wristEnd*(1+0.24*ramp(-0.002,-0.012,out)),rgb(104,71,54),ramp(0,0.014,out)) : mix(c.end,rgb(112,76,57),0.8)
                c.width = 0.00007
                c.thick = mix(2.0,1.2,ramp(-0.010,0.002,out))
                c.length *= 1.15*0.838
                c.stray = 0.16
                return c
            },order:{-10-hand.local($0).y},skin:{front ? wristSkin($0,s,arm) : .one(bone)},seed:step > 0.001 ? nil : 0xF00+UInt64(i*2)+(front ? 1 : 0))
            }
            for (_,_,c,e,r) in hand.toes {
                let way = unit(V(e.x-c.x,e.y-c.y,0)), long: Float = front ? 0.0054 : 0.0048
                let p0 = e+V(0,0,r*0.45), p1 = p0+way*long*0.60+V(0,0,long*0.22), p2 = p0+way*long*0.90-V(0,0,long*0.62)
                model.shape(8,10,skin:.one(bone),kind:27,colour:{_,v,_ in mix(rgb(56,40,32),rgb(26,18,15),v)}) { u,v in
                    let t = min(1,max(0,v)), m = 1-t
                    let centre = p0*(m*m)+p1*(2*m*t)+p2*(t*t), dir = unit((p1-p0)*m+(p2-p1)*t)
                    let side = unit(simd_cross(dir,V(0,0,1)),V(1,0,0)), top = simd_cross(side,dir)
                    let wide = r*0.62*pow(1-t,0.75)*min(1,0.5+t*4)+0.00004, turn = u*2 * .pi
                    return hand.place(centre+side*cos(turn)*wide*0.72-top*sin(turn)*wide*1.25)
                }
            }
        }
    }

    // MARK: Tail
    let long = Rig.tailStep*Float(Rig.tailBones), root = Rig.tailRoot
    /// Half the width of the brush and of its woolly core, `t` of the way along.
    func full(_ t: Float) -> Float {mix(tailBy[0],1,ramp(0,0.42,t))*mix(1,0.55,ramp(0.80,1.05,t))}
    let wool: @Sendable (V) -> Float = {p in
        let t = (Rig.tailRoot.y-p.y)/(Rig.tailStep*Float(Rig.tailBones)), c = min(1,max(0,t))
        let size = mix(0.35,1,ramp(0,0.28,c))*mix(1,0.30,ramp(0.70,1.0,c))
        let half = V2(0.0100,0.0078)*size, q = V2(p.x,p.z-Rig.tailRoot.z)/half
        return max((simd_length(q)-1)*half.y,max(p.y-Rig.tailRoot.y+0.001,Rig.tailRoot.y-0.182-p.y))
    }
    func tailSkin(_ t: Float) -> Skin {share(t*Float(Rig.tailBones)-0.5,(0..<Rig.tailBones).map {Float($0)},Rig.tail)}
    let core = surfaceNet(root+V(-0.017,-long-0.012,-0.012),root+V(0.017,0.010,0.012),0.0022,wool)
    for part in [Rig.Part.coat,.far] {
        model.add(core,to:part,kind:20,open:{_,_ in 0.75},colour:{p,_ in
            // Its end shows where the brush points at the eye, and must not be a dark dot there.
            mix(rgb(92,60,45),rgb(142,97,70),ramp(0.72,0.95,(root.y-p.y)/long))*(1+noise(p*160)*0.12)
        },skin:{p in tailSkin((root.y-p.y)/long)})
    }
    var random = Random(state:0x7A11)
    let count = 43500
    for i in 0..<count {
        let t = min(1,pow((Float(i)+random.next())/Float(count),0.94)*1.02), under = random.next() < 0.30
        // Two rows more than a bottle brush: the hair is parted along the bone, above and below.
        let spun = random.next()*2 * .pi, turn = atan2(sin(spun)*tailBy[1],cos(spun))
        let side = abs(cos(turn)), out = V(cos(turn),0,sin(turn)), size = full(t)
        let lock = noise(V(t*46,cos(turn)*2.4,sin(turn)*2.4)), wave = noise(V(t*11,cos(turn)*1.3+5,sin(turn)*1.3))
        // It lies close where it leaves the rump, stands out furthest half way and draws together at the end.
        let open = (under ? 0.70 : mix(tailBy[6],tailBy[7],side)*(0.60+0.75*random.next()))*mix(0.75,1,ramp(0,0.20,t))*mix(1,0.26,ramp(0.80,1,t))*(1+lock*0.20)
        let length = (under ? 0.0140 : mix(tailBy[2],tailBy[3],ramp(0.1,0.6,t)))*mix(tailBy[4],1,ramp(0,0.30,t))*mix(tailBy[5],1,side)*(0.62+0.50*random.next())
        let aside = V(random.signed(),random.signed(),random.signed())*0.10+V(-sin(turn),0,cos(turn))*(lock*0.34+wave*0.26)
        let lean = unit(V(0,-1,0)+out*open+aside)
        let slim = size*mix(1,0.35,ramp(0.7,1,t))
        let place = V(root.x+cos(turn)*0.0088*slim,root.y-t*long,root.z+sin(turn)*0.0069*slim)
        let shade = 1+lock*0.13+wave*0.08+random.signed()*0.08
        // Russet along the bone, sandy at the tips, so that the rim stands light against the bark.
        var end = mix(rgb(134,85,60),rgb(149,98,69),ramp(0.1,0.9,t))*shade
        let pick = random.next()
        if pick < 0.16 {end = mix(end,rgb(88,60,49)*shade,0.45)} else if pick > 0.76 {end = mix(end,rgb(190,144,106),0.40)}
        if under {end = mix(end,rgb(96,62,46),0.5)}
        model.hairs[Rig.Tuft.tail.rawValue].append(Hair(root:place,normal:out,tip:lean*length,skin:tailSkin(t),
            width:(under ? 0.00014 : 0.00012)*(0.70+0.6*random.next()),arch:length*(0.09+0.09*random.next())*mix(0.6,1,side),
            colour:rgb(84,52,38)*(0.88+0.24*random.next()),end:tinted(end),open:mix(0.7,1,ramp(0,0.2,t))))
    }

    // MARK: Tufts and whiskers
    for (i,s) in [Float(-1),1].enumerated() {
        let base = Rig.earRoot(s), tip = Rig.earTip(s), way = unit(tip-base), lean = V(s*0.62,0,0.78)
        let front = unit(lean-way*simd_dot(lean,way)), across = simd_cross(way,front)
        // The tuft: a brush of long dark hair that goes on in the line of the ear.
        for _ in 0..<Int(tuftBy[0]) {
            let back = random.next()*13, before = random.next() < 0.40, edge = max(0.6,earWide(earLong-back)*0.80), wide = edge*random.signed()
            let at = tip-way*(back+0.5)+across*wide+front*(0.04*wide*wide-(before ? 0.5 : 2.0)+random.signed()*0.4)
            let reach = back*0.85+(tuftBy[1]+tuftBy[2]*random.next()*random.next()+tuftBy[3]*random.next())*(1-0.35*abs(wide)/6)
            // Tips draw together, then the outermost part a little.
            let goal = tip+way*(reach-back)+across*(wide*0.55+random.signed()*2.2)+front*(random.signed()*1.8-2.6)+V(s*1.6,0,-1.0)
            let shade = 0.86+0.28*random.next(), pale = random.next()
            model.hairs[Rig.Tuft.head.rawValue].append(Hair(root:Rig.body(fromHead:at),normal:Rig.body(headWay:way),
                tip:Rig.body(headWay:goal-at)*Rig.unit,skin:.one(Rig.ears+i),width:0.00007,arch:0.0008,
                colour:rgb(74,48,36)*shade,end:mix(rgb(66,46,37),rgb(136,92,64),pale*pale)*shade,open:0.9,order:-150-back))
        }
        // The rim: russet hair that stands out from the edge all the way up and runs into the tuft.
        for _ in 0..<Int(tuftBy[4]) {
            let y = 1.5+(earLong-1.5)*random.next(), t = y/earLong, edge: Float = random.next() < 0.5 ? -1 : 1
            let wide = edge*earWide(y)*(0.80+0.20*random.next())
            let at = base+way*y+across*wide+front*(0.06*wide*wide-1.1+random.signed()*1.0)
            let long = mix(rimBy.x,rimBy.y,ramp(0.15,1,t))*(0.6+0.7*random.next())
            // Some of it leans in over the hollow and breaks the edge.
            let over = random.next() < rimBy.z
            let lie = unit(way*(0.80+0.15*t)+across*(edge*(over ? -0.55 : 0.62-0.30*t)+random.signed()*0.22)+front*(over ? 0.55 : random.signed()*0.30-0.15))
            let shade = 0.84+0.32*random.next()
            model.hairs[Rig.Tuft.head.rawValue].append(Hair(root:Rig.body(fromHead:at),normal:Rig.body(headWay:over ? front : across*edge),
                tip:Rig.body(headWay:lie)*long*Rig.unit,skin:Skin(a:Rig.head,b:Rig.ears+i,w:ramp(0,10,y)),width:0.00007,arch:0.0004,
                colour:rgb(92,58,42)*shade,end:mix(rgb(156,98,66),rgb(120,82,62),t)*shade,open:0.9,order:-140))
        }
        // Whiskers: four rows on the pad, a few over the eye and on the cheek. Black, stiff, fine.
        func whisker(_ at: V, _ way: V, _ length: Float, _ width: Float) {
            let fair = random.next() < 0.22
            var near = at
            for _ in 0..<12 {near -= unit(gradient(headDistance,near,0.2))*headDistance(near)*0.8}
            model.hairs[Rig.Tuft.whiskers.rawValue].append(Hair(root:Rig.body(fromHead:near),normal:Rig.body(headWay:V(0,1,0.2)),
                tip:Rig.body(headWay:unit(way+V(0,-0.42,0)))*length*Rig.unit,skin:.one(Rig.head),width:width,arch:length*Rig.unit*0.11,
                colour:fair ? rgb(120,96,76) : rgb(40,30,25),end:fair ? rgb(160,138,112) : rgb(70,54,43),lone:true,order:1000))
        }
        for row in 0..<4 {
            for k in 0..<(row == 3 ? 2 : 4) {
                let f = Float(k)/3, r = Float(row)
                let at = V(s*(4.2+f*2.2),-7.6-r*1.35-f*0.4,18.2-f*6.0)
                let lie = V(s*(0.95+random.signed()*0.08),0.10-r*0.24+random.signed()*0.07,-0.10-0.45*(1-f)+random.signed()*0.08)
                whisker(at,lie,mix(16,40,ramp(0,0.9,f))*(0.85+0.3*random.next())*(row == 3 ? 0.6 : 1),mix(0.00007,0.00011,f))
            }
        }
        for k in 0..<3 {whisker(V(s*(6.0+Float(k)*0.8),6.5,2-Float(k)*1.6),V(s*(0.45+0.2*Float(k)),0.9,-0.35),18+6*random.next(),0.00009)}
        for k in 0..<2 {whisker(V(s*12.5,-7.5-Float(k),-3),V(s*0.9,-0.35-0.2*Float(k),-0.5),20+5*random.next(),0.00009)}
    }

    // MARK: What casts the shadow
    let hull: @Sendable (V) -> Float = {p in
        let t = min(1,max(0,(Rig.tailRoot.y-p.y)/(Rig.tailStep*Float(Rig.tailBones)+0.02)))
        let half = V2(0.0290,0.0135)*(mix(0.5,1,ramp(0,0.42,t))*mix(1,0.55,ramp(0.80,1.05,t)))
        return max((simd_length(V2(p.x,p.z-Rig.tailRoot.z)/half)-1)*half.y,max(p.y-Rig.tailRoot.y,Rig.tailRoot.y-0.197-p.y))
    }
    model.add(surfaceNet(V(-0.033,-0.265,0.028),V(0.033,-0.058,0.064),0.006,hull),to:.shade,kind:20,skin:{p in tailSkin((root.y-p.y)/long)})
    model.add(surfaceNet(V(-0.100,-0.088,-0.024),V(0.100,0.112,0.088),0.0045,{p in
        // It thins out to the wrist and the hock, or hand and foot would stand in the shade of their own limb.
        let l = limb(p)
        return bodyDistance(p)-0.0025*(1-0.95*l.share*(l.front ? ramp(1.3,1.8,l.at) : ramp(1.4,2.0,l.at)))
    }),to:.shade,kind:20,skin:bodySkin)
    model.add(surfaceNet(V(-34,-21,-38),V(34,38,28),2.4,{min(skullDistance($0)-1.2,min(earDistance($0,-1),earDistance($0,1))-0.9)}),to:.shade,kind:20,
              place:toBody,way:wayOut,skin:headSkin)
    for (i,s) in [Float(-1),1].enumerated() {
        for front in [true,false] {
            let hand = paw(s,front:front), bone = (front ? Rig.arms : Rig.legs)+i*3+2
            model.add(surfaceNet(hand.palm-V(repeating:0.028),hand.palm+V(repeating:0.028),0.0030,{paw(s,front:front).distance($0)-0.0008}),
                      to:.shade,kind:20,skin:{_ in .one(bone)})
        }
    }
    return model
}

#if !MARTEN
@main
struct SquirrelBake {
    static func main() throws {
        let began = Date()
        loadPoses(CommandLine.arguments[2])
        try build().write(to:URL(fileURLWithPath:CommandLine.arguments[1]))
        print("Sculpted in",-began.timeIntervalSinceNow,"s")
    }
}
#endif
