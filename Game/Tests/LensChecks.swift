import MetalKit
import os

/// The camera: the balance of its light, how it steps down, that both command paths make the same picture, that the
/// exposure moves slowly and within its limits, and that nothing goes above the room a screen has.
@main @MainActor
struct LensChecks {
    static var bad = 0
    static func check(_ good: Bool, _ what: String) {
        print(good ? "ok    " : "FAILED",what)
        if !good {bad += 1}
    }
    static func ratios() {
        for (hour,rain): (Float,Float) in [(5.5,0),(7.2,0),(9.5,0),(12,0),(15,0),(18,0),(20,0),(12,1),(9.5,1)] {
            let d = Daylight(hour:hour).under(rain:rain), share = d.balanced(rain:rain).contrast(rain:rain)
            let (least,most): (Float,Float) = rain > 0 ? (1.7,2.4) : d.high < 5 ? (2,3.3) : (2.7,4.4)
            check(share >= least && share <= most,String(format:"%.1f h%@, sun at %.0f degrees: sun to shade %.2f to 1, it was %.2f",hour,rain > 0 ? " in rain" : "",d.high,share,d.contrast(rain:rain)))
        }
    }
    static func policy() {
        var p = LensPolicy(), largest: Float = 0, went = 0
        func second(late: Int, load: Double, hot: Bool = false) {
            p.second(frames:60,late:late,load:load,hot:hot)
            for _ in 0..<60 {
                let old = p.plenty
                p.move(1/60.0)
                largest = max(largest,abs(p.plenty-old))
            }
        }
        for _ in 0..<30 {second(late:0,load:0.5)}
        check(p.plenty == 1,"all of it stays while frames are in time")
        second(late:20,load:0.95)
        for _ in 0..<10 {second(late:0,load:0.5)}
        check(p.plenty == 1,"one bad second changes nothing")
        for _ in 0..<8 {second(late:20,load:0.95)}
        check(p.plenty == 0,"it goes when frames stay late")
        // A phone that is only in time without it: it may try again, but less and less often.
        var last = p.goal
        for _ in 0..<1200 {
            second(late:p.goal > 0 ? 20 : 0,load:p.goal > 0 ? 0.95 : 0.5)
            if p.goal != last {went += 1;last = p.goal}
        }
        check(went <= 12,"it does not swing: \(went) changes in twenty minutes")
        check(largest <= 0.0051,"no frame changes it by more than half of a hundredth")
        for _ in 0..<5 {second(late:0,load:0.4,hot:true)}
        check(p.plenty == 0,"a hot phone goes without")
    }

    /// Rays are a gift: strong ones at times on a morning, hardly any at noon.
    static func rays() {
        var seen = [Int:(all: Int,strong: Int,most: Float)]()
        for seed: UInt32 in 1...12 {
            for k in 0..<2400 {
                var p = ViewPose(height:12,angle:0,stride:28,time:90)
                p.course = Forest.opening
                (p.wood,p.tree,p.climbed) = (seed,2,Float(k)*0.2)
                let hour = Daylight.hour(metres:p.climbed)
                p.light = Daylight(hour:hour).under(rain:p.shaded)
                let haze = Lens.haze(p,weather:p.sky,air:p.air,sun:p.light.sun.w,night:p.light.skylight.w), own = Int(hour.truncatingRemainder(dividingBy:24)/3)
                var s = seen[own] ?? (0,0,0)
                s = (s.all+1,s.strong+(haze > 0.3 ? 1 : 0),max(s.most,haze))
                seen[own] = s
            }
        }
        for (part,s) in seen.sorted(by:{$0.key < $1.key}) {
            print(String(format:"       %02d to %02d h: strong rays %.0f %% of the way, at most %.2f",part*3,part*3+3,100*Float(s.strong)/Float(s.all),s.most))
        }
        func share(_ part: Int) -> Float {seen[part].map {Float($0.strong)/Float($0.all)} ?? 0}
        check(share(2) > 0.1 && share(2) < 0.6,"rays come and go on a morning")
        check(share(4) < 0.15,"and are rare at noon")
    }

