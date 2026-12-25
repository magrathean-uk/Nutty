import Foundation
import simd

private typealias V = SIMD3<Float>
private let up = V(0, 1, 0)
private let turn = Float.pi * 2

/// What makes a tree a silver birch. The rules of the climb do not know it.
enum BirchTree {
    /// Travels in `Placement.part.z`. Birch.h has the same number.
    /// How much slimmer than the rules the trunk is drawn between its limbs, in metres. Near a limb it swells to the
    /// full girth, where the shape that was tested stays.
    static let slimmer: Float = 0.030

    static func habit(_ seed: UInt32) -> Habit {
        var random = CanopySeed(seed:(seed ^ 0x3c6ef372) &* 0x9e3779b1)
        _ = random.next()
        var h = Habit(0)
        h.mark = .plain
        h.grain = 0.05*(random.next()-0.5)
        // No moss at all, as none grows on paper that peels. The last one picks the piece of the marks.
        (h.moss,h.crust) = (-3,random.next())
        (h.girth,h.twigs,h.stubs) = (0.62,0,0)
        return h
    }

    /// How rugged and black the bark is there, 0 to 1. It breaks open at the foot and is paper higher up.
    static func black(_ course: Course, _ theta: Float, _ height: Float) -> Float {
        let above = height+course.ground, own = Float(course.seed%89)
        let reach = 2.3+0.7*sin(theta+own)+0.35*sin(3*theta+own*2)
        return 1-smooth(0.15,reach,above)
    }
    /// The dark brow over a limb, whose ends hang down on both sides of it. Above 0 the bark is black, and a step of 1
    /// is 8 cm, as in the marks.
    static func brow(_ near: [Limb], _ theta: Float, _ height: Float) -> Float {
        var most: Float = -1
        for limb in near {
            let x = (theta-limb.angle).remainder(dividingBy:turn)*Course.radius, y = height-limb.height
            let a = limb.halfWidth*Course.radius, r = limb.radius, own = limb.angle*5+limb.height
            let reach = a*(1.9+0.4*sin(own)), across = abs(x)/reach
            let line = (r+0.055)*(1-1.55*powf(across,1.7))+0.020*sin(x*21+own)
            let thick = (0.036+0.012*sin(own*1.7))*(1-min(1,across*across))+0.004
            most = max(most,(across > 1.12 ? -0.08 : thick-abs(y-line))/0.08)
            // The skin that wraps the root itself is black all round.
            let gap = (hypotf(x/a,y/r)-1)*min(a,r)
            let over = 0.25+0.75*smooth(-0.5,0.6,y/r)
            most = max(most,((0.022+0.012*sin(3*atan2f(y,x)+own))*over-gap)/0.08)
        }
        return max(-1,min(1,most))
    }
    static func smooth(_ a: Float, _ b: Float, _ x: Float) -> Float {
        let t = min(1,max(0,(x-a)/(b-a)))
        return t*t*(3-2*t)
    }
    /// The outline of the trunk away from its limbs: rounder than an oak, with long soft swellings.
    static func figured(_ course: Course, _ theta: Float, _ height: Float) -> Float {
        let own = Float(course.seed%97), foot = 1-smooth(0.2,3,height+course.ground)
        return -slimmer*(1-0.7*foot)
            + 0.012*cos(2*(theta-own-0.35*height))
            + 0.011*sin(1.7*height+own)*cos(theta+0.4*height)
            + 0.006*sin(3.9*height+2*own+2*sin(theta+own))
            + 0.010*foot*cos(5*theta+own+0.4*height)
    }
    /// How much of the relief of the oak scan the bark keeps: hardly any where it is paper.
    static func relief(_ course: Course, _ height: Float) -> Float {
        0.0035+0.017*(1-smooth(0.3,2.8,height+course.ground))
    }
}

