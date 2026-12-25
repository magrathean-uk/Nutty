import Metal
import MetalFX

/// What MetalFX itself takes on this chip at the phone's size, with nothing else in the frame. The
/// textures only hold noise: its time does not depend on the picture.
@main
struct EffectsCost {
    static func main() throws {
        let device = MTLCreateSystemDefaultDevice()!, queue = device.makeCommandQueue()!
        let w = 1206, h = 2622
        func texture(_ f: MTLPixelFormat, _ w: Int, _ h: Int) -> MTLTexture {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:f,width:w,height:h,mipmapped:false)
            d.usage = [.shaderRead,.shaderWrite,.renderTarget]
            d.storageMode = .private
            return device.makeTexture(descriptor:d)!
        }
        func time(_ name: String, _ encode: (MTLCommandBuffer) -> Void) {
            var all = [Double]()
            for _ in 0..<60 {
                let c = queue.makeCommandBuffer()!
                encode(c)
                c.commit()
                c.waitUntilCompleted()
                all.append((c.gpuEndTime-c.gpuStartTime)*1000)
            }
            all = all.dropFirst(10).sorted()
            print(name,String(format:"%.2f ms best, %.2f ms p50",all[0],all[all.count/2]))
        }
        print(device.name)
        for share in [1.0,0.77,0.67,0.5] {
            let iw = Int(Double(w)*share), ih = Int(Double(h)*share)
            for format in [MTLPixelFormat.rg11b10Float,.rgba16Float] where share == 1 || format == .rgba16Float {
                let d = MTLFXTemporalScalerDescriptor()
                (d.inputWidth,d.inputHeight,d.outputWidth,d.outputHeight) = (iw,ih,w,h)
                (d.colorTextureFormat,d.depthTextureFormat,d.motionTextureFormat,d.outputTextureFormat) = (format,.depth32Float,.rg16Float,format)
                guard let s = d.makeTemporalScaler(device:device) else {print("temporal",share,"not made");continue}
                s.colorTexture = texture(format,iw,ih)
                s.depthTexture = texture(.depth32Float,iw,ih)
                s.motionTexture = texture(.rg16Float,iw,ih)
                s.outputTexture = texture(format,w,h)
                time("temporal \(share) \(format == .rgba16Float ? "16 bit" : "11 bit")") {s.encode(commandBuffer:$0)}
            }
        }
        guard MTLFXTemporalDenoisedScalerDescriptor.supportsDevice(device) else {print("no denoised scaler");return}
        for share in [0.67,0.5] {
            let iw = Int(Double(w)*share), ih = Int(Double(h)*share)
            let d = MTLFXTemporalDenoisedScalerDescriptor()
            (d.inputWidth,d.inputHeight,d.outputWidth,d.outputHeight) = (iw,ih,w,h)
            (d.colorTextureFormat,d.depthTextureFormat,d.motionTextureFormat,d.outputTextureFormat) = (.rgba16Float,.depth32Float,.rg16Float,.rgba16Float)
            (d.diffuseAlbedoTextureFormat,d.specularAlbedoTextureFormat,d.normalTextureFormat,d.roughnessTextureFormat) = (.rgba8Unorm,.rgba8Unorm,.rgba16Float,.r8Unorm)
            guard let s = d.makeTemporalDenoisedScaler(device:device) else {print("denoised",share,"not made");continue}
            s.colorTexture = texture(.rgba16Float,iw,ih)
            s.depthTexture = texture(.depth32Float,iw,ih)
            s.motionTexture = texture(.rg16Float,iw,ih)
            s.diffuseAlbedoTexture = texture(.rgba8Unorm,iw,ih)
            s.specularAlbedoTexture = texture(.rgba8Unorm,iw,ih)
            s.normalTexture = texture(.rgba16Float,iw,ih)
            s.roughnessTexture = texture(.r8Unorm,iw,ih)
            s.outputTexture = texture(.rgba16Float,w,h)
            time("denoised \(share)") {s.encode(commandBuffer:$0)}
        }
    }
}
