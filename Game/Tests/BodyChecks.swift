import Foundation
import simd

/// The body of the squirrel: skin that follows the spine without a step, paws that stay where they bear weight,
/// limbs that keep their length, and no bone that jumps from one picture to the next. Built with the drawing
/// sources, as FlightChecks is. The argument is the folder of the assets.
@main
struct BodyChecks {
    typealias V = SIMD3<Float>
    typealias Rig = SquirrelRig
    nonisolated(unsafe) static var checks = 0, failures = 0, told: [String:Int] = [:]
    static func expect(_ passed: Bool, _ what: String, _ detail: @autoclosure () -> String = "") {
        checks += 1
        if passed {return}
        failures += 1
        told[what,default:0] += 1
        if told[what]! <= 3 {print("FAIL",what,detail())}
    }

    /// The share of each bone along the back must run on from corner to corner. A step tears the skin open as a
    /// ring round the body with the first bend of the spine.
    static func skin(_ folder: String) throws {
        let data = try Data(contentsOf:URL(fileURLWithPath:folder+"/Squirrel.bin"))
        let head = 2+Rig.Part.allCases.count+Rig.Tuft.allCases.count
        let header = data.withUnsafeBytes {b in (0..<head).map {Int(b.loadUnaligned(fromByteOffset:$0*4,as:UInt32.self))}}
        let corners = data.withUnsafeBytes {b in (0..<header[1]).map {i in (0..<3).map {b.loadUnaligned(fromByteOffset:head*4+(i*3+$0)*16,as:SIMD4<Float>.self)}}}
        /// The place along the spine in bones, for skin that hangs on the spine alone.
        func spine(_ i: Int) -> Float? {
            guard abs(corners[i][0].w-20) < 0.5 else {return nil}
            let packed = corners[i][2].x, whole = Int(packed), a = whole%32, b = whole/32, w = min(1,max(0,(packed-Float(whole))/0.9))
            guard a <= Rig.neck, b <= Rig.neck+1 else {return nil}
            return Float(a)+Float(b-a)*w
        }
        var steepest: Float = 0, place = V.zero, edges = 0
        for t in stride(from:0,to:header[2],by:3) {
            let c = data.withUnsafeBytes {b in (0..<3).map {Int(b.loadUnaligned(fromByteOffset:head*4+header[1]*48+(t+$0)*4,as:UInt32.self))}}
            for k in 0..<3 {
                let i = c[k], j = c[(k+1)%3]
                guard let a = spine(i), let b = spine(j) else {continue}
                let p = V(corners[i][0].x,corners[i][0].y,corners[i][0].z), q = V(corners[j][0].x,corners[j][0].y,corners[j][0].z)
                // Per millimetre, but no edge counts as shorter than two.
                let slope = abs(a-b)/max(2,simd_distance(p,q)*1000)
                edges += 1
                if slope > steepest {(steepest,place) = (slope,p)}
            }
        }
        print("Skin on the spine:",edges,"edges, at most",steepest,"of a bone to a millimetre at",place)
        expect(edges > 5000 && steepest < 0.24,"The skin has a step in it","\(steepest) at \(place)")
    }

    static func gait(_ bark: Bark, speed: Float, lean: Float) {
        var run = Climb(course:Course(length:400,limbs:[],sideLimbs:[]),legs:.quick)
        run.start()
        run.land(at:.init(height:2,angle:0.4),speed:speed,ticks:0)
        run.pace = speed/Climb.Pace.first
        var last = run, before: (pose: ViewPose, bones: [Rig.Segment])?
        var slid: Float = 0, pulled = [Float](repeating:1,count:12), quick: Float = 0, worst = 0, deep: Float = 0, sunk = 0
        while run.stride < 11 {last = run;run.warm = 0;_ = run.step(steer:run.stride > 8 ? lean : 0)}
        while run.stride < 13 {
            last = run;run.warm = 0
            _ = run.step(steer:lean)
            for blend: Float in [0.25,0.5,0.75,1] {
                let pose = ViewPose(from:last,to:run,blend:blend), steps = pose.steps!
                let body = Squirrel.Body(pose,flight:nil,bark:bark), bones = Squirrel.skeleton(body,bark:bark)
                for (k,i) in ([Rig.arms,Rig.arms+1,Rig.arms+2,Rig.arms+3,Rig.arms+4,Rig.arms+5]+(0..<6).map {Rig.legs+$0}).enumerated() {
                    pulled[k] = max(pulled[k],simd_distance(bones[i].a,bones[i].b)/simd_distance(Rig.rest[i].a,Rig.rest[i].b))
                }
                for i in 0..<Rig.tail {
                    let p = bones[i].b
                    let under = bark.radius(atan2(p.x,p.z),p.y)-hypotf(p.x,p.z)
                    if under > deep {(deep,sunk) = (under,i)}
                }
                if let before {
                    let ends = [Rig.arms+2,Rig.arms+5,Rig.legs+2,Rig.legs+5]
                    for paw in Climb.Paw.allCases where pose.stride <= steps[paw].released && before.pose.steps![paw].beat == steps[paw].beat {
                        slid = max(slid,simd_distance(bones[ends[paw.rawValue]].b,before.bones[ends[paw.rawValue]].b))
                    }
                    for i in 0..<Rig.bones {
                        // Seen from the body, as the camera sees it.
                        let far = simd_distance(bones[i].b-body.origin,before.bones[i].b-Squirrel.Body(before.pose,flight:nil,bark:bark).origin)*480
                        if far > quick {(quick,worst) = (far,i)}
                    }
                }
                before = (pose,bones)
            }
        }
        print("At",speed,"m/s, steer",lean,": a planted paw slides",slid*1000,"mm, quickest bone",worst,quick,"m/s, deepest",sunk,deep*1000,"mm, limbs drawn out to",pulled.map {(100*$0).rounded()/100})
        expect(slid < 0.0006,"A planted paw slides","\(slid)")
        expect(quick < 4.5*max(2,speed),"A bone jumps","\(worst) \(quick)")
        expect(deep < 0.004,"A bone in the wood","\(deep)")
        expect(pulled.max()! < 1.45,"A limb is drawn out","\(pulled)")
    }

    static func main() throws {
        let folder = CommandLine.arguments[1]
        try skin(folder)
        if CommandLine.arguments.count < 3 {
            let bark = Bark(Bark(Bundle(path:folder)!),course:Forest(seed:7).tree(0))
            for speed: Float in [2,3,5,6.25] {for lean: Float in [0,1] {gait(bark,speed:speed,lean:lean)}}
        }
        print("\(checks-failures)/\(checks) body checks passed")
        exit(failures == 0 ? 0 : 1)
    }
}
