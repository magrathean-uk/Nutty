import Foundation
import simd

private typealias V = SIMD3<Float>
private let up = V(0, 1, 0)
private let turn = Float.pi * 2

/// One leaf, or the shoot that a rosette sits on, in the room of a single vertex. The graphics card
/// unfolds it into as many triangles as its distance calls for. Leaves.h reads the same numbers.
struct LeafRecord {
    /// 48 cells of the atlas: 24 green ones, then 24 dry ones. A shoot has a number of its own.
    static let green = 24, cells = 48, shoot = 48
    /// Where it holds on. For a leaf that is the end of the stalk.
    var anchor = SIMD3<Float>.zero
    var cell = 0
    /// Turns across, along and up out of the blade into the tree.
    var pose = simd_quatf(ix:0,iy:0,iz:0,r:1)
    var length: Float = 0
    /// The rise of each half from the midrib, the roll of the rim, how far the tip hangs in
    /// shares of the length, and the turn from stalk to tip.
    var fold: Float = 0, curl: Float = 0, droop: Float = 0, twist: Float = 0
    /// How much of the sun and of the sky reaches it through the crown. See LeafMesh.
    var sun: Float = 1, sky: Float = 1
    /// 0 for a soft young leaf, 1 for an old one, and a number that is its own.
    var age: Float = 0.5, own: Float = 0
    /// How wavy the rim is, and a second number of its own. A shoot keeps its half width there.
    var ripple: Float = 0, chance: Float = 0

    private static func pack(_ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
        func byte(_ x: Float) -> UInt32 {UInt32((max(0,min(1,x))*255).rounded())}
        // The top byte stays below 255, or the number would count as no number at all.
        return Float(bitPattern:byte(a) | byte(b)<<8 | byte(c)<<16 | min(126,byte(d)/2)<<24)
    }
    private static func open(_ x: Float) -> SIMD4<Float> {
        let b = x.bitPattern
        return SIMD4(Float(b & 255)/255,Float(b>>8 & 255)/255,Float(b>>16 & 255)/255,Float(b>>24)/126)
    }
    var vertex: OakVertex {
        var v = OakVertex(anchor,.zero,.zero,material:Float(cell)+0.5)
        v.normal = pose.vector
        v.uvAux = SIMD4(length,Self.pack(fold,curl*0.5+0.5,droop*0.5+0.5,twist*0.5+0.5),
                        Self.pack(sun,sky,age,own),Self.pack(ripple,chance,0,0))
        return v
    }
    init() {}
    init(_ v: OakVertex) {
        anchor = V(v.position.x,v.position.y,v.position.z)
        cell = Int(v.position.w)
        pose = simd_quatf(vector:v.normal)
        length = v.uvAux.x
        let a = Self.open(v.uvAux.y), b = Self.open(v.uvAux.z), c = Self.open(v.uvAux.w)
        (fold,curl,droop,twist) = (a.x,a.y*2-1,a.z*2-1,a.w*2-1)
        (sun,sky,age,own) = (b.x,b.y,b.z,b.w)
        (ripple,chance) = (c.x,c.y)
    }
}

