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
    static let width = 320, height = 2048, slices = 16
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

/// In metres, two travelling bending modes per ring. Adjacent twigs use the
/// same value at a fork. A leaf inherits the exact interpolation of the two
/// rings it grows between. Only the free blade flutters independently.
enum OakBreeze {
    typealias V = SIMD3<Float>
    typealias Weight = SIMD4<Float>
    static let extent:Float = 0.165

    static func weight(_ point:V) -> Weight {
        let r = hypotf(point.x,point.z)
        let free = max(0,min(1,(r-0.74)/3.15))
        let bend = free*free*(3-2*free)
        let lift = max(0,min(1,(point.y+2)/17))
        let a = bend*(0.054+0.047*lift)
        let b = bend*(0.012+0.015*lift)
        let phase = -point.x*0.82-point.z*0.37+point.y*0.43
        let ripple = point.z*1.12-point.x*1.36+point.y*0.29
        return Weight(a*cos(phase),a*sin(phase),b*cos(ripple),b*sin(ripple))
    }
    static func clock(_ phase:Float) -> Weight {
        Weight(sin(phase),cos(phase),sin(2*phase),cos(2*phase))
    }
    static func offset(_ weight:Weight, _ time:Weight) -> V {
        let a = weight.x*time.x+weight.y*time.y
        let b = weight.z*time.z+weight.w*time.w
        return V(a+b*0.32,-0.13*a+0.46*b,0.37*a+b)
    }
    /// Estimate the local rustle from the speed of the two bending modes
    /// on the windward side. Speed peaks as a branch crosses its rest pose.
    static func rustle(time:Float,height:Float,angle:Float) -> Float {
        guard time.isFinite && height.isFinite && angle.isFinite else {return 0}
        let p = Course.radial(angle)*3.25+V(0,height+0.66,0)
        let w = weight(p), t = clock(time*OakSun.wind)
        let a = w.x*t.y-w.y*t.x
        let b = 2*(w.z*t.w-w.w*t.z)
        let velocity = V(a+0.32*b,-0.13*a+0.46*b,0.37*a+b)*OakSun.wind
        return min(1,simd_length(velocity)/0.145)
    }

    static func tip(_ vertex:OakVertex, phase:Float) -> V {
        let shift = (vertex.position.w-6)*4*Float.pi
        let sweep = sin(phase+shift)+0.4*sin(phase*3+shift*2)
        let flutter = sin(phase*6+shift*3+vertex.uvAux.z*5)
        return V(0.014*sweep,-0.006*sweep+0.008*flutter,0.009*sweep+0.004*flutter)*vertex.uvAux.w
    }
}

/// The forest keeps moving on the start and result screens. Starting a
/// new run carries the wind on. Do not catch up after a suspension.
struct ForestClock {
    private var previous:Double?
    private(set) var elapsed:Double = 0
    mutating func sample(at stamp:Double, running:Bool) -> Float {
        defer {previous = stamp}
        if running, let previous {
            elapsed += min(0.1,max(0,stamp-previous))
        }
        return Float(elapsed)
    }
    /// The shaders get a 32-bit float, which moves in 4 ms steps after twelve hours.
    /// Start over after an hour. The view jumps back to the ground on a new run
    /// anyway, so the change in the wind does not show.
    mutating func beginRun() {
        if elapsed > 3600 {elapsed = 0}
    }
}

struct Grove {
    // A separate silhouette for each pass. The first six segments always
    // keep the physical shoulder. From there, specify the outward reach,
    // rise, sag, lateral sweep, elbow and positions of the larger forks.
    struct Leader {
        let reach, rise, sag, sweep, elbow:Float
        let forks:[Int]
        let shoot:Int
        init(_ reach:Float,_ rise:Float,_ sag:Float,_ sweep:Float,_ elbow:Float,_ forks:[Int],_ shoot:Int) {
            self.reach = reach; self.rise = rise; self.sag = sag
            self.sweep = sweep; self.elbow = elbow
            self.forks = forks; self.shoot = shoot
        }
    }

