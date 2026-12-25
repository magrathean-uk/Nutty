import MetalKit
import simd

/// The shade of the crown. The leaves and limbs of a tree are drawn as the sun sees them, in four layers by
/// their distance up the light, and each is blurred by the disc of the sun. Dapple.h puts them together again
/// for every place on the bark. One layer is drawn afresh in each picture and in between it goes with its
/// twigs, so the light and the wind are always those of the moment and a layer costs little.
final class CrownVeils {
    typealias V = SIMD3<Float>
    /// Dapple.h has the same numbers.
    static let from: [Float] = [0.5,1.2,2.3,3.9,8], reach = SIMD2<Float>(4.5,10), slices = 25, otherTree: Float = 512, period: Double = 25
    private static let size = (wide:640,high:1280)
    /// Where the wind is asked for, above and below the middle of a layer.
    private static let span: Float = 4

    /// Matches VeilJob in Veils.h.
    struct Job {
        var way = F4.zero, middle = F4.zero, foot = F4.zero
    }
    /// A tree whose shade is to be known: its number in the wood, where its foot stands and how to draw it.
    struct Tree {
        let number: Int, foot: V
        /// The third of the metres climbed when the climb of it began.
        let began: Float
        /// The height in the wood that the layers lie about.
        let height: Float
        let draw: (Drawing,ClipVolume) -> Void
    }
    private struct Layer {
        var slice: Int, light = V(0,1,0)
        /// From the foot of its tree.
        var height: Float = 0, time = -Float.infinity
    }
    private struct Shade {
        var number = -1, layers: [Layer]
    }
    private var shades: [Shade]
    /// Slices that no layer uses. The one that was let go last comes last, for up to three pictures on their way may still
    /// read it. There are twice as many as layers: after a change of all of them the very next picture takes one again,
    /// and that must not be one that the picture before the change still looks at.
    private var spare: [Int]
    private var beat = 0
    let leaves, wood, needles: MTLRenderPipelineState
    private let sun: MTLComputePipelineState
    private let raw, samples: MTLTexture
    /// Stands in for a layer in which nothing hangs.
    private let bare: MTLTexture
    /// Slot 8 of the picture.
    let map: MTLTexture

