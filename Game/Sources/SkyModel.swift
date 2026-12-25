import Foundation
import MetalKit

/// The pictures of the sky: the colours of the air for every height of the sun, the clouds and the moon.
/// They come from Tools/air.py, Tools/clouds.sh and Tools/moon.py. Sky.h draws them and has the same sizes.
final class SkyModel: ScenePart {
    let textures: [Int:MTLTexture]

    init(_ kit: SceneKit) throws {
        func bytes(_ name: String, _ size: Int) throws -> Data {
            guard let url = kit.bundle.url(forResource:name,withExtension:"bin"),
                  let data = try? Data(contentsOf:url,options:.mappedIfSafe), data.count == size
            else {throw Renderer.Failure.missingAsset(name)}
            return data
        }
        // Forty looks from the horizon up and four rows of light, for 24 turns from the sun and 64 heights of it.
        let desc = MTLTextureDescriptor()
        desc.textureType = .type3D
        (desc.width,desc.height,desc.depth) = (24,44,64)
        desc.pixelFormat = .rgba16Float
        desc.storageMode = .shared
        desc.usage = .shaderRead
        guard let air = kit.device.makeTexture(descriptor:desc) else {throw Renderer.Failure.noBuffer}
        air.label = "Colours of the air"
        try bytes("Air",24*44*64*8).withUnsafeBytes {
            air.replace(region:MTLRegionMake3D(0,0,0,24,44,64),mipmapLevel:0,slice:0,withBytes:$0.baseAddress!,bytesPerRow:24*8,bytesPerImage:24*44*8)
        }
        let flat = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.r8Unorm,width:128,height:128,mipmapped:true)
        flat.storageMode = .shared
        flat.usage = .shaderRead
        guard let moon = kit.device.makeTexture(descriptor:flat) else {throw Renderer.Failure.noBuffer}
        moon.label = "Moon"
        try bytes("Moon",(0..<8).reduce(0) {$0+(128>>$1)*(128>>$1)}).withUnsafeBytes {
            var at = $0.baseAddress!
            for level in 0..<8 {
                let edge = 128>>level
                moon.replace(region:MTLRegionMake2D(0,0,edge,edge),mipmapLevel:level,withBytes:at,bytesPerRow:edge)
                at += edge*edge
            }
        }
        textures = [4:air,31:try kit.texture("Clouds"),32:moon]
    }
}
