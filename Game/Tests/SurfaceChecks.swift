import Foundation
import MetalKit

/// Decode exactly what the renderer will sample on a device. A flipped, gamma
/// converted or premultiplied data map can look plausible in photographs while
/// putting moss in one place and cushioning claws elsewhere.
@main
struct SurfaceChecks {
    static func main() throws {
        setbuf(stdout,nil)
        guard (2...3).contains(CommandLine.arguments.count), let bundle = Bundle(path:CommandLine.arguments[1]),
              let device = MTLCreateSystemDefaultDevice() else { fatalError("Need Metal and a resource folder") }
        let bark = Bark(bundle)
        precondition(bark.complete)
        let load = MTKTextureLoader(device:device)
        func texture(_ name:String, _ w:Int, _ h:Int, _ format:MTLPixelFormat) throws -> MTLTexture {
            let url = bundle.url(forResource:name,withExtension:"ktx")!
            let tex = try load.newTexture(URL:url,options:[.textureUsage:MTLTextureUsage.shaderRead.rawValue])
            precondition(tex.width==w && tex.height==h && tex.pixelFormat==format)
            precondition(tex.mipmapLevelCount == 1 + Int(log2(Double(max(w,h)))))
            return tex
        }
        let colour = try texture("Bark",2048,8192,.astc_6x6_srgb)
        let grain = try texture("Grain",2048,8192,.astc_5x5_ldr)
        let fine = try texture("Detail",2048,2048,.astc_4x4_ldr)
        let sky = try texture("Canopy",2048,1024,.astc_5x5_srgb)
        let coat = try texture("Coat",1024,1536,.astc_4x4_ldr)
        let shoots = try texture("Sprigs",2048,2048,.astc_4x4_srgb)
        // The close bark is laid over the broad chart. Its colour is sRGB, its form and the moss are data.
        let plates = try texture("Plates",4096,4096,.astc_6x6_srgb)
        let form = try texture("Form",4096,4096,.astc_6x6_ldr)
        let cushion = try texture("Cushion",2048,2048,.astc_4x4_ldr)
        let bare = try texture("BareWood",2048,4096,.astc_6x6_ldr)
        print("Compressed textures, Metal allocated bytes", [colour,grain,fine,sky,coat,shoots,plates,form,cushion,bare].reduce(0){$0+$1.allocatedSize})
        let roughPath = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : nil
        let reference = try roughPath.map {try Array(Data(contentsOf:URL(fileURLWithPath:$0)))}
        if let reference {precondition(reference.count==256*2304)}
        let code = """
        #include <metal_stdlib>
        using namespace metal;
        kernel void sampleFields(texture2d<float> grain, texture2d<float> fine,
                                 texture2d<float> bark [[texture(2)]],
                                 device float4 *out [[buffer(0)]], device float *rough [[buffer(1)]],
                                 uint2 p [[thread_position_in_grid]]) {
            constexpr sampler s(coord::normalized, filter::linear, address::repeat);
            float2 uv=(float2(p)+.5f)/float2(256.f,2304.f);
            float2 gh=0;
            float finish=0;
            // Box-average the actual top mip, including fractional scan rows.
            for(int y=0;y<4;y++) for(int x=0;x<4;x++) {
                float2 pos=uv+(float2(x,y)-1.5f)/float2(1024.f,9216.f);
                gh+=grain.sample(s,pos,level(0)).ba;
                finish+=bark.sample(s,pos,level(0)).a;
            }
            rough[p.y*256+p.x] = finish*(255.0f/16);
            float4 d=fine.sample(s,uv,level(0));
            out[p.y*256+p.x]=float4(gh*(255.0f/16),d.ba);
        }
        """
        let library = try device.makeLibrary(source:code,options:nil)
        let state = try device.makeComputePipelineState(function:library.makeFunction(name:"sampleFields")!)
        let count = 256*2304
        let samples = device.makeBuffer(length:count*MemoryLayout<SIMD4<Float>>.stride,options:.storageModeShared)!
        let rough = device.makeBuffer(length:count*MemoryLayout<Float>.stride,options:.storageModeShared)!
        let queue = device.makeCommandQueue()!
        let command = queue.makeCommandBuffer()!
        let encoder = command.makeComputeCommandEncoder()!
        encoder.setComputePipelineState(state)
        encoder.setTexture(grain,index:0)
        encoder.setTexture(fine,index:1)
        encoder.setTexture(colour,index:2)
        encoder.setBuffer(rough,offset:0,index:1)
        encoder.setBuffer(samples,offset:0,index:0)
        encoder.dispatchThreadgroups(MTLSize(width:16,height:144,depth:1),
                                     threadsPerThreadgroup:MTLSize(width:16,height:16,depth:1))
        encoder.endEncoding()
        command.commit()
        command.waitUntilCompleted()
        if let error = command.error {throw error}
        let field = samples.contents().bindMemory(to: SIMD4<Float>.self,capacity:count)
        func grid(_ name:String) throws -> [UInt8] {
            try Array(Data(contentsOf:bundle.url(forResource:name,withExtension:"bin")!))
        }
        let heights = try grid("Height"), growth = try grid("Growth")
        var error = SIMD2<Double>.zero, second = error, fineMean = error, fineSquare = error
        let finish = rough.contents().bindMemory(to:Float.self,capacity:count)
        var surface = 0.0, variation = 0.0, delta = 0.0
        var panels = [Int](repeating:0,count:9)
        var misses = 0, known = 0
        for i in 0..<count {
            let scan = field[i]
            surface += Double(finish[i]);variation += Double(finish[i])*Double(finish[i])
            if let reference {delta += abs(Double(reference[i])-Double(finish[i]))}
            let d = SIMD2(Double(scan.x)-Double(heights[i]),Double(scan.y)-Double(growth[i]))
            error += SIMD2(abs(d.x),abs(d.y))
            second += d*d
            let freq = SIMD2(Double(scan.z),Double(scan.w))
            fineMean += freq
            fineSquare += freq*freq
            let cpu = max(0,(Float(growth[i])-128)/127)
            let a = ((Float(i%256)+0.5)/256-0.5)*(2*Float.pi)
            let y = 18-(Float(i/256)+0.5)/128
            precondition(abs(bark.growth(a,y)-cpu)<0.001)
            if i.isMultiple(of:157) { precondition(abs(bark.growth(a+2*Float.pi,y)-cpu)<0.001) }
            if cpu>0.5 {panels[8-i/65536] += 1}
            if cpu<0.30 || cpu>0.70 {
                known += 1
                if (scan.y>191.5) != (cpu>0.5) { misses += 1 }
            }
        }
        let mean = surface/Double(count)
        let spread = sqrt(variation/Double(count)-mean*mean)
        print("Roughness bytes, mean",mean,"SD",spread)
        // Detect accidentally opaque alpha or a gamma-converted data plane.
        precondition((230...247).contains(mean) && (1...5).contains(spread))
        if reference != nil {
            print("Roughness reference MAE",delta/Double(count))
            precondition(delta/Double(count)<6)
        }
        error /= Double(count)
        let rms = (second/Double(count)).squareRoot()
        fineMean /= Double(count)
        let sd = (fineSquare/Double(count)-fineMean*fineMean).squareRoot()
        print("Height and growth, error in bytes, mean absolute",error,"RMS",rms)
        print("Detail value and relief, mean",fineMean,"standard deviation",sd)
        print("Moss cells, foot to crown",panels,"classification disagreements",misses,"of",known)
        precondition(panels.min()! > 900 && Set(panels).count==9)
        precondition(error.x<5 && error.y<6 && rms.x<9 && rms.y<10)
        precondition(misses*1000 < 3*known)
        // The native 4x4 bake measures 0.168 / 0.100. Reject a flat or clipped band.
        precondition(abs(fineMean.x-0.5)<0.04 && abs(fineMean.y-0.5)<0.04)
        precondition((0.13...0.21).contains(sd.x) && (0.08...0.13).contains(sd.y))
    }
}
