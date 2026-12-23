import Foundation
import MetalKit

/// Compare actual movement with a much denser render. No movie encoder,
/// display clock or temporal averaging is involved.
@main
struct MotionImages {
    struct Series {
        let name: String
        let first: Int
        let steer: (Int)->Float
        init(_ name:String,_ first:Int,_ steer:@escaping (Int)->Float = traceSteer) {
            self.name=name
            self.first=first
            self.steer=steer
        }
    }

    struct Total {
        var error = 0.0, squared = 0.0, change = 0.0, count = 0
        mutating func add(_ v: SIMD4<Float>) {
            error += Double(v.x)
            squared += Double(v.y)
            change += Double(v.z)
            count += Int(v.w)
        }
    }

    static func main() throws {
        let env = ProcessInfo.processInfo.environment
        let w = Int(env["FRAME_WIDTH"] ?? "") ?? 1206
        let h = Int(env["FRAME_HEIGHT"] ?? "") ?? 2622
        let factor = Int(env["REFERENCE_FACTOR"] ?? "") ?? 4
        let n = Int(env["MOTION_FRAMES"] ?? "") ?? 48
        let still = env["CHECK_STILL"] == "1"
        let hz = Int(env["MOTION_HZ"] ?? "60") ?? 60
        precondition(hz==60 || hz==120)
        let out = URL(fileURLWithPath:CommandLine.arguments[1]).appendingPathComponent("motion.csv")
        precondition(1...4 ~= factor && 2...64 ~= n && w>=100 && h>=100 && w<=3000 && h<=3000 && w*h<=4_000_000)
        guard let gpu = MTLCreateSystemDefaultDevice(), let queue = gpu.makeCommandQueue() else {
            throw Renderer.Failure.noDevice
        }
        let samples = [1,2,4]
        let renderers = try samples.map {try Renderer(device:gpu,colourSamples:$0)}
        precondition(renderers.map(\.samples)==samples)
        let lib = try gpu.makeDefaultLibrary(bundle:.main)
        let reference: Renderer
        if let gold = Bundle.main.url(forResource:"Gold",withExtension:"metallib") {
            reference = try Renderer(device:gpu,colourSamples:1,shaders:gpu.makeLibrary(URL:gold))
            print("Separate reference shader")
        } else {
            reference = renderers[0]
        }
        func procedure(_ name:String) throws -> MTLComputePipelineState {
            guard let f = lib.makeFunction(name:name) else {throw Renderer.Failure.noShader}
            return try gpu.makeComputePipelineState(function:f)
        }
        let box = try procedure("boxReference"), compare = try procedure("motionError")
        let aspect = Float(w)/Float(h)
        let blocks = MTLSize(width:(w+15)/16,height:(h+7)/8,depth:1)
        let threads = MTLSize(width:16,height:8,depth:1)
        let stride = MemoryLayout<SIMD4<Float>>.stride
        let bytes = stride*blocks.width*blocks.height
        guard let partial = gpu.makeBuffer(length:bytes,options:.storageModeShared) else {throw Renderer.Failure.noBuffer}
        let previous = try samples.map { _ -> MTLBuffer in
            guard let result = gpu.makeBuffer(length:stride*w*h,options:.storageModePrivate) else {
                throw Renderer.Failure.noBuffer
            }
            return result
        }
        func texture(_ format:MTLPixelFormat,_ scale:Int,_ usage:MTLTextureUsage) throws -> MTLTexture {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:format,width:w*scale,height:h*scale,mipmapped:false)
            d.storageMode = format == .depth32Float ? .memoryless : .private
            d.usage = usage
            guard let result = gpu.makeTexture(descriptor:d) else {throw Renderer.Failure.noBuffer}
            return result
        }
        let ref = try texture(.rgba32Float,1,[.shaderWrite,.shaderRead])
        func target(_ scale:Int) throws -> MTLRenderPassDescriptor {
            let pass = MTLRenderPassDescriptor()
            pass.colorAttachments[0].texture = try texture(Renderer.colourFormat,scale,[.renderTarget,.shaderRead])
            pass.colorAttachments[0].loadAction = .clear
            pass.colorAttachments[0].storeAction = .store
            pass.depthAttachment.texture = try texture(.depth32Float,scale,.renderTarget)
            pass.depthAttachment.loadAction = .clear
            pass.depthAttachment.storeAction = .dontCare
            return pass
        }
        let big = try target(factor), small = try target(1)
        func complete(_ cmd:MTLCommandBuffer) throws {
            cmd.commit()
            cmd.waitUntilCompleted()
            if let error = cmd.error {throw error}
        }
        func measure(_ pipeline:MTLComputePipelineState,_ image:MTLRenderPassDescriptor,
                     _ input:UInt32,_ index:Int? = nil) throws {
            guard let cmd = queue.makeCommandBuffer(),let e = cmd.makeComputeCommandEncoder() else {
                throw Renderer.Failure.encoding
            }
            var argument = input
            e.setComputePipelineState(pipeline)
            e.setTexture(image.colorAttachments[0].texture,index:0)
            e.setTexture(ref,index:1)
            if let index {
                e.setBuffer(previous[index],offset:0,index:0)
                e.setBuffer(partial,offset:0,index:1)
            }
            e.setBytes(&argument,length:4,index:index==nil ? 0 : 2)
            e.dispatchThreadgroups(blocks,threadsPerThreadgroup:threads)
            e.endEncoding()
            try complete(cmd)
        }

