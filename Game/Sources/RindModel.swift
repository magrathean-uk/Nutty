import MetalKit

/// The other kinds of oak bark, one upon the other in two pictures with layers, so that every oak can wear
/// another one, or two at once, and nothing is bound again between two trees. The order is that of `Rind`.
final class RindModel: ScenePart {
    let textures: [Int:MTLTexture]

    init(_ kit: SceneKit) throws {
        let names = Rind.allCases.dropFirst().map(\.picture)
        textures = [38:try Self.stack(kit,names,"Rinds"),39:try Self.stack(kit,names.map {$0+"Form"},"Rind forms"),
                    40:try kit.texture("Growths"),41:try kit.texture("CherrySkin")]
    }

    /// Reads KTX files of one size and lays their blocks into the layers of one picture. MetalKit has no call
    /// for that, and a copy from single pictures would need all the memory twice.
    private static func stack(_ kit: SceneKit, _ names: [String], _ label: String) throws -> MTLTexture {
        var made: MTLTexture?
        for (layer,name) in names.enumerated() {
            guard let url = kit.bundle.url(forResource:name,withExtension:"ktx"),
                  let data = try? Data(contentsOf:url,options:.mappedIfSafe), data.count > 68 else {throw Renderer.Failure.missingAsset(name)}
            func number(_ at: Int) -> Int {data.withUnsafeBytes {Int($0.loadUnaligned(fromByteOffset:at,as:UInt32.self))}}
            // The formats of Tools/texture.sh for blocks of 8 by 8: plain numbers, and colours.
            let formats: [Int:MTLPixelFormat] = [0x93B7:.astc_8x8_ldr,0x93D7:.astc_8x8_srgb]
            let wide = number(36), levels = number(56)
            guard number(12) == 0x04030201, let format = formats[number(28)], number(40) == wide, levels > 0 else {throw Renderer.Failure.missingAsset(name)}
            if made == nil {
                let d = MTLTextureDescriptor()
                d.textureType = .type2DArray
                d.pixelFormat = format
                (d.width,d.height,d.arrayLength,d.mipmapLevelCount) = (wide,wide,names.count,levels)
                d.usage = .shaderRead
                d.storageMode = .shared
                made = kit.device.makeTexture(descriptor:d)
                made?.label = label
            }
            guard let made, made.width == wide, made.pixelFormat == format, made.mipmapLevelCount == levels else {throw Renderer.Failure.noBuffer}
            var at = 64+number(60)
            for level in 0..<levels {
                let size = number(at), side = max(1,wide>>level), row = (side+7)/8*16
                guard size == row*((side+7)/8), at+4+size <= data.count else {throw Renderer.Failure.missingAsset(name)}
                data.withUnsafeBytes {
                    made.replace(region:MTLRegionMake2D(0,0,side,side),mipmapLevel:level,slice:layer,withBytes:$0.baseAddress!+at+4,
                                 bytesPerRow:row,bytesPerImage:size)
                }
                at += 4+(size+3)/4*4
            }
        }
        guard let made else {throw Renderer.Failure.noBuffer}
        return made
    }
}