/// The leaves of the birch, cell by cell as `LeafShape` has those of the oak. Made by Tools/birch-leaves.sh.
enum BirchLeaf {
    private static let scans: [[Float]] = [
        [0.0706,0.0147,0.9795, 0.518,0.521,0.523, 0.172,0.498,0.834, 0.172,0.482,0.834, 0.464,0.486,0.502, 0.465,0.479,0.494],
        [0.0572,0.0161,0.9795, 0.494,0.508,0.510, 0.184,0.484,0.824, 0.184,0.480,0.824, 0.479,0.498,0.513, 0.480,0.496,0.512],
        [0.0619,0.0205,0.9795, 0.500,0.508,0.510, 0.180,0.521,0.834, 0.180,0.551,0.834, 0.487,0.504,0.534, 0.504,0.518,0.533],
        [0.0529,0.0176,0.9795, 0.474,0.486,0.488, 0.186,0.455,0.809, 0.186,0.537,0.809, 0.476,0.518,0.557, 0.524,0.539,0.555],
        [0.0720,0.0147,0.9795, 0.492,0.496,0.498, 0.174,0.523,0.824, 0.174,0.539,0.824, 0.466,0.494,0.513, 0.467,0.482,0.498],
        [0.0575,0.0147,0.9795, 0.500,0.502,0.512, 0.157,0.410,0.836, 0.138,0.537,0.836, 0.282,0.488,0.629, 0.476,0.486,0.500],
        [0.0508,0.0176,0.9795, 0.492,0.494,0.516, 0.262,0.535,0.694, 0.119,0.451,0.869, 0.119,0.502,0.869, 0.513,0.521,0.531],
        [0.0632,0.0176,0.9795, 0.480,0.488,0.490, 0.295,0.496,0.740, 0.166,0.514,0.824, 0.166,0.498,0.824, 0.474,0.484,0.494],
        [0.0552,0.0176,0.9795, 0.486,0.488,0.506, 0.174,0.516,0.797, 0.174,0.520,0.832, 0.319,0.504,0.684, 0.511,0.523,0.536],
        [0.0792,0.0176,0.9795, 0.471,0.486,0.488, 0.178,0.527,0.871, 0.178,0.463,0.871, 0.481,0.504,0.522, 0.482,0.498,0.514],
        [0.0750,0.0146,0.9795, 0.473,0.475,0.478, 0.143,0.459,0.833, 0.143,0.469,0.842, 0.235,0.516,0.750, 0.529,0.537,0.551],
        [0.0721,0.0146,0.9795, 0.502,0.504,0.507, 0.150,0.477,0.861, 0.150,0.453,0.861, 0.268,0.502,0.580, 0.498,0.508,0.524],
        [0.0724,0.0176,0.9795, 0.504,0.506,0.516, 0.180,0.525,0.834, 0.180,0.535,0.834, 0.450,0.496,0.583, 0.481,0.494,0.510],
        [0.0503,0.0146,0.9795, 0.492,0.494,0.506, 0.238,0.426,0.811, 0.174,0.535,0.811, 0.174,0.504,0.764, 0.516,0.523,0.537],
        [0.0571,0.0161,0.9795, 0.468,0.490,0.492, 0.209,0.494,0.826, 0.209,0.500,0.826, 0.502,0.520,0.562, 0.532,0.545,0.561],
        [0.0542,0.0176,0.9795, 0.480,0.498,0.500, 0.348,0.482,0.704, 0.164,0.482,0.869, 0.164,0.514,0.869, 0.530,0.537,0.547],
        [0.0737,0.0161,0.9780, 0.500,0.502,0.506, 0.245,0.520,0.832, 0.138,0.490,0.832, 0.201,0.490,0.718, 0.464,0.475,0.487],
        [0.0707,0.0146,0.9780, 0.484,0.492,0.494, 0.191,0.508,0.832, 0.191,0.539,0.832, 0.496,0.514,0.549, 0.518,0.533,0.549],
        [0.0672,0.0176,0.9780, 0.492,0.494,0.506, 0.162,0.520,0.822, 0.162,0.461,0.822, 0.234,0.490,0.703, 0.470,0.480,0.494],
        [0.0657,0.0161,0.9780, 0.493,0.502,0.504, 0.349,0.477,0.642, 0.150,0.459,0.840, 0.190,0.494,0.732, 0.460,0.473,0.485],
        [0.0579,0.0146,0.9780, 0.490,0.502,0.504, 0.146,0.582,0.883, 0.146,0.459,0.883, 0.446,0.504,0.615, 0.485,0.498,0.512],
        [0.0548,0.0176,0.9780, 0.469,0.492,0.494, 0.180,0.494,0.838, 0.180,0.520,0.838, 0.323,0.504,0.722, 0.471,0.482,0.495],
        [0.0589,0.0161,0.9780, 0.473,0.475,0.480, 0.143,0.510,0.844, 0.143,0.529,0.844, 0.304,0.508,0.703, 0.508,0.520,0.535],
        [0.0662,0.0190,0.9780, 0.506,0.508,0.516, 0.158,0.479,0.840, 0.158,0.439,0.840, 0.453,0.484,0.503, 0.453,0.467,0.484],
        [0.0635,0.0161,0.9795, 0.496,0.506,0.508, 0.188,0.518,0.809, 0.188,0.494,0.809, 0.372,0.492,0.514, 0.469,0.480,0.496],
        [0.0552,0.0147,0.9795, 0.477,0.479,0.482, 0.174,0.508,0.803, 0.174,0.531,0.803, 0.452,0.500,0.607, 0.487,0.500,0.514],
        [0.0707,0.0205,0.9795, 0.502,0.504,0.529, 0.143,0.529,0.836, 0.143,0.518,0.836, 0.457,0.492,0.546, 0.481,0.494,0.509],
        [0.0535,0.0176,0.9795, 0.465,0.488,0.490, 0.336,0.424,0.703, 0.191,0.553,0.859, 0.191,0.518,0.859, 0.516,0.523,0.533],
        [0.0767,0.0176,0.9795, 0.500,0.514,0.516, 0.207,0.502,0.816, 0.207,0.492,0.816, 0.448,0.488,0.509, 0.449,0.465,0.480],
        [0.0631,0.0147,0.9795, 0.510,0.516,0.518, 0.160,0.488,0.820, 0.160,0.477,0.820, 0.466,0.488,0.506, 0.467,0.480,0.496],
        [0.0741,0.0161,0.9795, 0.490,0.492,0.510, 0.166,0.514,0.820, 0.166,0.518,0.820, 0.387,0.490,0.590, 0.474,0.486,0.500],
        [0.0606,0.0147,0.9795, 0.494,0.498,0.500, 0.164,0.480,0.859, 0.164,0.439,0.859, 0.419,0.492,0.679, 0.456,0.469,0.481],
        [0.0601,0.0146,0.9795, 0.498,0.502,0.512, 0.305,0.490,0.686, 0.117,0.465,0.879, 0.117,0.498,0.879, 0.493,0.500,0.509],
        [0.0530,0.0146,0.9795, 0.498,0.500,0.520, 0.123,0.475,0.840, 0.123,0.445,0.840, 0.339,0.498,0.542, 0.499,0.510,0.525],
        [0.0559,0.0146,0.9795, 0.510,0.512,0.514, 0.174,0.562,0.791, 0.174,0.469,0.791, 0.460,0.486,0.505, 0.461,0.475,0.490],
        [0.0668,0.0146,0.9795, 0.502,0.504,0.526, 0.184,0.500,0.793, 0.184,0.496,0.793, 0.475,0.490,0.507, 0.477,0.490,0.506],
        [0.0611,0.0146,0.9795, 0.474,0.492,0.494, 0.191,0.498,0.814, 0.191,0.500,0.814, 0.481,0.516,0.599, 0.514,0.527,0.542],
        [0.0531,0.0161,0.9795, 0.516,0.518,0.524, 0.325,0.488,0.709, 0.125,0.469,0.854, 0.125,0.492,0.822, 0.479,0.488,0.498],
        [0.0686,0.0205,0.9795, 0.511,0.520,0.521, 0.305,0.521,0.673, 0.096,0.510,0.869, 0.096,0.494,0.766, 0.488,0.494,0.507],
        [0.0632,0.0176,0.9795, 0.490,0.492,0.500, 0.172,0.510,0.805, 0.172,0.535,0.805, 0.444,0.492,0.568, 0.465,0.479,0.493],
        [0.0563,0.0190,0.9780, 0.488,0.490,0.510, 0.158,0.523,0.822, 0.158,0.527,0.822, 0.471,0.490,0.642, 0.471,0.484,0.500],
        [0.0660,0.0176,0.9780, 0.490,0.510,0.512, 0.170,0.535,0.861, 0.170,0.547,0.861, 0.170,0.492,0.634, 0.459,0.469,0.483],
        [0.0602,0.0146,0.9780, 0.477,0.492,0.494, 0.282,0.562,0.652, 0.189,0.457,0.813, 0.189,0.504,0.652, 0.498,0.508,0.524],
        [0.0612,0.0146,0.9780, 0.500,0.502,0.514, 0.170,0.498,0.830, 0.170,0.500,0.830, 0.461,0.486,0.505, 0.461,0.475,0.490],
        [0.0761,0.0161,0.9780, 0.476,0.496,0.498, 0.170,0.510,0.852, 0.170,0.525,0.852, 0.473,0.500,0.520, 0.473,0.486,0.502],
        [0.0629,0.0146,0.9780, 0.467,0.469,0.475, 0.143,0.475,0.725, 0.143,0.445,0.879, 0.225,0.504,0.879, 0.478,0.488,0.499],
        [0.0652,0.0146,0.9780, 0.472,0.486,0.488, 0.371,0.502,0.627, 0.201,0.484,0.840, 0.201,0.504,0.840, 0.482,0.492,0.504],
        [0.0569,0.0161,0.9780, 0.508,0.510,0.530, 0.186,0.479,0.805, 0.186,0.447,0.805, 0.244,0.494,0.598, 0.497,0.508,0.525]
    ]
    private static let edges = [
        "85857c8a6e9a619d59ab49b53fc334cc32d03ec05ca27c7f7c7f7c7e7b7e7a7d7a7c7a7a",
        "81817984728d67a25da34eb045bb3ac532d03ac555ac7b817e817e817e807e807e807f7f",
        "81817b86748e6a975da350b242bd3acb35d044c257aa748a7e807e817f81808281848484",
        "7c7c74806c8c62985aa24fad46b93bc134cc3ac557ac8083808381848285848786898989",
        "7f7f79846f8d64985da24fae45bb39c52fce3ac450af748b7e817e807d807c7f7b7e7b7b",
        "80807a8a6f945e9c53a84ab33cbd33c825d32acb42b969927d807d7f7c7f7c7f7b7e7c7c",
        "7e7e78876e9065a057a64cb140be32c928d522da34c659a37d807e807f81808282848585",
        "7d7d76826f8b66955a9f51a846b63cbf31ca2dce40bd6a9780827f817e817d807c7e7c7c",
        "7d7d7987708f5a9b59a450ae45ba3cc531cf32c94bb46e8e7e807e817f82808382858585",
        "7c7c708368905fa053ad49bb3fc836d336d445c562a580848083808380827f827f817f7f",
        "7979767e6e8868905a9d53a845b638c22bd029d13fbf6599808381848285848686888989",
        "80807c85748e69985fa052ae43ba37c828d82fd145b8738a7d807e807e807f8180828181",
        "81817e86768c6b9661a156ac4ab93ec530d239c94eb3718a7d807d807d807d807d807e7e",
        "7e7e7c85758c6793629e56a749b23ebe31c830c942b9619b7d807e807f81808382858585",
        "7d7d74806b8f62955da351ae4abc41c53acc43c460aa80848184828583868588888a8b8b",
        "7f7f7781718b68a05ea454af4abb3ec634d42dda42c465a2808380838184838685888989",
        "80807b84728d69955b9f4eac44b538c22acd2cce3eba6a917e807d807c7f7b7e797c7979",
        "7e7e7a80728a699361a057ac4aba41c532d33ec857ae7d85808280838184838585878888",
        "7e7e7a876e90679658a14dac45b73abf2ecb2dcb42b965947e807d807d7f7c7e7a7d7b7b",
        "80807b82748a6a90619c56a749b33cbf31cd2ad13ac05ea17e817e807d7f7b7e797c7979",
        "80807981718a699a5da650b143c236cf28df32d746bd6d967f827f817f817f817e807f7f",
        "7e7e757f6e89659358a051ac46b93bc630d336d047bc689d8084808380827e807c7f7b7b",
        "797976806e875b935a9e4ead42b837c427d22cd047b57f88808380838184828482858484",
        "81817b887291679c5ca64db33ec033cc2dd13dbf5aa17c807c7f7c7e7b7d797c787a7777",
        "81817b82758a6b93619e55a849b43ebe33ca3ac358a97e817e807e807d7f7c7e7b7d7b7b",
        "7a7a78806f8a69915d9f52ab46b33bbf30cb37c54db171918082808280827f817f818080",
        "8080808a7392659c5ca64fb241be32c927d32fc743b564957b7e7b7e7c7e7c7e7c7f7e7e",
        "7d7d75806f8a64945da155ac4bba42c638cf36d649c36a9d818481848284828583868585",
        "83837b85738f6a9562a054ab4bb940c43bcd44bf5fa47d807d807d7f7b7e797c777a7777",
        "83837d86758e69a05ea14ead44ba34c72bcd37c353a87d807d807d7f7c7f7b7e7a7d7b7b",
        "7e7e7b86728d5c9959a34eae41ba35c72cce32c54bb16f8c7d807d807d7f7c7f7b7e7c7c",
        "7f7f79856f8e67985ca54fb245bf3acc2dd733d14eb37e817e817e807c7f7a7d787b7878",
        "808079877095649c58a94cb340bc33c728d322da2cd14ead7d807d807d807e807e808080",
        "80807d887390679a5ca14eae41b832c324d02aca43b270897c7f7d7f7e807f8180828282",
        "82827c86729166965da150ac44b838c131c440b75f9c7c807d7f7c7f7b7e7a7d797c7979",
        "8080808877906b9a5da051ae41b635c339bf47af61957b7f7c7e7c7e7c7e7c7e7c7f7d7d",
        "7e7e75806d8a65955ba250ac47b73cc533ce3bc653ac7b88808381848284838584878686",
        "84847d89759169a45da650b041bb36c52ad224d737c55d9f7c7f7c7f7c7e7c7e7b7e7d7d",
        "84847b897093659b56a44daf3dbb32c724d11bd72cca50a97c7f7c7f7d7f7d7f7d807e7e",
        "7e7e7b8174896a93619c55a748b33cbd2dcb39c456a77e817e817e807d7f7c7e7a7d7a7a",
        "7d7d7b88718e65985da24caf44b93ac329d035c94fad7d807d807d807d7f7c7f7b7e7c7c",
        "828279867190639959a750b144bf3aca2dda31d346be68987e817e807d7f7b7d797b7878",
        "7e7e76806f8869955f9e55a64bb340bc36c739c84db27192808380838083808380838181",
        "80807d877492699c5ba450b341bc36c932ce3dc159a17c807d7f7c7f7b7e7a7d797c7979",
        "7f7f76806e895c955ba14fb244bd39ca2ed53ec859aa8085808280827f817e807c7f7c7c",
        "78787281688d619856a74db641be36cc2cd728d939c764a08083808380827f817d7f7d7d",
        "7c7c777e70876c8f649b5ca552b347bc3dca37d040c85ca98083808380827f817e807e7e",
        "82827f8a76916b9a60a155aa48b33ebd32c935c449af71877b7e7c7e7d7f7e807f818181",
    ]
    static func scanned(_ cell: Int) -> Float {scans[cell][0]}
    static let table: [SIMD4<Float>] = scans.flatMap { s -> [SIMD4<Float>] in
        let steps = LeafShape.steps
        let rows = (0..<steps).map {SIMD4(s[3+3*$0],s[4+3*$0],s[5+3*$0],s[1]+(s[2]-s[1])*Float($0)/Float(steps-1))}
        return [SIMD4(s[1],s[2],rows.map(\.x).min()!,rows.map(\.z).max()!)]+rows
    }
    static let outlines: [SIMD4<Float>] = edges.flatMap { line -> [SIMD4<Float>] in
        let digits = Array(line.utf8).map {Float($0<58 ? $0-48 : $0-87)}
        let x = stride(from:0,to:digits.count,by:2).map {(digits[$0]*16+digits[$0+1])/255}
        return stride(from:0,to:x.count,by:4).map {SIMD4(x[$0],x[$0+1],x[$0+2],x[$0+3])}
    }
}

