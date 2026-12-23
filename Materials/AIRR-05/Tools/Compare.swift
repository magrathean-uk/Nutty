import MetalKit
import Foundation

/// Render two exact replays into each output video frame. There is no retiming between the two panels.
@main
struct Compare {
    static func main() throws {
        guard let gpu = MTLCreateSystemDefaultDevice() else { throw Renderer.Failure.noDevice }
        let renderer = try Renderer(device:gpu)
        let args = CommandLine.arguments
        let base = URL(filePath:args[1],directoryHint:.isDirectory)
        let tags = [args[2],args[3]]
        let begin = Int(args[4])!, end = Int(args[5])!
        let width=804, height=1748
        let aspect = Float(width) / Float(height)
        precondition(aspect == Float(1206)/Float(2622))
        let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: Renderer.colourFormat,
                                                            width:width, height:height, mipmapped:false)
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
        let uniforms=try Data(contentsOf:base.appending(component:"uniforms.f32"))
        let lines=try String(contentsOf:base.appending(component:"samples.csv"),encoding:.utf8)
        var inputs=[[(Int,Float,Int)]](repeating:[],count:2)
        for line in lines.split(separator:"\n").dropFirst() {
            let cols=line.split(separator:",")
            guard let k=tags.firstIndex(of:String(cols[1])) else {continue}
            inputs[k].append((Int(cols[0])!,Float(cols[6])!,Int(cols[3])!))
        }
        precondition(inputs[0].count>end && inputs[1].count>end)
        var sims=[Climb(),Climb()]
        sims[0].start()
        sims[1].start()
        var output=Data(count:width*height*8)
        var count=0
        for i in 0...end {
            let draw = i>=begin && (i-begin)%2==0
            for j in 0...1 {
                let (row,steer,tail)=inputs[j][i]
                if i>0 && tail==0 { _ = sims[j].step(steer:steer) }
                let pose = ViewPose(run:sims[j],tail:Float(tail)/120)
                var params = renderer.parameters(pose,aspect:aspect)
                let first=240*row
                withUnsafeBytes(of:&params) { bytes in
                    precondition(bytes.elementsEqual(uniforms[first..<(first+240)]), "Pose mismatch at row \(row)")
                }
                if draw {
                    try autoreleasepool {
                        let cmd = try renderer.encode(pose,into:pass,aspect:aspect)
                        cmd.commit()
                        cmd.waitUntilCompleted()
                        if let error=cmd.error {throw error}
                        output.withUnsafeMutableBytes { p in
                            target.getBytes(p.baseAddress!.advanced(by:j*width*4),bytesPerRow:width*8,
                                            from:MTLRegionMake2D(0,0,width,height),mipmapLevel:0)
                        }
                    }
                }
            }
            if draw {
                try FileHandle.standardOutput.write(contentsOf:output)
                count+=1
            }
        }
        FileHandle.standardError.write(Data("Confirmed all uniforms and rendered \(count) pairs for \(tags).\n".utf8))
    }
}
