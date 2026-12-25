import Foundation
import simd

/// Writes Tools/squirrel-poses.f32: how the bones stand in a few poses of the game, for Tools/SquirrelBake.swift.
/// Where these pull the skin out it is sown closer with hair. Run Tools/squirrel-poses.sh after a change to a pose
/// or to the resting bones, and then Tools/squirrel-bake.sh.
@main
struct SquirrelPoses {
    typealias Rig = SquirrelRig

    static func main() throws {
        let folder = CommandLine.arguments[1]
        var skeletons: [[Rig.Segment]] = []
        // The start screen.
        var still = ViewPose(height:0,angle:0,stride:0,time:0)
        still.course = Forest.opening
        (still.menu,still.perch,still.chase) = (1,1,1)
        let opening = Bark(Bark(Bundle(path:folder)!),course:Forest.opening)
        skeletons.append(Squirrel.waiting(still,bark:opening))
        // One bound in five steps, at a middling speed.
        let bark = Bark(Bark(Bundle(path:folder)!),course:Forest(seed:7).tree(0))
        var run = Climb(course:Course(length:400,limbs:[],sideLimbs:[]),legs:.quick)
        run.start()
        run.land(at:.init(height:2,angle:0.4),speed:4,ticks:0)
        run.pace = 4/Climb.Pace.first
        var last = run, next: Float = 9
        while skeletons.count < 6 {
            last = run
            run.warm = 0
            _ = run.step(steer:0)
            guard run.stride >= next else {continue}
            let pose = ViewPose(from:last,to:run,blend:1)
            skeletons.append(Squirrel.skeleton(Squirrel.Body(pose,flight:nil,bark:bark),bark:bark))
            next += 0.2
        }
        // As it stands before the first stride.
        var stand = ViewPose(height:2,angle:0.4,stride:0,time:0)
        stand.course = Forest(seed:7).tree(0)
        skeletons.append(Squirrel.skeleton(Squirrel.Body(stand,flight:nil,bark:bark),bark:bark))
        var rows: [SIMD4<Float>] = []
        for bones in skeletons {
            for (bone,rest) in zip(bones,Rig.rest) {
                let m = (bone.matrix*rest.matrix.inverse).transpose
                rows += [m.columns.0,m.columns.1,m.columns.2]
            }
        }
        try rows.withUnsafeBytes {Data($0)}.write(to:URL(fileURLWithPath:CommandLine.arguments[2]))
        print(skeletons.count,"poses")
    }
}