/// The outlines of the scanned leaves: a strip of five crosspieces from tip to stalk, each with the
/// left rim, the midrib and the right rim.
enum LeafShape {
    static let steps = 5, corners = 15
    /// Real length in metres, the height of the tip and of the stalk in the cell, then the
    /// crosspieces in shares of the cell's width. Made by Tools/leaf-atlas.sh.
    private static let scans: [[Float]] = [
        [0.1288,0.0117,0.9839, 0.215,0.475,0.493, 0.049,0.434,0.854, 0.049,0.490,0.951, 0.262,0.477,0.951, 0.351,0.406,0.438],
        [0.1175,0.0117,0.9853, 0.425,0.463,0.781, 0.219,0.498,0.781, 0.219,0.496,0.752, 0.389,0.555,0.708, 0.536,0.592,0.652],
        [0.1252,0.0352,0.9604, 0.189,0.414,0.789, 0.022,0.461,0.984, 0.016,0.566,0.984, 0.016,0.594,0.889, 0.659,0.688,0.727],
        [0.1234,0.0117,0.9839, 0.211,0.418,0.855, 0.145,0.490,0.855, 0.145,0.475,0.820, 0.297,0.484,0.738, 0.399,0.484,0.536],
        [0.0804,0.0117,0.9853, 0.306,0.508,0.733, 0.023,0.537,0.977, 0.023,0.562,0.977, 0.257,0.543,0.761, 0.534,0.537,0.563],
        [0.1185,0.0440,0.9531, 0.164,0.475,0.601, 0.016,0.502,0.984, 0.016,0.520,0.984, 0.167,0.480,0.881, 0.394,0.412,0.429],
        [0.1266,0.0117,0.9839, 0.396,0.498,0.672, 0.072,0.504,0.873, 0.072,0.498,0.928, 0.345,0.535,0.928, 0.489,0.541,0.586],
        [0.1260,0.0117,0.9853, 0.210,0.490,0.646, 0.152,0.471,0.850, 0.152,0.506,0.850, 0.305,0.518,0.706, 0.417,0.480,0.554],
        [0.1260,0.0117,0.9824, 0.252,0.438,0.959, 0.041,0.420,0.959, 0.041,0.430,0.879, 0.216,0.477,0.771, 0.474,0.578,0.649],
        [0.0994,0.0571,0.9370, 0.299,0.494,0.606, 0.016,0.461,0.887, 0.016,0.490,0.984, 0.298,0.518,0.984, 0.416,0.477,0.519],
        [0.1026,0.0117,0.9839, 0.236,0.492,0.718, 0.106,0.473,0.910, 0.090,0.564,0.910, 0.090,0.557,0.772, 0.606,0.629,0.674],
        [0.0864,0.0117,0.9824, 0.391,0.547,0.749, 0.121,0.529,0.879, 0.121,0.543,0.879, 0.322,0.547,0.719, 0.577,0.584,0.603],
        [0.1086,0.0747,0.9209, 0.200,0.469,0.471, 0.016,0.445,0.984, 0.016,0.486,0.984, 0.235,0.453,0.808, 0.341,0.400,0.455],
        [0.1103,0.0571,0.9385, 0.401,0.455,0.751, 0.016,0.529,0.984, 0.016,0.496,0.984, 0.242,0.547,0.781, 0.561,0.576,0.611],
        [0.1288,0.0117,0.9824, 0.381,0.461,0.795, 0.090,0.520,0.910, 0.090,0.500,0.910, 0.261,0.521,0.790, 0.564,0.580,0.602],
        [0.0869,0.0117,0.9839, 0.322,0.473,0.848, 0.152,0.498,0.848, 0.152,0.518,0.848, 0.353,0.562,0.750, 0.477,0.521,0.619],
        [0.0856,0.0205,0.9707, 0.464,0.475,0.832, 0.016,0.549,0.984, 0.016,0.543,0.984, 0.330,0.598,0.805, 0.642,0.646,0.678],
        [0.1172,0.0102,0.9824, 0.369,0.473,0.708, 0.229,0.502,0.773, 0.229,0.502,0.773, 0.363,0.525,0.673, 0.482,0.512,0.576],
        [0.1214,0.0425,0.9502, 0.324,0.561,0.699, 0.016,0.529,0.984, 0.016,0.494,0.984, 0.180,0.488,0.696, 0.503,0.518,0.559],
        [0.1019,0.0600,0.9327, 0.204,0.471,0.723, 0.047,0.465,0.984, 0.016,0.547,0.984, 0.016,0.545,0.793, 0.593,0.621,0.675],
        [0.0919,0.0102,0.9810, 0.329,0.482,0.598, 0.119,0.523,0.883, 0.119,0.539,0.883, 0.292,0.518,0.690, 0.492,0.498,0.526],
        [0.1219,0.0102,0.9824, 0.273,0.482,0.641, 0.084,0.557,0.916, 0.084,0.535,0.916, 0.084,0.543,0.786, 0.528,0.551,0.588],
        [0.0790,0.0542,0.9385, 0.351,0.529,0.672, 0.016,0.490,0.912, 0.016,0.496,0.984, 0.319,0.535,0.984, 0.459,0.518,0.565],
        [0.0765,0.0102,0.9810, 0.045,0.428,0.955, 0.045,0.482,0.955, 0.045,0.465,0.905, 0.234,0.480,0.795, 0.410,0.531,0.592],
        [0.0916,0.0088,0.9809, 0.228,0.398,0.597, 0.124,0.471,0.891, 0.109,0.418,0.891, 0.109,0.461,0.669, 0.510,0.568,0.594],
        [0.1037,0.0088,0.9809, 0.264,0.492,0.613, 0.260,0.492,0.740, 0.260,0.510,0.740, 0.398,0.490,0.589, 0.458,0.486,0.504],
        [0.1122,0.0088,0.9809, 0.377,0.525,0.840, 0.141,0.549,0.840, 0.141,0.553,0.859, 0.357,0.562,0.859, 0.456,0.477,0.479],
        [0.0938,0.0088,0.9809, 0.394,0.445,0.648, 0.227,0.490,0.773, 0.227,0.453,0.773, 0.227,0.502,0.657, 0.599,0.625,0.642],
        [0.1225,0.0088,0.9809, 0.278,0.514,0.791, 0.174,0.502,0.826, 0.174,0.525,0.826, 0.402,0.531,0.678, 0.535,0.588,0.599],
        [0.1026,0.0088,0.9809, 0.459,0.461,0.855, 0.145,0.480,0.855, 0.145,0.516,0.842, 0.185,0.602,0.720, 0.615,0.623,0.637],
        [0.0817,0.0088,0.9824, 0.445,0.488,0.641, 0.219,0.418,0.781, 0.219,0.508,0.781, 0.318,0.518,0.657, 0.530,0.566,0.599],
        [0.0856,0.0088,0.9809, 0.237,0.492,0.522, 0.197,0.506,0.805, 0.197,0.477,0.805, 0.336,0.459,0.732, 0.477,0.494,0.510],
        [0.1150,0.0088,0.9795, 0.273,0.514,0.557, 0.273,0.510,0.729, 0.273,0.486,0.729, 0.372,0.475,0.698, 0.504,0.535,0.540],
        [0.1257,0.0088,0.9795, 0.427,0.539,0.781, 0.215,0.553,0.781, 0.215,0.547,0.785, 0.387,0.551,0.785, 0.491,0.508,0.510],
        [0.0886,0.0088,0.9795, 0.143,0.500,0.604, 0.143,0.465,0.857, 0.143,0.496,0.857, 0.320,0.500,0.752, 0.420,0.463,0.512],
        [0.0899,0.0088,0.9795, 0.184,0.455,0.665, 0.184,0.486,0.816, 0.189,0.502,0.816, 0.340,0.502,0.630, 0.486,0.494,0.537],
        [0.0914,0.0088,0.9795, 0.419,0.461,0.666, 0.252,0.467,0.748, 0.252,0.518,0.748, 0.272,0.549,0.631, 0.518,0.533,0.546],
        [0.0897,0.0088,0.9795, 0.392,0.455,0.710, 0.193,0.457,0.807, 0.193,0.539,0.807, 0.254,0.506,0.687, 0.509,0.539,0.561],
        [0.0939,0.0088,0.9795, 0.221,0.537,0.720, 0.146,0.523,0.802, 0.146,0.562,0.854, 0.316,0.516,0.854, 0.355,0.375,0.377],
        [0.0958,0.0088,0.9795, 0.205,0.479,0.553, 0.205,0.465,0.795, 0.205,0.496,0.795, 0.323,0.477,0.682, 0.416,0.449,0.487],
        [0.0854,0.0073,0.9780, 0.370,0.455,0.664, 0.156,0.506,0.844, 0.156,0.525,0.844, 0.304,0.549,0.779, 0.494,0.541,0.570],
        [0.0939,0.0073,0.9780, 0.450,0.520,0.672, 0.186,0.490,0.814, 0.186,0.482,0.814, 0.333,0.500,0.714, 0.522,0.553,0.596],
        [0.0794,0.0073,0.9780, 0.290,0.439,0.658, 0.230,0.492,0.770, 0.230,0.492,0.770, 0.384,0.504,0.614, 0.509,0.518,0.554],
        [0.1081,0.0073,0.9780, 0.158,0.512,0.582, 0.158,0.518,0.842, 0.163,0.494,0.842, 0.325,0.479,0.827, 0.510,0.551,0.553],
        [0.0843,0.0073,0.9780, 0.166,0.438,0.766, 0.166,0.502,0.834, 0.166,0.496,0.834, 0.367,0.547,0.696, 0.577,0.586,0.617],
        [0.0931,0.0073,0.9780, 0.260,0.471,0.676, 0.209,0.494,0.791, 0.209,0.533,0.791, 0.406,0.531,0.710, 0.481,0.512,0.519],
        [0.1036,0.0073,0.9780, 0.463,0.557,0.647, 0.223,0.496,0.777, 0.223,0.479,0.777, 0.346,0.488,0.674, 0.518,0.551,0.586],
        [0.1290,0.0073,0.9795, 0.425,0.473,0.704, 0.094,0.500,0.906, 0.094,0.514,0.906, 0.247,0.533,0.730, 0.531,0.578,0.625]
    ]
    static func scanned(_ cell: Int) -> Float {scans[cell][0]}
    /// For the shader, six to a cell: tip, stalk and the widest left and right, then the crosspieces.
    static let table: [SIMD4<Float>] = scans.flatMap { s -> [SIMD4<Float>] in
        let rows = (0..<steps).map {SIMD4(s[3+3*$0],s[4+3*$0],s[5+3*$0],s[1]+(s[2]-s[1])*Float($0)/Float(steps-1))}
        return [SIMD4(s[1],s[2],rows.map(\.x).min()!,rows.map(\.z).max()!)]+rows
    }
    static func atlas(_ cell: Int, _ u: Float, _ v: Float) -> SIMD2<Float> {
        SIMD2((Float(cell%8)+u)/8,(Float(cell/8)+v)/6)
    }
    /// A corner in the frame of the blade, in metres. X is across, y along and z out of its
    /// upper side. W is how far along it lies. The end of the stalk stays at nothing. Leaves.h
    /// repeats these sums. Change both together.
    static func corner(_ leaf: LeafRecord, _ i: Int) -> (at: SIMD4<Float>, uv: SIMD2<Float>, lever: Float) {
        let head = table[leaf.cell*6], row = table[leaf.cell*6+1+i/3], foot = table[leaf.cell*6+steps]
        let u = row[i%3], size = leaf.length/(head.y-head.x)
        let t = (head.y-row.w)/(head.y-head.x)
        let lever = (u-row.y)*0.75*size, wide = abs(lever)
        var x = (u-foot.y)*0.75*size
        var z = wide*leaf.fold + leaf.curl*wide*wide/leaf.length*1.8 - leaf.droop*leaf.length*t*t
        z += leaf.ripple*wide*0.7*sin(t*9+leaf.own*25+(lever<0 ? 2.1 : 0))
        let a = leaf.twist*t, s = sin(a), c = cos(a)
        (x,z) = (x*c-z*s,x*s+z*c)
        return (SIMD4(x,t*leaf.length,z,t),atlas(leaf.cell,u,row.w),lever)
    }
}