// MARK: Wood

extension Grove {
    /// A limb of the birch. Its root is that of every limb, since the rules know it. Beyond its shoulder it thins
    /// quickly, turns steeply up and leans out again at the end. Long fine twigs hang from it.
    mutating func birchLimb(_ limb: Limb, long: Bool) {
        let radial = Course.radial(limb.angle), tangent = Course.tangent(limb.angle)
        let sign: Float = limb.angle >= 0 ? 1 : -1, radius = limb.radius
        let base: V = up*limb.height+radial*(Course.radius-0.095)
        let axis = simd_normalize(radial+tangent*(0.15*sign)+up*0.18)
        let side = simd_normalize(simd_cross(axis,up))
        var own = CanopySeed(seed:bark.course.seed &* 31 ^ UInt32(bitPattern:Int32(limb.height*977+limb.angle*131)) &* 2654435769)
        _ = own.next()
        let phase = own.next()*turn, samples = 36
        let steep: Float = 0.95+0.55*own.next(), sweep = (own.next()-0.5)*1.1, step: Float = (long ? 0.112 : 0.100)*(0.9+0.25*own.next())
        var points = [V](), widths = [Float](), way = axis
        for j in 0...samples {
            let t = Float(j)/32, k = 2.85*t
            // The first seven rings are those of `bough`, as a claw can graze them.
            let bend = t*0.12*sign+0.016*sin(t*9+phase)
            var width = radius*(1-0.82*t+0.21*exp(-t*17))
            if j <= 6 {
                points.append(base+axis*k+up*(2.85*0.29*t*t)+side*(bend*k))
            } else {
                let f = Float(j-6)/Float(samples-6)
                let rise = BirchTree.smooth(0,0.38,f), over = BirchTree.smooth(0.62,1,f)
                let level: V = radial+tangent*(sweep*f+0.16*sin(f*9+phase))
                let aim: V = simd_normalize(level*(1-0.30*rise+0.5*over)+up*(0.2+steep*rise-0.75*over*steep))
                way = simd_normalize(way+(aim-way)*0.35)
                // It turns a little at every twig it once had.
                let kink = side*(0.20*sin(Float(j)*2.3+phase)+0.22*sin(Float(j)*0.55+2*phase))+up*(0.13*sin(Float(j)*1.7+2*phase))
                points.append(points[j-1]+simd_normalize(way+kink)*step)
                let slim = BirchTree.smooth(0,0.58,f)
                width *= (1-0.62*slim)*(1-0.16*BirchTree.smooth(0,0.1,f))
                width = max(0.005,width*(1-0.45*f))
            }
            widths.append(width)
        }
        for j in points.indices {points[j] = hold(points[j])}
        tube(points:points,widths:widths,sides:Self.collarSides,elevation:limb.height,shade:1,collar:limb)
        // Side limbs in turn to the left and right, thinner and steeper than an oak's.
        var hand: Float = own.next() < 0.5 ? 1 : -1
        var j = 9+Int(own.next()*2)
        while j < samples-2 {
            let along = simd_normalize(points[j+1]-points[j-1])
            let across = simd_normalize(simd_cross(along,up)+radial*0.001)
            hand = -hand
            let out: V = along*0.75+across*(hand*(0.55+0.5*own.next()))+up*(0.35*own.next())+radial*0.25
            let share = 1-Float(j-9)/Float(samples-6)
            birchBranch(points[j],simd_normalize(out),max(0.0045,widths[j]*0.42),(0.55+1.05*share)*(0.75+0.5*own.next()),&own)
            j += 1+Int(own.next()*1.9)
        }
        strand(points[samples],way,1,&own)
        for k in 9..<samples where own.next() < 0.7 {
            strand(points[k],simd_normalize(side*(own.next()-0.5)*2+way*0.6+radial*0.3),0.75,&own)
        }
    }

