import Foundation
import simd

/// Intersect the actual root triangles with the displaced bark. The root of a
/// branch is the outline that matters during a grazing pass, even round the back.
@main
struct CollarChecks {
    static func main() {
        precondition(Bundle.main.url(forResource:"Height", withExtension:"bin") != nil)
        let bark = Bark()
        let grove = Grove(bark:bark)
        precondition(grove.collars.count == 12)
        var worst: Float = 0
        var count = 0
        for (limb, base) in grove.collars {
            func vertex(_ i: Int) -> SIMD3<Float> {
                let v = grove.wood.vertices[base+i].position
                return SIMD3(v.x,v.y,v.z)
            }
            func gap(_ p: SIMD3<Float>) -> Float {
                hypot(p.x,p.z) - bark.radius(atan2(p.x,p.z),p.y)
            }
            let row = Grove.collarSides + 1
            for k in 0..<Grove.collarSides {
                for m in 0..<8 {
                    let u = Float(m)/8
                    let a = vertex(k), b = vertex(k+1), c = vertex(k+row), d = vertex(k+row+1)
                    func sample(_ v: Float) -> SIMD3<Float> {
                        if u+v <= 1 { return a+(b-a)*u+(c-a)*v }
                        return d+(b-d)*(1-v)+(c-d)*(1-u)
                    }
                    precondition(gap(sample(0)) < 0 && gap(sample(1)) > 0)
                    var lo: Float = 0, hi: Float = 1
                    for _ in 0..<15 {
                        let v = (lo+hi)*0.5
                        if gap(sample(v)) < 0 { lo = v } else { hi = v }
                    }
                    let p = sample(hi)
                    let x = Climb.wrap(atan2(p.x,p.z) - limb.angle)/limb.halfWidth
                    let y = (p.y-limb.height)/limb.radius
                    let error = abs(hypot(x,y)-1) * max(limb.halfWidth*Course.radius,limb.radius)
                    worst = max(worst,error)
                    count += 1
                }
            }
            for side:Float in [-1,1] {
                // Shift both angles equally so a neutral climb runs exactly along the test line.
                for (delta, expected) in [(Float(0.16),Contact.clear),(0.14,.scrape),(0.04,.collision)] {
                    let at = Limb(height:limb.height,angle:side*(limb.halfWidth+delta),
                                  halfWidth:limb.halfWidth,radius:limb.radius)
                    var run = Climb(limbs:[at])
                    run.start()
                    var first: Contact?
                    while run.phase == .climbing && first == nil {
                        first = run.step(steer:0).first { $0 == .clear || $0 == .scrape || $0 == .collision }
                    }
                    precondition(first == expected, "unexpected contact at \(limb) on side \(side)")
                }
            }
        }
        print("Wood at bark",count,"samples / 72 passes, maximum ellipse deviation bound",worst*1000,"mm")
        precondition(worst < 0.003, "maximum metres \(worst)")
    }
}