    static let leaders = [
        Leader(2.80, 1.10, 0.19, 0.78,-0.34,[32,24,13], 8),
        Leader(3.12,-0.08,-0.48,-0.96, 0.28,[32,18],   9),
        Leader(1.68, 1.93, 0.08,-0.76,-0.23,[32,26,17,11],7),
        Leader(2.12, 0.53,-0.36, 1.12, 0.44,[32,28,12],10),
        Leader(1.94, 1.17,-0.23,-0.78, 0.27,[32,20],  12),
        Leader(2.43, 0.28, 0.36, 0.92,-0.26,[32,19,13],0),
        Leader(1.75, 0.91, 0.27, 0.72, 0.39,[32,14],   9),
        Leader(2.85, 1.55,-0.26,-0.94,-0.32,[32,27,19],0),
        Leader(2.17,-0.14,-0.41, 0.64, 0.23,[32,22,15],10),
        Leader(1.49, 1.63, 0.19,-0.63, 0.29,[32,19],   8),
        Leader(2.53, 0.96, 0.23, 1.05,-0.48,[32,26,16],0),
        Leader(2.74, 0.38,-0.34,-1.11, 0.32,[32,13],  11)
    ]


    static let trunkColumns = 144, trunkRows = 1152
    static let trunkBase: Float = -0.5, trunkHeight: Float = 25
    static let collarSides = 64
    var trunk = OakMesh(), wood = OakMesh(), leaves = OakMesh()
    let bark: Bark
    private(set) var leafWind = [OakBreeze.Weight](), woodWind = [OakBreeze.Weight]()
    #if CHECK_COLLARS
    private(set) var leafCells = [Int]()
    private(set) var collars: [(limb: Limb, base: Int)] = []
    private(set) var leafAnchors: [SIMD3<Float>] = []
    #endif
    private var random = CanopySeed()

