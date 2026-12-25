import Foundation
import simd

private typealias V = SIMD3<Float>
private let up = V(0,1,0)
private let turn = Float.pi*2

/// What lives on one tree: ivy, brackets, holes, seeps and ferns. All of it
/// follows from the seed of the tree. Nothing here can be touched, and nothing stands in the way:
/// on open bark all lies flat, and what is bigger grows on the limbs, clear of the climb.
struct Life {
    /// How high ivy may lie over open bark, and everything else there.
    static let leafHeight: Float = 0.015, barkHeight: Float = 0.008
    /// Bigger things keep within the outline of a limb, or further out from the axis than this. The
    /// camera behind the squirrel passes inside it.
    static let clearing: Float = 0.80
    /// Ivy keeps so far from the middle of a find.
    static let findRoom: Float = 0.17
    static let mostLeaves = 20000, mostBytes = 9_900_000

    /// One leaf of ivy or one frond, in the room of one vertex. Life.h unfolds it.
    struct Leaf {
        /// Cells 0 to 7 are ivy, 8 and 9 fronds of polypody.
        static let fronds = 8
        var anchor = SIMD3<Float>.zero
        var cell = 0
        /// Turns across, along and up out of the blade into the tree.
        var pose = simd_quatf(ix:0,iy:0,iz:0,r:1)
        var length: Float = 0
        /// The rise of each half from the midrib, and how far lobes and tip bend back, in lengths.
        var fold: Float = 0, bend: Float = 0
        /// The share of the sky that reaches it, its age and two numbers of its own.
        var sky: Float = 1, age: Float = 0.5, own: Float = 0, rank: Float = 0
        /// The limb it sits on, or -1 on the trunk.
        var limb = -1
        var isFrond: Bool {cell >= Self.fronds}

        var vertex: OakVertex {
            func pack(_ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
                func byte(_ x: Float) -> UInt32 {UInt32((max(0,min(1,x))*255).rounded())}
                // The top byte stays below 255, or the number would count as no number at all.
                return Float(bitPattern:byte(a) | byte(b)<<8 | byte(c)<<16 | min(126,byte(d)/2)<<24)
            }
            var v = OakVertex(anchor,.zero,.zero,material:Float(cell)+0.5)
            v.normal = pose.vector
            v.uvAux = SIMD4(length,pack(fold,bend*0.5+0.5,0,0),pack(sky,age,own,rank),0)
            return v
        }
    }
    /// The rows of a leaf of ivy from stalk to tip and how wide it is there, both in lengths.
    /// Life.h has the same numbers. Change both together.
    static let rows: [SIMD2<Float>] = [[-0.45,0.09],[-0.30,0.50],[0.02,0.75],[0.42,0.75],[0.74,0.44],[1.05,0.07]]
    /// A corner of a leaf, in the frame of the tree. Life.h repeats these sums.
    static func corner(_ leaf: Leaf, _ i: Int) -> SIMD3<Float> {
        let row = i/3, side = Float(i%3)-1
        if leaf.isFrond {
            let t = Float(row)/5
            return leaf.anchor+leaf.pose.act(SIMD3(side*0.25,t,abs(side)*0.25*leaf.fold-leaf.bend*t*t)*leaf.length)
        }
        let y = rows[row].x, x = side*rows[row].y, reach = max(0,y)
        return leaf.anchor+leaf.pose.act(SIMD3(x,y,abs(x)*leaf.fold-leaf.bend*(x*x+reach*reach))*leaf.length)
    }

    /// Wood and flesh, then what is only painted on the bark: holes, seeps and the shade under the
    /// ivy. What grows on limbs comes first, limb by limb, so that it goes when the limb breaks.
    struct Growth {
        var mesh = OakMesh()
        var wind = [OakBreeze.Weight]()
        var limbEnds = [Int]()
    }
    /// What a thing is made of, as the shader reads it.
    enum Kind: Float {case stem = 0, tails = 1, shelves = 2, bracket = 3, hole = 4, seep = 5, shade = 6}
    /// For the tests: where each bigger thing stands and what it is.
    struct Mark {
        let kind: Kind, limb: Int
        let place: SIMD3<Float>
    }

    private(set) var leaves = [Leaf]()
    private(set) var solid = Growth(), soft = Growth()
    private(set) var marks = [Mark]()

    static func draw(_ seed: UInt32, _ salt: UInt32) -> Float {
        var x = seed &+ salt &* 0x9e3779b9
        x = (x ^ (x >> 16)) &* 0x85ebca6b
        x = (x ^ (x >> 13)) &* 0xc2b2ae35
        return Float((x ^ (x >> 16)) >> 8)/16777216
    }
    /// About one tree in three carries ivy.
    static func hasIvy(_ course: Course) -> Bool {course.top == .broken && draw(course.seed,8) < 0.36}

    /// The signed distance to the outline of a limb on the bark, in metres. It errs on the wide side.
    static func gap(_ limb: Limb, _ a: Float, _ y: Float) -> Float {
        let x = (a-limb.angle).remainder(dividingBy:turn)*Course.radius, wide = limb.halfWidth*Course.radius
        return (hypot(x/wide,(y-limb.height)/limb.radius)-1)*min(wide,limb.radius)
    }

