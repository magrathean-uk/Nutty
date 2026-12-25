import MetalKit
import simd

/// What the shaders and the far wood take from `Season`: rain, wet and the colour of the leaves. Metres
/// here are a third of those of the run, as in `ViewPose.climbed`.
struct Weather: Equatable, Sendable {
    /// How hard it rains, and how wet the bark and coat are.
    var rain, wet: Float
    static let dry = Weather(rain:0,wet:0)

    private static func draw(_ number: Int, _ salt: UInt32, _ seed: UInt32) -> Float {
        var x = seed &+ UInt32(truncatingIfNeeded:number) &* 0x9e3779b9 &+ salt &* 0x85ebca6b
        x = (x ^ (x >> 16)) &* 0x7feb352d
        x = (x ^ (x >> 15)) &* 0x846ca68b
        return Float((x ^ (x >> 16)) >> 8) / 16777216
    }

    /// How far the leaves of the wood have turned, 0 green and 1 in full autumn. It drifts over some three
    /// hundred metres of the run, so nobody sees a leaf change its colour.
    static func season(metres: Float, seed: UInt32) -> Float {Season(metres:metres*3,seed:seed).colour}
    /// The same for one tree, which goes early or late by its own number, 0...1.
    static func turned(_ season: Float, own: Float) -> Float {
        min(1,max(0,season*1.45-0.45*own))*(1-0.3*own)
    }
    /// A tree that is climbed. The first is late.
    static func autumn(tree: Int, metres: Float, seed: UInt32) -> Float {
        turned(season(metres:metres,seed:seed),own:tree > 0 ? draw(tree,4,seed) : 0.9)
    }

    /// Nothing is climbed in a leap, so that a shower carries on over it. `seed` is the wood's.
    static func at(metres: Float, seed: UInt32) -> Weather {
        let now = Season(metres:metres*3,seed:seed)
        return Weather(rain:now.rain,wet:now.wet)
    }
}

extension Daylight {
    /// The same hour under a shower: the sun behind cloud and a paler, flatter sky.
    func under(rain: Float) -> Daylight {
        guard rain > 0 else {return self}
        let grey = (skylight.x*0.3+skylight.y*0.5+skylight.z*0.2)*1.05
        // A cloud throws the light about: hardly a shadow is left, and what the sun loses comes evenly from above.
        var sun = sun*(1-0.86*rain), above = skylight+(SIMD4(grey,grey,grey,skylight.w)-skylight)*(0.7*rain)+self.sun*(0.05*rain)
        sun.w = self.sun.w*(1-0.8*rain)
        above.w = skylight.w
        return Daylight(sun:sun,skylight:above,ground:ground,high:high,mist:mist,turn:turn)
    }
}

extension ViewPose {
    /// How overcast the sky is over this place.
    var overcast: Float {
        guard course.top == .broken else {return 0}
        return max(Season.overcast(metres:climbed*3,seed:wood),min(1,0.8*season.fog))
    }
    /// The height of the sun, the clouds, the mist and which way round the sun stands, as Common.h takes them. After a shower the floor steams.
    var air: F4 {F4(light.high,overcast,min(1.2,light.mist+0.45*max(0,sky.y-sky.x)),light.turn)}
    /// The sun is behind the clouds before the rain comes, and still for a while after it.
    var shaded: Float {max(sky.x,0.75*overcast)}
    /// The year and the weather where the squirrel is. The practice oak stays in late summer.
    var season: Season {
        course.top == .broken ? Season(metres:climbed*3,seed:wood) : .still
    }
    /// The slippery places on the tree that is climbed. Ask once for each tree and keep the answer.
    var patches: [Patch] {Patch.all(on:course,seed:wood)}
    /// How far the leaves of a tree in this wood have turned. The practice oak's never do.
    func autumn(_ number: Int) -> Float {
        course.top == .broken ? Weather.autumn(tree:number,metres:climbed,seed:wood) : 0
    }
    /// Rain, wet and the season of the whole wood as the shaders read them. Nothing is climbed in a leap, so
    /// none of it changes there. W is 1 where leaves may fall. All of it is
    /// zero on the practice oak, and on any other tree with a crown.
    var sky: F4 {
        guard course.top == .broken else {return .zero}
        let now = season
        return F4(now.rain,now.wet,now.colour,1)
    }
}

