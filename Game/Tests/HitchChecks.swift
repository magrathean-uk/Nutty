import MetalKit
import Foundation

/// What a new tree and an old one cost the thread that draws. The frames go through the game's own
/// presentation, sixty a second without a window. A tree is taken in, drawn, leapt to, and the old one is
/// let go, over and over. Each frame says how long it held the thread and how long until its picture was
/// there. It is done once as the game does it and once with the tree not made ready beforehand.
@main
struct HitchChecks {
    /// Steps of the eye from picture to picture over a whole tree and a leap, with the game's own frame clock
    /// and work that begins unevenly. A step that is longer or shorter than those beside it is a jerk.
    static func even(_ renderer: Renderer, _ gpu: MTLDevice) throws {
        let forest = Forest(seed:7), trees = [forest.tree(0),forest.tree(1),forest.tree(2)]
        for course in trees {renderer.keep(trees,adding:try OakModel(gpu,bark:Bark(renderer.bark,course:course)))}
        for hz in [60,80,120] {
            for behind in [true,false] {
                var run = Ascent(.endless,seed:7), last = run, slots = FrameSlots(), debt = 0.0, before = 0.0, i = 0
                var eyes = [(time: Double, eye: SIMD3<Float>, what: String)](), foot = SIMD3<Float>.zero, landed: Double?
                run.start()
                let period = 1/Double(hz)
                while run.phase == .climbing && landed.map({Double(i)*period < $0+1}) ?? true {
                    let opened = 1+Double(i)*period, luck = 0.5+0.5*sin(Double(i)*1.731)*sin(Double(i)*0.37)
                    let now = slots.moment(opened:opened,closes:opened+period,now:opened+0.0002+0.004*luck)
                    if before > 0 {debt += now-before}
                    before = now
                    while debt >= 1/120.0 && run.phase == .climbing {
                        debt -= 1/120.0
                        last = run
                        let news = run.step(steer:AuditDriver.steer(run,lapses:false))
                        if news.contains(.landed), let angle = last.crossingAngle {
                            foot += Flight.offset(top:last.climb.course.length,angle:angle)
                            landed = landed ?? Double(i)*period
                        }
                    }
                    var p = ViewPose(from:last,to:run,blend:Float(min(1,debt*120)))
                    p.chase = behind ? 1 : 0
                    var origin = foot
                    if let air = p.crossing, air.progress >= Flight.rebase, let next = p.next {origin += Flight.offset(top:p.course.length,angle:next.angle)}
                    let e = renderer.parameters(p,aspect:0.46).eyeTime
                    eyes.append((Double(i)*period,SIMD3(e.x,e.y,e.z)+origin,p.crossing != nil ? "leap" : run.slip != nil ? "slip" : "climb"))
                    i += 1
                }
                var worst = [(jerk: Float, time: Double, what: String)]()
                for k in 1..<eyes.count-1 {
                    let jerk = simd_length(eyes[k+1].eye-2*eyes[k].eye+eyes[k-1].eye)
                    worst.append((jerk*1000,eyes[k].time,eyes[k].what))
                }
                let sorted = worst.map(\.jerk).sorted()
                let top = worst.sorted {$0.jerk > $1.jerk}.prefix(6)
                print(String(format:"Eye at %d Hz %@: change of step p50 %.2f mm, p99 %.2f mm, worst",hz,behind ? "behind" : "eyes  ",sorted[sorted.count/2],sorted[sorted.count*99/100]),
                      top.map {String(format:"%.1f mm at %.2f %@",$0.jerk,$0.time,$0.what)}.joined(separator:", "))
            }
        }
    }

