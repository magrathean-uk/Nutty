import Foundation
import simd

private typealias V = SIMD3<Float>
private let up = V(0, 1, 0)
private let turn = Float.pi * 2
private let courseBoughs = Course.limbs + Course.sideLimbs

/// Low-frequency shape, sampled once here for the wood, paws and eye clearance.
struct Bark {
    private let data: [UInt8]
    init(_ bundle: Bundle = .main) {
        if let url = bundle.url(forResource: "Height", withExtension: "bin"),
           let bytes = try? Data(contentsOf: url), bytes.count == 256 * 2304 {
            data = Array(bytes)
        } else { data = [] }
    }

    func radius(_ theta: Float, _ height: Float) -> Float {
        let x = (theta / turn + 0.5) * 256 - 0.5
        let y = min(2302.99, max(0, (18 - height) * 128 - 0.5))
        var detail: Float = 0
        if !data.isEmpty {
            let a = Int(floor(x)), b = Int(y)
            let f = x - floor(x), g = y - floor(y)
            let i = a & 255, k = (a + 1) & 255
            let lower = Float(data[b * 256 + i]) * (1 - f) + Float(data[b * 256 + k]) * f
            let upper = Float(data[(b + 1) * 256 + i]) * (1 - f) + Float(data[(b + 1) * 256 + k]) * f
            detail = ((lower * (1 - g) + upper * g) / 255 - 0.5) * 0.036
        }
        let rib = sin(9 * theta + 0.58 * height) * 0.003 + cos(17 * theta - height * 1.3) * 0.0016
        var collar: Float = 0
        for limb in courseBoughs where abs(height - limb.height) < 0.65 {
            let dy = (height - limb.height) / (limb.radius * 1.46)
            let t = 2 * sin((theta - limb.angle) * 0.5) / limb.halfWidth
            let d = t * t + dy * dy
            collar += limb.radius * (0.43 * exp(-d * 1.4) + 0.075 * exp(-6 * (d - 1) * (d - 1)))
        }
        return Course.radius + detail + rib + collar - max(0, height - 18) * 0.024
    }

    func point(_ theta: Float, _ y: Float) -> SIMD3<Float> {
        Course.radial(theta) * radius(theta, y) + SIMD3(0, y, 0)
    }
}

private struct CanopySeed {
    var seed: UInt32 = 0x95e72a11
    mutating func next() -> Float {
        seed = seed &* 1664525 &+ 1013904223
        return Float(seed >> 8) / 16777216
    }
}

struct Grove {
    static let collarSides = 64
    var trunk = OakMesh(), wood = OakMesh(), leaves = OakMesh()
    let bark: Bark
    #if CHECK_COLLARS
    private(set) var collars: [(limb: Limb, base: Int)] = []
    #endif
    private var random = CanopySeed()

    init(bark: Bark) {
        self.bark = bark
        growTrunk()
        for (i, limb) in courseBoughs.enumerated() {
            let r = Course.radial(limb.angle), tangent = Course.tangent(limb.angle)
            let start = up * limb.height + r * (Course.radius - 0.095)
            let reach: Float = limb.angle >= 0 ? 1 : -1
            #if CHECK_COLLARS
            collars.append((limb, wood.vertices.count))
            #endif
            bough(start, r + tangent * (0.15 * reach) + up * 0.18, limb.radius, 2.85, i < Course.limbs.count ? 3 : 2, limb.height, reach, collar: limb)
        }
        // A crowned extension above the measured run keeps the finish inside the canopy.
        for i in 0..<9 {
            let angle = Float(i) * 2.4
            let axis = Course.radial(angle)
            let y = 18.9 + Float(i) * 0.59
            bough(up*y + axis*0.11, axis + up*0.63, 0.105, 2.6, 2, y, 1)
        }
        // Side trees at different depths give visible parallax against the distant panorama.
        for i in 0..<14 {
            let a = Float(i) * 2.4, r = Course.radial(a)
            let base = r * (4.2 + 7*random.next())
            let h = 13 + 12*random.next()
            stem(base - up*2, base + up*h + r*0.45, 0.16 + random.next()*0.27, 0.07, 0.62)
            for j in 0..<6 {
                let start = base + up * (h - Float(j) * 2.3)
                let direction = Course.radial(random.next()*turn) + up*0.66
                bough(start, direction, 0.067, 2, 1, start.y, 1)
            }
        }
    }