    private let bark: Bark
    private let course: Course
    private var random: CanopySeed

    /// `bare` leaves everything out, for measurements.
    init(_ grove: Grove, bare: Bool = false) {
        bark = grove.bark
        course = bark.course
        random = CanopySeed(seed:UInt32(Self.draw(course.seed,3)*16777215)^course.seed)
        let boughs = course.boughs
        // The practice oak stays bare, as it is the measure for all that came before.
        guard course.top == .broken, !boughs.isEmpty, !bare else {return}
        let limbs = Self.limbs(grove)
        var plan = [Int:[Kind]]()
        settle(&plan,limbs)
        for i in boughs.indices {
            for kind in plan[i] ?? [] {
                switch kind {
                case .hole: hole(limbs[i],i)
                case .stem: ferns(limbs[i],i)
                default: shelf(kind,limbs[i],i)
                }
            }
            solid.limbEnds.append(solid.mesh.indices.count)
            soft.limbEnds.append(soft.mesh.indices.count)
        }
        // What grows near the ground is the same on every first tree, whatever its limbs have drawn.
        if course.ground < 1 {random = CanopySeed(seed:course.seed ^ 0x3b1d)}
        if Self.hasIvy(course) {ivy(grove)}
        seeps(grove)
    }

    /// What it takes on the graphics card.
    var bytes: Int {
        leaves.count*64+(solid.mesh.vertices.count+soft.mesh.vertices.count)*64+(solid.mesh.indices.count+soft.mesh.indices.count)*4
    }

    private mutating func between(_ a: Float, _ b: Float) -> Float {a+(b-a)*random.next()}

    // MARK: Limbs

    /// The first tube of a limb, as it is drawn: rings of corners from the trunk outwards.
    struct Stem {
        static let sides = Grove.collarSides, rings = 40
        let ring: [[SIMD3<Float>]], middle: [SIMD3<Float>]
        /// The first ring whose middle lies so far from the axis of the trunk.
        func at(_ distance: Float) -> Float {
            for j in 12..<(middle.count-1) {
                let a = hypotf(middle[j].x,middle[j].z), b = hypotf(middle[j+1].x,middle[j+1].z)
                if b >= distance {return Float(j)+max(0,min(1,(distance-a)/max(1e-5,b-a)))}
            }
            return Float(middle.count-2)
        }
        func centre(_ j: Float) -> SIMD3<Float> {
            let i = max(0,min(middle.count-2,Int(j))), f = j-Float(i)
            return middle[i]+(middle[i+1]-middle[i])*f
        }
        func skin(_ j: Float, _ k: Float) -> SIMD3<Float> {
            let i = max(0,min(ring.count-2,Int(j))), f = j-Float(i)
            let whole = floor(k), g = k-whole, a = ((Int(whole)%Self.sides)+Self.sides)%Self.sides, b = (a+1)%Self.sides
            let low = ring[i][a]*(1-g)+ring[i][b]*g, high = ring[i+1][a]*(1-g)+ring[i+1][b]*g
            return low+(high-low)*f
        }
        func normal(_ j: Float, _ k: Float) -> SIMD3<Float> {
            let along = simd_normalize(centre(j+0.5)-centre(j-0.5)), out = skin(j,k)-centre(j)
            return simd_normalize(out-along*simd_dot(out,along))
        }
        /// The side whose outward direction comes nearest to `wish`.
        func side(_ j: Float, towards wish: SIMD3<Float>) -> Float {
            Float((0..<Self.sides).max {simd_dot(normal(j,Float($0)),wish) < simd_dot(normal(j,Float($1)),wish)}!)
        }
    }
    static func limbs(_ grove: Grove) -> [Stem] {
        let row = Stem.sides+1
        return grove.limbRanges.indices.map { i in
            let first = Int(grove.wood.indices[i == 0 ? 0 : grove.limbRanges[i-1].wood])
            let ring = (0..<Stem.rings).map { j in
                (0..<Stem.sides).map { k -> SIMD3<Float> in
                    let p = grove.wood.vertices[first+j*row+k].position
                    return SIMD3(p.x,p.y,p.z)
                }
            }
            return Stem(ring:ring,middle:ring.map {$0.reduce(.zero,+)/Float(Stem.sides)})
        }
    }

