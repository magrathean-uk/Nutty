import simd

/// What the sculpting tool (Tools/SquirrelBake.swift) and the game agree on: the bones and their
/// resting places. The measures are those of a grown red squirrel. Body space is +X its right,
/// +Y towards the nose, +Z off the bark, in metres. Head space, in which the head is sculpted,
/// is +X to the right of somebody facing it, +Y up and +Z out of the face, in millimetres from
/// the point between the eyes.
enum SquirrelRig {
    typealias V = SIMD3<Float>

    static let bones = 29
    static let pelvis = 0, mid = 1, chest = 2, neck = 3, head = 4, ears = 5
    static let arms = 7, legs = 13, tail = 19, tailBones = 10
    static let tailStep: Float = 0.0175

    /// Metres in a unit of head space.
    static let unit: Float = 0.001
    /// The point between the eyes in the resting body.
    static let headOrigin = V(0,0.109,0.060)

    static func body(fromHead p: V) -> V {headOrigin+V(-p.x,p.z,p.y)*unit}
    static func body(headWay d: V) -> V {V(-d.x,d.z,d.y)}

    /// Eye centres and their radius, in head space.
    static func eye(_ s: Float) -> V {V(s*9.2,0,0)}
    static let eyeRadius: Float = 4.3
    /// Which way an eye faces: well out to the side, a little forward and up.
    static func gaze(_ s: Float) -> V {simd_normalize(V(s*0.86,0.12,0.50))}
    /// The roots of the ears and their tips, without the tufts.
    static func earRoot(_ s: Float) -> V {V(s*9.8,5.4,-17.0)}
    static func earTip(_ s: Float) -> V {V(s*16.6,26.6,-22.0)}

    static func shoulder(_ s: Float) -> V {V(s*0.0135,0.044,0.036)}
    static func elbow(_ s: Float) -> V {V(s*0.0289,0.0468,0.0128)}
    static func wrist(_ s: Float) -> V {V(s*0.0464,0.0685,-0.0082)}
    static func palm(_ s: Float) -> V {V(s*0.0464,0.0815,-0.0137)}
    static func hip(_ s: Float) -> V {V(s*0.015,-0.040,0.042)}
    static func knee(_ s: Float) -> V {V(s*0.0428,-0.0139,0.0243)}
    static func ankle(_ s: Float) -> V {V(s*0.0821,-0.0262,-0.0023)}
    static func ball(_ s: Float) -> V {ankle(s)+toes(s)*0.0320-V(0,0,0.0090)}
    /// Which way the toes of a hind foot point at rest: half opened, so that no fold of skin has
    /// to be stretched far.
    static func toes(_ s: Float) -> V {simd_normalize(V(s*0.10,0.995,0))}
    /// The lengths of the limbs' two long bones.
    static let arm: (Float,Float) = (0.028,0.035), leg: (Float,Float) = (0.042,0.049)
    static let tailRoot = V(0,-0.062,0.046)
    static let spine: [V] = [V(0,-0.062,0.046),V(0,-0.026,0.048),V(0,0.014,0.047),
                             V(0,0.052,0.047),V(0,0.082,0.053),V(0,0.109,0.057)]

    /// Where a bone runs from and to, and which way its back faces.
    struct Segment {
        var a, b, up: V
        /// How thick what rides on it is drawn.
        var wide: Float = 1
        /// The same from its back to its belly.
        var deep: Float = 1
        var matrix: simd_float4x4 {
            let along = b-a, d = simd_normalize(along)
            let back = simd_normalize(up-d*simd_dot(up,d)), side = simd_cross(d,back)
            return simd_float4x4(SIMD4(side*wide,0),SIMD4(along,0),SIMD4(back*wide*deep,0),SIMD4(a,1))
        }
    }