/// Draws the drops and the loose leaves over the finished scene. The shaders work out every one
/// from its number, so there is nothing to upload and nothing to do per particle here.
struct Showers {
    /// Drops in the heaviest rain, then splashes by the paws and two drops on the lens.
    /// Rain.h repeats these numbers. Change both together.
    private static let motes = 1500+28+2
    private static let leaves = 56
    /// Dust in the air of a fast run.
    private static let dust = 64
    /// Dust that glitters in a ray of the sun. See Lens.h.
    private static let glints = 240
    let rain, fall, air, glow, find, puff, glint: MTLRenderPipelineState
    /// Rain is hidden by wood but hides nothing.
    private let glass: MTLDepthStencilState

    init(_ device: MTLDevice, _ library: MTLLibrary, samples: Int, book: PipelineBook) throws {
        func pipeline(_ name: String, _ look: String, blended: Bool) throws -> MTLRenderPipelineState {
            guard let vertex = library.makeFunction(name:name+"Vertex"),
                  let pixel = library.makeFunction(name:look+"Pixel") else {throw Renderer.Failure.noShader}
            let desc = MTLRenderPipelineDescriptor()
            desc.label = name
            desc.vertexFunction = vertex
            desc.fragmentFunction = pixel
            desc.rasterSampleCount = samples
            desc.depthAttachmentPixelFormat = .depth32Float
            let colour = desc.colorAttachments[0]!
            colour.pixelFormat = Lens.sceneFormat
            if blended {
                colour.isBlendingEnabled = true
                colour.sourceRGBBlendFactor = .one
                colour.destinationRGBBlendFactor = .oneMinusSourceAlpha
                colour.sourceAlphaBlendFactor = .zero
                colour.destinationAlphaBlendFactor = .one
            }
            return try book.make(device,desc)
        }
        rain = try pipeline("rain","rain",blended:true)
        fall = try pipeline("fall","fall",blended:false)
        // Seen as the drops are, only smaller and slower.
        air = try pipeline("air","rain",blended:true)
        glow = try pipeline("glare","glare",blended:true)
        find = try pipeline("findGlow","findGlow",blended:true)
        puff = try pipeline("dust","dust",blended:true)
        glint = try pipeline("glint","glint",blended:true)
        let ds = MTLDepthStencilDescriptor()
        ds.depthCompareFunction = .less
        ds.isDepthWriteEnabled = false
        guard let state = device.makeDepthStencilState(descriptor:ds) else {throw Renderer.Failure.noBuffer}
        glass = state
    }

    /// Leaves first, while the depth of the wood is still being written.
    func draw(_ e: some ForestDrawing, sky: F4, rush: Float, sunward: Float, haze: Float) {
        if sky.w > 0 {
            e.pipeline(fall)
            e.draw(.triangleStrip,count:4,instances:Self.leaves)
        }
        if sky.x > 0 || rush > 0.15 || sunward > 0.55 || haze > 0.1 {e.depth(glass)}
        if haze > 0.1 {
            e.pipeline(glint)
            e.draw(.triangleStrip,count:4,instances:Self.glints)
        }
        if sunward > 0.55 {
            e.pipeline(glow)
            e.draw(.triangleStrip,count:4,instances:1)
        }
        if rush > 0.15 {
            e.pipeline(air)
            e.draw(.triangleStrip,count:4,instances:Self.dust)
        }
        if sky.x > 0 {
            e.pipeline(rain)
            e.draw(.triangleStrip,count:4,instances:Self.motes)
        }
    }
}