    /// Which limb carries what. A tree is as tall as five, so it gets a few of each, far apart.
    private mutating func settle(_ plan: inout [Int:[Kind]], _ limbs: [Stem]) {
        let rows = course.limbs.count, all = course.boughs.count
        func height(_ i: Int) -> Float {course.boughs[i].height}
        var taken = [Float]()
        let flesh: [Kind] = [.tails,.bracket,.shelves,.tails]
        var next = Int(random.next()*4)
        let stormy = course.habit.torn > 0
        // The first one comes early in the climb, so that every tree has a face from the start.
        var low: Float = 0
        while low < course.length-8 {
            let some = (0..<all).filter {height($0) >= low && height($0) < low+22 && height($0) > 5}
            if !some.isEmpty {
                let i = some[min(some.count-1,Int(random.next()*Float(some.count)))]
                plan[i,default:[]].append(flesh[next%4])
                next += 1
                taken.append(height(i))
            }
            // Rot follows a storm: there they stand twice as close.
            low += between(34,52)*(stormy ? 0.45 : 1)
        }
        for k in 0..<3 {
            let i = min(all-1,Int(random.next()*Float(all)))
            guard k == 0 || random.next() < 0.6, plan[i] == nil else {continue}
            plan[i] = [.hole]
        }
        // Ferns like the older, mossy trees. The pale dry ones have none.
        guard course.tone.y >= 0.95, random.next() < 0.75 else {return}
        for i in 0..<all where random.next() < 0.22 && rows > 0 {plan[i,default:[]].append(.stem)}
    }

    // MARK: Brackets

    /// A fan of flesh that stands out level from `root`. Its rim is wavy, its underside flat and pale.
    private mutating func fan(_ kind: Kind, _ root: SIMD3<Float>, _ out: SIMD3<Float>, _ wind: OakBreeze.Weight,
                              wide: Float, deep: Float, thick: Float, tilt: Float, fine: Bool, into growth: inout Growth) {
        let along = simd_normalize(simd_cross(up,out)), own = random.next(), a = own*turn, b = random.next()*turn
        let columns = fine ? 34 : 14
        // From the bark over the top to the rim, then back underneath.
        let tops: [Float] = fine ? [0,0.3,0.6,0.8,0.92,0.975,1] : [0,0.45,0.85,1]
        let unders: [Float] = fine ? [0.985,0.95,0.86,0.7,0.45,0] : [0.95,0.78,0.45,0]
        let rows = tops.map {($0,true)}+unders.map {($0,false)}
        let wave: Float = kind == .bracket ? 0.05 : kind == .tails ? 0.13 : 0.16
        func point(_ s: Float, _ top: Bool, _ phi: Float) -> SIMD3<Float> {
            let rim = 1+wave*(0.6*sin(3*phi+a)+0.5*sin(5.3*phi+b)+0.28*sin(11*phi+a+b)+0.12*sin(23*phi+a*3))
            let ruffle = (kind == .bracket ? 0.05 : kind == .tails ? 0.9 : 0.5)*thick*s*s*(sin(4.4*phi+b)+0.6*sin(8.3*phi+a))
            var z: Float
            switch (kind,top) {
            case (.bracket,true): z = thick*(1-0.80*s*s)*(1-0.05*cos(s*26))
            case (.shelves,true): z = thick*(0.75-0.25*s)*(1-pow(s,7))+0.2*thick*s
            case (_,true): z = thick*(1-0.55*s)
            case (.bracket,false): z = -thick*0.55*(1-s*s)-0.004*s*(1-pow(s,8))
            case (.shelves,false): z = -thick*0.9*(1-s*s)-0.006*s*(1-pow(s,6))
            default: z = -thick*1.6*(1-s*s)-0.0012*s*(1-pow(s,6))
            }
            z += ruffle+tilt*deep*s*max(0,cos(phi))
            // Where it is fixed it runs down the wood a little way.
            if s == 0 && !top {z -= thick*0.5}
            return root+along*(wide*s*rim*sin(phi))+out*(deep*(s*rim*max(0,cos(phi))-0.02))+up*z
        }
        let first = growth.mesh.vertices.count
        for (row,(s,top)) in rows.enumerated() {
            for k in 0...columns {
                let phi = (Float(k)/Float(columns)-0.5)*3.0
                let p = point(s,top,phi)
                let du = point(max(0.04,s),top,phi+0.05)-point(max(0.04,s),top,phi-0.05)
                let dv = point(min(1,s+0.03),top,phi)-point(max(0,s-0.03),top,phi)
                var n = simd_cross(du,dv)
                n = simd_length_squared(n) > 1e-16 ? simd_normalize(n) : up
                if (n.y < 0) == top {n = -n}
                let edge = simd_normalize(along*sin(phi)*deep+out*max(0,cos(phi))*wide+up*0.0001)
                if s > 0.94 {n = simd_normalize(n+edge*(s == 1 ? 2.5 : 0.9))}
                let shade: Float = top ? 0.65+0.35*min(1,s*2) : 0.35+0.5*s
                growth.mesh.vertices.append(OakVertex(p,n,[wide*s*sin(phi),deep*s*cos(phi)],material:kind.rawValue+0.25,
                                                      occlusion:shade,aux:[s,min(0.98,own)+(top ? 1 : 0)]))
                growth.wind.append(wind)
                if row == 0 || k == 0 {continue}
                let c = UInt32(first+row*(columns+1)+k), d = c-UInt32(columns+1)
                growth.mesh.indices += [d-1,c-1,d,d,c-1,c]
            }
        }
    }

