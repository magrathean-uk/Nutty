import Foundation
import simd

/// The leap between two trees, seen from the eye. It has to leave one bark and reach the next
/// without a jump, pass over the torn top and keep out of the wood. Build with
/// Sources/{World,Climb,Ascent,Forest,Paws,Oak,FindModels,Flight,Renderer}.swift.
@main @MainActor
struct FlightChecks {
    typealias V = SIMD3<Float>
    static var checks = 0, failures = 0
    static func expect(_ passed: Bool, _ what: String) {
        checks += 1
        if !passed {failures += 1;print("FAIL",what)}
    }

    static func main() throws {
        let bark = Bark(Bundle(path:CommandLine.arguments[1])!)
        guard bark.complete else {print("usage: flight <Assets>");exit(2)}
        let steps = Crossing.ticks
        var closest: Float = 9, over: Float = 9, fastest: Float = 0, sharpest: Float = 0
        for seed:UInt32 in 1...6 {
            let forest = Forest(seed:seed)
            for number in 0..<2 {
                let old = forest.tree(number), new = forest.tree(number+1)
                let from = Bark(bark,course:old), to = Bark(bark,course:new)
                let woods = [Grove(bark:from),Grove(bark:to)].map(near)
                for turn:Float in [-1.2,-0.4,0,0.7,1.2] {
                    let landing = Float(seed)*1.3+Float(number)*0.7
                    // Off the edge at the first pace, at full speed and boosted.
                    for speed in [Climb.Pace.first,Climb.Pace.full,Climb.Pace.full*Ascent.boostPace] {
                    let leap = Crossing(launch:.init(height:old.length,angle:landing+turn),
                                        landing:.init(height:Crossing.landingHeight,angle:landing),speed:speed)
                    let foot = Flight.offset(top:old.length,angle:landing)
                    func out(_ b: Bark, _ h: Climb.Hold) -> Float {b.stance(h.angle,h.height)+ViewPose.eyeOffset}
                    let far = (old:out(from,leap.launch),new:out(to,leap.landing))
                    var last: (eye: V, forward: V)?
                    for i in 0...steps {
                        let f = Flight(leap,progress:Float(i)/Float(steps),out:far)
                        let eye = f.arrived ? f.eye+foot : f.eye
                        if let last {
                            fastest = max(fastest,simd_distance(eye,last.eye)*120)
                            sharpest = max(sharpest,acos(min(1,simd_dot(last.forward,f.forward)))*120)
                        }
                        last = (eye,f.forward)
                        // Above the torn rim there is only air. Beside it the trunk keeps its distance.
                        if hypotf(eye.x,eye.z) < 0.36 {over = min(over,eye.y-old.length)}
                        for (points,shift) in zip(woods,[V.zero,foot]) {
                            for p in points where simd_distance_squared(p+shift,eye) < closest*closest {closest = simd_distance(p+shift,eye)}
                        }
                        if i == 0 {
                            let start = Course.radial(leap.launch.angle)*far.old+V(0,old.length,0)
                            expect(simd_distance(eye,start) < 0.0001 && f.reach == 0 && !f.arrived,"the leap starts where the climb ended")
                        }
                        if i == steps {
                            let end = Course.radial(landing)*far.new+V(0,Crossing.landingHeight,0)
                            expect(simd_distance(f.eye,end) < 0.001 && f.reach == 0 && f.arrived && simd_length(f.skyShift) < 0.001,"the leap ends where the climb begins")
                            let ahead = V(0,1,0)*cos(ViewPose.pitch)-Course.radial(landing)*sin(ViewPose.pitch)
                            expect(simd_distance(ahead,f.forward) < 0.001,"the eye looks up the new trunk")
                        }
                    }
                    }
                }
            }
        }
        print("Closest wood",closest,"m, least height over the rim",over,"m, fastest",fastest,"m/s, quickest look",sharpest,"rad/s")
        expect(closest > 0.075,"the eye goes through wood")
        expect(over > 0.24,"the eye clips the torn top")
        expect(fastest < 9.5 && sharpest < 5.5,"the leap jerks")
        print("\(checks-failures)/\(checks) flight checks passed")
        if failures > 0 {exit(1)}
    }

    /// Wood that the path can come near, thinned to what matters at a hand's width.
    static func near(_ grove: Grove) -> [V] {
        (grove.trunk.vertices.enumerated().filter {$0.offset%5 == 0}.map(\.element)+grove.wood.vertices).compactMap {
            let p = V($0.position.x,$0.position.y,$0.position.z)
            return hypotf(p.x,p.z) < 6.5 && p.y > 0.5 ? p : nil
        }
    }
}