    static func main() throws {
        ratios()
        rays()
        policy()
        guard let gpu = MTLCreateSystemDefaultDevice() else {throw Renderer.Failure.noDevice}
        let w = 603, h = 1311
        func surface(_ format: MTLPixelFormat, _ mode: MTLStorageMode) -> MTLTexture {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:format,width:w,height:h,mipmapped:false)
            (d.usage,d.storageMode) = ([.renderTarget,.shaderRead],mode)
            return gpu.makeTexture(descriptor:d)!
        }
        func pass(_ target: MTLTexture) -> MTLRenderPassDescriptor {
            let p = MTLRenderPassDescriptor()
            p.colorAttachments[0].texture = target
            (p.colorAttachments[0].loadAction,p.colorAttachments[0].storeAction) = (.clear,.store)
            p.depthAttachment.texture = surface(.depth32Float,.memoryless)
            (p.depthAttachment.loadAction,p.depthAttachment.storeAction,p.depthAttachment.clearDepth) = (.clear,.dontCare,1)
            return p
        }
        let old = try Renderer(device:gpu), new = try Renderer(device:gpu), aspect = Float(w)/Float(h)
        let modern = try Presentation(new,environment:["NUTTY_METAL":"4","NUTTY_SAMPLES":"4"])
        print(modern.driver)
        let a = surface(.bgra8Unorm_srgb,.shared), b = surface(.bgra8Unorm_srgb,.shared), wide = surface(.rgba16Float,.shared)
        func bytes(_ t: MTLTexture) -> [UInt8] {
            var out = [UInt8](repeating:0,count:w*h*4)
            t.getBytes(&out,bytesPerRow:w*4,from:MTLRegionMake2D(0,0,w,h),mipmapLevel:0)
            return out
        }
        func classic(_ pose: ViewPose, _ target: MTLTexture) throws {
            let command = try old.encode(pose,into:pass(target),aspect:aspect)
            command.commit()
            command.waitUntilCompleted()
            if let error = command.error {throw error}
        }
        let queue = gpu.makeCommandQueue()!, one = gpu.makeBuffer(length:16,options:.storageModeShared)!
        func exposure() -> Float {
            guard let from = old.lens?.exposureNow, let command = queue.makeCommandBuffer(), let blit = command.makeBlitCommandEncoder() else {return .nan}
            blit.copy(from:from,sourceSlice:0,sourceLevel:0,sourceOrigin:MTLOrigin(),sourceSize:MTLSize(width:1,height:1,depth:1),
                      to:one,destinationOffset:0,destinationBytesPerRow:16,destinationBytesPerImage:16)
            blit.endEncoding()
            command.commit()
            command.waitUntilCompleted()
            return one.contents().load(as:Float.self)
        }
        // A quick climb from behind on the practice oak, picture after picture, on both paths.
        var was: Float?, step: Float = 0, low: Float = 9, high: Float = -9
        for i in 0..<150 {
            var p = ViewPose(height:1+Float(i)*5/60,angle:0.4+0.3*sin(Float(i)*0.03),stride:Float(i)*0.09,time:Float(i)/60)
            (p.chase,p.rush,p.speed) = (1,0.8,5)
            try classic(p,a)
            let ev = exposure()
            if let was {step = max(step,abs(ev-was))}
            (was,low,high) = (ev,min(low,ev),max(high,ev))
            let done = DispatchSemaphore(value:0)
            let problem = OSAllocatedUnfairLock<String?>(initialState:nil)
            _ = try modern.submit(p,into:pass(b),drawable:nil,displayLink:false,rate:60,limitDuration:false) {r in
                problem.withLock {$0 = r.error}
                done.signal()
            }
            done.wait()
            if let error = problem.withLock({$0}) {check(false,"Metal 4: "+error);break}
            if i == 0 || i == 75 || i == 149 {
                let x = bytes(a), y = bytes(b)
                var sum = 0, off = 0
                for k in x.indices {let d = abs(Int(x[k])-Int(y[k]));sum += d;if d > 24 {off += 1}}
                let mean = Double(sum)/Double(x.count), share = Double(off)/Double(x.count)
                check(mean < 0.6 && share < 0.002,String(format:"picture %d is the same on both paths: mean %.3f of 255, far off %.4f",i,mean,share))
                check(x.contains {$0 > 60},"picture \(i) shows something")
            }
        }
        check(step < 0.02,String(format:"the exposure moves by at most %.4f stops from one picture to the next",step))
        check(low >= -0.35 && high <= 0.40,String(format:"and stays between %.2f and %.2f",low,high))
        // What goes above white, for a screen with much room, with little and with none.
        for room: Float in [4,1.6,1] {
            old.lens?.room = room
            // The sun stands on one side of the practice oak. From the other the camera looks past the trunk at it.
            var p = ViewPose(height:12,angle:atan2(-OakSun.direction.x,-OakSun.direction.z)+0.9,stride:28,time:90)
            p.chase = 1
            try classic(p,wide)
            var out = [Float16](repeating:0,count:w*h*4)
            wide.getBytes(&out,bytesPerRow:w*8,from:MTLRegionMake2D(0,0,w,h),mipmapLevel:0)
            var most: Float = 0, above = 0, broken = 0
            for k in 0..<w*h {
                let v = max(Float(out[k*4]),max(Float(out[k*4+1]),Float(out[k*4+2])))
                if !v.isFinite {broken += 1} else {most = max(most,v);if v > 1.02 {above += 1}}
            }
            check(broken == 0 && most <= room+0.02 && (room < 2 || most > 1.5),String(format:"room %.1f: brightest %.2f, above white %.2f %% of the picture",room,most,100*Double(above)/Double(w*h)))
        }
        print(bad == 0 ? "Passed" : "FAILED \(bad)")
        exit(bad == 0 ? 0 : 1)
    }
}