    /// Whether a point of a limb's guest is out of the way of the climb.
    static func clear(_ p: SIMD3<Float>, _ limb: Limb) -> Bool {
        let r = hypotf(p.x,p.z)
        return r >= clearing || gap(limb,atan2(p.x,p.z),p.y) <= 0
    }

    private mutating func shelf(_ kind: Kind, _ stem: Stem, _ number: Int) {
        let limb = course.boughs[number], hand: Float = random.next() < 0.5 ? -1 : 1
        let far = between(0.98,1.18), j0 = stem.at(far)
        let along = simd_normalize(stem.centre(j0+0.5)-stem.centre(j0-0.5))
        let flank = simd_normalize(simd_cross(up,along))*hand
        func thickness(_ j: Float) -> Float {simd_length(stem.skin(j,0)-stem.centre(j))}
        let r = thickness(j0)
        // Shares of the way round, counted from level: below the flank, where rain does not beat.
        struct Spot {var ahead: Float, round: Float, wide: Float, deep: Float, thick: Float, tilt: Float}
        var spots = [Spot]()
        switch kind {
        case .tails:
            for row in 0..<7 {
                let lean = -1.05+0.24*Float(row)
                for k in 0..<Int(3+random.next()*4) {
                    let size = between(0.017,0.034)*(1-0.3*abs(Float(row)-3)/3)
                    spots.append(Spot(ahead:(Float(k)-2)*0.040+between(-0.016,0.016)+0.02*Float(row%2),round:lean+between(-0.07,0.07),
                                      wide:size*1.15,deep:size,thick:0.0032,tilt:between(0,0.22)))
                }
            }
        case .shelves:
            for row in 0..<4 {
                for k in 0..<(row == 0 || row == 3 ? 1 : 2) {
                    let size = between(0.052,0.082)
                    spots.append(Spot(ahead:Float(k)*0.085-0.04+between(-0.02,0.02),round:-0.85+0.36*Float(row),
                                      wide:size*1.1,deep:size,thick:0.017,tilt:between(0.02,0.16)))
                }
            }
        default:
            let count = 1+Int(random.next()*2.3)
            for k in 0..<count {
                let size = between(0.058,0.092)*(k == 0 ? 1 : 0.7)
                spots.append(Spot(ahead:Float(k)*0.12*(k%2 == 0 ? 1 : -1)+between(-0.02,0.02),round:-0.35-0.33*Float(k),wide:size*1.12,deep:size,
                                  thick:size*0.52,tilt:-0.05))
            }
        }
        let spacing = simd_length(stem.centre(j0+0.5)-stem.centre(j0-0.5))
        for spot in spots {
            let j = max(12,min(Float(Stem.rings-2),j0+spot.ahead/max(0.02,spacing)))
            let wish = flank*cos(spot.round)+up*sin(spot.round)
            let k = stem.side(j,towards:wish), n = stem.normal(j,k), at = stem.skin(j,k)
            let level = V(n.x,0,n.z)
            guard simd_length(level) > 0.2 else {continue}
            let out = simd_normalize(level*1.6+flank*0.4)
            // Set in so far that the curve of the limb leaves no gap behind it.
            let wide = min(spot.wide,r*0.80), sunk = r-(r*r-wide*wide).squareRoot()+0.005
            var one = Growth()
            fan(kind,at-n*sunk,out,OakBreeze.weight(at),wide:wide,deep:spot.deep+sunk,thick:spot.thick,tilt:spot.tilt,
                fine:kind != .tails,into:&one)
            guard one.mesh.vertices.allSatisfy({Self.clear(SIMD3($0.position.x,$0.position.y,$0.position.z),limb)}) else {continue}
            solid.add(one)
            marks.append(Mark(kind:kind,limb:number,place:at))
        }
    }

    // MARK: Holes and seeps

    /// A woodpecker's hole in the underside of a limb, or the scar of a lost branch there. It is a
    /// piece of skin just off the bark. The shader looks into it along the line of sight.
    private mutating func hole(_ stem: Stem, _ number: Int) {
        let scar = random.next() < 0.45
        let far = between(0.64,0.80), j0 = stem.at(far), spacing = simd_length(stem.centre(j0+0.5)-stem.centre(j0-0.5))
        let along = simd_normalize(stem.centre(j0+0.5)-stem.centre(j0-0.5)), flank = simd_normalize(simd_cross(up,along))
        let wish = simd_normalize(-up+flank*between(-0.5,0.5))
        let k0 = stem.side(j0,towards:wish), r = simd_length(stem.skin(j0,k0)-stem.centre(j0))
        let wide: Float = scar ? min(0.042,r*0.42) : min(0.026,r*0.30)
        let half = wide*2.3, count = 16, own = random.next()
        var one = Growth()
        for a in 0...count {
            for b in 0...count {
                let x = (Float(b)/Float(count)*2-1)*half, y = (Float(a)/Float(count)*2-1)*half
                let j = j0+y/max(0.02,spacing), k = k0+x/r/turn*Float(Stem.sides)
                let n = stem.normal(j,k), d = hypotf(x,y)/wide
                // The bark has rolled over the edge.
                let lip = (scar ? 0.0045 : 0.0018)*exp(-pow((d-1.3)/0.28,2))
                one.mesh.vertices.append(OakVertex(stem.skin(j,k)+n*(0.0022+lip),n,[x,y],material:Kind.hole.rawValue+0.25,
                                                   occlusion:0.8,aux:[wide,own+(scar ? 1 : 0)]))
                one.wind.append(OakBreeze.weight(stem.centre(j)))
                if a == 0 || b == 0 {continue}
                let c = UInt32(a*(count+1)+b), e = c-UInt32(count+1)
                one.mesh.indices += [e-1,e,c-1,c-1,e,c]
            }
        }
        soft.add(one)
        marks.append(Mark(kind:.hole,limb:number,place:stem.skin(j0,k0)))
    }