    /// No wood crosses the way of the leap, and none comes back to the trunk.
    private func hold(_ p: V) -> V {
        guard bark.course.top == .broken else {return p}
        let out = hypotf(p.x,p.z), far = max(0,out-3.4)
        guard out < 6.5 else {return p}
        let bend: Float = 0.3, roof = bark.course.length-0.45-0.12*out-0.9*far*far, over = p.y-(roof-bend)
        return over > 0 ? V(p.x,roof-bend*exp(-over/bend),p.z) : p
    }

    private mutating func birchBranch(_ root: V, _ aim: V, _ radius: Float, _ length: Float, _ own: inout CanopySeed) {
        let samples = 9, phase = own.next()*turn
        var points = [root], widths = [radius*1.5], way = aim
        let out = simd_normalize(V(root.x,0,root.z))
        let side = simd_normalize(simd_cross(aim,up)+out*0.001)
        for j in 1...samples {
            let t = Float(j)/Float(samples)
            // Up at first, then its own weight and that of its twigs bend the end over.
            let pull: V = up*(0.16-0.46*t*t)+side*(0.13*sin(phase+Float(j)*2.2))+out*0.05
            way = simd_normalize(way+pull)
            var p = points[j-1]+way*(length/Float(samples))
            let r = hypotf(p.x,p.z)
            if r < 0.80 {p += out*(0.80-r)}
            points.append(p)
            widths.append(max(0.0013,radius*(1-0.84*t)))
        }
        for j in points.indices {points[j] = hold(points[j])}
        tube(points:points,widths:widths,sides:radius > 0.012 ? 9 : 6,elevation:root.y,shade:1)
        strand(points[samples],way,1.3,&own)
        for j in 2..<samples where own.next() < 0.96 {
            let hand: Float = j%2 == 0 ? 1 : -1
            let along = simd_normalize(points[j+1]-points[j])
            let aside: V = along*0.6+side*(hand*(0.4+0.6*own.next()))+up*(0.2*own.next()-0.1)
            strand(points[j],simd_normalize(aside),0.55+0.5*Float(j)/Float(samples),&own)
        }
    }

