import MetalKit

/// Lays a small glare round the few spots that are brighter than white. It needs the finished picture back
/// from memory, so it is only made for WideLight, which the player has to ask for.
final class Glare {
    private let device: MTLDevice
    private let pick, spread, lay: MTLRenderPipelineState
    /// Two pictures of a quarter of the size, which take turns.
    private var small: [MTLTexture] = []
    private let ways: [MTLBuffer]
    var pipelines: [MTLRenderPipelineState] {[pick,spread,lay]}
    var buffers: [MTLBuffer] {ways}

    init?(_ library: MTLLibrary) {
        guard WideLight.on else {return nil}
        device = library.device
        func pipeline(_ name: String, adds: Bool = false) -> MTLRenderPipelineState? {
            let d = MTLRenderPipelineDescriptor()
            d.label = name
            d.vertexFunction = library.makeFunction(name:"skyVertex")
            d.fragmentFunction = library.makeFunction(name:name)
            let a = d.colorAttachments[0]!
            a.pixelFormat = .rgba16Float
            if adds {
                a.isBlendingEnabled = true
                (a.sourceRGBBlendFactor,a.destinationRGBBlendFactor) = (.one,.one)
                (a.sourceAlphaBlendFactor,a.destinationAlphaBlendFactor) = (.zero,.one)
            }
            return try? library.device.makeRenderPipelineState(descriptor:d)
        }
        let ways = (0..<2).compactMap {_ in library.device.makeBuffer(length:16)}
        guard let pick = pipeline("glarePick"), let spread = pipeline("glareSpread"), let lay = pipeline("glareLay",adds:true),
              ways.count == 2 else {return nil}
        (self.pick,self.spread,self.lay,self.ways) = (pick,spread,lay,ways)
    }

    /// The two small pictures for `target`, and whether they are new.
    func prepare(_ target: MTLTexture) -> (all: [MTLTexture], fresh: Bool)? {
        let wide = max(1,(target.width+3)/4), high = max(1,(target.height+3)/4)
        if let one = small.first, one.width == wide, one.height == high {return (small,false)}
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba16Float,width:wide,height:high,mipmapped:false)
        d.usage = [.renderTarget,.shaderRead]
        d.storageMode = .private
        let made = (0..<2).compactMap {_ in device.makeTexture(descriptor:d)}
        guard made.count == 2 else {return nil}
        for one in made {one.label = "Glare"}
        for (i,step) in [SIMD4<Float>(1/Float(wide),0,0,0),SIMD4(0,1/Float(high),0,0)].enumerated() {
            ways[i].contents().storeBytes(of:step,as:SIMD4<Float>.self)
        }
        small = made
        return (made,true)
    }
    /// What each of the four passes reads and draws into. The last one goes over the picture itself.
    func steps(_ target: MTLTexture) -> [(state: MTLRenderPipelineState, from: MTLTexture, to: MTLTexture, way: MTLBuffer)] {
        guard small.count == 2 else {return []}
        return [(pick,target,small[0],ways[0]),(spread,small[0],small[1],ways[0]),
                (spread,small[1],small[0],ways[1]),(lay,small[0],target,ways[0])]
    }

    func encode(_ command: MTLCommandBuffer, over target: MTLTexture) {
        guard target.usage.contains(.shaderRead), prepare(target) != nil else {return}
        for step in steps(target) {
            let pass = MTLRenderPassDescriptor()
            pass.colorAttachments[0].texture = step.to
            pass.colorAttachments[0].loadAction = step.to === target ? .load : .dontCare
            pass.colorAttachments[0].storeAction = .store
            guard let e = command.makeRenderCommandEncoder(descriptor:pass) else {return}
            e.label = "Glare"
            e.setRenderPipelineState(step.state)
            e.setFragmentTexture(step.from,index:0)
            e.setFragmentBuffer(step.way,offset:0,index:0)
            e.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3)
            e.endEncoding()
        }
    }
}
