import simd

/// What Tools/MartenBake.swift and the game agree on for the pine marten. It has the bones of the
/// squirrel, one for one, with a marten's measures: long and low, with a long neck and a broad head. It
/// is sculpted at half its size, so that it fits the ranges of the squirrel's file. Body and head space
/// are those of SquirrelRig.
enum MartenRig {
    typealias V = SIMD3<Float>
    typealias Segment = SquirrelRig.Segment
    /// As large as life: 45 cm from the nose to the rump, and 25 cm of tail.
    static let scale: Float = 2

    static let tailStep: Float = 0.0125
    static let headOrigin = V(0,0.114,0.042)
    static func body(fromHead p: V) -> V {headOrigin+V(-p.x,p.z,p.y)*SquirrelRig.unit}

    static func eye(_ s: Float) -> V {V(s*6.1,1.7,5.6)}
    static let eyeRadius: Float = 2.5
    static func gaze(_ s: Float) -> V {simd_normalize(V(s*0.62,0.20,0.75))}
    static func earRoot(_ s: Float) -> V {V(s*9.0,6.0,-9.0)}
    static func earTip(_ s: Float) -> V {V(s*16.0,21.5,-11.5)}

    static func shoulder(_ s: Float) -> V {V(s*0.014,0.042,0.026)}
    static func elbow(_ s: Float) -> V {V(s*0.0335,0.030,0.0035)}
    static func wrist(_ s: Float) -> V {V(s*0.038,0.062,-0.0080)}
    static func palm(_ s: Float) -> V {V(s*0.038,0.0750,-0.0125)}
    static func hip(_ s: Float) -> V {V(s*0.014,-0.066,0.030)}
    static func knee(_ s: Float) -> V {V(s*0.040,-0.045,0.012)}
    static func ankle(_ s: Float) -> V {V(s*0.052,-0.080,-0.006)}
    static func toes(_ s: Float) -> V {simd_normalize(V(s*0.10,0.995,0))}
    static func ball(_ s: Float) -> V {ankle(s)+toes(s)*0.0330-V(0,0,0.0080)}
    static let arm = (simd_distance(shoulder(1),elbow(1)),simd_distance(elbow(1),wrist(1)))
    static let leg = (simd_distance(hip(1),knee(1)),simd_distance(knee(1),ankle(1)))
    static let foot: Float = 0.0335, palmLong: Float = 0.0128
    static let tailRoot = V(0,-0.085,0.030)
    static let spine: [V] = [V(0,-0.085,0.030),V(0,-0.045,0.034),V(0,0.002,0.034),V(0,0.050,0.032),V(0,0.086,0.037),V(0,0.114,0.041)]

    static let rest: [Segment] = {
        let z = V(0,0,1)
        var all = (0..<5).map {Segment(a:spine[$0],b:spine[$0+1],up:z)}
        for s: Float in [-1,1] {all.append(Segment(a:body(fromHead:earRoot(s)),b:body(fromHead:earTip(s)),up:V(0,1,0)))}
        for s: Float in [-1,1] {
            all += [Segment(a:shoulder(s),b:elbow(s),up:z),Segment(a:elbow(s),b:wrist(s),up:z),Segment(a:wrist(s),b:palm(s),up:z)]
        }
        for s: Float in [-1,1] {
            all += [Segment(a:hip(s),b:knee(s),up:z),Segment(a:knee(s),b:ankle(s),up:z),Segment(a:ankle(s),b:ball(s),up:z)]
        }
        for i in 0..<SquirrelRig.tailBones {
            let a = tailRoot-V(0,Float(i)*tailStep,0)
            all.append(Segment(a:a,b:a-V(0,tailStep,0),up:z))
        }
        return all
    }()
}
