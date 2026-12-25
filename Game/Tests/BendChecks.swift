import Foundation
import simd

/// Trunks that bend, without a picture: do the lines keep to what TrunkLine.swift says of them, how fast does the
/// view tilt at full pace, is every row of limbs in sight as early as on a straight trunk, and does nothing that
/// can be seen fall outside the boxes that decide what is drawn. Tools/bend.sh runs it in a few seconds.
@main
struct BendChecks {
    typealias V = SIMD3<Float>
    nonisolated(unsafe) static var failed = 0
    static func expect(_ good: Bool, _ what: String) {
        if !good {failed += 1;print("FAILED:",what)}
    }
    static func degrees(_ x: Float) -> Float {x*180 / .pi}

    /// The frame of a view, as Renderer.parameters has it on an even trunk.
    static func frame(_ line: TrunkLine?, _ course: Course, _ h: Float, _ a: Float, behind: Bool, still: Bool = false) -> ForestFrame {
        let out = Course.radial(a), up = V(0,1,0), right = Course.tangent(a), pitch = behind ? ChaseView.pitch : ViewPose.pitch
        let look = up*cos(pitch)-out*sin(pitch), top = out*cos(pitch)+up*sin(pitch), aspect: Float = 1206/2622
        let chest = out*(Course.radius+0.055)+up*(h+0.025)
        let eye = behind ? chest-up*ChaseView.back+out*ChaseView.out : out*(Course.radius+ViewPose.eyeOffset)+up*h
        let fov = ViewPose.projectionScale(aspect:aspect), none = F4.zero, light = F4(OakSun.direction,0)
        var f = ForestFrame(eyeTime:F4(eye,0),rightX:F4(right,aspect*fov),upY:F4(top,fov),look:F4(look,0),light:light,left:none,right:none,
                            focus:none,feedback:none,grid:none,rootLeft:none,rootRight:none,sunX:none,sunY:none,breeze:none,skyShift:none,
                            sun:none,skylight:none,ground:none)
        f.clear = F4(chest,behind ? 1 : 0)
        f.grow(own:line,other:(nil,.zero),at:h,length:course.length,still:still,flying:false)
        return f
    }
    static func xyz(_ p: F4) -> V {V(p.x,p.y,p.z)}

    /// How much of the first metre of a limb can be seen, in fifths.
    static func seen(_ limb: Limb, _ f: ForestFrame) -> Int {
        let trunk = f.trunk(1), eye = xyz(f.eyeTime)
        return (0..<5).filter { k in
            let p = trunk.grown(Course.radial(limb.angle)*(0.42+0.2*Float(k))+V(0,limb.height,0)), d = p-eye, z = simd_dot(d,xyz(f.look))
            guard z > 0.05, abs(simd_dot(d,xyz(f.rightX))) < z*f.rightX.w, abs(simd_dot(d,xyz(f.upY))) < z*f.upY.w else {return false}
            for i in 1..<40 {
                let q = eye+d*(Float(i)/40), axis = trunk.at(q.y).place
                if hypotf(q.x-axis.x,q.z-axis.y) < 0.27 {return false}
            }
            return true
        }.count
    }

