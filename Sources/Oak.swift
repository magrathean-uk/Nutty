import Foundation
import simd

private typealias V = SIMD3<Float>
private let up = V(0, 1, 0)
private let turn = Float.pi * 2
private let courseBoughs = Course.limbs + Course.sideLimbs

/// The same fixed sun and projection drive the live shadow and the
/// distant foliage study. The light plane is measured in metres.
enum OakSun {
    static let direction = simd_normalize(SIMD3<Float>(-0.34,0.932,0.19))
    static let across = simd_normalize(simd_cross(SIMD3<Float>(0,1,0),direction))
    static let vertical = simd_cross(direction,across)
    static let width = 320, height = 2048, slices = 8
    static let scale: Float = 200   // samples per metre in the light plane
    static let wind: Float = 1.13
}

/// Low-frequency shape, sampled once here for the wood, paws and eye clearance.
struct Bark {
    private let heightField, organisms: [UInt8]
    var complete: Bool { !heightField.isEmpty && !organisms.isEmpty }

    init(_ bundle: Bundle = .main) {
        func grid(_ name: String) -> [UInt8] {
            guard let url = bundle.url(forResource: name, withExtension: "bin"),
                  let bytes = try? Data(contentsOf: url), bytes.count == 256 * 2304 else {return []}
            return Array(bytes)
        }
        heightField = grid("Height")
        organisms = grid("Growth")
    }

    private func sample(_ data: [UInt8], _ theta: Float, _ height: Float) -> Float {
        guard !data.isEmpty else {return 127.5}
        let x = (theta / turn + 0.5) * 256 - 0.5
        let y = min(2303, max(0, (18 - height) * 128 - 0.5))
        let a = Int(floor(x)), b = min(2302,Int(y))
        let f = x - floor(x), g = y - Float(b)
        let i = a & 255, k = (a + 1) & 255
        let lower = Float(data[b * 256 + i]) * (1 - f) + Float(data[b * 256 + k]) * f
        let upper = Float(data[(b + 1) * 256 + i]) * (1 - f) + Float(data[(b + 1) * 256 + k]) * f
        return lower * (1 - g) + upper * g
    }

    /// The scan stores lichen below 128 and moss above. Only moss cushions a grip.
    func growth(_ theta: Float, _ height: Float) -> Float {
        max(0,(sample(organisms,theta,height) - 128) / 127)
    }

    func radius(_ theta: Float, _ height: Float) -> Float {
        let detail = (sample(heightField,theta,height) / 255 - 0.5) * 0.036
        let rib = sin(9 * theta + 0.58 * height) * 0.003 + cos(17 * theta - height * 1.3) * 0.0016
        var collar: Float = 0
        for limb in courseBoughs where abs(height - limb.height) < 0.65 {
            let dy = (height - limb.height) / (limb.radius * 1.46)
            let t = 2 * sin((theta - limb.angle) * 0.5) / limb.halfWidth
            let d = t * t + dy * dy
            collar += limb.radius * 0.46 * exp(-d * 1.32)
        }
        return Course.radius + detail + rib + collar - max(0, height - 18) * 0.024
    }

    func normal(_ a: Float, _ y: Float) -> SIMD3<Float> {
        let t = point(a+0.024,y) - point(a-0.024,y)
        let v = point(a,y+0.009) - point(a,y-0.009)
        return simd_normalize(simd_cross(t,v))
    }