    // MARK: Hanging twigs and leaves

    /// A twig finer than a straw. It sets out sideways and hangs down under its leaves. All of it moves with the wood it
    /// grows from, and then swings about its root: `age` of each record says how far below that it hangs, in shares of
    /// `BirchTwig.long`. A shoot keeps the same for its lower end in `twist`.
    private mutating func strand(_ root: V, _ aim: V, _ share: Float, _ own: inout CanopySeed) {
        let radius = hypotf(root.x,root.z)
        // None where the squirrel climbs or its eye rides behind it.
        guard radius > 0.95 else {return}
        let weight = OakBreeze.stalk(root), out = V(root.x,0,root.z)/radius
        let long = min((0.38+0.72*own.next()*own.next()+0.22*own.next())*share,radius < 1.5 ? 0.45 : 1.24)
        let pieces = max(2,Int((long/0.125).rounded())), step = long/Float(pieces)
        var p = root, way = aim, fallen: Float = 0
        var hand: Float = own.next() < 0.5 ? 1 : -1
        let sway = own.next()*turn, stout = 0.30+0.20*share
        var last = LeafRecord()
        for s in 0..<pieces {
            let t = Float(s)/Float(pieces), drift: V = V(cos(sway),0,sin(sway))*(0.10*sin(Float(s)*1.9+sway))
            let next = simd_normalize(way-up*(0.42+0.35*t)+drift+out*0.05)
            var stem = LeafRecord()
            stem.anchor = p
            stem.cell = LeafRecord.shoot
            stem.length = step
            var bend: V = next-way*simd_dot(next,way)
            if simd_length(bend) < 0.02 {bend = simd_cross(way,V(cos(sway),0.1,sin(sway)))}
            bend = simd_normalize(bend)
            stem.pose = simd_quatf(simd_float3x3(columns:(simd_cross(way,bend),way,bend)))
            stem.droop = min(1,acos(max(-1,min(1,simd_dot(way,next))))/(2*LeafShape.bow))
            stem.own = own.next()
            stem.ripple = stout*(1-0.65*t)
            stem.fold = stout*(1-0.65*(t+1/Float(pieces)))
            stem.chance = 0
            stem.age = min(1,fallen/BirchTwig.long)
            stem = LeafRecord(stem.vertex)
            let tip = LeafShape.stem(stem,1)
            guard hypotf(tip.x,tip.z) > 0.80, tip.y < max(crown(tip),root.y+0.03) else {return}
            fallen += simd_distance(tip,p)
            stem.twist = min(1,fallen/BirchTwig.long)*2-1
            hang(stem,weight)
            last = stem
            // Leaves in turn on both sides, a pair of them on each short spur.
            let count = Int(step/0.034+own.next())
            for k in 0..<count {
                let at = (Float(k)+0.2+0.6*own.next())/Float(count)
                if s == 0 && at < 0.5 {continue}
                hand = -hand
                birchLeaf(stem,at,hand,weight,&own)
                if own.next() < 0.36 {birchLeaf(stem,at,-hand*0.6,weight,&own)}
            }
            p = tip
            way = LeafShape.heading(stem,1)
        }
        birchLeaf(last,1,0.3,weight,&own,end:p)
        // Cones hang at the end of some, brown and full of seed.
        if own.next() < 0.22 {
            var cone = LeafRecord()
            cone.anchor = p
            cone.cell = LeafRecord.shoot
            cone.length = 0.018+0.012*own.next()
            let down = simd_normalize(way*0.5-up), flat = simd_normalize(simd_cross(down,V(cos(sway),0,sin(sway))))
            cone.pose = simd_quatf(simd_float3x3(columns:(simd_cross(down,flat),down,flat)))
            (cone.ripple,cone.fold,cone.chance,cone.own) = (1,0.8,0,own.next())
            cone.age = min(1,fallen/BirchTwig.long)
            cone.twist = min(1,(fallen+cone.length)/BirchTwig.long)*2-1
            hang(cone,weight)
        }
    }
    private func crown(_ p: V) -> Float {
        guard bark.course.top == .broken else {return .infinity}
        let out = hypotf(p.x,p.z), far = max(0,out-3.4)
        return out < 6.5 ? bark.course.length-0.25-0.12*out-0.9*far*far : .infinity
    }
    private mutating func hang(_ leaf: LeafRecord, _ weight: OakBreeze.Weight) {
        leaves.indices.append(UInt32(leaves.vertices.count))
        leaves.vertices.append(leaf.vertex)
        leafWind.append(weight)
        #if CHECK_COLLARS
        leafAnchors.append(leaf.anchor)
        leafCells.append(leaf.cell)
        #endif
    }
    private mutating func birchLeaf(_ stem: LeafRecord, _ t: Float, _ hand: Float, _ weight: OakBreeze.Weight, _ own: inout CanopySeed,
                                    end: V? = nil) {
        let anchor = end ?? LeafShape.stem(stem,t), way = LeafShape.heading(stem,min(1,t))
        let level = simd_normalize(V(own.next()-0.5,0,own.next()-0.5)+V(0.001,0,0))
        var side = simd_cross(way,level)
        side = simd_length(side) < 0.1 ? level : simd_normalize(side)
        // The stalk stands off the twig and the blade hangs from it.
        let sag = own.next()
        let along = simd_normalize(way*(0.25+0.5*own.next())+side*(hand*(0.45+0.6*own.next()))-up*(0.25+0.75*sag))
        let askew = V(own.next()-0.5,own.next()-0.5,own.next()-0.5)
        let out = V(anchor.x,0,anchor.z)/max(0.1,hypotf(anchor.x,anchor.z))
        let light: V = up*0.7+OakSun.direction*0.4+out*0.35+askew*2.1
        var normal = light-along*simd_dot(light,along)
        if simd_length(normal) < 0.12 {normal = side}
        normal = simd_normalize(normal)
        let dry = own.next() < 0.004
        var leaf = LeafRecord()
        leaf.cell = Int(own.next()*24)+(dry ? LeafRecord.green : 0)
        // Those at the end of a twig are younger and smaller.
        leaf.length = BirchLeaf.scanned(leaf.cell)*(0.78+0.44*own.next())
        leaf.anchor = anchor
        leaf.pose = simd_quatf(simd_float3x3(columns:(simd_cross(along,normal),along,normal)))
        leaf.fold = 0.05+0.22*own.next()*own.next()
        leaf.curl = 0.45*(own.next()*1.6-1)
        leaf.droop = 0.02+0.34*own.next()
        leaf.twist = (own.next()-0.5)*0.7
        leaf.ripple = 0.05+0.14*own.next()
        let foot = stem.age, low = (stem.twist+1)/2
        leaf.age = end == nil ? foot+(low-foot)*t : low
        (leaf.own,leaf.chance) = (own.next(),own.next())
        hang(leaf,weight)
    }
}
enum BirchTwig {
    /// The longest a twig can hang. Birch.h has the same.
    static let long: Float = 1.3
}