    /// A dark streak below a limb, where water and sap run down the bark. It takes the corners of the
    /// drawn trunk, a hair further out.
    private mutating func seeps(_ grove: Grove) {
        for _ in 0..<2 {
            let limb = course.boughs[min(course.boughs.count-1,Int(random.next()*Float(course.boughs.count)))]
            let a0 = limb.angle+between(-0.5,0.5)*limb.halfWidth, top = limb.height-limb.radius*0.7, long = between(0.7,1.5), wide = between(0.045,0.075)
            guard top-long > 3 else {continue}
            let own = random.next()
            paint(grove,.seep,rows:(top-long,top)) { a, y in
                let t = (top-y)/long, x = Climb.wrap(a-a0-0.05*sin(y*5+own*9))*Course.radius/wide
                return abs(x) < 1.6 ? SIMD3(x,t,own) : nil
            }
            marks.append(Mark(kind:.seep,limb:-1,place:Course.radial(a0)*Course.radius+up*(top-long*0.5)))
        }
    }
    /// Lays a skin over the drawn trunk wherever `value` gives one, a millimetre and a half off it.
    private mutating func paint(_ grove: Grove, _ kind: Kind, rows: (low: Float, high: Float),
                                _ value: (Float,Float) -> SIMD3<Float>?) {
        let columns = Grove.trunkColumns, span = columns+1
        let low = max(0,Int((rows.low-bark.grid.base)*TrunkGrid.perMetre)), high = min(grove.trunkTop-1,Int((rows.high-bark.grid.base)*TrunkGrid.perMetre)+1)
        guard high > low else {return}
        var last = [Int32](repeating:-1,count:span), one = Growth()
        for j in low...high {
            var here = [Int32](repeating:-1,count:span)
            for k in 0..<span {
                let v = grove.trunk.vertices[j*span+k], p = V(v.position.x,v.position.y,v.position.z)
                guard let s = value((Float(k)/Float(columns)-0.5)*turn,p.y) else {continue}
                here[k] = Int32(one.mesh.vertices.count)
                let n = V(v.normal.x,v.normal.y,v.normal.z)
                one.mesh.vertices.append(OakVertex(p+n*0.0015,n,[s.x,s.y],material:kind.rawValue+0.25,occlusion:v.normal.w,aux:[s.z,0]))
                one.wind.append(.zero)
            }
            for k in 1..<span where last[k-1] >= 0 && last[k] >= 0 && here[k-1] >= 0 && here[k] >= 0 {
                let a = UInt32(last[k-1]), b = UInt32(last[k]), c = UInt32(here[k-1]), d = UInt32(here[k])
                one.mesh.indices += [a,b,c,c,b,d]
            }
            last = here
        }
        soft.add(one)
    }

    // MARK: Ferns

    /// Polypody roots in the moss on the back of a limb. Its fronds arch over both sides.
    private mutating func ferns(_ stem: Stem, _ number: Int) {
        let limb = course.boughs[number]
        for _ in 0..<(2+Int(random.next()*3)) {
            let j0 = stem.at(between(0.98,1.9))
            for _ in 0..<(5+Int(random.next()*6)) {
                let j = min(Float(Stem.rings-2),max(12,j0+between(-0.9,0.9)))
                let along = simd_normalize(stem.centre(j+0.5)-stem.centre(j-0.5)), flank = simd_normalize(simd_cross(up,along))
                let side = between(-1,1), n0 = simd_normalize(up+flank*side*0.75)
                let k = stem.side(j,towards:n0), n = stem.normal(j,k)
                let head = simd_normalize(n*0.75+flank*side*0.9+along*between(-0.6,0.6)+up*0.25)
                var face = up-head*simd_dot(up,head)
                face = simd_length(face) > 0.05 ? simd_normalize(face) : flank
                var leaf = Leaf()
                leaf.anchor = stem.skin(j,k)-n*0.004
                leaf.cell = Leaf.fronds+Int(random.next()*2)
                leaf.pose = Self.pose(along:head,face:face)
                leaf.length = between(0.11,0.23)
                leaf.fold = between(0.05,0.45)
                leaf.bend = between(0.40,0.95)
                (leaf.sky,leaf.age,leaf.own,leaf.rank) = (between(0.7,1),random.next(),random.next(),random.next())
                leaf.limb = number
                guard (0..<18).allSatisfy({Self.clear(Self.corner(leaf,$0),limb)}) else {continue}
                leaves.append(leaf)
            }
        }
    }
    private static func pose(along: SIMD3<Float>, face: SIMD3<Float>) -> simd_quatf {
        let x = simd_normalize(simd_cross(along,face))
        return simd_quatf(simd_float3x3(columns:(x,along,simd_cross(x,along))))
    }

