import MetalKit
import simd

/// What is behind the squirrel on the start screen: the wood itself, as a long lens that is wide open shows it. The
/// wood is drawn small, ahead of the picture, and Stage.h spreads each point of it over a round disc. Once the camera
/// has begun to glide the whole wood is drawn in full, and the camera of Lens.swift spreads what is far off by the same
/// sums, less and less. So the one goes over into the other, and nothing comes in that was not there.
final class StageModel: ScenePart {
    /// Above this share of the start screen the wood comes from the small picture. `stageThere` in Common.h is the same.
    static let glides: Float = 0.93
    /// The size of the small picture. Its points need not be square.
    private static let wide = 360, tall = 512
    /// So many times in a second it is drawn afresh. The leaves out there only sway.
    private static let beat: Float = 1/20

    private let pixel: MTLRenderPipelineState
    let rows, rowsFar, disc: MTLComputePipelineState
    private let scene, samples, depth: MTLTexture
    /// The sums along the rows, and what comes out of them.
    let sums, soft: MTLTexture
    var pipelines: [MTLRenderPipelineState] {[pixel]}
    var kernels: [MTLComputePipelineState] {[rows,rowsFar,disc]}
    var textures: [Int:MTLTexture] {[44:soft]}
    var all: [MTLTexture] {[sums,soft]}

    init(_ kit: SceneKit) throws {
        func kernel(_ name: String) throws -> MTLComputePipelineState {
            guard let function = kit.library.makeFunction(name:name) else {throw Renderer.Failure.noShader}
            return try kit.device.makeComputePipelineState(function:function)
        }
        func picture(_ format: MTLPixelFormat, _ usage: MTLTextureUsage, _ name: String, samples: Int = 1, part: Int = 1) throws -> MTLTexture {
            let d = MTLTextureDescriptor()
            (d.width,d.height,d.pixelFormat,d.usage,d.storageMode) = (Self.wide/part,Self.tall/part,format,usage,.private)
            if samples > 1 {(d.textureType,d.sampleCount) = (.type2DMultisample,samples)}
            #if !targetEnvironment(simulator)
            // Nobody reads the depth, and the samples are put together in the tile.
            if usage == .renderTarget {d.storageMode = .memoryless}
            #endif
            guard let made = kit.device.makeTexture(descriptor:d) else {throw Renderer.Failure.noBuffer}
            made.label = name
            return made
        }
        pixel = try kit.pipeline("skyVertex","stagePixel")
        (rows,rowsFar,disc) = (try kernel("stageRows"),try kernel("stageRowsFar"),try kernel("stageDisc"))
        scene = try picture(Lens.sceneFormat,[.renderTarget,.shaderRead],"Wood behind the start screen")
        samples = kit.samples > 1 ? try picture(Lens.sceneFormat,.renderTarget,"Its samples",samples:kit.samples) : scene
        depth = try picture(.depth32Float,.renderTarget,"Its depth",samples:kit.samples)
        sums = try picture(.rgba32Float,[.shaderRead,.shaderWrite],"Its rows")
        // What is spread over discs has nothing fine left in it, so half the size will do.
        soft = try picture(.rgba16Float,[.shaderRead,.shaderWrite],"Wood out of focus",part:2)
    }

    /// Whether the wood behind comes from here in this picture.
    static func holds(_ pose: ViewPose) -> Bool {pose.menu > glides}

    /// What the last small picture shows.
    private var shown: (view: ForestFrame, time: Float)?
    private func fresh(_ f: ForestFrame) -> Bool {
        guard let shown else {return true}
        let old = shown.view, passed = f.eyeTime.w-shown.time
        var there = f.eyeTime-old.eyeTime
        there.w = 0
        return passed < 0 || passed >= Self.beat || simd_length(there) > 1e-4 || simd_distance(f.look,old.look) > 1e-4 || f.rightX.w != old.rightX.w
            || f.sun != old.sun || f.skylight != old.skylight || f.trees != old.trees || f.falls != old.falls || f.light != old.light || f.weather != old.weather
    }

    /// Draws the wood small and spreads it, if it is time to. `draw` draws it.
    func encode(_ command: MTLCommandBuffer, _ pose: ViewPose, _ frame: ForestFrame, draw: (MTLRenderCommandEncoder) -> Void) -> Bool {
        guard Self.holds(pose) else {shown = nil;return false}
        guard fresh(frame) else {return false}
        shown = (frame,frame.eyeTime.w)
        let pass = MTLRenderPassDescriptor(), a = pass.colorAttachments[0]!, z = pass.depthAttachment!
        (a.texture,a.loadAction,a.storeAction) = (samples,.clear,.store)
        if samples !== scene {(a.resolveTexture,a.storeAction) = (scene,.multisampleResolve)}
        (z.texture,z.loadAction,z.storeAction,z.clearDepth) = (depth,.clear,.dontCare,1)
        guard let e = command.makeRenderCommandEncoder(descriptor:pass) else {return false}
        e.label = "Wood behind the start screen"
        draw(e)
        e.endEncoding()
        guard let c = command.makeComputeCommandEncoder() else {return false}
        c.label = "Out of focus"
        withUnsafeBytes(of:frame) {c.setBytes($0.baseAddress!,length:$0.count,index:1)}
        for step in [Lens.Step(name:"rows",state:rows,into:[sums],from:[(0,scene)],waits:true,lines:true),
                     Lens.Step(name:"disc",state:disc,into:[soft],from:[(0,sums)],waits:true)] {
            c.setComputePipelineState(step.state)
            for (slot,texture) in step.from {c.setTexture(texture,index:slot)}
            for (i,texture) in step.into.enumerated() {c.setTexture(texture,index:Lens.made+i)}
            c.dispatchThreads(step.grid,threadsPerThreadgroup:Lens.Step.group)
        }
        c.endEncoding()
        return true
    }
    /// The same while the camera glides, out of the picture of the wood at half its size.
    func steps(_ half: MTLTexture, _ range: MTLTexture) -> [Lens.Step] {
        [Lens.Step(name:"rows",state:rowsFar,into:[sums],from:[(0,half),(1,range)],waits:true,lines:true),
         Lens.Step(name:"disc",state:disc,into:[soft],from:[(0,sums)],waits:true)]
    }
    func draw(_ e: some ForestDrawing) {
        e.pipeline(pixel)
        e.draw(.triangle,count:3,instances:1)
    }
}

extension ViewPose {
    /// The same with the light of the start screen. There the sun stands low behind the animal and to one side, so that
    /// a bright rim runs along ears, back and tail. A run begins with it on the other side of the trunk. While the
    /// camera swings round, a cloud passes, and when it has gone the sun stands where the run has it.
    var staged: ViewPose {
        guard menu > 0 else {return self}
        var pose = self
        let there = menu > 0.5
        pose.light = Daylight(sun:light.sun,skylight:light.skylight,ground:light.ground,
                              high:there && light.high > 0 ? min(light.high,MenuView.sun.high) : light.high,
                              // Mist against the light would be all that there is to see.
                              mist:light.mist*(1-MenuView.clear*menu),turn:there ? angle+MenuView.sun.turn : light.turn)
        return pose
    }
    /// How much of the sun that cloud takes.
    var cloudOnTheWay: Float {
        guard menu > 0 else {return 0}
        let x = max(0,1-abs(menu-0.5)/0.42)
        return x*x*(3-2*x)
    }
}
