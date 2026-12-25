import MetalKit
import simd

/// What the sky does to the endless wood: a passing shower, the wet it leaves and autumn trees.
/// It changes what is seen and never how anything collides or grips.
struct Weather: Equatable, Sendable {
    /// How hard it rains, and how wet the bark and coat are.
    var rain, wet: Float
    static let dry = Weather(rain:0,wet:0)

    /// The first metres of a run are always dry. After that one shower comes in every so many.
    private static let first: Float = 40, block: Float = 90, unit: Float = 18

    private static func draw(_ number: Int, _ salt: UInt32, _ seed: UInt32) -> Float {
        var x = seed &+ UInt32(truncatingIfNeeded:number) &* 0x9e3779b9 &+ salt &* 0x85ebca6b
        x = (x ^ (x >> 16)) &* 0x7feb352d
        x = (x ^ (x >> 15)) &* 0x846ca68b
        return Float((x ^ (x >> 16)) >> 8) / 16777216
    }

    /// How far the year has gone in the wood, 0 in summer and 1 in full autumn, by the same `metres` as the
    /// hour. It drifts over a few hundred real metres each way, so nobody sees a leaf change its colour.
    static func season(metres: Float, seed: UInt32) -> Float {
        let year: Float = 300, turn: Float = 100
        func ease(_ x: Float) -> Float {let t = min(1,max(0,x));return t*t*(3-2*t)}
        // A run begins in summer. When the leaves begin to turn differs from wood to wood.
        let at = max(0,metres-35-25*draw(0,4,seed)).truncatingRemainder(dividingBy:year)
        return ease(at/turn)*(1-ease((at-year+turn+40)/turn))
    }
    /// The same for one tree, which goes early or late by its own number, 0...1.
    static func turned(_ season: Float, own: Float) -> Float {
        min(1,max(0,season*1.45-0.45*own))*(1-0.3*own)
    }
    /// A tree that is climbed. The first is late.
    static func autumn(tree: Int, metres: Float, seed: UInt32) -> Float {
        turned(season(metres:metres,seed:seed),own:tree > 0 ? draw(tree,4,seed) : 0.9)
    }

    /// `metres` climbed in the run, so that a shower carries on over a leap. `seed` is the wood's.
    static func at(metres: Float, seed: UInt32) -> Weather {
        guard metres > first else {return .dry}
        func ease(_ low: Float, _ high: Float, _ x: Float) -> Float {
            let t = min(1,max(0,(x-low)/(high-low)))
            return t*t*(3-2*t)
        }
        // The shower of this block. It has dried off before the next block begins.
        let number = Int((metres-first)/block), u = (metres-first-Float(number)*block)/unit
        let start = 2.3*draw(number,1,seed), length = 0.9+0.8*draw(number,2,seed), end = start+length
        let peak = 0.7+0.3*draw(number,3,seed)
        let rain = peak*ease(start,start+0.35*length,u)*(1-ease(end-0.4*length,end,u))
        // A few seconds of climbing soak the bark. It dries over the next tree.
        let wet = ease(start,start+0.35,u)*(1-ease(end-0.15,end+0.95,u))
        return Weather(rain:rain,wet:wet)
    }

    /// How far the grey of a shower has covered the sky. It comes up well before the first drop and goes
    /// slowly after the last, for a sky does not change in the time of a few steps.
    static func overcast(metres: Float, seed: UInt32) -> Float {
        func ease(_ low: Float, _ high: Float, _ x: Float) -> Float {
            let t = min(1,max(0,(x-low)/(high-low)))
            return t*t*(3-2*t)
        }
        let here = Int(((metres-first)/block).rounded(.down))
        return (max(0,here-1)...max(0,here+1)).map { number in
            let u = (metres-first-Float(number)*block)/unit
            let start = 2.3*draw(number,1,seed), length = 0.9+0.8*draw(number,2,seed), end = start+length
            return ease(start-1.4,start+0.25*length,u)*(1-ease(end-0.35*length,end+1.5,u))
        }.max()!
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
        return Daylight(sun:sun,skylight:above,ground:ground,high:high,mist:mist)
    }
}

extension ViewPose {
    /// How overcast the sky is over this place.
    var overcast: Float {course.top == .broken ? Weather.overcast(metres:climbed,seed:wood) : 0}
    /// The height of the sun, the clouds and the mist, as Common.h takes them. After a shower the floor steams.
    var air: F4 {F4(light.high,overcast,min(1.2,light.mist+0.45*max(0,sky.y-sky.x)),0)}
    /// The sun is behind the clouds before the rain comes, and still for a while after it.
    var shaded: Float {max(sky.x,0.75*overcast)}
    /// How far the leaves of a tree in this wood have turned. The practice oak's never do.
    func autumn(_ number: Int) -> Float {
        course.top == .broken ? Weather.autumn(tree:number,metres:climbed,seed:wood) : 0
    }
    /// Rain, wet and the season of the whole wood as the shaders read them. Nothing is climbed in a leap, so
    /// none of it changes there. W is 1 where leaves may fall. All of it is
    /// zero on the practice oak, and on any other tree with a crown.
    var sky: F4 {
        guard course.top == .broken else {return .zero}
        let now = Weather.at(metres:climbed,seed:wood)
        return F4(now.rain,now.wet,Weather.season(metres:climbed,seed:wood),1)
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