    // MARK: Ivy

    private struct Shoot {
        var angle, height, heading, wide, left: Float
        let whole: Float
        let age: Int
        var trace = [SIMD3<Float>]()
    }

    /// Ivy roots where a limb leaves the trunk, clings to the bark and climbs towards the next row.
    private mutating func ivy(_ grove: Grove) {
        let rows = Array(Set(course.limbs.map(\.height))).sorted()
        var number = 0
        // The lowest climbs up from the ground, and is what a leap ends on.
        // Then always the row that lies furthest from the ivy so far, or nearly, so that no part of the
        // climb goes without.
        var turns = [-1], left = rows.indices.filter {course.length-1-rows[$0] > 3}
        while !left.isEmpty {
            let far = left.map { row in (turns.map {abs(rows[row]-($0 < 0 ? 0 : rows[$0]))}.min() ?? 0)*between(0.8,1) }
            turns.append(left.remove(at:far.indices.max {far[$0] < far[$1]}!))
        }
        var most = (leaves:0,bytes:0)
        for i in turns {
            let y = i < 0 ? (course.ground > 1 ? Float(-3.5) : 0.2) : rows[i]
            let roof = i+1 < rows.count ? rows[i+1]+1.2 : course.length-1
            guard roof-y > 3 else {continue}
            // Room for one more like the largest so far.
            if leaves.count+most.leaves*5/4 > Self.mostLeaves || bytes+most.bytes*5/4 > Self.mostBytes {break}
            let near = course.boughs.filter {abs($0.height-y) < 0.2}, before = (leaves.count,bytes)
            let from = near.isEmpty ? between(-1.2,1.2) : near[min(near.count-1,Int(random.next()*Float(near.count)))].angle
            patch(grove,from:from,at:y+(near.isEmpty ? 0 : 0.22),height:min(roof-y,between(2.2,3.8)+(i < 0 ? 2.5 : 0)),number:&number)
            // The one at the foot is larger than all that follow.
            if i >= 0 {most = (max(most.leaves,leaves.count-before.0),max(most.bytes,bytes-before.1))}
            else {most = ((leaves.count-before.0)/2,(bytes-before.1)/2)}
        }
    }
    private mutating func patch(_ grove: Grove, from angle: Float, at foot: Float, height: Float, number: inout Int) {
        let boughs = course.boughs.filter {$0.height > foot-1 && $0.height < foot+height+1.5}
        let finds = course.finds.filter {$0.height > foot-1 && $0.height < foot+height+1.5}
        func room(_ a: Float, _ y: Float) -> Float {boughs.map {Self.gap($0,a,y)}.min() ?? 9}
        func free(_ a: Float, _ y: Float, _ more: Float = 0) -> Bool {
            !finds.contains {hypot(Climb.wrap(a-$0.angle)*Course.radius,y-$0.height) < Self.findRoom+more}
        }
        var shoots = (0..<(3+Int(random.next()*2))).map { k -> Shoot in
            let long = height*(k == 0 ? 1 : between(0.55,0.95))
            return Shoot(angle:angle+between(-0.55,0.55),height:foot+between(-0.05,0.15),heading:between(-0.35,0.35),
                         wide:between(0.0036,0.0062),left:long,whole:long,age:0)
        }
        // Which places have a leaf already, in cells of two centimetres.
        var taken = [SIMD2<Int32>:SIMD2<Float>](), cover = [Int:Float]()
        let step: Float = 0.02, columns = Grove.trunkColumns
        var done = [Shoot](), grown = [Leaf](), first = 0
        while first < shoots.count && shoots.count < 130 {
            var s = shoots[first]
            first += 1
            while s.left > 0 {
                s.trace.append(SIMD3(s.angle,s.height,s.wide*max(0.16,(s.left/s.whole).squareRoot())))
                s.heading += (random.next()-0.5)*0.42-s.heading*0.055
                // Round a limb, not over it.
                for limb in boughs {
                    let near = Self.gap(limb,s.angle,s.height+0.05)
                    if near < 0.11 {s.heading += (Climb.wrap(s.angle-limb.angle) < 0 ? -1 : 1)*0.32*(1-near/0.11)}
                }
                s.heading = max(-1.5,min(1.5,s.heading))
                s.angle = Climb.wrap(s.angle+sin(s.heading)*step/Course.radius)
                s.height += cos(s.heading)*step
                s.left -= step
                if room(s.angle,s.height) < 0.012 || !free(s.angle,s.height) || s.height > course.length-0.6 {break}
                if s.age < 4 && s.left > 0.18 && random.next() < 0.052 {
                    let hand: Float = random.next() < 0.5 ? -1 : 1, long = s.left*between(0.35,0.8)
                    shoots.append(Shoot(angle:s.angle,height:s.height,heading:s.heading+hand*between(0.5,1.15),
                                        wide:s.wide*0.62,left:long,whole:long,age:s.age+1))
                }
                // The oldest wood at the foot is bare.
                let up01 = (s.height-foot)/height, bare = s.age == 0 && up01 < 0.10
                let tries = bare ? 1 : s.left < 0.10 ? 3 : 6
                for _ in 0..<tries {
                    let hand: Float = random.next() < 0.5 ? -1 : 1, off = hand*(0.010+0.075*random.next()*min(1,s.left/0.25+0.25))
                    let a = Climb.wrap(s.angle+(cos(s.heading)*off)/Course.radius), y = s.height-sin(s.heading)*off+between(-0.015,0.015)
                    let own = random.next(), size = (0.015+0.023*pow(random.next(),0.8))*(s.left < 0.12 ? 0.6 : 1)
                    let least = size*0.76
                    guard room(a,y) > size*1.08+0.004, free(a,y,size) else {continue}
                    let place = SIMD2<Float>(Climb.wrap(a)*Course.radius,y), cell = SIMD2<Int32>(Int32(floor(place.x/step)),Int32(floor(place.y/step)))
                    var clash = false
                    for u: Int32 in -2...2 {for v: Int32 in -2...2 {
                        if let other = taken[cell &+ SIMD2(u,v)], simd_distance(other,place) < least {clash = true}
                    }}
                    if clash {continue}
                    // Tips hang down and outwards, at the growing end some still point up.
                    let swing = hand*0.45+between(-0.75,0.75)+(s.left < 0.1 ? hand*1.0 : 0)
                    guard let leaf = leaf(a,y,swing,size,own,shade:bark.shade(a,y),old:up01) else {continue}
                    taken[cell] = place
                    grown.append(leaf)
                    let k0 = Int(((a/turn+0.5)*Float(columns)).rounded()), j0 = Int(((y-size*0.4-bark.grid.base)*TrunkGrid.perMetre).rounded())
                    for dj in -2...2 {for dk in -3...3 {
                        let weight = exp(-Float(dj*dj)/1.6-Float(dk*dk)/3)
                        cover[(j0+dj)*columns+((k0+dk)%columns+columns)%columns,default:0] += 0.62*weight
                    }}
                }
            }
            done.append(s)
        }
        for s in done {
            stem(s)
            if s.age < 1 {roots(s)}
        }
        // The deep shade that so many leaves keep on the bark.
        let base = bark.grid.base
        paint(grove,.shade,rows:(foot-0.6,foot+height+0.6)) { a, y in
            let j = Int(((y-base)*TrunkGrid.perMetre).rounded()), k = Int(((a/turn+0.5)*Float(columns)).rounded())%columns
            // Where it hardly shows it is not worth its corners.
            func value(_ dj: Int, _ dk: Int) -> Float {max(0,(cover[(j+dj)*columns+(k+dk+columns)%columns] ?? 0)-0.12)}
            let here = value(0,0)
            guard here > 0 || value(1,0) > 0 || value(-1,0) > 0 || value(0,1) > 0 || value(0,-1) > 0
                    || value(1,1) > 0 || value(-1,-1) > 0 || value(1,-1) > 0 || value(-1,1) > 0 else {return nil}
            return SIMD3(1-exp(-here),0,0)
        }
        grown.sort {$0.anchor.y < $1.anchor.y}
        leaves += grown.prefix(max(0,Self.mostLeaves-leaves.count))
        number += 1
    }

