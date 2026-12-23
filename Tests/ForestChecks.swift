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

    func pixels(_ pose: ViewPose, sky: Bool = true, name: String? = nil) throws -> [UInt8] {
        try autoreleasepool {
            renderer.skyOnly = sky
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

    func skyChecks() throws {
        let start = ViewPose(height:0,angle:0,stride:0,time:0)
        let first = try pixels(start,name:"front")
        // Compare RGB bytes, ignoring the constant alpha channel.
        func change(_ label: String, _ a: [UInt8], _ b: [UInt8]) -> Double {
            var sum = 0, over = 0
            for i in stride(from:0,to:a.count,by:4) {
                var delta = 0
                for c in 0..<3 {delta += abs(Int(a[i+c])-Int(b[i+c]))}
                sum += delta
                if delta >= 24 {over += 1}
            }
            let mean = Double(sum)/Double(width*height*3)
            print(label,"mean absolute RGB difference",mean,"pixels with mean >=8",over,"of",width*height)
            return mean
        }
        let repeatFrame = try pixels(start)
        precondition(first == repeatFrame)
        print("Paused sky identical")
        var wrap = start
        wrap.angle = 2 * .pi
        let residual = change("360 deg",first,try pixels(wrap))
        precondition(residual < 0.15)
        let front = renderer.parameters(start,aspect:aspect)
        // Reconstruct the finite crown independently in world space, then
        // reproject landmarks into the new camera. A picture glued to the
        // screen or turning the wrong way should fail in both directions.
        typealias V = SIMD3<Float>
        func xyz(_ v:F4) -> V { V(v.x,v.y,v.z) }
        func check(_ label:String, angle:Float, rise:Float) throws {
            var pose = start
            pose.angle = angle
            pose.height = rise
            let other = try pixels(pose,name:label)
            let view = renderer.parameters(pose,aspect:aspect)
            precondition(front.light == view.light)
            let difference = change(label,first,other)
            precondition(difference > 10)
            let origin = xyz(front.eyeTime)
            let centre = V(0,5,0)
            var samples = 0, matched = 0, fixed = 0
            for y in 0..<height {
                for x in 0..<width {
                    let ndcX = (Float(x)+0.5)*2/Float(width)-1
                    let ndcY = 1-(Float(y)+0.5)*2/Float(height)
                    let dx = xyz(front.rightX)*(ndcX*front.rightX.w)
                    let dy = xyz(front.upY)*(ndcY*front.upY.w)
                    let ray = simd_normalize(xyz(front.look) + dx + dy)
                    let closest = origin + ray*simd_dot(centre-origin,ray)
                    let hit = closest + ray*sqrt(36*36-simd_length_squared(closest-centre))
                    let to = hit - xyz(view.eyeTime)
                    let z = simd_dot(to,xyz(view.look))
                    guard z > 0 else {continue}
                    let u = simd_dot(to,xyz(view.rightX))/(view.rightX.w*z)
                    let v = simd_dot(to,xyz(view.upY))/(view.upY.w*z)
                    guard abs(u)<1, abs(v)<1 else {continue}
                    let col = Int((u+1)*0.5*Float(width)), row = Int((1-v)*0.5*Float(height))
                    guard col < width && row < height else {continue}
                    for c in 0..<3 {
                        let i = (y*width+x)*4+c
                        matched += abs(Int(first[i])-Int(other[(row*width+col)*4+c]))
                        fixed += abs(Int(first[i])-Int(other[i]))
                    }
                    samples += 1
                }
            }
            print(label,"overlap",samples,"reprojected vs fixed RGB error",Double(matched)/Double(samples*3),
                  Double(fixed)/Double(samples*3))
            precondition(samples > width*height/6 && matched*2 < fixed)
        }
        try check("left",angle:-0.75,rise:0)
        try check("right",angle:0.75,rise:0)
        try check("rise",angle:0,rise:10)
        var breeze = start
        breeze.time = 2.4
        let next = try pixels(breeze,name:"drift")
        precondition(change("Sky drift",first,next) > 0.5)
        let ready = try pixels(start,sky:false)
        let still = try pixels(start,sky:false)
        precondition(ready == still)
        let blown = try pixels(breeze,sky:false)
        precondition(change("Whole scene at rest",ready,blown) > 0.5)
        var wood = 0, moved = 0
        for i in 0..<(width*height) {
            let j = 4*i
            if (0..<3).contains(where: {abs(Int(first[j+$0])-Int(ready[j+$0]))>12}) {
                wood += 1
                if (0..<3).contains(where: {abs(Int(blown[j+$0])-Int(ready[j+$0]))>12}) {moved += 1}
            }
        }
        print("Foreground pixels varying by >12 in a channel",moved,"of",wood)
        precondition(wood>width*height/4 && moved>wood/100)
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
        var report = "case,tick,sky_only,mean_rgb_difference,changed_pixels,over_four,maximum\n"
        func pair(_ pose:ViewPose, _ section:String, _ tick:Int, _ sky:Bool) throws {
            let left = try pixels(pose,sky:sky)
            let right = try shipping.pixels(pose,sky:sky)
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
            report += "\(section),\(tick),\(sky),\(mean),\(different),\(large),\(peak)\n"
        }
        for i in 0..<12 {
            let pose = ViewPose(height:Float(i)*1.5,angle:Float(i)*Float.pi/6,
                                stride:Float(i)*1.5/0.42,time:Float(i)*0.73)
            try pair(pose,"azimuth",i,true)
            try pair(pose,"azimuth",i,false)
        }
        for path: AuditScenario.Path in [.clean,.graze,.impact] {
            var run = Climb()
            run.start()
            while run.phase == .climbing {
                let events = run.step(steer:path.steer(run.ticks))
                if run.ticks%47==0 || run.phase != .climbing || events.contains(.scrape) {
                    try pair(ViewPose(run:run),path.rawValue,run.ticks,false)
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
        else if seconds == 0 {try test.skyChecks()}
        else {try test.pace(seconds:seconds,rate:rate)}
    }
}
