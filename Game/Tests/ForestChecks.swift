import Foundation
import MetalKit
import ImageIO
import QuartzCore
import UniformTypeIdentifiers
import os

/// Offscreen checks. No display link or presentation timestamps are involved.
@main
struct ForestChecks {
    let renderer: Renderer
    let pass: MTLRenderPassDescriptor
    let target: MTLTexture
    let width, height: Int
    let folder: URL
    var aspect: Float { Float(width)/Float(height) }

    init(_ gpu: MTLDevice, width: Int, height: Int, readback: Bool, bundle:Bundle = .main) throws {
        self.width = width
        self.height = height
        folder = URL(fileURLWithPath:CommandLine.arguments[1])
        renderer = try Renderer(device:gpu,bundle:bundle)
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:Renderer.colourFormat,
                                                         width:width,height:height,mipmapped:false)
        d.usage = .renderTarget
        d.storageMode = readback ? .shared : .private
        target = gpu.makeTexture(descriptor:d)!
        d.pixelFormat = .depth32Float
        d.storageMode = gpu.hasUnifiedMemory ? .memoryless : .private
        pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = target
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        pass.depthAttachment.texture = gpu.makeTexture(descriptor:d)!
        pass.depthAttachment.loadAction = .clear
        pass.depthAttachment.storeAction = .dontCare
        print(gpu.name,"offscreen",width,height,"samples",renderer.samples)
    }

    func pixels(_ pose: ViewPose, name: String? = nil) throws -> [UInt8] {
        try autoreleasepool {
            let cmd = try renderer.encode(pose,into:pass,aspect:aspect)
            cmd.commit()
            cmd.waitUntilCompleted()
            if let error = cmd.error {throw error}
            var data = [UInt8](repeating:0,count:width*height*4)
            data.withUnsafeMutableBytes {
                target.getBytes($0.baseAddress!,bytesPerRow:width*4,from:MTLRegionMake2D(0,0,width,height),mipmapLevel:0)
            }
            if let name {
                let info = CGBitmapInfo(rawValue:CGImageAlphaInfo.premultipliedFirst.rawValue).union(.byteOrder32Little)
                let bitmap = CGImage(width:width,height:height,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:width*4,
                    space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:info,
                    provider:CGDataProvider(data:Data(data) as CFData)!,decode:nil,shouldInterpolate:false,intent:.defaultIntent)!
                let url = folder.appendingPathComponent(name+".png")
                let dst = CGImageDestinationCreateWithURL(url as CFURL,UTType.png.identifier as CFString,1,nil)!
                CGImageDestinationAddImage(dst,bitmap,nil)
                precondition(CGImageDestinationFinalize(dst))
            }
            return data
        }
    }

    /// The wood round about has places of its own. A picture glued to the screen, one that turns the wrong
    /// way, or one that jumps in the middle of a leap would all pass a look at a single still.
    func woodChecks() throws {
        // Mean difference of the RGB bytes over the part of the picture that `counts` picks.
        func change(_ a: [UInt8], _ b: [UInt8], where counts: (Int,Int) -> Bool = {_,_ in true}) -> Double {
            var sum = 0, n = 0
            for y in 0..<height {
                for x in 0..<width where counts(x,y) {
                    let i = (y*width+x)*4
                    for c in 0..<3 {sum += abs(Int(a[i+c])-Int(b[i+c]))}
                    n += 1
                }
            }
            precondition(n > 0)
            return Double(sum)/Double(3*n)
        }
        let start = ViewPose(height:6,angle:0.4,stride:14,time:3)
        let first = try pixels(start,name:"start")
        let again = try pixels(start)
        print("The same moment twice",change(first,again))
        precondition(first == again,"The same moment gives another picture")
        var round = start
        round.angle += 2 * .pi
        let wrap = change(first,try pixels(round))
        print("Once round the trunk",wrap)
        precondition(wrap < 0.6)

        // Through a leap the eye flies past every tree. Nothing may jump, least of all where the frame
        // of the climb changes from the old tree to the new one.
        let forest = Forest(seed:7), old = forest.tree(0), new = forest.tree(1)
        for course in [old,new] {renderer.keep([Course.practice,old,new],adding:try OakModel(renderer.device,bark:Bark(renderer.bark,course:course)))}
        func leap(_ progress: Float, behind: Bool) -> ViewPose {
            let launch = Climb.Hold(height:old.length,angle:0.5), landing = Climb.Hold(height:Crossing.landingHeight,angle:0.2)
            var p = ViewPose(height:old.length,angle:0.5,stride:old.length/0.42,time:20+progress*Float(Crossing.ticks)/Climb.Tuning.ticksPerSecond)
            (p.course,p.boughs,p.next) = (old,old.boughs,(new,landing.angle,1))
            p.crossing = (Crossing(launch:launch,landing:landing),progress)
            p.chase = behind ? 1 : 0
            return p
        }
        // The whole leap as a film of sixtieths of a second.
        for behind in [false,true] {
            var last: [UInt8]?, steps = [Double](), light = [Double]()
            for i in 0...Crossing.ticks/2 {
                let now = try pixels(leap(Float(i*2)/Float(Crossing.ticks),behind:behind))
                if let last {steps.append(change(last,now))}
                last = now
                var sum = 0
                for i in stride(from:0,to:now.count,by:4) {sum += Int(now[i])+Int(now[i+1])+Int(now[i+2])}
                light.append(Double(sum)/Double(3*width*height))
            }
            // A step may be large where the eye moves fast, but not out of line with those around it.
            var worst = (0.0,0), flash = (0.0,0), jump = (0.0,0)
            for i in 2..<steps.count-2 {
                let around = [steps[i-2],steps[i-1],steps[i+1],steps[i+2]].max()!
                if steps[i]/(around+0.5) > worst.0 {worst = (steps[i]/(around+0.5),i)}
                let drift = abs(light[i+1]-light[i])
                let usual = [abs(light[i]-light[i-1]),abs(light[i+2]-light[i+1])].max()!
                if drift-usual > flash.0 {flash = (drift-usual,i)}
                // When the light itself jumps, nearly every pixel goes the same way, so the mean goes as far
                // as the pixels do. Leaves that pass close to the eye change as much up as down.
                if drift-usual > 2.5, drift/steps[i] > jump.0 {jump = (drift/steps[i],i)}
            }
            let change = Int(Flight.rebase*Float(Crossing.ticks)/2)
            print("Leap",behind ? "from behind," : "through the eyes,","frames",steps.count,"largest step against its neighbours",worst.0,"at frame",worst.1,
                  "sudden change of light",flash.0,"of 255 at frame",flash.1,"; the new tree takes over at frame",change)
            print("  steps",steps.map {String(format:"%.1f",$0)}.joined(separator:" "))
            print("  light",light.map {String(format:"%.1f",$0)}.joined(separator:" "))
            // The moments round the greatest change of light, to be looked at.
            for i in max(0,flash.1-2)...min(Crossing.ticks/2,flash.1+3) {
                _ = try pixels(leap(Float(i*2)/Float(Crossing.ticks),behind:behind),name:"leap-\(behind ? "behind" : "eyes")-\(i)")
            }
            precondition(worst.0 < 1.6,"The picture jumps in a leap")
            print("  of a sudden change, the share that goes one way",jump.0,"at frame",jump.1)
            precondition(jump.0 < 0.3,"The light flickers in a leap")
        }
        // The next tree is there from the first moment of the leap, and not only half way over.
        let there = leap(0.02,behind:true)
        let whole = try pixels(there,name:"next")
        // The same moment without it.
        var alone = there
        alone.next = nil
        let near = change(whole,try pixels(alone))
        // While its own wood is not ready, another oak stands in its place.
        renderer.keep([Course.practice,old])
        let standIn = change(try pixels(alone),try pixels(there))
        precondition(standIn > 0.5,"No tree stands in for the next one")
        print("What the next tree adds at the start of a leap",near)
        precondition(near > 0.5)

        // The wind moves the leaves and leaves the bark under the paws alone.
        var breeze = start
        breeze.time += 1.7
        breeze.stride = start.stride
        let blown = try pixels(breeze)
        let crown = change(first,blown) {_,y in y < height/3}, bark = change(first,blown) {x,y in y > height*4/5 && abs(x-width/2) < width/8}
        print("Wind in the crown",crown,"and on the bark",bark)
        precondition(crown > 1 && bark < crown)
    }

    /// Drive a single command buffer at a time on an absolute schedule.
    /// Expired slots remain missing. They still advance simulation and wind.
    /// Save raw host and GPU times for independent verification.
    @MainActor func pace(seconds: Int, rate: Int) throws {
        struct Draw {
            let slot, run, tick: Int
            let phase: String
            let wake, encoded, start, end, complete: Double
            let thermal: Int
        }
        let url = folder.appendingPathComponent("pace.csv")
        precondition(!FileManager.default.fileExists(atPath:url.path))
        let info = ProcessInfo.processInfo
        let env = info.environment
        guard ["0", nil].contains(env["NUTTY_METALFX"]) else {
            print("The paced native check requires MetalFX to be off.")
            throw Renderer.Failure.encoding
        }
        let presenter = try Presentation(renderer)
        print("Paced graphics", presenter.driver)
        // Use the same queues and submission timestamps as the game. One
        // command at a time keeps the completion paired with its own pose.
        let ready = DispatchSemaphore(value: 0)
        let feedback = OSAllocatedUnfairLock<GPUResult?>(initialState: nil)
        func render(_ pose: ViewPose) throws -> (Double, GPUResult) {
            let stamp = try presenter.submit(pose, into: pass, drawable: nil, displayLink: false,
                                             rate: rate, limitDuration: false) { result in
                feedback.withLock { $0 = result }
                ready.signal()
            }
            guard ready.wait(timeout: .now() + .seconds(10)) == .success,
                  let result = feedback.withLock({ $0 }), result.error == nil, !result.scaled,
                  result.start > 0, result.end > result.start else { throw Renderer.Failure.encoding }
            return (stamp, result)
        }
        // Foreground timing for this thread only. Keep the default power policy.
        Thread.current.qualityOfService = .userInteractive
        var rows = [Draw]()
        let total = seconds*rate
        rows.reserveCapacity(total)
        var climb = Climb(), run = 0, grazes = 0, simSlot = -1
        func advance() {
            if climb.phase != .climbing {
                climb.start()
                grazes = 0
                run += 1
            }
            let route = AuditScenario.mixed.path(run)
            for _ in 0..<(120/rate) {
                let events = climb.step(steer:route.steer(climb.ticks))
                if events.contains(.scrape) {grazes += 1}
                if climb.phase != .climbing {
                    precondition(route.matches(tick:climb.ticks,grazes:grazes,phase:climb.phase))
                    break
                }
            }
        }
        // Populate caches before timing. Use a fresh route for the trace.
        for i in 0..<300 {
            advance()
            try autoreleasepool {
                var pose = ViewPose(run:climb)
                pose.time = Float(i)/Float(rate)
                _ = try render(pose)
            }
        }
        run = 0
        climb = Climb()
        let h = Double(rate)
        var timebase = mach_timebase_info_data_t()
        mach_timebase_info(&timebase)
        let ticks = 1e9*Double(timebase.denom)/Double(timebase.numer)
        let origin = mach_absolute_time()+UInt64(ticks*0.25)
        let t0 = Double(origin)/ticks
        var slot = 0, late = 0, minute = 0
        var thermal = info.thermalState.rawValue
        print("Thread QoS",Thread.current.qualityOfService.rawValue)
        print("Requested slots",total,"Hz",rate,"warm-up draws 300, elapsed seconds",seconds)
        fflush(stdout)
        while slot < total {
            let due = origin+UInt64((Double(slot)*ticks/h).rounded(.up))
            while mach_absolute_time() < due {mach_wait_until(due)}
            let now = mach_absolute_time()
            let wake = Double(now-origin)/ticks
            slot = max(slot,Int(floor(wake*h)))
            guard slot < total else {break}
            if slot/rate > simSlot/rate || simSlot < 0 {
                thermal = info.thermalState.rawValue
                guard thermal < ProcessInfo.ThermalState.serious.rawValue else {
                    print("Thermal stop",thermal,slot)
                    break
                }
            }
            while simSlot < slot {advance(); simSlot += 1}
            let row = try autoreleasepool { () throws -> Draw in
                var pose = ViewPose(run:climb)
                pose.time = Float(wake)
                let (stamp, result) = try render(pose)
                let complete = CACurrentMediaTime()-t0
                return Draw(slot:slot,run:run,tick:climb.ticks,phase:AuditScenario.mixed.path(run).rawValue,
                            wake:wake,encoded:stamp-t0,start:result.start-t0,end:result.end-t0,
                            complete:complete,thermal:thermal)
            }
            rows.append(row)
            slot += 1
            if row.complete > Double(slot)/h {late += 1}
            if slot/(60*rate) > minute {
                minute = slot/(60*rate)
                print("Minute",minute,"draws",rows.count,"skipped",slot-rows.count,"late",late,"thermal",thermal)
                fflush(stdout)
            }
        }
        let stop = CACurrentMediaTime()-t0
        var csv = "hz,seconds,slot,run,route,tick,wake_s,encoded_s,gpu_start_s,gpu_end_s,complete_s,thermal\n"
        for a in rows {
            csv += "\(rate),\(seconds),\(a.slot),\(a.run),\(a.phase),\(a.tick),\(a.wake),\(a.encoded),"
            csv += "\(a.start),\(a.end),\(a.complete),\(a.thermal)\n"
        }
        try Data(csv.utf8).write(to:url,options:.withoutOverwriting)
        print("Elapsed from first deadline origin",stop,"s, draws",rows.count,"missing",total-rows.count,
              "complete late",late,"last route",run,"last tick",climb.ticks)
        guard slot >= total, !rows.isEmpty else {throw Renderer.Failure.encoding}
        func report(_ name: String,_ field: (Draw)->Double) {
            let v = rows.map {field($0)*1000}.sorted()
            func p(_ n: Int) -> Double {v[(v.count*n-1)/100]}
            print(name,"ms p50",p(50),"p95",p(95),"p99",p(99),"max",v.last!)
        }
        report("Wake lateness") {$0.wake-Double($0.slot)/h}
        report("Simulation and encode") {$0.encoded-$0.wake}
        report("GPU") {$0.end-$0.start}
        report("Scheduled start to GPU end") {$0.end-Double($0.slot)/h}
        report("Scheduled start to CPU return") {$0.complete-Double($0.slot)/h}
        print("GPU end past target",rows.filter {$0.end>Double($0.slot+1)/h}.count)
    }

    // The standalone toolchain and Xcode can emit different libraries.
    // Compare the pixels from the actual app resources on this GPU.
    func compareRelease(_ bundle: Bundle) throws {
        let shipping = try ForestChecks(renderer.device,width:width,height:height,readback:true,bundle:bundle)
        var count = 0, total = 0, changed = 0, visible = 0, worst = 0
        var report = "case,tick,mean_rgb_difference,changed_pixels,over_four,maximum\n"
        func pair(_ pose:ViewPose, _ section:String, _ tick:Int) throws {
            let left = try pixels(pose)
            let right = try shipping.pixels(pose)
            var different = 0, large = 0, sum = 0, peak = 0
            if left != right {
                for j in stride(from:0,to:left.count,by:4) {
                    var delta = 0
                    for k in 0..<3 {
                        let d = abs(Int(left[j+k])-Int(right[j+k]))
                        delta = max(delta,d)
                        sum += d
                    }
                    precondition(left[j+3] == right[j+3])
                    if delta>0 {different += 1}
                    if delta>4 {large += 1}
                    peak = max(peak,delta)
                }
            }
            count += 1
            total += sum
            changed += different
            visible += large
            worst = max(worst,peak)
            let mean = Double(sum)/Double(width*height*3)
            report += "\(section),\(tick),\(mean),\(different),\(large),\(peak)\n"
        }
        for i in 0..<12 {
            let pose = ViewPose(height:Float(i)*1.5,angle:Float(i)*Float.pi/6,
                                stride:Float(i)*1.5/0.42,time:Float(i)*0.73)
            try pair(pose,"azimuth",i)
        }
        for path: AuditScenario.Path in [.clean,.graze,.impact] {
            var run = Climb()
            run.start()
            while run.phase == .climbing {
                let events = run.step(steer:path.steer(run.ticks))
                if run.ticks%47==0 || run.phase != .climbing || events.contains(.scrape) {
                    try pair(ViewPose(run:run),path.rawValue,run.ticks)
                }
            }
            precondition(run.ticks==path.terminalTick)
        }
        let n = width*height*count
        try Data(report.utf8).write(to:folder.appendingPathComponent("bundle.csv"),options:.atomic)
        print("Release vs inspection",count,"pairs",n,"pixels",changed,"changed",visible,
              "over 4, peak",worst,"mean RGB difference",Double(total)/Double(3*n))
        fflush(stdout)
        precondition(visible*1000<n && Double(total)/Double(3*n)<0.05)
    }

    static func main() throws {
        // A check that traps must still show what it had measured.
        setbuf(stdout,nil)
        guard let gpu = MTLCreateSystemDefaultDevice() else { throw Renderer.Failure.noDevice }
        let env = ProcessInfo.processInfo.environment
        let seconds = Int(env["FOREST_SECONDS"] ?? "") ?? 0
        let rate = Int(env["FOREST_RATE"] ?? "") ?? 60
        precondition([60,120].contains(rate) && (0...7200).contains(seconds))
        var package: Bundle?
        if let path = env["FOREST_PACKAGE"] {
            guard let found = Bundle(url:URL(fileURLWithPath:path)),found.bundleIdentifier=="dev.nutty.oak",
                  found.url(forResource:"default",withExtension:"metallib") != nil else {
                throw Renderer.Failure.missingAsset("Nutty.app")
            }
            package = found
        }
        let test = try ForestChecks(gpu,
            width:Int(env["FRAME_WIDTH"] ?? "") ?? (seconds == 0 ? 480 : 1206),
            height:Int(env["FRAME_HEIGHT"] ?? "") ?? (seconds == 0 ? 852 : 2622),
            readback:seconds==0,bundle:seconds>0 ? package ?? .main : .main)
        if seconds == 0, let package {try test.compareRelease(package)}
        else if seconds == 0 {try test.woodChecks()}
        else {try test.pace(seconds:seconds,rate:rate)}
    }
}
