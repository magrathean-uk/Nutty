import MetalKit
import Foundation
import ImageIO
import UniformTypeIdentifiers

@main
struct Inspect {
    static func main() throws {
        guard let gpu = MTLCreateSystemDefaultDevice() else { throw Renderer.Failure.noDevice }
        let folder = URL(fileURLWithPath: CommandLine.arguments[1])
        let renderer = try Renderer(device:gpu)
        print("Colour samples",renderer.samples)
        let width = Int(ProcessInfo.processInfo.environment["FRAME_WIDTH"] ?? "") ?? 900
        let height = Int(ProcessInfo.processInfo.environment["FRAME_HEIGHT"] ?? "") ?? 1600
        let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: Renderer.colourFormat, width:width, height:height, mipmapped:false)
        desc.storageMode = .shared
        desc.usage = [.renderTarget,.shaderRead]
        let target = gpu.makeTexture(descriptor:desc)!
        desc.pixelFormat = .depth32Float
        desc.storageMode = .private
        let depth = gpu.makeTexture(descriptor:desc)!
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = target
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        pass.depthAttachment.texture = depth
        pass.depthAttachment.loadAction = .clear
        pass.depthAttachment.storeAction = .dontCare
        pass.depthAttachment.clearDepth = 1
        if let ffmpeg = ProcessInfo.processInfo.environment["NUTTY_FFMPEG"] {
            try Replay.export(renderer, pass, target, folder, encoder: ffmpeg)
            return
        }
        // All saved poses are real simulation states. The second pose uses a
        // smaller turn so the branch is visible over both paws.
        func climb(_ ticks: Int, late: Bool = false) -> ViewPose {
            var run = Climb()
            run.start()
            for i in 0..<ticks {
                _ = run.step(steer: late ? ((190..<238).contains(i) ? -0.36 : 0) : traceSteer(i))
            }
            precondition(run.phase != .impact)
            return ViewPose(run:run)
        }
        var views:[ViewPose] = [
            ViewPose(run:Climb()),
            climb(295, late:true), climb(371), climb(620), climb(1210), climb(1500)
        ]
        if ProcessInfo.processInfo.environment["LEADER_VIEWS"] == "1" {
            // Equal viewing distances and relative angle expose repetitions.
            // These geometry checks are independent of the winning path.
            views = []
            for limb in Course.limbs {
                for gap:Float in [2.45,1.08] {
                    let h = limb.height-gap
                    views.append(ViewPose(height:h,angle:limb.angle-0.13,
                                         stride:h/0.42,time:h/1.5))
                }
            }
        }
        if ProcessInfo.processInfo.environment["CONTACT_VIEWS"] == "1" {
            var hit = Climb(), graze = Climb()
            hit.start()
            graze.start()
            views = []
            for i in 0..<370 {
                _ = hit.step(steer:0)
                _ = graze.step(steer:grazeSteer(i))
                if [301,319,324,328].contains(i+1) {views.append(ViewPose(run:hit))}
                if i+1 == 328 {views.append(ViewPose(run:hit,tail:0.04))}
                if [330,336,344,352,360,370].contains(i+1) {views.append(ViewPose(run:graze))}
            }
        }
        if ProcessInfo.processInfo.environment["OFFLINE_VIEWS"] == "1" {
            // Samples 297, 1872 and 3443 of the offline replay packet, for a comparison with
            // Materials/AIRR-05/CPU-2026-12-24. Each path starts with its resting pose.
            views = [(297,traceSteer),(323,grazeSteer),(327,{ _ in 0 })].map { (ticks,steer:(Int) -> Float) in
                var run = Climb()
                run.start()
                for i in 0..<ticks {_ = run.step(steer:steer(i))}
                return ViewPose(run:run)
            }
        }
        if ProcessInfo.processInfo.environment["LEAP_VIEWS"] == "1" {
            // The end of one tree, twelve moments of the leap and the first grip on the next.
            let forest = Forest(seed:7), old = forest.tree(0), new = forest.tree(1)
            let from = Climb.Hold(height:old.length,angle:0.5), to = Climb.Hold(height:Crossing.landingHeight,angle:0.2)
            let began = CACurrentMediaTime()
            let first = try OakModel(gpu,bark:Bark(renderer.bark,course:old))
            print("One tree built in",CACurrentMediaTime()-began,"s,",first.buffers.reduce(0) {$0+$1.length}/1_048_576,"MiB")
            renderer.keep([old,new],adding:first)
            renderer.keep([old,new],adding:try OakModel(gpu,bark:Bark(renderer.bark,course:new)))
            func pose(_ height: Float, _ course: Course) -> ViewPose {
                var p = ViewPose(height:height,angle:from.angle,stride:height/0.42,time:height/1.5)
                p.course = course
                p.boughs = course.boughs
                p.finds = course.finds
                return p
            }
            views = []
            for back:Float in [2.4,0.9,0.3] {
                var p = pose(old.length-back,old)
                p.next = (new,to.angle,back < 1 ? 1 : 0)
                views.append(p)
            }
            for i in 0...11 {
                var p = pose(old.length,old)
                p.next = (new,to.angle,1)
                p.crossing = (Crossing(launch:from,landing:to),Float(i)/11)
                views.append(p)
            }
            views.append(pose(2.3,new))
        }
        if ProcessInfo.processInfo.environment["WOOD_VIEWS"] == "1" {
            // One still from each of the first twelve trees of a wood.
            let forest = Forest(seed:7)
            views = []
            for number in 0..<12 {
                let course = forest.tree(number)
                renderer.keep([course]+views.map(\.course),adding:try OakModel(gpu,bark:Bark(renderer.bark,course:course)))
                var p = ViewPose(height:6.2,angle:Float(number)*1.9,stride:6.2/0.42,time:Float(number)*3)
                p.course = course
                p.boughs = course.boughs
                p.finds = course.finds
                p.light = Daylight(hour:Daylight.hour(tree:number,height:p.height,length:course.length))
                (p.tree,p.wood) = (number,forest.seed)
                p.light = p.light.under(rain:p.sky.x)
                print("Tree",number,"rain, wet, autumn",p.sky)
                views.append(p)
            }
        }
        if ProcessInfo.processInfo.environment["FIND_VIEWS"] == "1" {
            // Each kind of find from 1.2 m and from 0.35 m below, then a limb that has just burst.
            views = []
            let kinds = Find.Kind.allCases
            var course = Course(length:Course.length,limbs:Course.limbs,sideLimbs:Course.sideLimbs)
            course.seed = 5
            course.finds = kinds.enumerated().map {Find(id:$0.offset,kind:$0.element,height:9.2+Float($0.offset)*0.12,angle:-0.21+Float($0.offset)*0.14)}
            renderer.keep([course],adding:try OakModel(gpu,bark:Bark(renderer.bark,course:course)))
            for back:Float in [1.2,0.35] {
                var p = ViewPose(height:9.2-back,angle:0,stride:22,time:3)
                p.course = course
                p.boughs = course.boughs
                p.finds = course.finds
                views.append(p)
            }
            for age:Float in [0.05,0.25,0.6] {
                var p = ViewPose(height:3.1+age*1.5,angle:0.1,stride:7,time:3)
                p.course = course
                p.broken = [(0,age)]
                views.append(p)
            }
        }
        let n=Int(ProcessInfo.processInfo.environment["SAMPLE_COUNT"] ?? "") ?? views.count
        var samples = [Double]()
        // Any of the views from behind the squirrel.
        let behind = ProcessInfo.processInfo.environment["VIEW_BEHIND"] == "1"
        for i in 0..<n {
            try autoreleasepool {
                var pose = views[i % views.count]
                if i >= views.count {
                    pose = ViewPose(height: Float(i % 720)*0.025,angle:0,stride:0,time:0)
                    pose.angle = 0.7*sin(Float(i)*0.024)
                    pose.stride = pose.height / 0.42
                    pose.time = Float(i)/60
                }
                if behind {pose.chase = 1}
                let cmd = try renderer.encode(pose,into:pass,aspect:Float(width)/Float(height))
                cmd.commit()
                cmd.waitUntilCompleted()
                if let error = cmd.error {throw error}
                let ms = (cmd.gpuEndTime-cmd.gpuStartTime)*1000
                if i>=views.count { samples.append(ms); return }
                print(gpu.name, "pose",i,"height",pose.height,"angle",pose.angle,"GPU ms",ms)
                var bytes=Data(count:width*height*4)
                bytes.withUnsafeMutableBytes { ptr in
                    target.getBytes(ptr.baseAddress!,bytesPerRow:width*4,from:MTLRegionMake2D(0,0,width,height),mipmapLevel:0)
                }
                let info=CGBitmapInfo(rawValue:CGImageAlphaInfo.premultipliedFirst.rawValue).union(.byteOrder32Little)
                let image=CGImage(width:width,height:height,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:width*4,
                                  space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:info,provider:CGDataProvider(data:bytes as CFData)!,
                                  decode:nil,shouldInterpolate:false,intent:.defaultIntent)!
                let url=folder.appendingPathComponent("pose-\(i).png")
                let dst=CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString,1,nil)!
                CGImageDestinationAddImage(dst,image,nil)
                precondition(CGImageDestinationFinalize(dst))
            }
        }
        if !samples.isEmpty {
            let s = samples.sorted()
            print("Mac offscreen",width,height,"frames",s.count,"GPU ms p50",s[s.count/2],"p95",s[(s.count*95+99)/100-1],"max",s.last!)
        }
    }
}