    static func main() {
        let began = Date()
        var courses = [(Course,TrunkLine)]()
        for seed: UInt32 in [1,3,7,11,19] {
            let forest = Forest(seed:seed)
            for n in 0..<4 {
                let course = forest.tree(n)
                if let line = TrunkLine.of(course) {courses.append((course,line))}
            }
        }
        print("Trees:",courses.count,String(format:"%.1f s",-began.timeIntervalSinceNow))

        // The lines.
        for kind in TreeKind.allCases {
            let own = courses.filter {$0.0.kind == kind}
            if own.isEmpty {continue}
            var lean: Float = 0, bend: Float = 0, aside: Float = 0, means = [Float]()
            for (course,line) in own {
                var most: Float = 0
                for i in 0..<Int(course.length*10) {
                    let h = Float(i)/10, now = line.at(h), then = line.at(h+0.1)
                    most = max(most,simd_length(now.tilt))
                    bend = max(bend,simd_length(then.tilt-now.tilt)*10)
                    aside = max(aside,simd_length(now.place))
                }
                lean = max(lean,most)
                means.append(degrees(atan(most)))
            }
            print(String(format:"%@  %d trees  steepest %.1f degrees  tightest %.2f degrees in a metre  furthest aside %.2f m",
                         "\(kind)",own.count,degrees(atan(lean)),degrees(bend),aside),"steepest of each",means.map {Int($0.rounded())})
            expect(degrees(atan(lean)) < 12.5,"\(kind) leans too far")
            expect(bend < TrunkLine.kink*1.05,"\(kind) bends too sharply")
            expect(aside < 2.2,"\(kind) wanders too far")
        }
        for (course,line) in courses {
            for h in [0,0.8,Crossing.landingHeight,3.4,course.length-1.9,course.length,course.length+3] {
                let at = line.at(h)
                expect(at.place == .zero && at.tilt == .zero,"not upright at \(h) of \(course.length)")
            }
        }

        // How fast the head turns against the wood, and how smoothly, at 60, 80 and 120 pictures in a second.
        for still in [false,true] {
            for rate: Float in [60,80,120] {
                var fastest: Float = 0, jerk: Float = 0
                for (course,line) in courses.prefix(10) {
                    var last: V?, speed: V?
                    var h: Float = 0.2
                    while h < course.length {
                        let f = frame(line,course,h,0.6,behind:true,still:still), look = xyz(f.look)
                        if let last {
                            let v = (look-last)*rate
                            fastest = max(fastest,simd_length(v))
                            if let speed {jerk = max(jerk,simd_length(v-speed))}
                            speed = v
                        }
                        last = look
                        h += 5/rate
                    }
                }
                print(String(format:"%@ at 5 m/s and %.0f Hz: the view tilts by at most %.2f degrees in a second, its pace changes by %.3f from one picture to the next",
                             still ? "Reduce Motion" : "Full motion",rate,degrees(fastest),degrees(jerk)))
                expect(degrees(fastest) < (still ? 1 : 3),"the view tilts too fast")
            }
        }

        // The eye against the bark: it must come no nearer than on a straight trunk.
        var nearest: Float = 9
        for (course,line) in courses {
            for i in 1..<Int(course.length) {for a: Float in [0,1.6,3.1,4.7] {
                let f = frame(line,course,Float(i),a,behind:true), trunk = f.trunk(1), eye = xyz(f.eyeTime), p = trunk.home(eye,at:eye.y)
                nearest = min(nearest,hypotf(p.x,p.z)-Course.radius)
            }}
        }
        print(String(format:"From behind the eye stays %.2f m off the bark. On a straight trunk it is %.2f m",nearest,0.055+ChaseView.out))
        expect(nearest > 0.25,"the eye comes too near the bark")

        // Neighbours. The next tree stands beside the whole of this one. Where it came nearer, its limbs would hang
        // before the eye.
        var closest: Float = 9
        for seed: UInt32 in [1,3,7,11,19] {
            let forest = Forest(seed:seed)
            for n in 0..<3 {
                let course = forest.tree(n), next = forest.tree(n+1)
                for angle: Float in [0,1.6,3.1,4.7] {
                    let foot = Flight.offset(top:course.length,angle:angle)
                    // Landed on, it no longer knows of the old tree. Nothing of it may move at that moment.
                    if let line = TrunkLine.of(next) {
                        var air = frame(nil,next,Crossing.landingHeight,0.6,behind:true), ground = air
                        air.grow(own:line,other:(TrunkLine.of(course),-foot),at:Crossing.landingHeight,length:next.length,still:false,flying:true)
                        ground.grow(own:line,other:(nil,.zero),at:Crossing.landingHeight,length:next.length,still:false,flying:false)
                        for i in 0...60 {
                            let y = Float(i)*0.5
                            expect(air.trunk(1).at(y).place == ground.trunk(1).at(y).place,"the new tree moves at \(y) m as the squirrel lands")
                        }
                    }
                    for i in 1..<Int(course.length/4) {
                        var f = frame(nil,course,Float(i)*4,0.6,behind:true)
                        f.grow(own:TrunkLine.of(course),other:(TrunkLine.of(next),foot),at:Float(i)*4,length:course.length,still:false,flying:false)
                        for up: Float in [0,8,16] where Float(i)*4+up < foot.y {
                            let y = Float(i)*4+up, a = f.trunk(1).stand(y).middle, b = f.trunk(2).stand(y).middle
                            closest = min(closest,simd_distance(a,b))
                        }
                    }
                }
            }
        }
        print(String(format:"Two neighbours come as near as %.2f m. Straight ones stand %.2f m apart",closest,Crossing.distance))
        expect(closest > Crossing.distance-0.5,"two trees lean into each other")

        // Rows. How far below one can two fifths of the first metre of its front limb be seen?
        for behind in [true,false] {
            var sums: SIMD2<Double> = .zero, count = 0.0, late = 0, least: Float = 99, worst = "", early = [Float]()
            for (course,line) in courses {
                for limb in course.limbs where limb.height > 9 {
                    for off: Float in [-0.5,0,0.5] {
                        func sight(_ line: TrunkLine?) -> Float {
                            // From close by outwards, as long as it stays in view.
                            var d: Float = 1.2
                            while d < 10.2 && seen(limb,frame(line,course,limb.height-d-0.2,limb.angle+off,behind:behind)) >= 2 {d += 0.2}
                            return d
                        }
                        let bent = sight(line), straight = sight(nil)
                        sums += SIMD2(Double(straight),Double(bent))
                        count += 1
                        early.append(bent)
                        if bent < min(straight,8.2) {late += 1}
                        if bent < least {(least,worst) = (bent,"\(course.kind) row at \(limb.height), \(off)")}
                    }
                }
            }
            early.sort()
            print(String(format:"%@: a row is in view from %.2f m on a straight trunk, %.2f m on a bent one. Later than 8.2 m: %d of %.0f. Latest %.1f m (%@), one in twenty by %.1f m",
                         behind ? "From behind" : "Through its eyes",sums.x/count,sums.y/count,late,count,least,worst,early[early.count/20]))
            if behind {expect(late*50 < Int(count),"rows come into view too late")}
        }

        // Boxes. Any place within one must lie in the box that stands for it.
        var random = CanopySeed(), tried = 0
        func between(_ a: Float, _ b: Float) -> Float {a+(b-a)*random.next()}
        for (course,line) in courses.prefix(8) {
            for _ in 0..<150 {
                let h = between(3,course.length-3), f = frame(line,course,h,between(0,6),behind:random.next() < 0.5)
                let trunk = f.trunk(1), volume = ClipVolume(f,shadow:false)
                let half = V(between(0.02,0.7),between(0.02,0.9),between(0.02,0.7)), a = between(0,6.3), r = between(0,4.5)
                let centre = Course.radial(a)*r+V(0,h+between(-4,14),0), box = trunk.box(centre,half), eye = xyz(f.eyeTime)
                let hidden = volume.screened(box.centre,box.half,by:1,below:course.length)
                for _ in 0..<12 {
                    let p = centre+half*V(between(-1,1),between(-1,1),between(-1,1)), q = trunk.grown(p), off = abs(q-box.centre)-box.half
                    expect(max(off.x,max(off.y,off.z)) < 0.001,"a place lies outside its box by \(off)")
                    tried += 1
                    guard hidden else {continue}
                    // Said to be behind the trunk: then the line of sight has to go through it.
                    let through = (1..<400).contains {i in
                        let s = eye+(q-eye)*(Float(i)/400), axis = trunk.at(s.y).place
                        return hypotf(s.x-axis.x,s.z-axis.y) < 0.235
                    }
                    expect(through,"left out, but in sight past the trunk")
                }
            }
        }
        print("Places tried in boxes:",tried)
        print(failed == 0 ? "All good" : "\(failed) FAILED",String(format:"in %.1f s",-began.timeIntervalSinceNow))
        exit(failed == 0 ? 0 : 1)
    }
}