    init(_ library: MTLLibrary, queue: MTLCommandQueue) throws {
        let device = library.device
        func pipeline(_ vertex: String, _ pixel: String) throws -> MTLRenderPipelineState {
            let d = MTLRenderPipelineDescriptor()
            guard let v = library.makeFunction(name:vertex), let p = library.makeFunction(name:pixel) else {throw Renderer.Failure.noShader}
            (d.label,d.vertexFunction,d.fragmentFunction,d.rasterSampleCount) = (vertex,v,p,4)
            let a = d.colorAttachments[0]!
            (a.pixelFormat,a.isBlendingEnabled) = (.r8Unorm,true)
            // What a blade lets through is taken from what is left.
            (a.sourceRGBBlendFactor,a.destinationRGBBlendFactor) = (.zero,.sourceColor)
            (a.sourceAlphaBlendFactor,a.destinationAlphaBlendFactor) = (.zero,.one)
            return try device.makeRenderPipelineState(descriptor:d)
        }
        func kernel(_ name: String) throws -> MTLComputePipelineState {
            guard let f = library.makeFunction(name:name) else {throw Renderer.Failure.noShader}
            return try device.makeComputePipelineState(function:f)
        }
        leaves = try pipeline("veilLeafVertex","veilLeafPixel")
        wood = try pipeline("veilWoodVertex","veilWoodPixel")
        needles = try pipeline("veilNeedleVertex","veilLeafPixel")
        sun = try kernel("veilSun")
        func texture(_ wide: Int, _ high: Int, _ label: String, deep: Int = 1, samples: Int = 1) throws -> MTLTexture {
            let d = MTLTextureDescriptor()
            (d.width,d.height,d.pixelFormat,d.storageMode) = (wide,high,.r8Unorm,.private)
            if deep > 1 {(d.textureType,d.depth,d.usage) = (.type3D,deep,[.shaderRead,.shaderWrite])}
            else if samples > 1 {
                (d.textureType,d.sampleCount,d.usage) = (.type2DMultisample,samples,.renderTarget)
                #if !targetEnvironment(simulator)
                d.storageMode = .memoryless
                #endif
            } else {d.usage = [.renderTarget,.shaderRead,.shaderWrite]}
            guard let made = device.makeTexture(descriptor:d) else {throw Renderer.Failure.noBuffer}
            made.label = label
            return made
        }
        raw = try texture(Self.size.wide,Self.size.high,"The crown as the sun sees it")
        samples = try texture(Self.size.wide,Self.size.high,"The crown, four samples",samples:4)
        let plain = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.r8Unorm,width:Self.size.wide,height:Self.size.high,mipmapped:false)
        (plain.usage,plain.storageMode) = (.shaderRead,.shared)
        guard let white = device.makeTexture(descriptor:plain) else {throw Renderer.Failure.noBuffer}
        white.label = "A crown without leaves"
        white.replace(region:MTLRegionMake2D(0,0,Self.size.wide,Self.size.high),mipmapLevel:0,
                      withBytes:[UInt8](repeating:255,count:Self.size.wide*Self.size.high),bytesPerRow:Self.size.wide)
        bare = white
        map = try texture(Self.size.wide,Self.size.high,"Light through the crown",deep:Self.slices)
        shades = (0..<2).map {set in Shade(layers:(0..<4).map {Layer(slice:set*4+$0)})}
        spare = Array(8..<(Self.slices-1))
        // The trees round about stay as they are. They have the last slice for ever.
        let square = try texture(1024,1024,"Leaves of the wood round about")
        let paint = try kernel("woodLeaves"), blur = try kernel("woodSun")
        guard let command = queue.makeCommandBuffer(), let e = command.makeComputeCommandEncoder() else {throw Renderer.Failure.encoding}
        e.setComputePipelineState(paint)
        e.setTexture(square,index:0)
        e.dispatchThreads(MTLSize(width:1024,height:1024,depth:1),threadsPerThreadgroup:MTLSize(width:8,height:8,depth:1))
        e.setComputePipelineState(blur)
        e.setTexture(map,index:1)
        e.dispatchThreads(MTLSize(width:map.width,height:map.height,depth:1),threadsPerThreadgroup:MTLSize(width:8,height:8,depth:1))
        e.endEncoding()
        command.commit()
    }

    /// How far up the light the middle of a layer hangs, as Dapple.h has it.
    private static func middle(_ k: Int) -> Float {0.5*(from[k]+from[k+1])*(k == 3 ? 0.8 : 1)}
    private static func across(_ p: V, _ light: V) -> SIMD2<Float> {
        let c = max(1e-4,1-light.y*light.y).squareRoot()
        return SIMD2(p.x*light.z-p.z*light.x,c*c*p.y-light.y*(p.x*light.x+p.z*light.z))/c
    }

    /// Before the picture that reads them. The first tree is the one that is climbed, the second may be missing. Says
    /// whether a layer was painted.
    func encode(_ command: MTLCommandBuffer, trees: [Tree], leaping: Bool, metres: Float, frame: inout ForestFrame) -> Bool {
        var painted = false
        let light = V(frame.light.x,frame.light.y,frame.light.z), time = frame.eyeTime.w
        beat += 1
        // Which layer has its turn. The other tree stands five metres off and can wait longer.
        let others = trees.count > 1 && beat%(leaping ? 2 : 6) == 0
        let turn = (others ? 4 : 0)+(others ? beat/(leaping ? 2 : 6) : beat)%4
        // A set belongs to one tree for as long as it is in sight, whichever is climbed.
        var used = [Int]()
        for tree in trees {
            let set = tree.number & 1
            used.append(set)
            if shades[set].number != tree.number {
                shades[set].number = tree.number
                for k in 0..<4 {shades[set].layers[k].time = -.infinity}
            }
        }
        var slots = VeilSlots()
        withUnsafeMutableBytes(of:&slots) { bytes in
            let list = bytes.bindMemory(to:F4.self)
            for (i,tree) in trees.prefix(2).enumerated() {
                let set = used[i]
                for k in 0..<4 {
                    var layer = shades[set].layers[k]
                    let height = tree.height-tree.foot.y, still = layer.time == time && layer.height == height && layer.light == light
                    let far = abs(layer.height-height) > (i == 0 ? 1.2 : 2.5) || simd_dot(layer.light,light) < 0.9994
                    let old = !(abs(time-layer.time) <= (i == 0 ? 0.25 : 0.6))
                    if !still, far || old || turn == i*4+k {
                        spare.append(layer.slice)
                        layer = Layer(slice:spare.removeFirst(),light:light,height:height,time:time)
                        shades[set].layers[k] = layer
                        draw(command,tree,k,layer,frame)
                        painted = true
                    }
                    // How far the twigs up the light have gone since then, at three heights.
                    func sway(_ up: Float) -> SIMD2<Float> {
                        let weight = OakBreeze.weight(V(0,layer.height+up,0)+light*Self.middle(k))
                        let gone = OakBreeze.offset(weight,OakBreeze.clock(time*OakSun.wind))-OakBreeze.offset(weight,OakBreeze.clock(layer.time*OakSun.wind))
                        return Self.across(gone,layer.light)
                    }
                    let low = sway(-Self.span), mid = sway(0), high = sway(Self.span), at = (i*4+k)*3
                    list[at] = F4(layer.light,Float(layer.slice))
                    list[at+1] = F4(layer.height+tree.foot.y+(i == 0 ? 0 : Self.otherTree),0,mid.x,mid.y)
                    list[at+2] = F4(low.x,low.y,high.x,high.y)
                }
            }
            if trees.count < 2 {for k in 4..<8 {list[k*3+1].x = 1e9}}
        }
        frame.veil = slots
        // Crowns further off sway wide and slowly, more in a gust.
        let gust = OakBreeze.gust(time:time,at:V(4,0,3)), a = 0.022+0.075*gust, b = 0.016+0.040*gust
        frame.wood = F4(0,0,a*(sin(0.83*time)+0.4*sin(1.71*time+1.3)),b*(sin(1.07*time+0.7)+0.4*sin(2.03*time)))
        let rise = (1-light.y*light.y).squareRoot()
        for (i,tree) in trees.prefix(2).enumerated() {
            let up = SunPath.shift(metres:metres,began:tree.began,rise:rise,period:Self.period)-tree.foot.y*rise
            if i == 0 {frame.wood.x = up} else {frame.wood.y = up}
        }
        return painted
    }

    private func draw(_ command: MTLCommandBuffer, _ tree: Tree, _ k: Int, _ layer: Layer, _ frame: ForestFrame) {
        var frame = frame
        var job = Job(way:F4(layer.light,0),middle:F4(layer.height+tree.foot.y,Self.from[k],Self.from[k+1],Float(layer.slice)),
                      foot:F4(tree.foot.x,0,tree.foot.z,0))
        let pass = MTLRenderPassDescriptor(), a = pass.colorAttachments[0]!
        (a.texture,a.resolveTexture,a.loadAction,a.storeAction) = (samples,raw,.clear,.multisampleResolve)
        a.clearColor = MTLClearColor(red:1,green:1,blue:1,alpha:1)
        // Near the foot of a tree and in a bare crown there may be nothing in a layer. Then no pass is begun at all: it is
        // waste, and the driver of a virtual Mac does not bear a pass without a draw.
        let opened = Opened {
            guard let e = command.makeRenderCommandEncoder(descriptor:pass) else {return nil}
            e.label = "Crown, layer \(k)"
            e.setVertexBytes(&frame,length:MemoryLayout<ForestFrame>.stride,index:1)
            e.setVertexBytes(&job,length:MemoryLayout<Job>.stride,index:5)
            return e
        }
        let volume = ClipVolume(light:layer.light,about:V(tree.foot.x,layer.height+tree.foot.y,tree.foot.z),reach:Self.reach,
                                from:Self.from[k]-0.1,to:Self.from[k+1]+0.1)
        tree.draw(Drawing(pass:opened),volume)
        opened.encoder?.endEncoding()
        guard let c = command.makeComputeCommandEncoder() else {return}
        c.label = "Sun through layer \(k)"
        c.setComputePipelineState(sun)
        c.setBytes(&job,length:MemoryLayout<Job>.stride,index:0)
        c.setTexture(opened.encoder == nil ? bare : raw,index:0)
        c.setTexture(map,index:1)
        c.dispatchThreads(MTLSize(width:raw.width,height:raw.height,depth:1),threadsPerThreadgroup:MTLSize(width:8,height:8,depth:1))
        c.endEncoding()
    }

    /// The pass of one layer, begun with its first draw.
    fileprivate final class Opened {
        private let begin: () -> MTLRenderCommandEncoder?
        private(set) var encoder: MTLRenderCommandEncoder?
        var state: MTLRenderPipelineState?
        var set: (vertices: MTLBuffer, offset: Int, place: Placement, wind: MTLBuffer?)?
        private var stands: MTLRenderPipelineState?
        init(_ begin: @escaping () -> MTLRenderCommandEncoder?) {self.begin = begin}
        /// The encoder with everything set that the next draw needs.
        func ready() -> MTLRenderCommandEncoder? {
            if encoder == nil {encoder = begin()}
            guard let encoder else {return nil}
            if let state, state !== stands {
                encoder.setRenderPipelineState(state)
                stands = state
            }
            if var one = set {
                encoder.setVertexBuffer(one.vertices,offset:one.offset,index:0)
                encoder.setVertexBytes(&one.place,length:MemoryLayout<Placement>.stride,index:2)
                if let wind = one.wind {encoder.setVertexBuffer(wind,offset:0,index:4)}
                set = nil
            }
            return encoder
        }
    }
    /// Draws into a layer. It has one pipeline for each kind of thing and no depth.
    struct Drawing: ForestDrawing {
        fileprivate let pass: Opened
        func pipeline(_ state: MTLRenderPipelineState) {pass.state = state}
        func depth(_ state: MTLDepthStencilState) {}
        func mesh(_ vertices: MTLBuffer, offset: Int, place: Placement, wind: MTLBuffer?) {pass.set = (vertices,offset,place,wind)}
        func indexed(_ buffer: MTLBuffer, count: Int, type: MTLIndexType, offset: Int, base: Int, instances: Int) {
            guard count > 0, instances > 0, let encoder = pass.ready() else {return}
            encoder.drawIndexedPrimitives(type:.triangle,indexCount:count,indexType:type,indexBuffer:buffer,indexBufferOffset:offset,
                                          instanceCount:instances,baseVertex:base,baseInstance:0)
        }
        func draw(_ type: MTLPrimitiveType, count: Int, instances: Int) {
            guard count > 0, instances > 0, let encoder = pass.ready() else {return}
            encoder.drawPrimitives(type:type,vertexStart:0,vertexCount:count,instanceCount:instances)
        }
    }
}

