import Foundation
import MetalKit

// Inspect a compiled Leaf.png through the same loader options as the game.
// This runs on the build Mac, including for assets copied from other platforms.
// The comparison includes transparent RGB because filtering reaches those pixels.
guard CommandLine.arguments.count >= 3 else {
    print("Supply Assets/Leaf.png followed by the built leaf file(s).")
    exit(2)
}
let device = MTLCreateSystemDefaultDevice()!
let loader = MTKTextureLoader(device:device)
let queue = device.makeCommandQueue()!
func read(_ name:String) throws -> [[UInt8]] {
    let tex = try loader.newTexture(URL:URL(fileURLWithPath:name),options:[
        .SRGB:true,.generateMipmaps:true,.origin:MTKTextureLoader.Origin.topLeft,
        .textureUsage:MTLTextureUsage.shaderRead.rawValue])
    print(tex.width,tex.height,tex.pixelFormat.rawValue,tex.mipmapLevelCount)
    guard tex.width==1024,tex.height==2048,tex.mipmapLevelCount==12,
          tex.pixelFormat == .bgra8Unorm_srgb || tex.pixelFormat == .rgba8Unorm_srgb else {exit(3)}
    return (0..<tex.mipmapLevelCount).map { level -> [UInt8] in
        let w=max(1,tex.width>>level), h=max(1,tex.height>>level), pitch=max(256,4*w)
        let buf = device.makeBuffer(length:pitch*h,options:.storageModeShared)!
        let cmd=queue.makeCommandBuffer()!, op=cmd.makeBlitCommandEncoder()!
        op.copy(from:tex,sourceSlice:0,sourceLevel:level,sourceOrigin:MTLOrigin(x:0,y:0,z:0),
                sourceSize:MTLSize(width:w,height:h,depth:1),to:buf,destinationOffset:0,
                destinationBytesPerRow:pitch,destinationBytesPerImage:pitch*h)
        op.endEncoding()
        cmd.commit()
        cmd.waitUntilCompleted()
        precondition(cmd.status == .completed)
        let b=buf.contents().assumingMemoryBound(to:UInt8.self)
        var out=[UInt8]()
        for row in 0..<h {
            out.append(contentsOf:UnsafeBufferPointer(start:b+row*pitch,count:4*w))
        }
        return out
    }
}
do {
    let ref = try read(CommandLine.arguments[1])
    var differences = false
    for i in 2..<CommandLine.arguments.count {
        let packed = try read(CommandLine.arguments[i])
        for l in 0..<ref.count {
            let a=ref[l],b=packed[l]
            var total=0,alpha=0,m=0,coverage=0,visible=0,changed=0,error=0,maxRGB=0
            for n in 0..<a.count {
                let diff=abs(Int(a[n])-Int(b[n]))
                total += diff
                m=max(m,diff)
                if n%4 != 3 && a[n|3]>=118 {
                    visible += 1
                    changed += diff>0 ? 1:0
                    error += diff
                    maxRGB = max(maxRGB,diff)
                }
                if n%4==3 {
                    alpha += diff
                    if (a[n]>=118) != (b[n]>=118) {coverage+=1}
                }
            }
            if total>0 {differences = true}
            print("Level",l,"bytes",a.count,"absolute total",total,"max",m,"alpha",alpha,"coverage changed",coverage,
                  "RGB above cutoff",changed,"of",visible,"total",error,"max",maxRGB)
        }
    }
    if differences {exit(1)}
} catch { print(error.localizedDescription);exit(2) }