    private mutating func growTrunk() {
        let cols = 144, rows = 1152
        trunk.vertices.reserveCapacity((cols+1)*(rows+1))
        for j in 0...rows {
            let y = Float(j) * (25 / Float(rows)) - 0.5
            for k in 0...cols {
                let u = Float(k)/Float(cols), a = (u - 0.5) * turn
                let p = bark.point(a,y)
                let t = bark.point(a+0.024,y) - bark.point(a-0.024,y)
                let v = bark.point(a,y+0.009) - bark.point(a,y-0.009)
                let n = simd_normalize(simd_cross(t,v))
                var shade: Float = 1
                for limb in courseBoughs where abs(y - limb.height) < 0.7 {
                    let x = 2 * sin((a-limb.angle)/2)/limb.halfWidth
                    let h = (y - limb.height + 0.055) / limb.radius
                    shade *= 1 - 0.56 * exp(-0.65 * (x*x + h*h))
                }
                trunk.vertices.append(OakVertex(p,n,[u,(18-y)/18],occlusion:shade))
                if k < cols && j < rows {
                    let m = UInt32(j*(cols+1)+k), b = m + UInt32(cols+1)
                    trunk.indices += [m,m+1,b,b,m+1,b+1]
                }
            }
        }
    }

    private mutating func stem(_ a: V, _ b: V, _ ra: Float, _ rb: Float, _ shade: Float) {
        tube(points:[a,b], widths:[ra,rb], sides:10, elevation:a.y, shade:shade)
    }

    private mutating func tube(points: [V], widths: [Float], sides: Int, elevation: Float, shade: Float, collar: Limb? = nil) {
        var distance: Float = 0
        let direction = simd_normalize(points[1]-points[0])
        var e = simd_normalize(simd_cross(direction,abs(direction.y) < 0.9 ? up : V(1,0,0)))
        let u0 = random.next()
        for j in points.indices {
            let p = points[j]
            let t = simd_normalize(points[min(j+1,points.count-1)] - points[max(0,j-1)])
            let f = simd_normalize(simd_cross(t,e))
            e = simd_normalize(simd_cross(f,t))
            if j>0 {distance += simd_distance(points[j-1],p)}
            let start = UInt32(wood.vertices.count)
            for k in 0...sides {
                let u = Float(k)/Float(sides)
                var n = e*cos(u*turn) + f*sin(u*turn)
                let variation = 1 + 0.047*sin(u*turn*7+distance*1.5) + 0.018*cos(u*turn*13-distance*1.9)
                var v = p + n * (variation * widths[j])
                if let limb = collar, j < 5 {
                    // Extrude the same ellipse that Climb tests, in unrolled bark
                    // coordinates. Defer the sideways lean until clear of the player.
                    let c = cos(u*turn), s = sin(u*turn)
                    let theta = limb.angle - c*limb.halfWidth
                    let height = limb.height - s*limb.radius
                    let lip = Course.radius + 0.058
                    let r = j == 0 ? Course.radius - 0.065 : lip
                    let root = Course.radial(theta) * r + up*height
                    let edge = simd_normalize(-Course.tangent(theta)*(c/(r*limb.halfWidth)) - up*(s/limb.radius))
                    // Ease the shading across the flared lip rather than lighting a right-angle cut.
                    let flare: Float = j == 0 ? 1.85 : j == 1 ? 0.82 : j == 2 ? 0.19 : 0
                    let rootNormal = simd_normalize(edge + Course.radial(theta)*flare)
                    let blend = max(0, Float(j-1)*0.25)
                    let t = blend*blend*(3-2*blend)
                    let away = max(0, distance - 0.153)
                    let extensionPoint = root + Course.radial(limb.angle) * away
                    v = extensionPoint + (v - extensionPoint) * t
                    n = simd_normalize(rootNormal + (n-rootNormal)*t)
                }
                let uv = SIMD2<Float>(u0 + u*widths[0]*Float.pi, (18 - elevation - distance)/18)
                let edgeAO: Float = j == 0 ? 0.52 : j == 1 ? 0.81 : 1
                let rim: Float = collar == nil ? 0 : (j <= 1 ? 1 : (j == 2 ? 0.54 : 0))
                wood.vertices.append(OakVertex(v,n,uv,material:1,occlusion:shade*edgeAO,aux:[rim,0]))
                if j < points.count-1 && k < sides {
                    let m = start + UInt32(k), b = m + UInt32(sides+1)
                    wood.indices += [m,m+1,b,b,m+1,b+1]
                }
            }
        }
    }