    static let rest: [Segment] = {
        let z = V(0,0,1)
        var all = (0..<5).map {Segment(a:spine[$0],b:spine[$0+1],up:z)}
        for s: Float in [-1,1] {
            all.append(Segment(a:body(fromHead:earRoot(s)),b:body(fromHead:earTip(s)),up:V(0,1,0)))
        }
        for s: Float in [-1,1] {
            all += [Segment(a:shoulder(s),b:elbow(s),up:z),Segment(a:elbow(s),b:wrist(s),up:z),
                    Segment(a:wrist(s),b:palm(s),up:z)]
        }
        for s: Float in [-1,1] {
            all += [Segment(a:hip(s),b:knee(s),up:z),Segment(a:knee(s),b:ankle(s),up:z),
                    Segment(a:ankle(s),b:ball(s),up:z)]
        }
        for i in 0..<tailBones {
            let a = tailRoot-V(0,Float(i)*tailStep,0)
            all.append(Segment(a:a,b:a-V(0,tailStep,0),up:z))
        }
        return all
    }()

    /// The skin, in the order its parts lie in the file: what grows hair, the same more coarsely
    /// for when it is further off, the bare things (eyes,
    /// nose, claws), and a coarse shape as thick as the coat, which casts the shadow.
    enum Part: Int, CaseIterable {case coat, far, bare, shade}

    /// The hair, a part to a region of the body.
    enum Tuft: Int, CaseIterable {
        case tail, trunk, head, leftArm, rightArm, leftLeg, rightLeg, whiskers
        /// How many straight pieces one of its hairs is drawn with, close to and further off.
        var steps: (near: Int, far: Int) {
            switch self {
            case .whiskers: (7,5)
            case .tail: (3,2)
            default: (2,2)
            }
        }
    }

    /// So many hairs that grow side by side are kept, thinned and left out together.
    static let clump = 64
    /// What the game asks of a clump before it draws any of it.
    struct Clump {
        /// Its middle and its bones, as a corner of the skin has them.
        var place: SIMD4<Float>
        /// The way out of the skin, and the cosine of how far a hair of it may look away from that.
        var way: SIMD4<Float>
        /// The width of its hairs, their length, which `Tuft` they are of and how many there are.
        var size: SIMD4<Float>
    }

    /// One hair, or one whisker, as it lies in the file: 28 bytes, `Strand` in Fur.h.
    struct Strand {
        /// The root in shares of `room`, signed.
        var x, y, z: Int16
        /// The way out of the skin: two signed bytes on the octahedron.
        var normal: UInt16
        /// From root to tip in shares of `reach`, signed, then the width in shares of `widest`.
        var tipX, tipY, tipZ: Int16
        var width: UInt16
        /// Two bones of five bits each, the share of the second at the root and at the tip in
        /// seven bits each, the arch in five, and a bit for a whisker.
        var bones: UInt32
        /// Colour near the root and how open its place is, then colour at the tip and a number of
        /// its own.
        var root, tip: UInt32
    }
    static let room: Float = 0.32, reach: Float = 0.08, widest: Float = 0.005, highest: Float = 0.02
}

/// The colours of a coat, as shares of the chestnut one that lies in the file. Cream, grey and white
/// hair keeps its own colour. The shaders find it behind the bones, `coatDye` in Fur.h.
struct CoatPaint: Equatable, Sendable {
    /// Body and brush. W is not used.
    var body = SIMD4<Float>(1,1,1,0), tail = SIMD4<Float>(1,1,1,0)
    /// The grey of winter flanks and, in W, how much of it there is.
    var flank = SIMD4<Float>(1,1,1,0)
    static let chestnut = CoatPaint()
    /// How many rows the shaders read.
    static let count = 3
    var rows: [SIMD4<Float>] {[body,tail,flank]}
    /// Part of the way to another coat.
    func towards(_ other: CoatPaint, _ share: Float) -> CoatPaint {
        CoatPaint(body:body+(other.body-body)*share,tail:tail+(other.tail-tail)*share,flank:flank+(other.flank-flank)*share)
    }
}
