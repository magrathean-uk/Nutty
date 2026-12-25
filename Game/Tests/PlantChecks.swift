import Foundation
import simd

/// Standalone paw contact checks. Nothing is drawn or played:
///   swiftc -O -swift-version 6 -parse-as-library Sources/{World,Climb,Paws,Oak,FindModels,Flight,Ascent,Forest,Renderer}.swift \
///       Sources/SampleRun.swift Tests/PlantChecks.swift -o <out> && <out> Assets
/// The folder holds Height.bin. Every run is viewed eight times per simulation step.
@main @MainActor
struct PlantChecks {
    static var checks = 0, failures = 0
    static func expect(_ condition: Bool, _ message: String, line: Int = #line) {
        checks += 1
        if !condition { failures += 1; print("FAIL line \(line): \(message)") }
    }

    static let views = 8
    static let routes: [(name: String, limbs: Bool, steer: (Int) -> Float)] = [
        ("straight", false, { _ in 0 }),
        ("full right", false, { _ in 1 }),
        ("full left", false, { _ in -1 }),
        ("reversals", false, { $0 % 120 < 60 ? 1 : -1 }),
        ("quick reversals", false, { $0 % 40 < 20 ? 1 : -1 }),
        ("late right", false, { $0 < 60 ? 0 : 1 }),
        ("late left", false, { $0 < 60 ? 0 : -1 }),
        ("winning", true, traceSteer),
        ("impact", true, { _ in 0 })
    ]

    static func main() {
        guard CommandLine.arguments.count > 1, let bundle = Bundle(path: CommandLine.arguments[1]),
              bundle.url(forResource: "Height", withExtension: "bin") != nil else {
            print("usage: plant <folder with Height.bin>"); exit(2)
        }
        rest()
        opening()
        reactions()
        for route in routes {
            follow(route.name, route.limbs ? Climb() : Climb(limbs: []), route.steer)
        }
        // Clips a limb in mid-turn, which stops the turn dead.
        let limb = Limb(height: 6, angle: 1.3, halfWidth: 0.4, radius: 0.15)
        var scrapes = 0
        for start in stride(from: 400, through: 560, by: 4) {
            scrapes += follow("scrape \(start)", Climb(limbs: [limb]), { $0 >= start && $0 < start + 90 ? 1 : 0 }, quiet: true)
        }
        print("scrapes met in a turn: \(scrapes)")
        expect(scrapes > 0, "some timed turns scrape")
        display()
        steadyPose()
        clearances(Bark(bundle))
        print("\(checks - failures)/\(checks) checks passed")
        exit(failures == 0 ? 0 : 1)
    }

    /// A culling cutoff can introduce a snap even before the root is
    /// close enough for a paw to touch it. Move a nominal grip in 1 mm
    /// increments through the full approach to every outer shoulder.
    static func opening() {
        var worst:Float = 0
        var pairs = 0
        for limb in Course.limbs+Course.sideLimbs {
            for side:Float in [-1,1] {
                let angle = limb.angle + side*limb.halfWidth
                var last = angle
                for mm in 260...500 {
                    let grip = Climb.Hold(height:limb.height-Float(mm)*0.001,angle:angle)
                    let p = grip.braced(side,against:[limb])
                    if mm>260 {
                        worst = max(worst,abs(last-p.angle)*Course.radius)
                        pairs += 1
                    }
                    last = p.angle
                }
            }
        }
        print("Outer approach",pairs,"steps, worst change per vertical mm",worst*1000,"mm")
        expect(pairs>5000 && worst<0.00025,"smooth approach before contact")
    }

