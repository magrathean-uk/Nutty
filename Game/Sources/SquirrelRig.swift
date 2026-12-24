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
    static func eye(_ s: Float) -> V {V(s*9.0,0,0)}
    static let eyeRadius: Float = 4.4
    /// Which way an eye faces: well out to the side, a little forward and up.
    static func gaze(_ s: Float) -> V {simd_normalize(V(s*0.86,0.12,0.50))}
    /// The roots of the ears and their tips, without the tufts.
    static func earRoot(_ s: Float) -> V {V(s*9.5,6.5,-17.0)}
    static func earTip(_ s: Float) -> V {V(s*16.5,25.5,-20.5)}

    static func shoulder(_ s: Float) -> V {V(s*0.017,0.044,0.036)}
    static func elbow(_ s: Float) -> V {V(s*0.0324,0.0468,0.0128)}
    static func wrist(_ s: Float) -> V {V(s*0.0499,0.0685,-0.0082)}
    static func palm(_ s: Float) -> V {V(s*0.0499,0.0815,-0.0137)}
    static func hip(_ s: Float) -> V {V(s*0.017,-0.040,0.042)}
    static func knee(_ s: Float) -> V {V(s*0.0448,-0.0139,0.0243)}
    static func ankle(_ s: Float) -> V {V(s*0.0841,-0.0262,-0.0023)}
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
        var matrix: simd_float4x4 {
            let along = b-a, d = simd_normalize(along)
            let back = simd_normalize(up-d*simd_dot(up,d)), side = simd_cross(d,back)
            return simd_float4x4(SIMD4(side*wide,0),SIMD4(along,0),SIMD4(back*wide,0),SIMD4(a,1))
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

    /// The skin, in the order its parts lie in the file: what grows hair, the bare things (eyes,
    /// nose, claws), and a coarse shape as thick as the coat, which casts the shadow.
    enum Part: Int, CaseIterable {case coat, bare, shade}

    /// The hair, a part to a tuft of the body, so that the far ones can be drawn first. Within a
    /// part the hairs lie in the order they overlap, the uppermost last. The tail has eight, one
    /// for each way its hair stands out: half of it is always behind the other half.
    enum Tuft: Int, CaseIterable {
        case tail0, tail1, tail2, tail3, tail4, tail5, tail6, tail7
        case trunk, head, leftArm, rightArm, leftLeg, rightLeg, whiskers
        static let sectors = 8
        var isTail: Bool {rawValue < Self.sectors}
        /// How many straight pieces one of its hairs is drawn with, close to and further off.
        var steps: (near: Int, far: Int) {
            switch self {
            case .whiskers: (7,5)
            case .trunk, .head: (4,3)
            case .leftArm, .rightArm, .leftLeg, .rightLeg: (3,2)
            default: (5,4)
            }
        }
        /// Out of the middle of a bone, in its own directions, to the middle of the tuft.
        var offset: V {
            guard isTail else {return .zero}
            let turn = (Float(rawValue)+0.5)/Float(Self.sectors)*2 * .pi
            return V(cos(turn),0,sin(turn))*0.012
        }
        /// The bone in the middle of it.
        var bone: Int {
            switch self {
            case .tail0, .tail1, .tail2, .tail3, .tail4, .tail5, .tail6, .tail7: SquirrelRig.tail+4
            case .trunk: SquirrelRig.mid
            case .head, .whiskers: SquirrelRig.head
            case .leftArm: SquirrelRig.arms+1
            case .rightArm: SquirrelRig.arms+4
            case .leftLeg: SquirrelRig.legs+1
            case .rightLeg: SquirrelRig.legs+4
            }
        }
    }

    /// One hair as it lies in the file: 28 bytes, `Strand` in Forest.metal.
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
    static let room: Float = 0.32, reach: Float = 0.08, widest: Float = 0.0005, highest: Float = 0.02
}