/// How a leaf turns about its stalk in the wind. Leaves.h repeats these sums. Change both together.
extension OakBreeze {
    /// What makes one blade differ from the next, out of numbers it has.
    private static func own(_ leaf: LeafRecord,_ x: Float,_ y: Float) -> Float {
        let v = leaf.own*x+leaf.chance*y
        return v-floor(v)
    }
    private static func stiffness(_ leaf: LeafRecord) -> Float {0.7+0.7*own(leaf,7.31,3.7)}
    /// The movement of the tip and the turn about the midrib, in radians. Each leaf has its own
    /// stiffness, pace and delay, and a dry one rattles late. A shoot only goes with its twig.
    static func swing(_ leaf: LeafRecord, weight: Weight, phase: Float) -> (tip: V, twist: Float) {
        guard weight.x>0 && leaf.cell<LeafRecord.shoot else {return (.zero,0)}
        let time = phase/OakSun.wind
        let stiff = stiffness(leaf)
        let t = time*(0.78+0.5*own(leaf,13.73,5.3))
        let shift = 2*Float.pi*own(leaf,3.17,11.9)
        let lag = 0.45*weight.x+0.35*own(leaf,5.9,8.7)+(leaf.cell>=LeafRecord.green ? 0.5 : 0)
        let g = gust(time:time-lag,at:place(weight))
        let force = (0.2+0.8*g)*(0.45+0.55*min(1,4*weight.x))/stiff
        let swing = sin(2.17*t+shift)+0.45*sin(3.53*t+2*shift)
        let flutter = sin(8.9*t+3*shift)*g
        let n = leaf.pose.act(V(0,0,1))
        var move = n*(force*(0.008*swing+0.0035*flutter))
        move += V(-n.z,0,n.x)*(force*0.005*sin(1.31*t+1.7*shift))
        move += bearing*(0.006*g/stiff)
        return (move,force*(0.18*sin(2.83*t+1.7*shift)+0.05*flutter))
    }
    /// The movement of one corner about the stalk, where it is nothing.
    static func tip(_ leaf: LeafRecord, along: Float, lever: Float, weight: Weight, phase: Float) -> V {
        let (move,twist) = swing(leaf,weight:weight,phase:phase)
        return move*along + leaf.pose.act(V(0,0,1))*(lever*twist*min(1,4*along))
    }
    /// The furthest `tip` can ever carry this corner, on each axis.
    static func flutterReach(_ leaf: LeafRecord, along: Float, lever: Float, weight: Weight) -> V {
        guard weight.x>0 && leaf.cell<LeafRecord.shoot else {return .zero}
        let stiff = stiffness(leaf)
        let force = (0.45+0.55*min(1,4*weight.x))/stiff
        let n = leaf.pose.act(V(0,0,1))
        var move = abs(n)*(force*(0.008*1.45+0.0035))
        move += abs(V(n.z,0,n.x))*(force*0.005)
        move += bearing*(0.006/stiff)
        return move*abs(along) + abs(n)*(abs(lever)*force*0.23*min(1,4*abs(along)))
    }
}