    static func reactions() {
        var peaks = [Float]()
        for severe in [false,true] {
            for side: Float in [-1,1] {
                let bough = Limb(height:3.6,angle:side * (severe ? 0.18 : 0.50),halfWidth:0.4,radius:0.15)
                var climb = Climb(limbs:[bough])
                climb.start()
                var before = climb
                for _ in 0..<500 where climb.blow == nil {
                    before = climb
                    _ = climb.step(steer:0)
                }
                guard let event = climb.blow else {expect(false,"missing contact");continue}
                expect(event.fatal == severe && side*event.side > 0,"impact side and type")
                expect(event.time >= before.elapsed-1e-6 && event.time <= climb.elapsed,"sub-step time")
                expect(abs(event.lostSpeed - (1.5-climb.speed)) < 0.00001,"velocity loss")
                expect(ViewPose(from:before,to:climb,blend:0).reaction == .zero,"no early camera response")
                var peak: Float = 0, peakTilt: Float = 0
                var fixed = true, calm = true, aimed = true, pace: Float = 0
                for tick in 0...72 {
                    let tail: Float = severe ? Float(tick)/120 : 0
                    let pose = ViewPose(run:climb,tail:tail)
                    let steady = ViewPose(run:climb,tail:tail,reduced:true)
                    let r = pose.reaction
                    fixed = fixed && (pose.paw(-1) == steady.paw(-1)) && (pose.paw(1) == steady.paw(1))
                        && pose.height == steady.height && pose.angle == steady.angle
                    calm = calm && steady.reaction == .zero && (tick < 45 || r == .zero)
                    aimed = aimed && r.x*side <= 0 && r.y <= 0 && r.z >= 0 && r.w >= 0
                    let metres = simd_length(SIMD3(r.x,r.y,r.z))
                    if metres > peak {peak = metres; pace = Float(tick)/120}
                    peakTilt = max(peakTilt,r.w)
                    if !severe {_ = climb.step(steer:0)}
                }
                print(severe ? "hit" : "brush",side,"peak mm",peak*1000,"pitch degrees",peakTilt*180/Float.pi,"s",pace)
                expect(fixed,"paws and steering independent of reaction")
                expect(calm && aimed,"damped away from obstacle and reduced motion respected")
                expect(peak > 0.002 && peak < 0.013 && peakTilt < 0.022,"bounded response")
                expect((0.015...0.05).contains(pace),"early peak")
                peaks.append(peak)
                climb.start()
                expect(climb.blow == nil && ViewPose(run:climb).reaction == .zero,"clean retry")
            }
        }
        if peaks.count == 4 {
            expect(abs(peaks[0]-peaks[1]) < 1e-6 && abs(peaks[2]-peaks[3]) < 1e-6,"mirrored response")
            expect(peaks[2] > peaks[0]*1.7,"hits more pronounced than brushes")
        }
    }

    /// The still framing before the paws were anchored: stride 0.045 of the former gait.
    static func rest() {
        let pose = ViewPose(run: Climb())
        let left = pose.paw(-1), right = pose.paw(1)
        expect(abs(left.height - 0.0745) < 0.0005 && abs(left.lift - 0.0114) < 0.0005, "left rests where it did, \(left)")
        expect(abs(left.angle + 0.0388 / 0.3) < 0.002, "left rests as wide as it did")
        expect(abs(right.height - 0.1154) < 0.0005 && right.lift == 0, "right rests where it did, \(right)")
        expect(abs(right.angle - 0.034 / 0.3) < 0.002, "right rests as wide as it did")
        var started = Climb()
        started.start()
        expect(ViewPose(run: started).paw(-1) == left && ViewPose(run: started).paw(1) == right, "starting moves neither paw")
    }

    /// Returns the number of scrapes.
    @discardableResult
    static func follow(_ name: String, _ climb: Climb, _ steer: (Int) -> Float, quiet: Bool = false) -> Int {
        var run = climb
        run.start()
        var tick = 0, scrapes = 0, plants = 0
        var edges = true, planted = true, grounded = true
        var fastest: Float = 0, sharpest: Float = 0, landing: Float = 0
        var last = [ViewPose(run: run).paw(-1), ViewPose(run: run).paw(1)]
        var speeds: [SIMD3<Float>] = [.zero, .zero]
        var lowest: Float = 1, highest: Float = -1
        while run.phase == .climbing && tick < 4000 {
            let previous = run
            let contacts = run.step(steer: steer(tick))
            tick += 1
            scrapes += contacts.filter { $0 == .scrape }.count
            edges = edges && contacts.contains(.left) == (run.leftHold != previous.leftHold)
                && contacts.contains(.right) == (run.rightHold != previous.rightHold)
            for view in 1...views {
                let pose = ViewPose(from: previous, to: run, blend: Float(view) / Float(views))
                for (i, side) in [Float(-1), 1].enumerated() {
                    let paw = pose.paw(side)
                    let cycle = pose.stride + (i == 0 ? 0.5 : 0), phase = cycle - floor(cycle)
                    let hold = i == 0 ? run.leftHold : run.rightHold
                    let landed = i == 0 ? contacts.contains(.left) : contacts.contains(.right)
                    let firstHalf = i == 0 && pose.stride < 0.5
                    if phase < Climb.Gait.loaded - 1e-4 && !firstHalf {
                        // Bit for bit, from the very contact.
                        planted = planted && paw.height == hold.height && paw.angle == hold.angle
                        grounded = grounded && paw.lift == 0
                        if landed && view == views { plants += 1 }
                    }
                    let dt = Climb.Tuning.dt / Float(views)
                    let speed = SIMD3((paw.angle - last[i].angle) * Course.radius, paw.height - last[i].height,
                                      paw.lift - last[i].lift) / dt
                    fastest = max(fastest, simd_length(speed))
                    if phase > 0.98 { landing = max(landing, simd_length(SIMD2(speed.x, speed.y))) }
                    if run.phase == .climbing { sharpest = max(sharpest, simd_distance(speed, speeds[i])) }
                    speeds[i] = speed
                    last[i] = paw
                    lowest = min(lowest, paw.height - pose.height)
                    highest = max(highest, paw.height - pose.height)
                }
            }
        }
        expect(edges, "\(name): holds change exactly on their own grip sounds")
        expect(planted && grounded, "\(name): loaded paws do not move at all")
        expect(plants > 3, "\(name): paws land")
        // The body climbs at 1.5 m/s. A returning paw needs under twice that; a jump of
        // 2 mm between views would read as 1.9 m/s more.
        expect(fastest < 3.6, "\(name): no teleport, \(fastest) m/s")
        expect(lowest > 0.03 && highest < 0.18, "\(name): paws stay in reach, \(lowest)...\(highest) m")
        if !quiet {
            print(String(format: "%@: %d plants, paw peak %.2f m/s, change between views %.2f, last 2%% before contact %.2f, reach %.3f...%.3f m",
                         name, plants, fastest, sharpest, landing, lowest, highest))
        }
        return scrapes
    }

