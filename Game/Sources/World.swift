import Foundation
import simd

/// Right-handed, Y towards the crown. A positive turn moves clockwise on the bark
/// when facing up from outside the trunk, with the right paw at positive X at zero.
struct Limb: Equatable, Sendable {
    let height: Float
    let angle: Float
    let halfWidth: Float
    let radius: Float
}

/// Something to pick up on the way, resting on the bark. Contact is enough to take it.
struct Find: Equatable, Sendable {
    enum Kind: Int, Sendable, CaseIterable {case acorn, heart, speed, fireball}
    /// Counted from the foot of its own tree.
    let id: Int
    let kind: Kind
    let height: Float
    let angle: Float
    /// Acorns of one trail share a number. Taking all of them earns one more.
    var trail: Int = -1
}

/// How fast the player wants the endless run to be. A wood is grown for one of these and proved at it.
/// `standard` is the climb as it always was, to the last bit.
enum Tempo: String, CaseIterable, Codable, Sendable {
    case easy, standard, hard
    /// A share of the usual speed.
    var speed: Float {
        switch self {
        case .easy: 0.8
        case .standard: 1
        case .hard: 1.15
        }
    }
    /// How much further apart its rows stand, for the speed at which they are met.
    var gaps: Float {
        switch self {
        case .easy: 1.15
        case .standard: 1
        case .hard: 0.925
        }
    }
    /// How far below a row it comes into view, times `Forest.room`. It goes with the gaps, so that a
    /// row is still never seen before the one below it is left behind.
    var sight: Float {
        switch self {
        case .easy: 2.95
        case .standard: 2.6
        case .hard: 2.35
        }
    }
    /// Seconds from a row coming into view to the latest turn that must still work.
    var warning: Float {
        switch self {
        case .easy: 1.3
        case .standard: 1.1
        case .hard: 0.9
        }
    }
    /// The same in ticks, with a little to spare.
    var patience: Int {Int(warning*120)+1}
    /// How far the rows of a stretch have gone from easy ones, 0, to the hardest, 1.
    func demand(_ stretch: Int) -> Float {
        switch self {
        case .easy: min(0.35,Float(stretch-1)/20)
        case .standard: min(1,Float(stretch-1)/10)
        case .hard: min(1,Float(stretch+4)/10)
        }
    }
}

/// One tree to climb: where its limbs are, what lies on the bark and where the climb ends.
/// Heights are metres above the foot of this tree. Every trunk has the same nominal radius.
struct Course: Equatable, Sendable {
    enum Top: Equatable, Sendable {
        /// The trunk goes on into a leafy crown. Reaching `length` is the finish.
        case crown
        /// The trunk is broken off just above `length`, and the squirrel leaps on from there.
        case broken
    }
    let length: Float
    /// Ordered by height. Side limbs share the height of one of these.
    let limbs: [Limb]
    let sideLimbs: [Limb]
    var finds: [Find] = []
    var top = Top.crown
    /// Turns the bark round the trunk in radians, so that two trees do not show the same scars.
    var barkTurn: Float = 0
    /// What sort of stretch of the wood it stands in. See TreeKind.
    var stand = 0
    /// Picks the shapes of the outer boughs, the twigs and the trees around.
    var seed: UInt32 = 0
    /// How far the forest floor lies below the foot. A run starts just above it, and a leap ends
    /// a few metres up the next trunk, so that the trees around can be seen to stand on something.
    var ground: Float = 0.5
    /// How far up its ramp the squirrel is at the foot, at most. The tree is made for that pace.
    var warm: Float = 0
    /// The pace for which its rows were laid out, and at which it is climbed.
    var tempo = Tempo.standard
    /// The wood has pale, grey, brown and dark oaks. The practice oak keeps the scanned colour.
    var tone: SIMD4<Float> {
        let tones: [SIMD4<Float>] = [[1.16,0.99,0.80,0],[0.90,0.98,1.10,0],[1,1,1,0],[1.32,1.29,1.22,0],
                                     [0.70,0.69,0.68,0],[0.94,1.10,0.80,0]]
        return seed == 0 ? [1,1,1,0] : tones[Int(seed/7%6)]
    }
    var boughs: [Limb] {limbs+sideLimbs}

    static let radius: Float = 0.30
    /// The old oak, kept as it is for practice, records and measurements.
    static let practice = Course(length: length, limbs: limbs, sideLimbs: sideLimbs)
    static let length: Float = 18
    static let limbs: [Limb] = [
        .init(height: 3.6, angle: 0.22, halfWidth: 0.51, radius: 0.136),
        .init(height: 7.6, angle: -0.58, halfWidth: 0.62, radius: 0.155),
        .init(height: 12.0, angle: -0.35, halfWidth: 0.57, radius: 0.15),
        .init(height: 16.0, angle: 0.47, halfWidth: 0.65, radius: 0.166)
    ]
    /// Side boughs, two at each primary height. They are ordinary solid limbs and must all be
    /// drawn. None comes within 1.2 rad of the front, so the front route is left to `limbs`;
    /// together with `limbs` they block the tested fixed tilts and most lines followed
    /// after a single timed turn. Each height keeps an opening round the back, staggered from the next.
    /// The angles were searched for that; rerun the bypass checks after changing any of them.
    static let sideLimbs: [Limb] = [
        .init(height: 3.6, angle: 2.92, halfWidth: 0.50, radius: 0.15),
        .init(height: 3.6, angle: -1.83, halfWidth: 0.60, radius: 0.15),
        .init(height: 7.6, angle: 1.70, halfWidth: 0.50, radius: 0.15),
        .init(height: 7.6, angle: -2.43, halfWidth: 0.65, radius: 0.15),
        .init(height: 12.0, angle: 1.80, halfWidth: 0.60, radius: 0.15),
        .init(height: 12.0, angle: -2.00, halfWidth: 0.65, radius: 0.15),
        .init(height: 16.0, angle: 3.00, halfWidth: 0.60, radius: 0.15),
        .init(height: 16.0, angle: -1.63, halfWidth: 0.40, radius: 0.15)
    ]
    static func radial(_ theta: Float) -> SIMD3<Float> { SIMD3(sin(theta), 0, cos(theta)) }
    static func tangent(_ theta: Float) -> SIMD3<Float> { SIMD3(cos(theta), 0, -sin(theta)) }
}

/// Shared Swift / Metal vertex, three consecutive float4. The integer part of
/// position.w selects the material. On wood only, its fraction stores one quarter
/// of the trunk blend weight. uvAux.zw then carries the trunk chart at the joint.
/// On leaves the fraction stores half a wind cycle, uvAux.w is distance along
/// the leaf from the anchored petiole in units of the texture cell height.
struct OakVertex {
    var position: SIMD4<Float>
    var normal: SIMD4<Float>
    var uvAux: SIMD4<Float>
    init(_ p: SIMD3<Float>, _ n: SIMD3<Float>, _ uv: SIMD2<Float>, material: Float = 0, occlusion: Float = 1, aux: SIMD2<Float> = .zero) {
        position = SIMD4(p, material)
        normal = SIMD4(n, occlusion)
        uvAux = SIMD4(uv.x, uv.y, aux.x, aux.y)
    }
}
struct OakMesh {
    var vertices: [OakVertex] = []
    var indices: [UInt32] = []
}

enum RunPhase: Equatable { case ready, climbing, paused, impact, summit }
/// `hind` is both hind feet landing in a bound.
enum Contact: Equatable { case left, right, hind, scrape, collision, clear, finish }
