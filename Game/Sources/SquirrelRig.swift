import simd

/// What the sculpting tool (Tools/SquirrelBake.swift) and the game agree on: the bones, their
/// resting places and where the head sits. Body space is +X its right, +Y towards the nose,
/// +Z off the bark, in metres. Head space, in which the head was sculpted, is +X to the right of
/// somebody facing it, +Y up and +Z out of the face, in units of the distance between the eyes.
enum SquirrelRig {
    typealias V = SIMD3<Float>

    static let bones = 29
    static let pelvis = 0, mid = 1, chest = 2, neck = 3, head = 4, ears = 5
    static let arms = 7, legs = 13, tail = 19, tailBones = 10
    static let tailStep: Float = 0.020

    /// Metres between the eyes, the unit of the head.
    static let unit: Float = 0.042
    /// The point between the eyes in the resting body.
    static let headOrigin = V(0,0.127,0.076)

    static func body(fromHead p: V) -> V {headOrigin+V(-p.x,p.z,p.y)*unit}
    static func body(headWay d: V) -> V {V(-d.x,d.z,d.y)}

    /// Eye centres and radius, and the half width and half height of the opening, in head units.
    static let eye = V(0.468,0.0,0.055)
    static let eyeRadius: Float = 0.315
    static let opening = SIMD2<Float>(0.274,0.262)
    /// The roots of the ears and their tips, in head space.
    static func earRoot(_ s: Float) -> V {V(s*0.55,0.45,-0.34)}
    static func earTip(_ s: Float) -> V {V(s*0.82,1.31,-0.40)}

    static func shoulder(_ s: Float) -> V {V(s*0.022,0.040,0.042)}
    static func elbow(_ s: Float) -> V {V(s*0.047,0.038,0.030)}
    static func wrist(_ s: Float) -> V {V(s*0.038,0.070,0.014)}
    static func palm(_ s: Float) -> V {V(s*0.038,0.085,0.008)}
    static func hip(_ s: Float) -> V {V(s*0.024,-0.050,0.043)}
    static func knee(_ s: Float) -> V {V(s*0.052,-0.022,0.034)}
    static func ankle(_ s: Float) -> V {V(s*0.048,-0.067,0.017)}
    static func ball(_ s: Float) -> V {V(s*0.052,-0.035,0.007)}
    static let tailRoot = V(0,-0.074,0.048)
    static let spine: [V] = [V(0,-0.074,0.048),V(0,-0.032,0.052),V(0,0.012,0.050),
                             V(0,0.056,0.049),V(0,0.082,0.058),V(0,0.132,0.058)]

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

    /// The parts of the baked mesh, in the order they lie in the file.
    enum Part: Int, CaseIterable {
        /// Skin that grows short fur, then the tail, then what has none, then the loose hairs:
        /// those of the head, which always show, and those of the outline. Last, the coat and
        /// the tail again, coarse, for play and for the sun.
        case coat, tail, solid, hair, fuzz, farCoat, farTail
    }
}