    @MainActor static func main() throws {
        guard let gpu = MTLCreateSystemDefaultDevice() else {throw Renderer.Failure.noDevice}
        Thread.current.qualityOfService = .userInteractive
        func ms(_ seconds: Double) -> String {String(format:"%.2f",seconds*1000)}
        var began = CACurrentMediaTime()
        let renderer = try Renderer(device:gpu)
        print("Renderer",ms(CACurrentMediaTime()-began),"ms")
        began = CACurrentMediaTime()
        try renderer.rehearse()
        print("Rehearsal",ms(CACurrentMediaTime()-began),"ms on the loading thread")
        began = CACurrentMediaTime()
        let presenter = try Presentation(renderer)
        print("Presentation",ms(CACurrentMediaTime()-began),"ms,",presenter.driver)
        let w = 1206, h = 2622
        func surface(_ format: MTLPixelFormat) -> MTLTexture {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:format,width:w,height:h,mipmapped:false)
            d.usage = .renderTarget
            d.storageMode = .private
            return gpu.makeTexture(descriptor:d)!
        }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = surface(Renderer.colourFormat)
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        pass.depthAttachment.texture = surface(.depth32Float)
        pass.depthAttachment.loadAction = .clear
        pass.depthAttachment.storeAction = .dontCare
        pass.depthAttachment.clearDepth = 1
        try even(renderer,gpu)
        let done = DispatchSemaphore(value:0)
        /// Seconds on this thread, and until the picture is there.
        func frame(_ pose: ViewPose) throws -> (Double,Double) {
            let start = CACurrentMediaTime()
            _ = try presenter.submit(pose,into:pass,drawable:nil,displayLink:false,rate:60,limitDuration:false) {_ in done.signal()}
            let held = CACurrentMediaTime()-start
            done.wait()
            let there = CACurrentMediaTime()-start
            Thread.sleep(forTimeInterval:max(0,1/60.0-there))
            return (held,there)
        }
        let forest = Forest(seed:7), courses = (0..<7).map(forest.tree)
        func model(_ i: Int, ready: Bool) -> OakModel {
            // Grown as in the game, on another thread.
            var made: OakModel?
            let bark = Bark(renderer.bark,course:courses[i])
            DispatchQueue.global(qos:.userInitiated).sync {made = try? OakModel(gpu,bark:bark)}
            if !ready {made!.residency = nil}
            return made!
        }
        func pose(_ i: Int, _ height: Float, next: Int? = nil) -> ViewPose {
            var p = ViewPose(height:height,angle:0.3,stride:height/0.42,time:height/5)
            (p.course,p.boughs,p.chase,p.tree,p.wood,p.climbed) = (courses[i],courses[i].boughs,1,i,7,Float(i)*18+height/3)
            if let next {p.next = (courses[next],0.2,1)}
            return p
        }
        var usual = [Double](), first = [Bool:[(Double,Double)]](), free = [Double]()
        renderer.keep([courses[0]],adding:model(0,ready:true))
        for i in 0..<40 {let f = try frame(pose(0,3+Float(i)*0.08));if i >= 10 {usual.append(f.0)}}
        for i in 0..<6 {
            let ready = i%2 == 0, new = model(i+1,ready:ready)
            renderer.keep([courses[i],courses[i+1]],adding:new)
            let base = courses[i].length-2
            first[ready,default:[]].append(try frame(pose(i,base,next:i+1)))
            for k in 1..<20 {usual.append(try frame(pose(i,base+Float(k)*0.05,next:i+1)).0)}
            renderer.keep([courses[i+1]])
            var most = 0.0
            for k in 0..<20 {most = max(most,try frame(pose(i+1,2+Float(k)*0.08)).0)}
            free.append(most)
        }
        // The last hand on a tree, on this thread, as it was before.
        var lone: OakModel? = model(1,ready:true)
        began = CACurrentMediaTime()
        lone = nil
        let dropped = CACurrentMediaTime()-began
        _ = lone
        usual.sort()
        let p99 = usual[usual.count*99/100]
        print("A usual frame holds the thread",ms(usual[usual.count/2]),"ms, p99",ms(p99))
        for ready in [true,false] {
            print(ready ? "First frame with a tree made ready:  " : "First frame with a tree not made ready:",
                  first[ready]!.map {"\(ms($0.0)) (picture after \(ms($0.1)))"}.joined(separator:", "),"ms")
        }
        print("Slowest frame while an old tree goes:",free.map(ms).joined(separator:", "),"ms")
        print("Giving back one tree by hand:",ms(dropped),"ms")
        let bad = max(first[true]!.map(\.0).max()!,free.max()!)
        guard bad < max(0.004,3*p99) else {print("FAILED: a tree holds up a frame for",ms(bad),"ms");exit(1)}
        print("Passed: no tree holds up a frame")
    }
}