    /// One leaf, laid on the bark so that no corner sinks in or stands too high. Nothing if it will not lie.
    private mutating func leaf(_ a: Float, _ y: Float, _ swing: Float, _ size: Float, _ own: Float, shade: Float, old: Float) -> Leaf? {
        let d: Float = 0.018
        let across = bark.point(a+d/Course.radius,y)-bark.point(a-d/Course.radius,y), along = bark.point(a,y+d)-bark.point(a,y-d)
        let n = simd_normalize(simd_cross(across,along)), t = simd_normalize(across)
        let b = simd_normalize(simd_cross(n,t))
        let flat = simd_normalize(b*(-cos(swing))+t*sin(swing)), roll = between(-0.16,0.16)
        var leaf = Leaf()
        leaf.cell = min(7,Int(own*(old > 0.85 ? 7.99 : 6.6)))
        leaf.length = size
        leaf.fold = between(0.02,0.13)
        leaf.bend = between(-0.02,0.07)
        (leaf.age,leaf.own,leaf.rank) = (between(0.25,1),own,random.next())
        let deep = random.next()
        leaf.sky = shade*(0.50+0.50*deep)
        // As steep as it can stand, then flatter until it lies within the rule.
        var lift = (0.12+0.55*random.next())*(0.4+0.6*deep)
        for _ in 0..<6 {
            let dir = simd_normalize(flat*cos(lift)+n*sin(lift))
            let side = simd_normalize(simd_cross(dir,n)), face = simd_normalize(simd_cross(side,dir)+side*roll)
            leaf.pose = Self.pose(along:dir,face:simd_normalize(face-dir*simd_dot(face,dir)))
            var base: Float = 0.0018+0.0035*deep
            leaf.anchor = bark.point(a,y)+n*base
            var (low,high) = heights(leaf)
            if low < 0.0004 {
                base = min(0.009,0.0006-low)
                leaf.anchor += n*base
                (low,high) = heights(leaf)
            }
            // Two millimetres are kept for the wind.
            if high < Self.leafHeight-0.0021 && low > -0.003 {return leaf}
            lift *= 0.62
        }
        return nil
    }