    init(bark: Bark) {
        self.bark = bark
        precondition(courseBoughs.count == Self.leaders.count)
        growTrunk()
        for (i, limb) in courseBoughs.enumerated() {
            let r = Course.radial(limb.angle), tangent = Course.tangent(limb.angle)
            let start = up * limb.height + r * (Course.radius - 0.095)
            let reach: Float = limb.angle >= 0 ? 1 : -1
            #if CHECK_COLLARS
            collars.append((limb, wood.vertices.count))
            #endif
            bough(start, r + tangent * (0.15 * reach) + up * 0.18, limb.radius, 2.85, i < Course.limbs.count ? 3 : 2, limb.height, reach, collar: limb, leader: Self.leaders[i])
        }
        // A crowned extension above the measured run keeps the finish inside the canopy.
        for i in 0..<9 {
            let angle = Float(i) * 2.4
            let axis = Course.radial(angle)
            let y = 18.9 + Float(i) * 0.59
            bough(up*y + axis*0.11, axis + up*0.63, 0.105, 2.6, 2, y, 1)
        }
        // Branches on the surrounding trees start on actual stem rings.
        // A bent trunk with six growth nodes replaces the old straight pole.
        for i in 0..<14 {
            let a = Float(i)*2.4 + 0.19*(random.next()-0.5)
            let r = Course.radial(a), lateral = Course.tangent(a)
            let base = r * (4.6 + 6.5*random.next())
            let h = 14 + 11*random.next()
            let width = 0.15 + random.next()*0.26
            var nodes = [base-up*2], widths = [width]
            for j in 0..<6 {
                let t = Float(j)/5
                let level = h * (0.36 + 0.64*t)
                let lean = r*(0.28+0.79*t*t) + lateral*(sin(a+t*4)*0.41)
                nodes.append(base + up*level + lean)
                widths.append(width*(0.77-0.62*t))
            }
            tube(points:nodes,widths:widths,sides:12,elevation:-2,shade:0.68)
            for j in 1...6 {
                let start = nodes[j]
                let direction = Course.radial(a+Float(j)*2.39+random.next()) + up*(0.25+random.next()*0.84)
                bough(start,direction,min(0.076,widths[j]*0.81),1.4+1.21*random.next(),1,start.y,j%2==0 ? 1 : -1)
            }
        }
        precondition(wood.vertices.count == woodWind.count && leaves.vertices.count == leafWind.count)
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

    private mutating func tube(points: [V], widths: [Float], sides: Int, elevation: Float, shade: Float, collar: Limb? = nil) {
        var distance: Float = 0
        let direction = simd_normalize(points[1]-points[0])
        var e = simd_normalize(simd_cross(direction,abs(direction.y) < 0.9 ? up : V(1,0,0)))
        let u0 = random.next()
        let start = wood.vertices.count
        let count = collar != nil ? Self.extraRings : 0
        if count > 0 {
            woodWind.append(contentsOf:repeatElement(.zero,count:count*(sides+1)))
            let placeholder = OakVertex(.zero,up,.zero)
            wood.vertices.append(contentsOf: repeatElement(placeholder,count:count*(sides+1)))
        }
        for j in points.indices {
            let p = points[j]
            let weight = OakBreeze.weight(p)
            woodWind.append(contentsOf:repeatElement(weight,count:sides+1))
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

    /// Small, torn-off secondary limb. The dark bark rim and broken core
    /// share the same irregular contour. Face the fracture towards the base.
    private mutating func snag(_ root:V,_ dir:V,_ length:Float,_ r:Float) {
        let n = simd_normalize(dir)
        let rim = root+n*length
        let middle = root+n*(length*0.55)+up*0.016
        let count = 56, bands = 10
        tube(points:[root,middle,rim],widths:[r*1.32,r*1.12,r],sides:count,elevation:root.y,shade:0.86)
        let base = wood.vertices.count-count-1
        let grain = simd_normalize(rim-middle)
        let wind = OakBreeze.weight(rim)
        let seed = turn*random.next()
        let centre = UInt32(wood.vertices.count)
        let cut = SIMD2<Float>(cos(seed),sin(seed))
        // A short step across the middle, with short fibres at its lip.
        // Carry several rings through the break instead of a planar disc.
        func split(_ uv:SIMD2<Float>) -> Float {
            let v = simd_dot(uv,cut)
            let u = uv.x*cut.y-uv.y*cut.x
            let edge = u - 0.23 + 0.12*sin(v*6+seed)
            let lip = 0.23*exp(-abs(edge)*13)
            let fibre = sin(v*53+3*sin(v*31))+0.42*cos(v*97+seed)
            return 0.15*u+0.073*v+0.14*tanh(15*edge)+fibre*(0.017+lip)
        }
        wood.vertices.append(OakVertex(rim+grain*(r*split(.zero)),grain,.zero,material:7,aux:[seed,0]))
        woodWind.append(wind)
        for j in 1...bands {
            let t = Float(j)/Float(bands)
            for i in 0...count {
                let theta = turn*Float(i%count)/Float(count)
                let uv = SIMD2<Float>(cos(theta),sin(theta))*t
                let scar = split(uv)
                let point = wood.vertices[base+i].position
                let p = rim+(V(point.x,point.y,point.z)-rim)*t + grain*(r*scar)
                if j==bands {wood.vertices[base+i].position = SIMD4(p,1)}
                let id = UInt32(wood.vertices.count)
                wood.vertices.append(OakVertex(p,grain,uv,material:7,occlusion:1-0.24*t*t,aux:[seed,scar]))
                woodWind.append(wind)
                if i==0 {continue}
                if j==1 {
                    wood.indices.append(contentsOf:[centre,id-1,id])
                } else {
                    let inner = id-UInt32(count+1)
                    wood.indices.append(contentsOf:[inner-1,id-1,id,inner-1,id,inner])
                }
            }
        }
    }

    /// A tuft of new growth just above a bud scar. Its short stem follows
    /// the side of the branch. Keep the leaf blades outside the claw line.
    private mutating func spray(_ start:V,_ r:V,_ a:V,_ age:Float) {
        let points = [start, start+a*0.124+r*0.051-up*0.005,
                      start+a*0.225+r*0.086+up*0.023,
                      start+a*0.297+r*0.107+up*0.089,
                      start+a*0.383+r*0.114+up*0.107]
        tube(points:points,widths:[0.019,0.014,0.009,0.006,0.002],sides:10,elevation:start.y,shade:1)
        for j in 2...4 {
            cluster(points[j-1],points[j],simd_normalize(a+up*0.58),r,2+j,age)
        }
    }

    /// Local landmarks visible before the long tips leave the top of the
    /// phone. They start in the branch, well past the shoulder ellipse.
    private mutating func landmarks(_ limb:Limb, _ knots:[V]) {
        guard let id = courseBoughs.firstIndex(of:limb) else {return}
        let previous = random
        random.seed = 0x38c7ec2 &+ UInt32(id) &* 72869
        defer {random = previous}
        let r = Course.radial(limb.angle), a = Course.tangent(limb.angle)
        switch id {
        case 0:
            // A low, leafy spur on the underside of the first branch.
            spray(knots[4],r,-a,0.79)
            bough(knots[7],r*0.34-a*0.86-up*0.52,0.025,0.48,1,limb.height,-1)
        case 1:
            // A storm break on the outer edge, with a smaller older scar.
            snag(knots[4],r*0.21+a*0.84-up,0.26,0.065)
            snag(knots[11],r*0.29-a-up*0.71,0.205,0.043)
        case 2:
            // A wide, asymmetric low Y instead of another single leader.
            bough(knots[4],r*0.32+a+up*0.18,0.072,1.68,2,limb.height,1)
        case 3:
            spray(knots[4],r,a,0.98)
            snag(knots[5],r*0.2-a-up*0.36,0.30,0.048)
            bough(knots[6],r*0.69+a*0.97-up*0.44,0.046,0.78,1,limb.height,-1)
        case 5,7,10:
            snag(knots[7],r*0.47+a*(id==7 ? -0.63 : 0.76)-up*0.56,0.27,0.054)
        default: break
        }
    }

    private mutating func bough(_ base:V,_ dir:V,_ radius:Float,_ length:Float,
                               _ depth:Int,_ y:Float,_ sign:Float,collar:Limb? = nil, leader:Leader? = nil) {
        var points = [V](), widths = [Float]()
        let axis = simd_normalize(dir)
        let side = simd_normalize(simd_cross(axis,abs(axis.y)<0.998 ? up : V(1,0,0)))
        let samples = collar != nil ? 32 : (depth >= 2 ? 16 : 5)
        let phase = random.next()*turn
        let taper = 0.80+0.13*random.next()
        let roll = (random.next()-0.44)*0.55
        let radial = simd_normalize(V(base.x,0,base.z))
        for j in 0...samples {
            let t = Float(j)/Float(samples)
            let k = length*t
            let bend = t*0.12*sign+0.016*sin(t*9+phase)
            var p = base+axis*k+up*(length*0.29*t*t)+side*(bend*k)
            var width = radius*(1-0.82*t+0.21*exp(-t*17))
            if let l = leader {
                if j>6 {
                    let f = Float(j-6)/26
                    let f2 = f*f*(3-2*f)
                    let bow = sin(Float.pi*f)
                    let catchUp = min(1,f*6)
                    let across = l.sweep*f2 + l.elbow*bow*catchUp
                    let rise = l.rise*f2 + l.sag*bow*catchUp
                    let advance = (l.reach-length*0.8125)*f2
                    p += axis*advance + side*across + up*(rise-length*0.29*(t*t-0.03515625))
                    let knob = exp(-pow((f-0.31-0.1*sin(phase))*15,2))
                    width *= 1+0.095*knob+0.05*sin(phase+t*22)
                }
            } else {
                let arc = t*t*(3-2*t)
                let outward = 0.13*sin(phase)+0.057*sin(phase+9*t)
                let rise = roll+0.069*sin(phase*3+7*t)
                p += side*(arc*length*outward) + up*(arc*length*rise)
                width = radius*(1-taper*t+0.21*exp(-t*17))
                // No new twig may cut back through the playable cylinder.
                let inner = hypotf(base.x,base.z)
                if inner>0.5 {
                    let offset = max(0,min(0.71,inner)-simd_dot(p,radial))
                    p += radial*offset
                }
            }
            points.append(p)
            widths.append(width)
        }
        let sides = collar != nil ? Self.collarSides : (depth>=2 ? 16 : 7)
        tube(points:points,widths:widths,sides:sides,elevation:y,shade:1,collar:collar)
        if let collar {landmarks(collar,points)}
        if depth <= 1 {
            let season = random.next()
            let density = depth == 0 ? 6+Int(random.next()*6) : 2+Int(random.next()*5)
            for j in 1...samples {
                // Leaves gather at the tip. Leave a little bare twig below.
                let count = max(1,density+j-3)
                cluster(points[j-1],points[j],axis,side,count,season)
            }
        }
        guard depth>0 else {return}
        // A short, close side spray identifies an opening before the whole
        // silhouette fits in view. Its heel stays on the solid main branch.
        if let l = leader, l.shoot>0 {
            let origin = points[l.shoot]
            let hand:Float = l.elbow<0 ? -1 : 1
            let bearing = radial*0.47+side*hand+up*(0.20+l.sag*1.6)
            let size = 0.46+abs(l.sweep)*0.23
            bough(origin,bearing,0.024,size,1,y+0.34,hand)
        }
        var sites = [samples]
        if let l = leader {sites = l.forks}
        else if depth==1 {
            sites.append(2+Int(random.next()*2))
            if random.next()<0.64 {sites.append(4)}
        } else {
            sites.append(9+Int(random.next()*5))
            if random.next()<0.86 {sites.append(5+Int(random.next()*4))}
        }
        for (j,at) in sites.enumerated() {
            let hand:Float = j%2==0 ? sign : -sign
            let along = simd_normalize(points[at]-points[at-1])
            let spread = j==0 ? 0.12+random.next()*0.49 : 0.77+random.next()*1.19
            let lift = random.next()*1.23-0.37
            var forward = along*0.81+side*(hand*spread)+up*lift
            // Keep the split clear of the trunk without straightening its curl.
            if leader != nil {forward += radial*max(0,0.43-simd_dot(forward,radial))}
            let scale:Float = j==0 ? 0.5+0.16*random.next() : 0.32+0.26*random.next()
            let child = min(radius*0.53,widths[at]*(j==0 ? 0.93 : 0.67))
            bough(points[at],forward,child,length*scale,depth-1,y+length,hand)
        }
    }

    // Petioles measured on the two opacity scans. The old leaves are
    // sideways in the scan. Rotate the UV chart rather than the texture.
    static let petioles:[SIMD2<Float>] = [
        [0.522,0.906], [0.412,0.843], [0.355,0.842],
        [0.610,0.880], [0.610,0.861], [0.414,0.881],
        [0.5176,0.8193],[0.5293,0.8057],[0.5273,0.7998],[0.5156,0.7803],
        [0.5430,0.8779],[0.4629,0.8838],[0.6504,0.7881],[0.4043,0.8115]
    ]

    static func atlas(_ cell:Int,_ v:SIMD2<Float>) -> SIMD2<Float> {
        if cell<6 {
            return (v+SIMD2(Float(cell%3),Float(cell/3)))/SIMD2(3,4)
        }
        let i = cell-6
        return SIMD2((Float(i%2)+v.y)*0.5,0.5+(Float(i/2)+1-v.x)*0.125)
    }

    private mutating func cluster(_ start:V,_ end:V,_ axis:V,_ side:V,_ count:Int,_ family:Float) {
        let early = OakBreeze.weight(start), late = OakBreeze.weight(end)
        let phase0 = random.next()*turn
        for i in 0..<count {
            let a = phase0+Float(i)*2.39996+0.39*random.next()
            let dry = random.next() < (family>0.91 ? 0.34 : 0.036)
            let cell = (dry ? 6 : 0)+Int(random.next()*(dry ? 8 : 6))
            let stretch = 0.047+random.next()*0.111
            let span = min(stretch*(dry ? 0.91 : 1),hypotf(start.x,start.z)<0.72 ? 0.093 : 0.16)
            let width = span*(dry ? 0.42+random.next()*0.23 : 0.54+random.next()*0.28)
            let down:Float = dry ? 1.06 : 0.39
            let along = simd_normalize(axis+side*(2*cos(a))+up*(sin(a)-down))
            let edge = simd_normalize(simd_cross(along,up+side*(random.next()-0.5)))
            let face = simd_normalize(simd_cross(edge,along))
            let twist = (random.next()-0.5)*1.87
            let cross = edge*cos(twist)+face*sin(twist)
            let n = simd_normalize(simd_cross(cross,along))
            let t = random.next()
            let anchor = start+(end-start)*t
            let weight = early+(late-early)*t
            #if CHECK_COLLARS
            leafAnchors.append(anchor)
            leafCells.append(cell)
            #endif
            let phase = anchor.x*4+anchor.z*2.8+anchor.y*0.43+random.next()*1.6
            let wave = phase/turn-floor(phase/turn)
            let colour = family*0.56+random.next()*0.44
            let stem = Self.petioles[cell]
            let b = UInt32(leaves.vertices.count)
            for v in [SIMD2<Float>(0,0),[1,0],[0,1],[1,1]] {
                let pos = anchor+along*((stem.y-v.y)*span)+cross*((v.x-stem.x)*width)
                let normal = simd_normalize(n+cross*((v.x-stem.x)*0.61)+along*((v.y-stem.y)*0.34))
                leaves.vertices.append(OakVertex(pos,normal,Self.atlas(cell,v),material:6+0.5*wave,aux:[colour,stem.y-v.y]))
                leafWind.append(weight)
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