    /// The same accumulator as Session.draw at common and uneven frame rates, with pauses and a retry.
    static func display() {
        for rate in [30.0, 59.94, 75, 120, 144] {
            var run = Climb(limbs: []), previous = run
            run.start()
            previous = run
            var debt = 0.0, frame = 0, retried = false
            var last = ViewPose(run: run), smooth = true, forward = true, held = true
            while run.phase != .summit {
                frame += 1
                let delta = (frame % 7 == 0 ? 1.6 : 1) / rate
                debt += delta
                while debt >= 1.0 / 120 && run.phase == .climbing {
                    debt -= 1.0 / 120
                    previous = run
                    _ = run.step(steer: sin(Float(run.elapsed) * 2))
                }
                let pose = ViewPose(from: previous, to: run, blend: run.phase == .climbing ? Float(min(debt * 120, 1)) : 1)
                let limit = Float(delta + 1.0 / 120) * 3.6 + 1e-4
                smooth = smooth && gap(last, pose) < limit
                forward = forward && pose.height >= last.height
                last = pose
                if frame % 53 == 0 {
                    run.pause()
                    let frozen = ViewPose(from: previous, to: run, blend: 1)
                    smooth = smooth && gap(last, frozen) < 3.6 / 120 + 1e-4
                    _ = run.step(steer: 1)
                    held = held && gap(frozen, ViewPose(from: previous, to: run, blend: 1)) == 0
                    run.resume()
                    previous = run
                    debt = 0
                    let resumed = ViewPose(from: previous, to: run, blend: 0)
                    held = held && gap(frozen, resumed) == 0
                    last = resumed
                }
                if frame == 200 && !retried {
                    retried = true
                    run.pause()
                    run.start()
                    previous = run
                    debt = 0
                    last = ViewPose(from: previous, to: run, blend: 0)
                    held = held && gap(last, ViewPose(run: Climb())) == 0
                }
            }
            expect(smooth && forward, "\(rate) Hz: drawn paws never jump")
            expect(held, "\(rate) Hz: pause, resume and retry hold the paws")
        }
    }

    static func gap(_ a: ViewPose, _ b: ViewPose) -> Float {
        [Float(-1), 1].map { side in
            let p = a.paw(side), q = b.paw(side)
            return simd_length(SIMD3((p.angle - q.angle) * Course.radius, p.height - q.height, p.lift - q.lift))
        }.max()!
    }

    /// The five-value initialiser, used for stills, agrees with a real steady climb.
    static func steadyPose() {
        for steer: Float in [0, 1, -1] {
            var run = Climb(limbs: [])
            run.start()
            var worst: Float = 0
            for tick in 0..<900 {
                _ = run.step(steer: steer)
                let still = ViewPose(height: run.height, angle: run.angle, stride: run.stride, time: run.elapsed, turning: run.angularVelocity)
                if tick > 400 { worst = max(worst, gap(still, ViewPose(run: run))) }
            }
            expect(worst < 0.001, "steady stills match the run at steer \(steer), \(worst) m")
        }
    }