// MARK: Curls of paper

/// One curl in 32 bytes. `PaperCurl` in Birch.h reads it.
struct BirchCurl {
    let x, y, z, angle: Float
    let shape: SIMD4<Float>
}
struct BirchCurls {
    let list: [BirchCurl]
    /// Where each tenth of a metre from the foot begins.
    let starts: [Int]
    static let rows: Float = 10

    /// The black cracks that Tools/BirchBark.cpp draws in the marks, in millimetres on its chart: middle, half width,
    /// half height and lean. Same numbers in the same order, so that a curl can keep out of them.
    private static let cracks: [(x: Float, y: Float, a: Float, b: Float, lean: Float)] = {
        var state: UInt32 = 77
        func next() -> Float {
            var x = state &+ 0x9e3779b9
            x ^= x >> 16; x = x &* 0x7feb352d; x ^= x >> 15; x = x &* 0x846ca68b; x ^= x >> 16
            state = x
            return Float(x >> 8)/16777216
        }
        func between(_ a: Float, _ b: Float) -> Float {a+(b-a)*next()}
        var list = [(x: Float, y: Float, a: Float, b: Float, lean: Float)]()
        for i in 0..<84 {
            let size = powf(next(),1.8), x = next()*1885, y = (Float(i)+next())/84*15080
            let a = 24+80*size*between(0.6,1), b = 46+170*size*between(0.55,1.1), lean = between(-0.22,0.22)
            _ = next()
            list.append((x,y,a,b,lean))
            if next() < 0.55 {
                let dx = between(-50,50), way: Float = next() < 0.5 ? -1 : 1, dy = way*(b+between(30,130))
                list.append((x+dx,y+dy,a*between(0.25,0.55),b*between(0.3,0.6),lean))
                _ = next()
            }
        }
        return list
    }()
    /// How far out of the nearest crack that is: 0 in its middle, 1 at its rim.
    static func clear(_ course: Course, _ theta: Float, _ height: Float) -> Float {
        let w = course.habit.crust, wide: Float = 1885, tall: Float = 15080
        let x = (theta/turn+0.5+course.barkTurn/turn+w*7.31)*wide, y = w*tall-height*1000
        var least: Float = 9
        for c in cracks {
            let dy = (y-c.y).remainder(dividingBy:tall)
            guard abs(dy) < 2*c.b else {continue}
            let dx = (x-c.x-c.lean*dy).remainder(dividingBy:wide)
            least = min(least,powf(abs(dx)/c.a,0.85)+powf(abs(dy)/c.b,1.05))
        }
        return least
    }

