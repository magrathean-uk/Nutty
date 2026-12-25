import CoreGraphics
import ImageIO
import MetalKit
import simd
import UniformTypeIdentifiers

/// The sky with no wood before it, for one look at every hour. See Tools/sky.sh.
@main
struct SkyPictures {
    static func main() throws {
        // Nothing in the light of a day may step. A tenth of these metres goes by in four frames at full speed.
        // The light may rise steeply at dawn. A step would show as a sudden change of that pace.
        func light(_ i: Int) -> [SIMD4<Float>] {
            let l = Daylight(hour:Daylight.hour(metres:Float(i)*0.1))
            return [l.sun,l.skylight,l.ground]
        }
        var steepest: (Float,Int) = (0,0), jump: (Float,Int) = (0,0)
        for i in 1..<2400 {
            let (a,b,c) = (light(i-1),light(i),light(i+1))
            for k in 0..<3 {
                let rise = simd_reduce_max(abs(b[k]-a[k])), turn = simd_reduce_max(abs(c[k]-2*b[k]+a[k]))
                if rise > steepest.0 {steepest = (rise,i)}
                if turn > jump.0 {jump = (turn,i)}
            }
        }
        fputs("Light in a tenth of a metre: steepest \(steepest.0) at \(Float(steepest.1)/10) m, change of pace \(jump.0) at \(Float(jump.1)/10) m\n",stderr)
        precondition(jump.0 < 0.03,"The light steps")
        let gpu = MTLCreateSystemDefaultDevice()!, folder = URL(fileURLWithPath:CommandLine.arguments[1])
        let env = ProcessInfo.processInfo.environment
        let width = Int(env["FRAME_WIDTH"] ?? "") ?? 603, height = Int(env["FRAME_HEIGHT"] ?? "") ?? 1311
        // Where to look, in degrees up and round from the sun, how wide, and seconds on the clock.
        func list(_ name: String, _ other: String) -> [Float] {(env[name] ?? other).split(separator:",").compactMap {Float($0)}}
        let hours = list("HOURS","9.5,12,15,17,18.5,19.5,20,20.5,21,21.5,0"), wide = list("WIDE","0.96")[0]
        let up = list("UP","70")[0] * .pi/180, round = list("ROUND","180")[0] * .pi/180, over = list("OVER","0"), clock = list("CLOCK","3")
        let library = try gpu.makeLibrary(URL:URL(fileURLWithPath:CommandLine.arguments[2])), assets = URL(fileURLWithPath:"Assets")
        let desc = MTLRenderPipelineDescriptor()
        (desc.vertexFunction,desc.fragmentFunction) = (library.makeFunction(name:"skyVertex"),library.makeFunction(name:"skyPixel"))
        desc.colorAttachments[0].pixelFormat = .bgra8Unorm_srgb
        let pipeline = try gpu.makeRenderPipelineState(descriptor:desc), loader = MTKTextureLoader(device:gpu)
        func flat(_ edge: Int, _ bytes: [UInt8], levels: Int) -> MTLTexture {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.r8Unorm,width:edge,height:edge,mipmapped:levels > 1), t = gpu.makeTexture(descriptor:d)!
            var at = 0
            for level in 0..<levels {
                let e = edge>>level
                bytes[at...].withUnsafeBytes {t.replace(region:MTLRegionMake2D(0,0,e,e),mipmapLevel:level,withBytes:$0.baseAddress!,bytesPerRow:e)}
                at += e*e
            }
            return t
        }
        var seed: UInt32 = 0x9a41be1
        let noise = flat(128,(0..<16384).map {_ in seed = seed &* 1664525 &+ 1013904223;return UInt8(seed >> 24)},levels:1)
        let moon = flat(128,[UInt8](try Data(contentsOf:assets.appendingPathComponent("Moon.bin"))),levels:8)
        let clouds = try loader.newTexture(URL:assets.appendingPathComponent("Clouds.ktx"),options:nil)
        let canopy = try loader.newTexture(URL:assets.appendingPathComponent("Canopy.ktx"),options:nil)
        let d3 = MTLTextureDescriptor()
        (d3.textureType,d3.width,d3.height,d3.depth,d3.pixelFormat) = (.type3D,24,44,64,.rgba16Float)
        let air = gpu.makeTexture(descriptor:d3)!
        try Data(contentsOf:assets.appendingPathComponent("Air.bin")).withUnsafeBytes {
            air.replace(region:MTLRegionMake3D(0,0,0,24,44,64),mipmapLevel:0,slice:0,withBytes:$0.baseAddress!,bytesPerRow:24*8,bytesPerImage:24*44*8)
        }
        let td = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.bgra8Unorm_srgb,width:width,height:height,mipmapped:false)
        td.usage = .renderTarget
        let target = gpu.makeTexture(descriptor:td)!, queue = gpu.makeCommandQueue()!
        typealias V = SIMD3<Float>
        let light = simd_normalize(V(-0.34,0.932,0.19)), away = simd_normalize(V(light.x,0,light.z)), side = V(-away.z,0,away.x)
        for hour in hours {
            for grey in over {
                for time in clock {
                    let day = Daylight(hour:hour), out = away*cos(round)+side*sin(round)
                    let look = out*cos(up)+V(0,1,0)*sin(up), right = simd_normalize(simd_cross(look,V(0,1,0))), top = simd_cross(right,look)
                    var f = [SIMD4<Float>](repeating:.zero,count:23)
                    f[0] = [0,30,0,time]
                    f[1] = SIMD4(right,wide*Float(width)/Float(height))
                    f[2] = SIMD4(top,wide)
                    f[3] = SIMD4(look,0)
                    f[4] = SIMD4(light,0)
                    (f[16],f[17],f[18]) = (day.sun,day.skylight,day.ground)
                    f[20] = [24,17,0,0]
                    f[22] = [day.high,grey,day.mist,0]
                    let pass = MTLRenderPassDescriptor()
                    pass.colorAttachments[0].texture = target
                    pass.colorAttachments[0].loadAction = .clear
                    let command = queue.makeCommandBuffer()!, e = command.makeRenderCommandEncoder(descriptor:pass)!
                    e.setRenderPipelineState(pipeline)
                    e.setFragmentBytes(f,length:f.count*16,index:1)
                    for (slot,t) in [3:canopy,4:air,9:noise,26:clouds,27:moon] {e.setFragmentTexture(t,index:slot)}
                    e.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3)
                    e.endEncoding()
                    command.commit()
                    command.waitUntilCompleted()
                    if let error = command.error {throw error}
                    var bytes = [UInt8](repeating:0,count:width*height*4)
                    target.getBytes(&bytes,bytesPerRow:width*4,from:MTLRegionMake2D(0,0,width,height),mipmapLevel:0)
                    let info = CGBitmapInfo(rawValue:CGImageAlphaInfo.noneSkipFirst.rawValue).union(.byteOrder32Little)
                    let image = CGImage(width:width,height:height,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:width*4,space:CGColorSpace(name:CGColorSpace.sRGB)!,
                                        bitmapInfo:info,provider:CGDataProvider(data:Data(bytes) as CFData)!,decode:nil,shouldInterpolate:false,intent:.defaultIntent)!
                    let name = String(format:"sky-%05.2f-%.0f-%05.0f.png",hour,grey*10,time)
                    let to = CGImageDestinationCreateWithURL(folder.appendingPathComponent(name) as CFURL,UTType.png.identifier as CFString,1,nil)!
                    CGImageDestinationAddImage(to,image,nil)
                    precondition(CGImageDestinationFinalize(to))
                    print(name,"high",day.high,"sun",day.sun,"sky",day.skylight,"GPU ms",(command.gpuEndTime-command.gpuStartTime)*1000)
                }
            }
        }
    }
}