/// A fair weather cloud that goes before the sun now and then. The light goes within two or three seconds, the
/// shadows with it, and comes back in the same way.
enum PassingCloud {
    /// One in each of these spans of seconds, or none.
    private static let span: Float = 34
    /// How much of the sun it takes, 0...1. `seed` is the wood's.
    static func cover(time: Float, seed: UInt32) -> Float {
        let number = Int(max(0,time)/span), t = max(0,time)-Float(number)*span
        var random = CanopySeed(seed:(seed ^ 0x51ab37c5) &+ UInt32(truncatingIfNeeded:number) &* 0x9e3779b9)
        _ = random.next()
        guard random.next() < 0.6 else {return 0}
        let start = 3+10*random.next(), long = 5+7*random.next(), quick = 1.8+1.2*random.next(), deep = 0.6+0.4*random.next()
        func ease(_ x: Float) -> Float {let v = min(1,max(0,x));return v*v*(3-2*v)}
        return deep*ease((t-start)/quick)*(1-ease((t-start-long)/(quick*1.2)))
    }
    static func dim(_ frame: inout ForestFrame, by cover: Float) {
        guard cover > 0 else {return}
        let lost = SIMD3(frame.sun.x,frame.sun.y,frame.sun.z)*(0.84*cover)
        frame.sun -= F4(lost,0.7*cover*frame.sun.w)
        // Some of it comes back evenly from the white of the cloud.
        frame.skylight += F4(lost*SIMD3(0.045,0.052,0.062),0)
    }
}

/// `veil` of Frame in Common.h: three rows for each of eight layers.
struct VeilSlots {
    typealias Three = (F4,F4,F4)
    var own: (Three,Three,Three,Three) = ((.zero,.zero,.zero),(.zero,.zero,.zero),(.zero,.zero,.zero),(.zero,.zero,.zero))
    var other: (Three,Three,Three,Three) = ((.zero,.zero,.zero),(.zero,.zero,.zero),(.zero,.zero,.zero),(.zero,.zero,.zero))
}
