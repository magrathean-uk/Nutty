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
        let views:[ViewPose] = [
            ViewPose(height:0,angle:0,stride:0.02,time:0),
            ViewPose(height:3.02,angle:-0.20,stride:7.12,time:2.4),
            ViewPose(height:3.35,angle:-0.62,stride:7.64,time:2.7),
            ViewPose(height:7.0,angle:-0.23,stride:16.23,time:5.4),
            ViewPose(height:14.4,angle:0.08,stride:34.96,time:10.5),
            ViewPose(height:17.96,angle:-0.56,stride:42.21,time:12.6)
        ]
        let n=Int(ProcessInfo.processInfo.environment["SAMPLE_COUNT"] ?? "") ?? views.count
        var samples = [Double]()
        for i in 0..<n {
            try autoreleasepool {
                var pose = views[i % views.count]
                if i >= views.count {
                    pose.height = Float(i % 720)*0.025
                    pose.angle = 0.7*sin(Float(i)*0.024)
                    pose.stride = pose.height / 0.42
                    pose.time = Float(i)/60
                }
                let cmd = try renderer.encode(pose,into:pass,aspect:Float(width)/Float(height))
                cmd.commit()
                cmd.waitUntilCompleted()
                if let error = cmd.error {throw error}
                let ms = (cmd.gpuEndTime-cmd.gpuStartTime)*1000
                if i>=views.count { samples.append(ms); return }
                print(gpu.name, "pose",i,"GPU ms",ms)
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
            print("Mac offscreen",width,height,"frames",s.count,"GPU ms p50",s[s.count/2],"p95",s[Int(0.95*Double(s.count))],"max",s.last!)
        }
    }
}