/// The leaves on the twigs.
extension Grove {
    /// No blade comes nearer to the axis of the trunk than this, in any wind.
    static let clear: Float = 0.535

    /// The nearest that any corner of a leaf can ever come to the axis.
    private static func nearest(_ leaf: LeafRecord, _ weight: OakBreeze.Weight) -> Float {
        var least = Float.infinity
        let out = simd_normalize(SIMD2(leaf.anchor.x,leaf.anchor.z)), twig = OakBreeze.reach(weight)
        for i in 0..<LeafShape.corners {
            let (at,_,lever) = LeafShape.corner(leaf,i)
            let p = leaf.anchor+leaf.pose.act(V(at.x,at.y,at.z))
            let reach = twig+OakBreeze.flutterReach(leaf,along:at.w,lever:lever,weight:weight)
            least = min(least,simd_dot(SIMD2(p.x,p.z),out)-simd_dot(SIMD2(reach.x,reach.z),abs(out)))
        }
        return least
    }

    private mutating func add(_ leaf: LeafRecord, _ weight: OakBreeze.Weight) {
        leaves.indices.append(UInt32(leaves.vertices.count))
        leaves.vertices.append(leaf.vertex)
        leafWind.append(weight)
        #if CHECK_COLLARS
        leafAnchors.append(leaf.anchor)
        leafCells.append(leaf.cell)
        #endif
    }