    /// Broad clearance against the eye and between arms. The vertex shader also
    /// conforms the tips to individual triangles, measured in a separate Metal check.
    static func clearances(_ bark: Bark) {
        let sides: [Float] = [-1, 1]
        // Skin, claws and the tips of the hair, each with the bone that carries it.
        let points = sides.map { side -> [(at: SIMD4<Float>, bone: Int)] in
            let vertices = Paws.make(side: side).vertices, grown = Paws.coat(side: side), locks = grown.short+grown.long
            return stride(from:0,to:vertices.count,by:5).map {
                (SIMD4(vertices[$0].position.x,vertices[$0].position.y,vertices[$0].position.z,1),Int(vertices[$0].uvAux.x)&31)
            } + stride(from:0,to:locks.count,by:7).map {
                let s = locks[$0], root = SIMD3(Float(s.x),Float(s.y),Float(s.z))/32767*SquirrelRig.room
                let tip = SIMD3(Float(s.tipX),Float(s.tipY),Float(s.tipZ))/32767*SquirrelRig.reach
                return (SIMD4(root+tip,1),Int(s.bones&31))
            }
        }
        for route in routes where route.name != "impact" {
            var run = route.limbs ? Climb() : Climb(limbs: [])
            run.start()
            var nearest: Float = 1, apart: Float = 1, when = 0, tick = 0
            var seen = 0, looks = 0, loadedSeen = 0, loadedLooks = 0
            while run.phase == .climbing {
                _ = run.step(steer: route.steer(tick))
                tick += 1
                guard tick % 3 == 0 else { continue }
                let pose = ViewPose(run: run)
                let radial = Course.radial(pose.angle), up = SIMD3<Float>(0, 1, 0)
                let eye = radial * (bark.stance(pose.angle, pose.height) + ViewPose.eyeOffset) + up * pose.height
                let look = up * cos(ViewPose.pitch) - radial * sin(ViewPose.pitch)
                let top = radial * cos(ViewPose.pitch) + up * sin(ViewPose.pitch)
                // The arms as the game bends them for this pose, without a branch beside them.
                func grip(_ side: Float) -> SIMD4<Float> {
                    let paw = pose.paw(side)
                    return SIMD4(paw.angle,paw.height,bark.radius(paw.angle,paw.height),paw.lift)
                }
                let none = SIMD4<Float>.zero, right = Course.tangent(pose.angle)
                let frame = ForestFrame(eyeTime:SIMD4(eye,pose.time),rightX:SIMD4(right,1),upY:SIMD4(top,1),look:SIMD4(look,0),light:none,
                    left:grip(-1),right:grip(1),focus:none,feedback:SIMD4(pose.angle,bark.stance(pose.angle,pose.height),1/Course.radius,0),
                    grid:none,rootLeft:none,rootRight:none,sunX:none,sunY:none,breeze:none,skyShift:none,sun:none,skylight:none,ground:none)
                let arms = sides.map {ArmPose(frame,side:$0,radius:ArmPose.wood(bark))}, rows = zip(arms,sides).map {$0.rows(side:$1)}
                for (i, side) in sides.enumerated() {
                    for p in points[i] {
                        let m = p.bone*3, q = SIMD3(simd_dot(rows[i][m],p.at),simd_dot(rows[i][m+1],p.at),simd_dot(rows[i][m+2],p.at))
                        nearest = min(nearest, simd_distance(q, eye))
                    }
                    // The pad of the longest finger.
                    let d = arms[i].bones[Paws.finger(2,2)].b - eye, depth = simd_dot(d, look), fov = ViewPose.projectionScale(aspect:9.0/19.5)
                    let half = depth * fov
                    let inside = depth > 0 && abs(simd_dot(d, top)) < half
                        && abs(simd_dot(d, Course.tangent(pose.angle))) < half * 9 / 19.5
                    looks += 1
                    if inside { seen += 1 }
                    if pose.paw(side).lift == 0 { loadedLooks += 1; if inside { loadedSeen += 1 } }
                }
                // Along each arm, from the shoulder to the knuckles.
                func arm(_ side: Float) -> [SIMD3<Float>] {
                    let bones = arms[side < 0 ? 0 : 1].bones
                    return [0,0.25,0.5,0.75,1].flatMap {t in (0..<3).map {bones[$0].a+(bones[$0].b-bones[$0].a)*t}}
                }
                for a in arm(-1) { for b in arm(1) where simd_distance(a, b) < apart { apart = simd_distance(a, b); when = tick } }
            }
            let share = Float(seen) / Float(looks), loaded = Float(loadedSeen) / Float(loadedLooks)
            print(String(format: "%@: nearest fur to eye %.1f mm, arms apart %.1f mm at step %d, toes in a phone's picture %.0f%%, loaded %.0f%%",
                         route.name, nearest * 1000, apart * 1000, when, share * 100, loaded * 100))
            expect(nearest > 0.02, "\(route.name): paws stay off the near plane")
            expect(apart > 0.030, "\(route.name): paws do not cross")
            // The former gait showed 77% and 84% at worst, on the same routes.
            expect(share > 0.82 && loaded > 0.94, "\(route.name): toes stay in the picture")
        }
    }
}