        var csv = "sequence,tick,height_m,colour_samples,region,channels,absolute_error,squared_error,delta_squared_error,render_gpu_ms\n"
        let sequences = [Series("first",268),Series("crossing",510),Series("last",1160),
                         Series("graze",298,grazeSteer),Series("impact",280,{_ in 0})]
        print(gpu.name,w,h,"reference",w*factor,h*factor,"frames per sequence",n,"still",still,"rate",hz)
        // Use full tile rows to avoid rounding the same pixel into two regions.
        let top = max(1,Int((Double(h)*0.28/8).rounded())), base = Int((Double(h)*0.64/8).rounded())
        print("Rows",top*8,base*8,h)
        let regions = ["canopy","middle","foreground","full"]
        for scene in sequences {
            var run = Climb()
            run.start()
            var tick = 0, stopped: Int?
            for frame in 0..<n {
                let due = scene.first+(still ? 0 : frame*(120/hz))
                while tick<due {
                    if run.phase == .climbing {
                        _ = run.step(steer:scene.steer(tick))
                        if run.phase == .impact {stopped=tick+1}
                    }
                    tick += 1
                }
                let pose = ViewPose(run:run,tail:stopped.map {Float(tick-$0)/120} ?? 0)
                try autoreleasepool {
                    try complete(reference.encode(pose,into:big,aspect:aspect))
                    try measure(box,big,UInt32(factor))
                    for (i,r) in renderers.enumerated() {
                        let cmd = try r.encode(pose,into:small,aspect:aspect)
                        try complete(cmd)
                        let duration = (cmd.gpuEndTime-cmd.gpuStartTime)*1000
                        try measure(compare,small,frame==0 ? 1:0,i)
                        let values = partial.contents().bindMemory(to:SIMD4<Float>.self,capacity:bytes/stride)
                        var totals = Array(repeating:Total(),count:4)
                        for row in 0..<blocks.height {
                            let region = row<top ? 0 : (row<base ? 1 : 2)
                            for col in 0..<blocks.width {
                                let v = values[row*blocks.width+col]
                                totals[region].add(v)
                                totals[3].add(v)
                            }
                        }
                        precondition(totals[3].count==3*w*h)
                        for (k,t) in totals.enumerated() {
                            precondition(t.squared.isFinite && t.change.isFinite && t.count>0)
                            if still || frame==0 {precondition(t.change < 0.001*Double(t.count))}
                            if factor==1 && i==0 {precondition(t.squared < 0.001*Double(t.count))}
                            let delta = frame==0 ? "" : String(t.change)
                            csv += "\(scene.name),\(due),\(pose.height),\(r.samples),\(regions[k]),\(t.count),"
                            csv += "\(t.error),\(t.squared),\(delta),\(duration)\n"
                        }
                    }
                }
            }
            print(scene.name,"through tick",tick)
            fflush(stdout)
        }
        try Data(csv.utf8).write(to:out,options:.withoutOverwriting)
    }
}
