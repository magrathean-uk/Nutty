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
    /// Added to the cell once for each slot. What has none stays as far as one sees, and the others go one
    /// slot after the other. See LeafMesh.
    static let slot = 64, slots = 8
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
    /// How wavy the rim is, and a second number of its own. A shoot keeps its half width at the
    /// foot in `ripple` and at the end in `fold`, its bend in `droop`, and `chance` is 1 where it ends in buds.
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
    /// Where the blade itself begins and ends on 18 lines from tip to stalk, two hex digits each, in
    /// shares of the cell's width. The shadow is cut to it, so it needs no picture. Same tool.
    static let slices = 18
    private static let edges = [
        "79793c85256f24bb23c329c70fc70fc519ec27f13ae74ad74d8e4f7e5198528b56846868",
        "76766ca95aa94bc349c54dbc3eac3dbe45bf4bbb56b265aa65ad6cac76a779ab89a29797",
        "6a6a6ad055da4cd40aed08f916f425ef11e807d50ce720e843d35cc05ecb77c28eb9afaf",
        "6b6b38b23dbb36ca28d826d22ace5ad25cc743b839bc40c34eba52a656a15c9e61927c7c",
        "818153ad4dbc21db28f032f710f207e80cd51ddb4cce5fba4caf47bc59ab6ca480928989",
        "79793a9b1fb114d117f121f809fa05e80be938f634e536d127ad32a9449c5073647e6969",
        "7f7f5ca4448a3fce39d337d417d014d31ee632eb42e94fdf589a618d68ad6fa575a38a8a",
        "7d7d4b974d9f2ec635cc3fc62dbb2cd535d53dc84fba5aae54af56aa609f5f9d718e7b7b",
        "707036d435d92cec12f20ee20de446e447d12cbd1fc528cd3ac543b24db05db16ba99393",
        "7e7e48982f7d2acb24d324d606d107cc13ee25f936f747e9519758885ca8609d65987a7a",
        "7e7e7ac058c952c720dd23e72ce132e43bdb19ca1ed72acc49bd5ab058b972b085a9a0a0",
        "8b8b67ad5eb538cd39db40de27d820cf24bf30c854c067af59a758b367a877a58a9a9595",
        "78783986206e1fc321ca27cf0ad005e70bf91bf434e542d3448a467949974d8a52846666",
        "747460bb3dc82dde24f623fa08f406da0fd938e635e73dd836b747b762b0709387a19393",
        "767665b343bd32d02de42fe61ce118d91dd33fdd3ed745c83daa4bac5fa86e8c869d9494",
        "797955a344aa38ce3bd743d12cc02fd43dd645d252c560b95ebb64b76dac6cab7a9b8585",
        "79796bc243cb2fe92df630f70df205de0ec525d543cc64c057ba5ac970bb80b998aba5a5",
        "79795e9a5f9f49be4dbf52ba46b03ec345c04eb459a961a45fa862a36d9e6e9c79918282",
        "8f8f53b032bf25ca24f427f909fa06e30cdf33e733db2fcb28ab38ab4ea4618279938484",
        "787875c54fd14cd011ec10f917f221f02de007cc07de13d539c251b250be6eb380aa9e9e",
        "7b7b569d53aa33c238d740de25db20d025bf30c453bb62ab53a24fab5d9d6b9779897f7f",
        "7b7b6db04fbe4ebe1bd716e71fe32fdd2bcf19bf17d127d441bd5aac59b36ba7789c8c8c",
        "878751a2378632d52cdb2ade09d806e010f326fa38f748eb539b5b8e63af68a66ea28484",
        "6d6d2dca2dd11bdf0cf20ee917db4ee94fe230cf26cb31d441cc45b54cae56ac61a08787",
        "6666478346b945c223bf21bb26b42ce052de37d01dbc21b533af51a5448f5b988c8f9191",
        "7e7e5b96459b47b14eb047ac44b94ab755af5eab54aa5f9d6d8e6d91708d7189777f7c7c",
        "86866ba666a93bc93cd441d24bcc30bb25be2dd741d94bd364b560ba7ab974a07c7f7a7a",
        "7272669060b25ab33ead3ba841a148c253c34ebe3db244ac4da766a25e956f9d97999f9f",
        "838362b33db53acd3fcb32c12fcd3ad048c654bc47c45ab4719c72a377a17c9e89909696",
        "7676759660b74bd747d64ccd27c527ce31d245c539b82cb33fb159af67ae71aa88a39f9f",
        "7d7d70a46da654bb50bb51b653b139c43cc243b84eab5ca2559856a4679f749c7e999090",
        "7e7e6f8b539c37b136af38c83eca43c633b539a946c052c054b15d9d63a46b98778c7e7e",
        "8383798e619949a847a64cb752b755b547ad4ba553b560af62a568986c9e73977f908888",
        "898975a370a54cbd4ec553c35abe42b238b33fc650c658c06aaa67ae7daf7a9e81838181",
        "80804d9247b731bf26c32ac13ad53fd827d52cd33bc949b464bf57ba5ea46499688f7676",
        "7474469743ba34bc32b83dce46cc31c338b745af44b550a76594679869926e907a897e7e",
        "76766b825e9b4fb550b747b143ad42b448bb53b351a9459f4d9d609a649868937a8c8888",
        "7474678356a242c343c64cbe33b735bd3ecb49c553bb3cae46aa60a561a2659b79908989",
        "8989568e56982fb939c943cb4eca2dc127c231d844d24cc752af54ac6aa9619066686060",
        "7a7a61884da73aaf36b23fb04ac54ec935c83bc245b654a566ad58a95c98638d67867373",
        "747463a54aab42c83bcc3ec730bc2abf30d539d345c856b953a753b366aa6fa3759a8a8a",
        "848476a05dba49bd3ebc3cb942cc46cb30c335bb43b24ea665b55eb269a3749f7d9d8d8d",
        "7070549851b341b543b049c043c23cb943ac54a44cab57a16b926b95709175917f8c8484",
        "8282779752a72bbe2abb36d140d040d42bcb33bf42d356cd5abe5fab64b26fa680998c8c",
        "707055aa4dc936c72cc034d032d02cc638b745b340c44eb2729f70a477a17da28c9b9595",
        "787859a13fa63ebf44c03ab839c146c753bf5db751c160b2779b759f769a75947c838282",
        "8e8e789c62b34fb249b34bb04ec350c33abc40b24aa8579e66aa5fa8689d74997d988c8c",
        "797965b263b742d63bd83bd23eca19e320e12ad33ac14bb443a645b65dad6fa87aa39393",
    ]
    /// For the shader, nine to a cell: left and right, left and right.
    static let outlines: [SIMD4<Float>] = edges.flatMap { line -> [SIMD4<Float>] in
        let digits = Array(line.utf8).map {Float($0<58 ? $0-48 : $0-87)}
        let x = stride(from:0,to:digits.count,by:2).map {(digits[$0]*16+digits[$0+1])/255}
        return stride(from:0,to:x.count,by:4).map {SIMD4(x[$0],x[$0+1],x[$0+2],x[$0+3])}
    }
    static func scanned(_ cell: Int) -> Float {scans[cell][0]}
    /// For the shader, six to a cell: tip, stalk and the widest left and right, then the crosspieces.
    static let table: [SIMD4<Float>] = scans.flatMap { s -> [SIMD4<Float>] in
        let rows = (0..<steps).map {SIMD4(s[3+3*$0],s[4+3*$0],s[5+3*$0],s[1]+(s[2]-s[1])*Float($0)/Float(steps-1))}
        return [SIMD4(s[1],s[2],rows.map(\.x).min()!,rows.map(\.z).max()!)]+rows
    }
    /// How far the end of a shoot leaves its line, in shares of its length.
    static let bow: Float = 0.3
    /// The line of a shoot. It bends out of its upper side. Leaves.h repeats it.
    static func stem(_ shoot: LeafRecord, _ t: Float) -> SIMD3<Float> {
        shoot.anchor+shoot.pose.act(SIMD3(0,t*shoot.length,bow*shoot.droop*t*t*shoot.length))
    }
    static func heading(_ shoot: LeafRecord, _ t: Float) -> SIMD3<Float> {
        simd_normalize(shoot.pose.act(SIMD3(0,1,2*bow*shoot.droop*t)))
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

    /// The highest that new growth may reach beside a broken top, where the squirrel leaps off.
    /// Oak.swift bends the boughs down below the same line.
    private func roof(_ p: V) -> Float {
        guard bark.course.top == .broken else {return .infinity}
        let out = hypotf(p.x,p.z), far = max(0,out-3.4)
        return out<6.5 ? bark.course.length-0.25-0.12*out-0.9*far*far : .infinity
    }

    /// What the shoots of one spray have in common.
    private struct Spray {
        let weight: OakBreeze.Weight
        /// Out of the upper side of the layer that the spray spreads in.
        let level: V
        let age, size, dry: Float
        var hand: Float
    }

    /// Sprays along a piece of twig, as an oak grows them: flat and loose, tilted to the light, the
    /// shoots to the left and right in turn. `count` tells how thick they stand.
    mutating func cluster(_ start:V,_ end:V,_ axis:V,_ side:V,_ count:Int,_ family:Float) {
        // The wood draws from the same numbers. Take as many as ever, so that every branch stays
        // where it was, and grow the leaves from numbers of their own.
        var own = CanopySeed(seed:(random.seed ^ 0x51f0a7c3) &* 2654435769)
        for _ in 0..<(1+10*count) {_ = random.next()}
        _ = own.next()
        let early = OakBreeze.stalk(start), late = OakBreeze.stalk(end)
        let twig = simd_normalize(end-start)
        // A short piece of twig carries fewer, or its sprays would close into a ball.
        let room = min(1.35,max(0.35,simd_distance(start,end)/0.16))
        // The trees one leaps to are seen whole against the sky, so the middle of their crown is fuller.
        let inside = 1-min(1,max(0,(hypotf(start.x,start.z)-1.2)/2.6))
        let thick: Float = bark.course.top == .broken ? 0.26+0.12*inside : 0.205
        let shoots = max(1,Int(Float(count)*thick*room+own.next()))
        let first: Float = own.next()<0.5 ? -1 : 1
        for i in 0..<shoots {
            let t = (Float(i)+own.next())/Float(shoots)
            let root = start+(end-start)*t, radius = hypotf(root.x,root.z)
            let out = V(root.x,0,root.z)/max(0.01,radius)
            // Close to the way there are fewer, so that no branch ahead is hidden.
            if radius<1 && own.next()>0.55 {continue}
            // Each spray is a layer of its own, a little askew.
            let askew = V(own.next()-0.5,own.next()*0.3,own.next()-0.5)
            let level = simd_normalize(up+OakSun.direction*0.3+askew*0.75)
            var across = simd_cross(level,twig)
            if simd_length(across)<0.35 {
                // An upright twig sends them out all round.
                let a = own.next()*turn
                across = V(cos(a),0,sin(a))
            }
            let hand = i%2==0 ? first : -first
            let ahead = 0.35+0.9*own.next(), aside = hand*(0.45+0.6*own.next()), rise = 0.34*own.next()-0.08
            var aim: V = twig*ahead+simd_normalize(across)*aside
            aim = simd_normalize(aim+up*rise+out*0.32)
            if radius<1.4 {aim = simd_normalize(aim+out*max(0,0.45-simd_dot(aim,out)))}
            // From single tufts to full sprays that lie over their neighbours.
            let r = own.next()
            let long = min(0.05+(bark.course.top == .broken ? 0.80 : 0.62)*r*(0.35+0.65*r),max(0.045,(radius-0.72)*0.42))
            // A late flush is soft and pale. The rest have hardened through the summer.
            let flush = own.next()<0.07
            let age = flush ? 0.08+0.2*own.next() : 0.42+0.3*family+0.2*own.next()
            var spray = Spray(weight:early+(late-early)*t,level:level,age:age,
                              size:(flush ? 0.074 : 0.086)+0.034*own.next(),dry:family>0.91 ? 0.045 : 0.006,hand:hand)
            grow(root,aim,long,1,&spray,&own)
        }
    }

    /// One shoot in pieces, each with its leaves behind it in the list. It forks where one piece
    /// ends and the next begins, twice at most.
    private mutating func grow(_ root: V,_ aim: V,_ long: Float,_ order: Int,_ spray: inout Spray,_ own: inout CanopySeed) {
        let pieces = long>0.26 ? 3 : long>0.12 ? 2 : 1
        let step = long/Float(pieces)
        let stout = min(1,0.36+1.0*long)
        var p = root, way = aim
        for s in 0..<pieces {
            let last = s==pieces-1, share = Float(s)/Float(pieces)
            var stem = LeafRecord()
            stem.anchor = p
            stem.cell = LeafRecord.shoot
            stem.length = step*(0.85+0.3*own.next())
            // It hangs under its leaves, more towards the end, and sways to one side.
            let flank = simd_normalize(simd_cross(spray.level,way))
            let sway = (own.next()-0.5)*1.5
            let pull: V = flank*sway-up*(0.5+0.5*share)
            var bend = pull-way*simd_dot(pull,way)
            if simd_length(bend)<0.05 {bend = flank}
            bend = simd_normalize(bend)
            stem.pose = simd_quatf(simd_float3x3(columns:(simd_cross(way,bend),way,bend)))
            stem.droop = 0.25+0.75*own.next()
            stem.own = own.next()
            stem.ripple = stout*(1-0.62*share)
            stem.fold = stout*(1-0.62*(share+1/Float(pieces)))
            stem.chance = last ? 1 : 0
            // Go on from what the record can hold, as that is what is drawn.
            stem = LeafRecord(stem.vertex)
            let tip = LeafShape.stem(stem,1)
            guard hypotf(tip.x,tip.z)-0.17*spray.weight.x>Self.clear+0.02, tip.y<max(roof(tip),root.y+0.03) else {return}
            add(stem,spray.weight)
            // The foot of a long shoot is bare.
            let bare: Float = s==0 && pieces>1 ? 0.55 : 0.12
            let single = Int(stem.length*(1-bare)/(0.034+0.016*own.next())+own.next()*0.8)
            for k in 0..<single {
                let t = bare+(1-bare)*(Float(k)+0.2+0.6*own.next())/Float(single)
                spray.hand = -spray.hand
                leaf(on:stem,at:min(0.97,t),open:0.75+0.6*own.next(),hand:spray.hand,share:0.25+0.3*own.next(),spray,&own)
            }
            way = LeafShape.heading(stem,1)
            if last {
                // The tuft at the end: a fan that lies in the layer, the large ones to the sides.
                let fan = 2+Int(own.next()*4)
                for k in 0..<fan {
                    let x = (Float(k)+0.2+0.6*own.next())/Float(fan)*2-1
                    leaf(on:stem,at:1-0.035*abs(x),open:abs(x)*1.45,hand:x<0 ? -1 : 1,share:0.75*(1-abs(x)),spray,&own)
                }
                return
            }
            p = tip
            let side = simd_normalize(simd_cross(spray.level,way))
            let hand: Float = (s%2==0) == (spray.hand>0) ? 1 : -1
            if order<3 && own.next()<(order==1 ? 0.85 : 0.5) {
                let rest = long*(1-share-1/Float(pieces))
                let spread = hand*(0.55+0.45*own.next()), tilt = 0.24*(own.next()-0.5)
                let branch: V = simd_normalize(way*0.75+side*spread+spray.level*tilt)
                grow(p,branch,max(0.05,rest*(0.6+0.5*own.next())),order+1,&spray,&own)
            }
            // The main shoot gives way to the other side.
            let tilt = 0.16*(own.next()-0.5)
            way = simd_normalize(way-side*(hand*0.22)+spray.level*tilt)
        }
    }

    /// One leaf on a shoot, `open` radians away from its line to one side.
    private mutating func leaf(on stem: LeafRecord,at t: Float,open: Float,hand: Float,share: Float,_ spray: Spray,_ own: inout CanopySeed) {
        let anchor = LeafShape.stem(stem,t), way = LeafShape.heading(stem,t)
        let side = simd_normalize(simd_cross(spray.level,way))
        let tilt = 1.0*(own.next()-0.5), hang = own.next()
        let flat: V = way*cos(open)+side*(hand*sin(open))
        let along = simd_normalize(flat+spray.level*tilt-up*(0.05+0.65*hang*hang))
        // Blades turn their faces to the light, some more than others.
        let askew = V(own.next()-0.5,own.next()-0.5,own.next()-0.5)
        let light: V = spray.level+OakSun.direction*0.2+askew*1.9
        var normal = light-along*simd_dot(light,along)
        if simd_length(normal)<0.15 {normal = simd_cross(along,side)}
        normal = simd_normalize(normal)
        let dry = own.next()<spray.dry
        var leaf = LeafRecord()
        leaf.cell = Int(own.next()*24)+(dry ? LeafRecord.green : 0)
        leaf.length = min(0.15,spray.size*(1.14-0.45*share)*(0.56+0.66*own.next())*LeafShape.scanned(leaf.cell)/0.108)
        leaf.anchor = anchor
        leaf.pose = simd_quatf(simd_float3x3(columns:(simd_cross(along,normal),along,normal)))
        leaf.fold = (dry ? 0.25 : 0.10)+0.34*own.next()*own.next()+0.05*(1-spray.age)
        leaf.curl = (dry ? 0.8 : 0.55)*(own.next()*1.7-1.05)
        leaf.droop = -0.08+(dry ? 0.4 : 0.30)*own.next()
        leaf.twist = (own.next()-0.5)*(dry ? 1.4 : 0.8)
        leaf.ripple = (dry ? 0.4 : 0.14)+0.24*own.next()
        (leaf.age,leaf.own,leaf.chance) = (spray.age+0.16*(own.next()-0.5),own.next(),own.next())
        let radius = hypotf(anchor.x,anchor.z)
        if radius<1.7 {
            if radius<1.25 {leaf.length = min(leaf.length,radius<1 ? 0.088 : 0.115)}
            // What the record can hold is what the shader draws, so measure that.
            if Self.nearest(LeafRecord(leaf.vertex),spray.weight)<Self.clear {leaf.length *= 0.7}
            if Self.nearest(LeafRecord(leaf.vertex),spray.weight)<Self.clear {return}
        }
        add(leaf,spray.weight)
    }
}
