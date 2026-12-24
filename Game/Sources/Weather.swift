import MetalKit
import simd

/// What the sky does to the endless wood: a passing shower, the wet it leaves and autumn trees.
/// It changes what is seen and never how anything collides or grips.
struct Weather: Equatable, Sendable {
    /// How hard it rains, how wet the bark and coat are, and how far the leaves have turned.
    var rain, wet, autumn: Float
    static let dry = Weather(rain:0,wet:0,autumn:0)

    /// The height a climb on one tree is measured from and over. Every endless trunk is at least
    /// this tall, so the top of one tree and the landing on the next have the same weather.
    private static let span: Float = 12.8
    /// One shower in every so many trees.
    private static let block = 5

    /// `seed` is the wood's, not the tree's, so that a shower can carry on over the leap.
    static func at(tree: Int, height: Float, seed: UInt32) -> Weather {
        guard tree >= 2 else {return .dry}
        func draw(_ number: Int, _ salt: UInt32) -> Float {
            var x = seed &+ UInt32(truncatingIfNeeded:number) &* 0x9e3779b9 &+ salt &* 0x85ebca6b
            x = (x ^ (x >> 16)) &* 0x7feb352d
            x = (x ^ (x >> 15)) &* 0x846ca68b
            return Float((x ^ (x >> 16)) >> 8) / 16777216
        }
        func ease(_ low: Float, _ high: Float, _ x: Float) -> Float {
            let t = min(1,max(0,(x-low)/(high-low)))
            return t*t*(3-2*t)
        }
        let along = min(1,max(0,(height-Crossing.landingHeight)/span))
        // Trees since the first that can be rained on, and the shower of this stretch of them.
        // It has dried off before the next stretch begins.
        let since = Float(tree-2)+along
        let number = Int(since)/block, u = since-Float(number*block)
        let start = 2.3*draw(number,1), length = 0.9+0.8*draw(number,2), end = start+length
        let peak = 0.7+0.3*draw(number,3)
        let rain = peak*ease(start,start+0.35*length,u)*(1-ease(end-0.4*length,end,u))
        // A few seconds of climbing soak the bark. It dries over the next tree.
        let wet = ease(start,start+0.35,u)*(1-ease(end-0.15,end+0.95,u))
        return Weather(rain:rain,wet:wet,autumn:draw(tree,4) < 0.2 ? 1 : 0)
    }
}

extension Daylight {
    /// The same hour under a shower: the sun behind cloud and a paler, flatter sky.
    func under(rain: Float) -> Daylight {
        guard rain > 0 else {return self}
        let grey = (skylight.x*0.3+skylight.y*0.5+skylight.z*0.2)*1.05
        var sun = sun*(1-0.55*rain), above = skylight+(SIMD4(grey,grey,grey,skylight.w)-skylight)*(0.7*rain)
        sun.w = self.sun.w*(1-0.8*rain)
        above.w = skylight.w
        return Daylight(sun:sun,skylight:above,ground:ground)
    }
}

extension ViewPose {
    /// Whether the leaves of a tree in this wood have turned. The practice oak's never do.
    func autumn(_ number: Int) -> Float {
        course.top == .broken ? Weather.at(tree:number,height:Crossing.landingHeight,seed:wood).autumn : 0
    }
    /// Rain, wet and autumn as the shaders read them. W is 1 where leaves may fall. All of it is
    /// zero on the practice oak, and on any other tree with a crown.
    var sky: F4 {
        guard course.top == .broken else {return .zero}
        var now = Weather.at(tree:tree,height:height,seed:wood)
        if let crossing {
            // The leaves turn while the squirrel is in the air.
            let there = Weather.at(tree:tree+1,height:Crossing.landingHeight,seed:wood)
            let t = min(1,max(0,(crossing.progress-0.25)*2))
            now.autumn += (there.autumn-now.autumn)*t*t*(3-2*t)
        }
        return F4(now.rain,now.wet,now.autumn,1)
    }
}

/// Draws the drops and the loose leaves over the finished scene. The shaders work out every one
/// from its number, so there is nothing to upload and nothing to do per particle here.
struct Showers {
    /// Drops in the heaviest rain, then splashes by the paws and two drops on the lens.
    /// Forest.metal repeats these numbers. Change both together.
    private static let motes = 1500+28+2
    private static let leaves = 56
    let rain, fall: MTLRenderPipelineState
    /// Rain is hidden by wood but hides nothing.
    private let glass: MTLDepthStencilState

    init(_ device: MTLDevice, _ library: MTLLibrary, samples: Int) throws {
        func pipeline(_ name: String, blended: Bool) throws -> MTLRenderPipelineState {
            guard let vertex = library.makeFunction(name:name+"Vertex"),
                  let pixel = library.makeFunction(name:name+"Pixel") else {throw Renderer.Failure.noShader}
            let desc = MTLRenderPipelineDescriptor()
            desc.label = name
            desc.vertexFunction = vertex
            desc.fragmentFunction = pixel
            desc.rasterSampleCount = samples
            desc.depthAttachmentPixelFormat = .depth32Float
            let colour = desc.colorAttachments[0]!
            colour.pixelFormat = Renderer.colourFormat
            if blended {
                colour.isBlendingEnabled = true
                colour.sourceRGBBlendFactor = .one
                colour.destinationRGBBlendFactor = .oneMinusSourceAlpha
                colour.sourceAlphaBlendFactor = .zero
                colour.destinationAlphaBlendFactor = .one
            }
            return try device.makeRenderPipelineState(descriptor:desc)
        }
        rain = try pipeline("rain",blended:true)
        fall = try pipeline("fall",blended:false)
        let ds = MTLDepthStencilDescriptor()
        ds.depthCompareFunction = .less
        ds.isDepthWriteEnabled = false
        guard let state = device.makeDepthStencilState(descriptor:ds) else {throw Renderer.Failure.noBuffer}
        glass = state
    }

    /// Leaves first, while the depth of the wood is still being written.
    func draw(_ e: some ForestDrawing, sky: F4) {
        if sky.w > 0 {
            e.pipeline(fall)
            e.draw(.triangleStrip,count:4,instances:Self.leaves)
        }
        if sky.x > 0 {
            e.depth(glass)
            e.pipeline(rain)
            e.draw(.triangleStrip,count:4,instances:Self.motes)
        }
    }
}