    init(_ bark: Bark) {
        var own = CanopySeed(seed:bark.course.seed ^ 0x6b43a9b5), list = [BirchCurl](), starts = [Int]()
        let count = Int(bark.course.length*Self.rows)
        for row in 0..<count {
            starts.append(list.count)
            let near = bark.course.boughs.filter {abs($0.height-Float(row)/Self.rows) < 0.8}
            // They come in crowds, where a layer has just burst.
            let crowd = 0.5+0.5*sin(Float(row)*0.23+Float(bark.course.seed%31))*sin(Float(row)*0.071)
            for _ in 0..<(6+Int(own.next()*(6+20*crowd))) {
                let y = (Float(row)+own.next())/Self.rows, a = (own.next()-0.5)*turn
                let luck = own.next(), size = own.next()
                // None where the bark is cracked and black, for there the paper is long gone.
                guard BirchTree.brow(near,a,y) < -0.2, BirchTree.black(bark.course,a,y) < 0.3,
                      Self.clear(bark.course,a,y) > 1.12 else {continue}
                let hand: Float = own.next() < 0.5 ? -1 : 1
                // Most are shreds no longer than a fingernail, a few up to 3.6 cm.
                let long = luck > 0.90 ? 0.020+0.016*size : 0.007+0.011*size*size
                let high = luck > 0.90 ? 0.003+0.005*own.next() : 0.0022+0.0038*own.next()
                let p = bark.point(a,y)
                list.append(BirchCurl(x:p.x,y:p.y,z:p.z,angle:a,shape:SIMD4(long*hand,high,2.4+3.0*own.next(),own.next())))
            }
        }
        starts.append(list.count)
        (self.list,self.starts) = (list,starts)
    }
}