    func shade(_ a: Float, _ y: Float) -> Float {
        var occlusion: Float = 1
        for limb in courseBoughs where abs(y - limb.height) < 0.7 {
            let x = 2 * sin((a-limb.angle)/2)/limb.halfWidth
            let h = (y - limb.height + 0.055) / limb.radius
            occlusion *= 1 - 0.56 * exp(-0.65 * (x*x + h*h))
        }
        return occlusion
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
    static let trunkColumns = 144, trunkRows = 1152
    static let trunkBase: Float = -0.5, trunkHeight: Float = 25
    static let collarSides = 64
    var trunk = OakMesh(), wood = OakMesh(), leaves = OakMesh()
    let bark: Bark
    #if CHECK_COLLARS
    private(set) var collars: [(limb: Limb, base: Int)] = []
    private(set) var leafAnchors: [SIMD3<Float>] = []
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
        let cols = Self.trunkColumns, rows = Self.trunkRows
        trunk.vertices.reserveCapacity((cols+1)*(rows+1))
        for j in 0...rows {
            let y = Float(j) * (Self.trunkHeight / Float(rows)) + Self.trunkBase
            for k in 0...cols {
                // Keep two UV values at the join but give them identical
                // geometry. Evaluating sin at opposite ends of Float.pi
                // can separate the projected edges by a fraction of a pixel.
                let u = Float(k)/Float(cols), a = k==cols ? -Float.pi : (u-0.5)*turn
                let p = bark.point(a,y)
                let n = bark.normal(a,y)
                let shade = bark.shade(a,y)
                trunk.vertices.append(OakVertex(p,n,[u,(18-y)/18],occlusion:shade))
                #if CHECK_CULLING
                if k < cols && j < rows {
                    let m = UInt32(j*(cols+1)+k), b = m + UInt32(cols+1)
                    trunk.indices += [m,m+1,b,b,m+1,b+1]
                }
                #endif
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
        let start = wood.vertices.count
        let count = collar != nil ? Self.extraRings : 0
        if count > 0 {
            let placeholder = OakVertex(.zero,up,.zero)
            wood.vertices.append(contentsOf: repeatElement(placeholder,count:count*(sides+1)))
        }
        for j in points.indices {
            let p = points[j]
            let t = simd_normalize(points[min(j+1,points.count-1)] - points[max(0,j-1)])
            let f = simd_normalize(simd_cross(t,e))
            e = simd_normalize(simd_cross(f,t))
            if j>0 {distance += simd_distance(points[j-1],p)}
            for k in 0...sides {
                let u = Float(k)/Float(sides)
                let angle = k == sides ? 0 : u * turn
                let n = e*cos(angle) + f*sin(angle)
                var variation = 1 + 0.047*sin(angle*7+distance*1.5) + 0.018*cos(angle*13-distance*1.9)
                if collar != nil && j>5 {
                    // Keep the contact outline and its tangent untouched.
                    let weight = min(1,Float(j-5)*0.33)
                    let growth = sin(angle*4+u0*turn+distance*5.7)
                    let furrow = sin(angle*19+distance*3.3)+0.73*sin(angle*27-distance*2)
                    variation += weight*(0.047*growth+0.019*furrow)
                }
                let v = p + n * (variation * widths[j])
                let uv = SIMD2<Float>(u0 + u*(collar == nil ? widths[0]*Float.pi : 1), (18 - elevation - distance)/18)
                let edgeAO: Float = j == 0 ? 0.52 : j == 1 ? 0.81 : 1
                wood.vertices.append(OakVertex(v,n,uv,material:1,occlusion:shade*edgeAO))
            }
        }
        if let collar = collar { join(collar,at:start) }
        for j in 0..<(points.count+count-1) {
            for k in 0..<sides {
                let m = UInt32(start+j*(sides+1)+k), b = m + UInt32(sides+1)
                wood.indices += [m,m+1,b,b,m+1,b+1]
            }
        }
    }

    /// Each root starts on the collision ellipse. For the first few millimetres
    /// the material wraps flat against the trunk, then turns into a round bough.
    /// The extra rings only occur on the 12 solid, climbable-height shoulders.
    static let bendEnd = 6, shoulderEnd = 11
    private static let extraRings = shoulderEnd - 4

    private mutating func join(_ limb: Limb, at base: Int) {
        let sides = Self.collarSides, row = sides + 1
        let bend = Self.bendEnd, end = Self.shoulderEnd
        let radial = Course.radial(limb.angle)
        func index(_ j: Int, _ k: Int) -> Int { base + j * row + k }
        func point(_ j: Int, _ k: Int) -> V {
            let vertex = wood.vertices[index(j,k)].position
            return V(vertex.x,vertex.y,vertex.z)
        }

        // Start from a radial wall. That keeps the intersection fixed even at
        // a ridge or a furrow where the scan differs from the average radius.
        for k in 0...sides {
            let angle = Float(k % sides) * turn / Float(sides)
            let c = cos(angle), s = sin(angle)
            let da = -c * limb.halfWidth, dy = -s * limb.radius
            let theta = limb.angle + da, y = limb.height + dy
            let sector = Course.radial(theta)
            let length = hypot(da*Course.radius,dy)
            let surface = bark.radius(theta,y)
            var path = [sector * (surface - 0.026) + up*y]
            for j in 1...bend {
                let phi = Float(j - 1) * (Float.pi/2) / Float(bend - 1)
                let q = 1 - 0.18 * sin(phi)
                let a = limb.angle + da * q, h = limb.height + dy * q
                let radius = bark.radius(a,h) + 0.0045 + limb.radius * 0.255 * (1 - cos(phi))
                path.append(Course.radial(a) * radius + up*h)
            }
            // A cubic bridge starts along the root and matches the tangent of
            // the existing tapered tube. Interpolating the ring centres alone
            // would leave a crease on the lower, concave side of the branch.
            let p0 = path[bend], p3 = point(end,k)
            let arm = simd_distance(p0,p3) / 3
            let p1 = p0 + simd_normalize(sector+radial)*arm
            let p2 = p3 - simd_normalize(point(end+1,k)-p3)*arm
            for j in (bend+1)...end {
                let t = Float(j-bend)/Float(end-bend), u = 1-t
                let start = p0*(u*u*u) + p1*(3*t*u*u)
                path.append(start + p2*(3*t*t*u) + p3*(t*t*t))
            }
            var arc = [Float](repeating:0,count:path.count)
            for j in 2...end {arc[j] = arc[j-1] + simd_distance(path[j-1],path[j])}
            let last = wood.vertices[index(end,k)].uvAux
            let n = bark.normal(theta,y)
            let occlusion = bark.shade(theta,y)
            for j in 0..<end {
                // Draw both surfaces in the same trunk UV at the root. Move
                // along the curved surface in metres, avoiding radial streaks.
                let fall = min(1,max(0,(arc[j]-0.018)/0.057))
                let weight = 1 - fall*fall*(3-2*fall)
                let q = max(0.28, 1-arc[j]/length)
                let rootUV = SIMD2<Float>(0.5+(limb.angle+da*q)/turn,1-(limb.height+dy*q)/18)
                let tubeUV = SIMD2<Float>(last.x,last.y + (arc[end]-arc[j])/18)
                let ao = 1-(1-occlusion)*weight
                wood.vertices[index(j,k)] = OakVertex(path[j],n,tubeUV,material:1+0.25*weight,
                                                        occlusion:ao,aux:rootUV)
            }
        }
        // The two seam vertices share a normal. Preserve the trunk shading at
        // the contact then recover the true surface normal around the bend.
        for j in 2..<end {
            for k in 0...sides {
                let du = point(j,(k+1)%sides) - point(j,(k+sides-1)%sides)
                let dv = point(j+1,k) - point(j-1,k)
                let surface = simd_normalize(simd_cross(du,dv))
                let a = wood.vertices[index(1,k)].normal
                let root = V(a.x,a.y,a.z)
                let mix = min(1,Float(j-1)*0.42)
                let normal = simd_normalize(root+(surface-root)*mix)
                let id = index(j,k)
                wood.vertices[id].normal = SIMD4(normal,wood.vertices[id].normal.w)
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
            // Vary the upward sweep and the bends after the contact shoulder.
            // Preserve the first six sections and their tangent at the root.
            let free = collar == nil ? t : max(0,(t-0.1875)/0.8125)
            let elbow = free * free * (3 - 2*free)
            let sweep = elbow*(0.186*sin(phase) + 0.052*sin(phase + 10*free))
            let rise = 0.29*t*t + elbow*(0.157*cos(phase) + 0.041*sin(phase*3 + 9*free))
            let p = base + axis*k + up*(length*rise) + side*(bend*k+sweep*length)
            points.append(p)
            let swell = 1 + 0.067*elbow*sin(phase + t*22)
            widths.append(radius*(1 - 0.82*t + 0.21*exp(-t*17))*swell)
        }
        tube(points:points,widths:widths,sides:collar != nil ? Self.collarSides : (depth == 3 ? 32 : depth == 2 ? 15 : 7),elevation:y,shade:1,collar:collar)
        if depth <= 1 {
            for j in 1...samples {
                cluster(points[j-1],points[j],axis,side,depth == 0 ? 11 : 6)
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

    // Stem positions in the six cells, measured on the opacity scan.
    static let petioles: [SIMD2<Float>] = [
        [0.522,0.906], [0.412,0.843], [0.355,0.842],
        [0.610,0.880], [0.610,0.861], [0.414,0.881]
    ]
    private mutating func cluster(_ start: V, _ end: V, _ axis: V, _ side: V, _ count: Int) {
        for _ in 0..<count {
            let a = turn*random.next()
            let along = simd_normalize(axis + side*(2*cos(a)) + up*(sin(a)-0.23))
            let cross = simd_normalize(simd_cross(along,up+side*(random.next()-0.5)))
            let span = 0.064+random.next()*0.095
            // Keep each petiole on the twig even as the tip moves.
            let anchor = start + (end-start)*random.next()
            #if CHECK_COLLARS
            leafAnchors.append(anchor)
            #endif
            let phase = anchor.x*4 + anchor.z*2.8 + anchor.y*0.43
            let wave = phase/turn-floor(phase/turn)
            let n = simd_normalize(simd_cross(cross,along))
            let cell = min(5,Int(6*random.next()))
            let colour = random.next()
            let stem = Self.petioles[cell]
            let b = UInt32(leaves.vertices.count)
            for v in [SIMD2<Float>(0,0),[1,0],[0,1],[1,1]] {
                let pos = anchor + along*((stem.y-v.y)*span) + cross*((v.x-stem.x)*0.68*span)
                let uv = (v + SIMD2(Float(cell%3),Float(cell/3))) / SIMD2<Float>(3,2)
                leaves.vertices.append(OakVertex(pos,n,uv,material:6+0.5*wave,aux:[colour,stem.y-v.y]))
            }
            leaves.indices += [b,b+1,b+2,b+2,b+1,b+3]
        }
    }
}

/// Each frond has a fixed root and growth direction in tree space. The
/// instance list is ordered by height so only the nearest bark is submitted.
struct MossBeds {
    struct Shoot {
        let root, axis, across: SIMD4<Float>
    }
    let shoots: [Shoot]
    let starts: [Int]
    static let rows = 2304

    init(bark: Bark, radii: [Float]) {
        var plants: [Shoot] = []
        var indices: [Int] = []
        var rng = CanopySeed(seed:0x672A873F)
        let cols = Grove.trunkColumns, span = cols + 1
        let step = turn/Float(cols), sine = sin(step)
        // A radial ray intersects one of the two actual triangles. A
        // nearest-height sample would leave some of the stems floating.
        func radius(_ a: Float, _ h: Float) -> Float {
            let u = a/turn+0.5
            let x = (u-floor(u))*Float(cols)
            let y = (h-Grove.trunkBase)*Float(Grove.trunkRows)/Grove.trunkHeight
            let k = Int(y)*span+Int(x)
            let a = radii[k], b = radii[k+1], c = radii[k+span], d = radii[k+span+1]
            let f = x-floor(x), v = y-floor(y)
            let left = sin(f*step), right = sin((1-f)*step)
            if right*b*(1-v) >= left*c*v {
                return sine*(a+(c-a)*v)*b/(left*a+right*b)
            }
            return sine*(b+(d-b)*v)*c/(left*c+right*d)
        }
        plants.reserveCapacity(130_000)
        for row in 0..<Self.rows {
            indices.append(plants.count)
            for k in 0..<256 {
                let y = (Float(row)+rng.next())/128
                let theta = ((Float(k)+rng.next())/256-0.5)*turn
                let amount = bark.growth(theta,y)
                guard amount > 0.20 && rng.next() < 0.19+amount*0.64 else {continue}
                let spin = turn*rng.next()
                for j in 0..<(amount>0.68 ? 3 : 2) {
                    let angle = theta+(rng.next()-0.5)*0.014
                    let h = min(18,max(0,y+(rng.next()-0.5)*0.004))
                    guard bark.growth(angle,h) > 0.14 else {continue}
                    let radial = Course.radial(angle)
                    let root = radial*(radius(angle,h)-0.00038) + up*h
                    let yaw = spin+Float(j)*2.37+rng.next()*0.54
                    let t = Course.tangent(angle)
                    let lateral = t*cos(yaw)+up*sin(yaw)
                    let side = t*sin(yaw)-up*cos(yaw)
                    let blade = simd_normalize(radial*(0.52+0.48*rng.next())+lateral*(0.15+0.85*rng.next()))
                    let id = Int(rng.next()*9)
                    let long = id == 1 || id == 2
                    let length = (0.0023+0.0029*amount)*(0.62+0.64*rng.next())*(long ? 1.5 : 1)
                    plants.append(Shoot(root:SIMD4(root,Float(id)),axis:SIMD4(blade*length,amount),
                                        across:SIMD4(side*length,rng.next())))
                }
            }
        }
        indices.append(plants.count)
        shoots = plants
        starts = indices
    }
}
