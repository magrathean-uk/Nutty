import MetalKit
import ImageIO
import UniformTypeIdentifiers

/// Holds the layers of the crown's shade against rays: the same leaves and limbs at the same moment, 256 rays
/// to the disc of the sun from each point of a sheet round the bark. Prints how far they are apart, what the
/// rays would cost in every picture, and leaves both side by side. Tools/sun-truth.sh OUT runs it.
@main
struct SunTruth {
    static func main() throws {
        guard let gpu = MTLCreateSystemDefaultDevice(), gpu.supportsRaytracing else {throw Renderer.Failure.noDevice}
        let folder = URL(fileURLWithPath:CommandLine.arguments[1]), renderer = try Renderer(device:gpu), course = Forest(seed:7).tree(0)
        let model = try OakModel(gpu,bark:Bark(renderer.bark,course:course))
        renderer.keep([course],adding:model)
        let queue = gpu.makeCommandQueue()!
        func state(_ name: String) throws -> MTLComputePipelineState {try gpu.makeComputePipelineState(function:renderer.library.makeFunction(name:name)!)}
        let leavesState = try state("truthLeaves"), woodState = try state("truthWood"), sunState = try state("truthSun")
        func buffer(_ label: String) -> MTLBuffer {model.buffers.first {$0.label == label}!}
        let leaves = buffer("Leaves"), sway = buffer("Leaf wind"), swayWood = buffer("Boughs wind weights")
        let count = sway.length/16, corners = model.wood.vertices.length/MemoryLayout<OakVertex>.stride
        let posed = gpu.makeBuffer(length:count*18*12,options:.storageModePrivate)!, posedWood = gpu.makeBuffer(length:corners*12,options:.storageModePrivate)!
        let size = (wide:384,high:768)
        let out = gpu.makeBuffer(length:size.wide*size.high*8,options:.storageModeShared)!
        var faults = 0
        for (i,(height,time)) in [(Float(8),Float(3)),(30,11),(20,20),(75,31)].enumerated() {
            var p = ViewPose(height:height,angle:0.2,stride:height/0.42,time:time)
            (p.course,p.boughs,p.climbed,p.wood,p.chase) = (course,course.boughs,height/3,7,1)
            p.light = Daylight(hour:Daylight.hour(metres:p.climbed))
            // A few pictures on the way there, so that some layers are as old as they get in play.
            var frame = renderer.uniforms(p,aspect:0.46)
            for back in [4,3,2,1,0] {
                p.time = time-Float(back)/60
                frame = renderer.uniforms(p,aspect:0.46)
                let command = queue.makeCommandBuffer()!
                renderer.trace(p,frame:&frame,into:command)
                command.commit()
                command.waitUntilCompleted()
            }
            func compute(_ state: MTLComputePipelineState, _ size: MTLSize, _ bind: (MTLComputeCommandEncoder) -> Void) throws -> Double {
                let command = queue.makeCommandBuffer()!, e = command.makeComputeCommandEncoder()!
                e.setComputePipelineState(state)
                e.setBytes(&frame,length:MemoryLayout<ForestFrame>.stride,index:1)
                bind(e)
                e.dispatchThreads(size,threadsPerThreadgroup:size.height > 1 ? MTLSize(width:8,height:8,depth:1) : MTLSize(width:64,height:1,depth:1))
                e.endEncoding()
                command.commit()
                command.waitUntilCompleted()
                if let error = command.error {throw error}
                return (command.gpuEndTime-command.gpuStartTime)*1000
            }
            _ = try compute(leavesState,MTLSize(width:count*18,height:1,depth:1)) {e in
                e.setBuffer(leaves,offset:0,index:0);e.setBuffer(sway,offset:0,index:4);e.setBuffer(posed,offset:0,index:5)
            }
            _ = try compute(woodState,MTLSize(width:corners,height:1,depth:1)) {e in
                e.setBuffer(model.wood.vertices,offset:0,index:0);e.setBuffer(swayWood,offset:0,index:4);e.setBuffer(posedWood,offset:0,index:5)
            }
            func triangles(_ v: MTLBuffer, _ count: Int, _ order: MTLBuffer? = nil) -> MTLAccelerationStructureTriangleGeometryDescriptor {
                let g = MTLAccelerationStructureTriangleGeometryDescriptor()
                (g.vertexBuffer,g.vertexStride,g.vertexFormat,g.triangleCount,g.indexBuffer,g.indexType) = (v,12,.float3,count,order,.uint32)
                return g
            }
            let whole = MTLPrimitiveAccelerationStructureDescriptor()
            whole.geometryDescriptors = [triangles(posed,count*6),triangles(posedWood,Grove(bark:model.bark).wood.indices.count/3,model.wood.indices)]
            whole.usage = .refit
            let sizes = gpu.accelerationStructureSizes(descriptor:whole)
            let crown = gpu.makeAccelerationStructure(size:sizes.accelerationStructureSize)!
            let scratch = gpu.makeBuffer(length:max(sizes.buildScratchBufferSize,sizes.refitScratchBufferSize),options:.storageModePrivate)!
            func structure(_ body: (MTLAccelerationStructureCommandEncoder) -> Void) -> Double {
                let command = queue.makeCommandBuffer()!, e = command.makeAccelerationStructureCommandEncoder()!
                body(e)
                e.endEncoding()
                command.commit()
                command.waitUntilCompleted()
                return (command.gpuEndTime-command.gpuStartTime)*1000
            }
            _ = structure {$0.build(accelerationStructure:crown,descriptor:whole,scratchBuffer:scratch,scratchBufferOffset:0)}
            let refit = structure {$0.refit(sourceAccelerationStructure:crown,descriptor:whole,destinationAccelerationStructure:crown,scratchBuffer:scratch,scratchBufferOffset:0)}
            // Round the side that the sun stands on, a metre and a half up and down.
            var lie = F4(p.light.turn,height+1.2,1.2,1.5)
            func rays(_ n: UInt32, layers: Bool) throws -> Double {
                var job = SIMD4<UInt32>(UInt32(size.wide),UInt32(size.high),n,layers ? 1 : 0)
                return try compute(sunState,MTLSize(width:size.wide,height:size.high,depth:1)) {e in
                    e.setBytes(&job,length:16,index:2);e.setBytes(&lie,length:16,index:3)
                    e.setAccelerationStructure(crown,bufferIndex:4);e.useResource(posed,usage:.read)
                    e.setBuffer(out,offset:0,index:5)
                    e.setTexture(renderer.sceneTextures(shadowMap:try! renderer.makeShadow()).first {$0.slot == 8}!.texture,index:8)
                }
            }
            let few = try rays(8,layers:false)
            _ = try rays(256,layers:true)
            let list = out.contents().bindMemory(to:SIMD2<Float>.self,capacity:size.wide*size.high)
            // In doubles: so many points added up as floats gave a likeness of more than one.
            var sum = SIMD2<Double>.zero, off = 0.0, xx = 0.0, yy = 0.0, xy = 0.0
            let all = Double(size.wide*size.high)
            for k in 0..<size.wide*size.high {let v = SIMD2<Double>(list[k]);sum += v;off += abs(v.x-v.y)}
            let mean = sum/all
            for k in 0..<size.wide*size.high {let d = SIMD2<Double>(list[k])-mean;xx += d.x*d.x;yy += d.y*d.y;xy += d.x*d.y}
            print(String(format:"height %.0f sun %.0f deg: open by rays %.3f, by layers %.3f, mean gap %.3f, alike %.3f. Refit %.2f ms, 8 rays a point %.2f ms",
                         height,p.light.high,mean.x,mean.y,off/all,xy/max(1e-6,(xx*yy).squareRoot()),refit,few))
            if off/all > 0.05 {faults += 1}
            var bytes = [UInt8](repeating:0,count:size.wide*2*size.high)
            for y in 0..<size.high {for x in 0..<size.wide {
                let v = list[y*size.wide+x]
                bytes[y*size.wide*2+x] = UInt8(min(1,max(0,v.x))*255)
                bytes[y*size.wide*2+size.wide+x] = UInt8(min(1,max(0,v.y))*255)
            }}
            let image = CGImage(width:size.wide*2,height:size.high,bitsPerComponent:8,bitsPerPixel:8,bytesPerRow:size.wide*2,space:CGColorSpaceCreateDeviceGray(),
                                bitmapInfo:CGBitmapInfo(rawValue:0),provider:CGDataProvider(data:Data(bytes) as CFData)!,decode:nil,shouldInterpolate:false,intent:.defaultIntent)!
            let to = CGImageDestinationCreateWithURL(folder.appendingPathComponent("truth-\(i).png") as CFURL,UTType.png.identifier as CFString,1,nil)!
            CGImageDestinationAddImage(to,image,nil)
            CGImageDestinationFinalize(to)
        }
        print(faults == 0 ? "sun truth passed" : "FAILED: \(faults) places too far from the rays")
        exit(faults == 0 ? 0 : 1)
    }
}