    /// Short shoots along a piece of twig, each with a rosette of leaves at its end, as an oak
    /// grows them. `count` tells how thick they stand.
    mutating func cluster(_ start:V,_ end:V,_ axis:V,_ side:V,_ count:Int,_ family:Float) {
        // The wood draws from the same numbers. Take as many as ever, so that every branch stays
        // where it was, and grow the leaves from numbers of their own.
        var own = CanopySeed(seed:(random.seed ^ 0x51f0a7c3) &* 2654435769)
        for _ in 0..<(1+10*count) {_ = random.next()}
        _ = own.next()
        let early = OakBreeze.stalk(start), late = OakBreeze.stalk(end)
        let twig = simd_normalize(end-start)
        let around = own.next()*turn
        let shoots = max(1,Int(Float(count)*0.33+own.next()))
        for i in 0..<shoots {
            let t = (Float(i)+own.next())/Float(shoots)
            let root = start+(end-start)*t, weight = early+(late-early)*t
            let out = V(root.x,0,root.z)/max(0.01,hypotf(root.x,root.z))
            let a = around+Float(i)*2.39996
            let e = simd_normalize(simd_cross(twig,abs(twig.y)<0.9 ? up : V(1,0,0))), f = simd_cross(e,twig)
            let aim = simd_normalize(twig*(0.35+0.6*own.next())+(e*cos(a)+f*sin(a))*0.8+up*0.22+out*0.25)
            // Close to the way there are fewer, so that no branch ahead is hidden.
            let radius = hypotf(root.x,root.z)
            if radius<1 && own.next()>0.55 {continue}
            // Long shoots spread the crown into sprays. Short spurs stay by the twig.
            let r = own.next(), long = radius<1.1 ? 0.03+0.05*r : 0.03+0.24*r*sqrt(r)
            let tip = root+aim*long
            var stem = LeafRecord()
            stem.anchor = root
            stem.cell = LeafRecord.shoot
            stem.length = long
            stem.pose = simd_quatf(from:up,to:aim)
            stem.own = own.next()
            stem.ripple = min(1,0.42+0.2*own.next()+1.6*long)
            guard hypotf(tip.x,tip.z)-0.17*weight.x>Self.clear+0.02 else {continue}
            add(stem,weight)
            let b = simd_normalize(simd_cross(aim,abs(aim.y)<0.9 ? up : V(1,0,0))), c = simd_cross(b,aim)
            // A late flush is soft and pale. The rest have hardened through the summer.
            let late = own.next()<0.10
            let age = late ? 0.05+0.2*own.next() : 0.38+0.4*family+0.22*own.next()
            let size = (late ? 0.072 : 0.082)+0.034*own.next()
            let begin = own.next()*turn, rosette = 4+Int(own.next()*4), total = rosette+Int(long/0.038)
            for k in 0..<total {
                // Those beyond the rosette stand one by one along the shoot, larger towards the tip.
                let single = k>=rosette, below = single ? (Float(k-rosette)+0.4+0.5*own.next())/Float(total-rosette) : 1
                let share = single ? 0.35-0.2*below : Float(k)/Float(rosette)
                let round = begin+Float(k)*2.39996+0.35*(own.next()-0.5)
                // The outer ones came first. They are large and lie flat. The inner ones stand up.
                let open = (single ? 1.05 : 1.62-0.95*share)+0.4*(own.next()-0.5)
                let along = simd_normalize(aim*cos(open)+(b*cos(round)+c*sin(round))*sin(open)-up*0.14)
                // Blades turn their faces to the light.
                let light = up*0.75+OakSun.direction*0.35+aim*0.45+V(own.next()-0.5,own.next()-0.5,own.next()-0.5)*0.9
                var normal = light-along*simd_dot(light,along)
                if simd_length(normal)<0.15 {normal = simd_cross(along,b)}
                normal = simd_normalize(normal)
                let dry = own.next()<(family>0.91 ? 0.045 : 0.006)
                var leaf = LeafRecord()
                leaf.cell = Int(own.next()*24)+(dry ? LeafRecord.green : 0)
                leaf.length = min(0.15,size*(1.12-0.42*share)*(0.8+0.4*own.next())*LeafShape.scanned(leaf.cell)/0.108)
                leaf.anchor = single ? root+aim*(long*(0.12+0.8*below)) : tip-aim*(0.006*(1-share))
                leaf.pose = simd_quatf(simd_float3x3(columns:(simd_cross(along,normal),along,normal)))
                leaf.fold = (dry ? 0.25 : 0.10)+0.34*own.next()*own.next()+0.05*(1-age)
                leaf.curl = (dry ? 0.8 : 0.55)*(own.next()*1.7-1.05)
                leaf.droop = -0.08+(dry ? 0.4 : 0.30)*own.next()
                leaf.twist = (own.next()-0.5)*(dry ? 1.4 : 0.8)
                leaf.ripple = (dry ? 0.4 : 0.14)+0.24*own.next()
                (leaf.age,leaf.own,leaf.chance) = (age+0.12*(own.next()-0.5),own.next(),own.next())
                if radius<1.6 {
                    leaf.length = min(leaf.length,radius<1 ? 0.088 : 0.115)
                    // What the record can hold is what the shader draws, so measure that.
                    if Self.nearest(LeafRecord(leaf.vertex),weight)<Self.clear {leaf.length *= 0.7}
                    if Self.nearest(LeafRecord(leaf.vertex),weight)<Self.clear {continue}
                }
                add(leaf,weight)
            }
        }
    }
}
