import Foundation
import simd

/// The joints of limbs, on forty trees of each kind: the web that a trunk builds round the foot of a limb takes no room
/// where the squirrel may be, the foot stays on the oval that the rules know, one skin goes over into the other without a
/// step, and the eye keeps its distance. Each tree is the first forty metres of one in a wood, for the rest is the same.
/// Built with CHECK_COLLARS. As a second word it takes one kind, so that the kinds can run side by side.
@main
struct JointChecks {
    typealias V = SIMD3<Float>
    static func main() {
        let scans = Bark(Bundle(path:CommandLine.arguments[1])!), wanted = CommandLine.arguments.dropFirst(2).first
        precondition(scans.complete)
        var bad = 0
        func expect(_ good: Bool, _ what: String) {if !good {bad += 1;print("FAIL",what)}}
        for kind in TreeKind.allCases where wanted == nil || "\(kind)" == wanted! {
            var most: Float = 0, place = ""
            var joints = 0, web: Float = 0, stray: Float = 0, over: Float = 0, eye: Float = 9, bare: Float = 9, off: Float = 0, gap: Float = 9, lit: Float = 1, step: Float = 0
            let began = Date()
            for number in 0..<40 {
                let whole = Forest(seed:UInt32(1+number/8)).tree(1+number%8)
                var course = Course(length:40,limbs:whole.limbs.filter {$0.height < 38},sideLimbs:whole.sideLimbs.filter {$0.height < 38})
                (course.top,course.barkTurn,course.stand,course.seed,course.ground) = (.broken,whole.barkTurn,whole.stand,whole.seed,whole.ground)
                // Each kind has stretches of the wood where it grows. Elsewhere no seed would ever draw it.
                course.stand = kind == .pine ? 1 : kind == .birch ? 2 : kind == .oak ? number%3 : 0
                var tries = 0
                while course.kind != kind {(course.seed,tries) = (course.seed &+ 1,tries+1);precondition(tries < 10_000,"no \(kind) grows here")}
                let bark = Bark(scans,course:course), grove = Grove(bark:bark), row = Grove.collarSides+1
                func corner(_ i: Int) -> V {let p = grove.wood.vertices[i].position;return V(p.x,p.y,p.z)}
                func inside(_ limb: Limb, _ angle: Float, _ height: Float) -> Float {
                    hypotf(Climb.wrap(angle-limb.angle)/limb.halfWidth,(height-limb.height)/limb.radius)
                }
                for (limb,base) in grove.collars {
                    joints += 1
                    // What the web adds to the bark outside of the oval.
                    for i in 0..<48 {
                        for d: Float in [1.001,1.05,1.1,1.2,1.35,1.5,1.7,1.9,2.2] {
                            let t = Float(i)/48*2 * .pi
                            web = max(web,bark.web(limb.angle+cos(t)*d*limb.halfWidth,limb.height+sin(t)*d*limb.radius))
                        }
                    }
                    for k in 0..<Grove.collarSides {
                        // The foot stands on the oval.
                        for j in 0...1 {
                            let p = corner(base+j*row+k)
                            stray = max(stray,abs(inside(limb,atan2(p.x,p.z),p.y)-1)*limb.radius)
                        }
                        for j in 1...Grove.shoulderEnd {
                            let p = corner(base+j*row+k), angle = atan2(p.x,p.z), high = hypotf(p.x,p.z)-bark.radius(angle,p.y)
                            // As high as an animal is over the bark, no wood of the limb is further out than its foot.
                            if high < 0.08 && inside(limb,angle,p.y) > 1.002 {
                                over = max(over,high)
                                let out = (inside(limb,angle,p.y)-1)*limb.radius
                                if out > most {(most,place) = (out,"by mm \(out*1000) at ring \(j) side \(k) high \(high*1000)")}
                            }
                            if j <= Grove.bendEnd {gap = min(gap,high)}
                        }
                        // Bark and limb look the same way where they meet, and the skin does not fold.
                        let foot = corner(base+row+k), n = bark.normal(atan2(foot.x,foot.z),foot.y), m = grove.wood.vertices[base+row+k].normal
                        lit = min(lit,simd_dot(n,V(m.x,m.y,m.z)))
                        for j in 1..<Grove.shoulderEnd {
                            let a = grove.wood.vertices[base+j*row+k].normal, b = grove.wood.vertices[base+(j+1)*row+k].normal
                            step = max(step,acos(min(1,simd_dot(V(a.x,a.y,a.z),V(b.x,b.y,b.z)))))
                        }
                    }
                    // The eye right beside the limb, where the body only just clears it, and the wood round about.
                    let near = (base..<(base+20*row)).map(corner)
                    for i in 0..<24 {
                        // The rules know the body as a box, so its middle goes round the oval grown by one.
                        let t = (Float(i)+0.5)/24*2 * .pi, wide = Climb.Tuning.bodyHalfWidth, long = Climb.Tuning.bodyHalfLength
                        let angle = limb.angle+cos(t)*limb.halfWidth+copysign(wide,cos(t)), height = limb.height+sin(t)*limb.radius+copysign(long,sin(t))
                        let at = Course.radial(angle)*(bark.stance(angle,height)+ViewPose.eyeOffset)+V(0,height,0)
                        for p in near {eye = min(eye,simd_distance(p,at))}
                        for y in -4...4 {for x in -4...4 {bare = min(bare,simd_distance(bark.point(angle+Float(x)*0.05,height+Float(y)*0.02),at))}}
                    }
                    off = max(off,abs(corner(base+row).y-corner(base+row+Grove.collarSides).y))
                }
            }
            print(kind,"joints",joints,"web outside the oval at most mm",web*1000,"foot off the oval mm",stray*1000,"limb outside it up to mm",over*1000,place,
                  "least over the trunk mm",gap*1000,"eye from the limb m",eye,"and from the bark",bare,"normals at the foot",lit,"largest turn from ring to ring",step,"seconds",Date().timeIntervalSince(began))
            expect(joints > 400,"too few joints")
            expect(web < 0.020,"the web takes room from the squirrel")
            expect(stray < 0.003 && off < 0.0001,"the foot has left the oval of the rules")
            expect(over < 0.020,"the limb stands out over its foot")
            expect(gap > 0,"the web is buried in the trunk")
            // The squirrel's own eye, where its body only just clears a limb. Before there was a web a limb came as near as
            // 90.4 mm. The camera behind it has its 10 cm in FlightChecks.
            expect(min(eye,bare) > 0.0904,"the web brings wood nearer to the eye than it was")
            expect(lit > 0.999 && step < 0.75,"the skin has an edge")
        }
        print(bad == 0 ? "Joint checks passed" : "\(bad) joint checks failed")
        exit(bad == 0 ? 0 : 1)
    }
}