    private mutating func bough(_ base: V, _ dir: V, _ radius: Float, _ length: Float, _ depth: Int, _ y: Float, _ sign: Float, collar: Limb? = nil) {
        var points = [V](), widths = [Float]()
        let axis = simd_normalize(dir)
        let side = simd_normalize(simd_cross(axis,up))
        let samples = collar != nil ? 32 : (depth >= 2 ? 16 : 5)
        let phase = random.next()*turn
        for j in 0...samples {
            let t = Float(j)/Float(samples)
            let k = length*t
            let bend = t*0.12*sign + 0.016*sin(t*9 + phase)
            let p = base + axis*k + up*(length*t*t*0.29) + side*(bend*k)
            points.append(p)
            widths.append(radius*(1 - 0.82*t + 0.21*exp(-t*17)))
        }
        tube(points:points,widths:widths,sides:collar != nil ? Self.collarSides : (depth == 3 ? 32 : depth == 2 ? 15 : 7),elevation:y,shade:1,collar:collar)
        if depth <= 1 {
            for j in 1...samples {
                cluster(points[j],axis,side,depth == 0 ? 11 : 6)
            }
        }
        if depth == 0 { return }
        for j in 0..<3 {
            let hand: Float = j % 2 == 0 ? sign : -sign
            let at = samples - (j * samples/5)
            let forward = simd_normalize(axis + side*(hand*(0.48+random.next())) + up*(random.next()*0.84 - 0.18))
            bough(points[at],forward,radius*0.44,length*(0.44+0.23*random.next()),depth-1,y+length,hand)
        }
    }

    private mutating func cluster(_ center: V, _ axis: V, _ side: V, _ count: Int) {
        for _ in 0..<count {
            let a = turn*random.next()
            let along = simd_normalize(axis + side*(2*cos(a)) + up*(sin(a)-0.23))
            let cross = simd_normalize(simd_cross(along,up+side*(random.next()-0.5)))
            let span = 0.064+random.next()*0.095
            let origin = center + along * (random.next()*0.12)
            let n = simd_normalize(simd_cross(cross,along))
            let cell = min(5,Int(6*random.next()))
            let colour = random.next()
            let b = UInt32(leaves.vertices.count)
            for v in [SIMD2<Float>(0,0),[1,0],[0,1],[1,1]] {
                let pos = origin + along*((1-v.y)*span) + cross*((v.x-0.5)*0.68*span)
                let uv = (v + SIMD2(Float(cell%3),Float(cell/3))) / SIMD2<Float>(3,2)
                leaves.vertices.append(OakVertex(pos,n,uv,material:6,aux:[colour,1-v.y]))
            }
            leaves.indices += [b,b+1,b+2,b+2,b+1,b+3]
        }
    }
}