    /// The lowest and the highest corner over the bark.
    private func heights(_ leaf: Leaf) -> (Float,Float) {
        var low: Float = 9, high: Float = -9
        for i in 0..<18 {
            let p = Self.corner(leaf,i), h = hypotf(p.x,p.z)-bark.radius(atan2(p.x,p.z),p.y)
            (low,high) = (min(low,h),max(high,h))
        }
        return (low,high)
    }

    /// The wood of the ivy, pressed to the bark: a low arch of five corners.
    private mutating func stem(_ s: Shoot) {
        guard s.trace.count > 3, s.wide > 0.0017 else {return}
        var one = Growth(), run: Float = 0
        let points = stride(from:0,to:s.trace.count,by:s.age < 1 ? 1 : 2).map {s.trace[$0]}
        for (i,p) in points.enumerated() {
            let before = points[max(0,i-1)], after = points[min(points.count-1,i+1)]
            let way = simd_normalize(SIMD2(Climb.wrap(after.x-before.x)*Course.radius,after.y-before.y))
            // It comes out of a furrow and thins into nothing.
            let t = Float(i)/Float(points.count-1), wide = p.z*min(1,0.35+t*9)*min(1,0.12+(1-t)*7)*(1+0.13*sin(run*43+s.angle*9))
            run += 0.02
            let sink = s.age == 0 ? max(0,1-Float(i)/6)*0.006 : 0
            for k in 0..<5 {
                let x = Float(k)*0.5-1, a = p.x+way.y*x*wide/Course.radius, y = p.y-way.x*x*wide
                let rise = min(0.0072,wide*1.5)*max(0,1-x*x).squareRoot()
                let base = bark.point(a,y), n = Course.radial(p.x), side = Course.tangent(p.x)*way.y-up*way.x
                let h = k == 0 || k == 4 ? -0.0008 : rise
                one.mesh.vertices.append(OakVertex(base+n*(h-sink),simd_normalize(n*(0.25+max(0,1-x*x).squareRoot())+side*x),[x,run],
                                                   material:Kind.stem.rawValue+0.25,occlusion:0.75,aux:[wide,s.angle.magnitude.truncatingRemainder(dividingBy:1)]))
                one.wind.append(.zero)
                if i == 0 || k == 0 {continue}
                let c = UInt32(i*5+k), e = c-5
                one.mesh.indices += [e-1,e,c-1,c-1,e,c]
            }
        }
        solid.add(one)
    }
    /// The brown fringe of fine roots with which an old stem holds on.
    private mutating func roots(_ s: Shoot) {
        var one = Growth()
        for (i,p) in s.trace.enumerated() where i%2 == 1 && i+1 < s.trace.count && p.z > 0.002 {
            let q = s.trace[i+1], way = simd_normalize(SIMD2(Climb.wrap(q.x-p.x)*Course.radius,q.y-p.y))
            for _ in 0..<3 {
                let hand: Float = random.next() < 0.5 ? -1 : 1, long = p.z+between(0.004,0.011), lean = between(-0.7,0.7)
                let side = SIMD2(way.y,-way.x)*hand, dir = simd_normalize(side+way*lean), across = SIMD2(-dir.y,dir.x)*0.00045
                let from = SIMD2(p.x*Course.radius,p.y)+side*(p.z*0.6)
                let first = UInt32(one.mesh.vertices.count)
                for (k,q) in [from-across,from+across,from+dir*long].enumerated() {
                    let a = q.x/Course.radius, n = Course.radial(a)
                    one.mesh.vertices.append(OakVertex(bark.point(a,q.y)+n*(k < 2 ? 0.0022 : 0.0006),n,[2,0],material:Kind.stem.rawValue+0.25,
                                                       occlusion:0.6,aux:[0.001,0.5]))
                    one.wind.append(.zero)
                }
                one.mesh.indices += [first,first+1,first+2]
            }
        }
        solid.add(one)
    }
}

extension Life.Growth {
    mutating func add(_ other: Life.Growth) {
        let base = UInt32(mesh.vertices.count)
        mesh.vertices += other.mesh.vertices
        mesh.indices += other.mesh.indices.map {$0+base}
        wind += other.wind
    }
}
