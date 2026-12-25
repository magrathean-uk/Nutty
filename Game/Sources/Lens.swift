import MetalKit
import simd

/// What one picture tells the camera. Matches LensFrame in Lens.h.
struct LensFrame {
    var foot = F4.zero, other = F4.zero, shaft = F4.zero
    var eye = F4.zero, right = F4(1,0,0,1), up = F4(0,1,0,1), ahead = F4(0,0,1,0)
    var body = F4.zero, blur = F4.zero, light = F4.zero, tone = F4.zero, look = F4.zero
    /// 1 where the wood is drawn smaller than the screen.
    var small = F4.zero
}

/// The camera, from the light of the wood to the screen. The wood is drawn into a picture of true light. Out of
/// that come, at half the size and less, the rays of the sun, the glow of what is bright, what is soft because it is
/// near, and a map of how bright each part of the picture is. One pass at full size puts them together, sees to
/// exposure, film and colour and writes to the screen. Lens.h holds the shaders, both command paths take the same
/// list of steps.
final class Lens {
    /// The checks that compare pictures bit by bit look at the wood itself and do without it, and so does a
    /// simulator, whose graphics have no such formats. NUTTY_LENS=0 draws the old way, to compare.
    static let on: Bool = {
        #if CHECK_CULLING || targetEnvironment(simulator)
        return false
        #else
        return MTLCreateSystemDefaultDevice()?.supportsFamily(.apple4) == true && ProcessInfo.processInfo.environment["NUTTY_LENS"] != "0"
        #endif
    }()
    /// Three colours that share an exponent: the range of light in four bytes, as many as the screen's own pixels.
    static let sceneFormat: MTLPixelFormat = !on ? Renderer.colourFormat
        : ["16":.rgba16Float,"11":.rg11b10Float][ProcessInfo.processInfo.environment["NUTTY_SCENE"] ?? ""] ?? .rgb9e5Float
    /// Names what a test wants to do without, as in NUTTY_WITHOUT=shafts,bloom,near,far,motion,tone,exposure,grain,corners,colour.
    private static let without = Set((ProcessInfo.processInfo.environment["NUTTY_WITHOUT"] ?? "").split(separator:",").map(String.init))
    /// Or gives a part another measure, as in NUTTY_LENS_SET=tone=0.2,bloom=0.06.
    private static let given: [String:Float] = Dictionary((ProcessInfo.processInfo.environment["NUTTY_LENS_SET"] ?? "").split(separator:",").compactMap {
        let pair = $0.split(separator:"=")
        return pair.count == 2 ? Float(pair[1]).map {(String(pair[0]),$0)} : nil
    }) {$1}
    private static func share(_ part: String, _ value: Float) -> Float {without.contains(part) ? 0 : given[part] ?? value}

    /// One kernel over a whole picture. What it makes is bound from slot 10 on.
    struct Step {
        let name: String
        let state: MTLComputePipelineState
        let into: [MTLTexture]
        let from: [(slot: Int, texture: MTLTexture)]
        /// Waits for all that came before it. What stands together without it runs at once.
        let waits: Bool
        /// One thread works through a whole line.
        var lines = false
        var grid: MTLSize {MTLSize(width:lines ? 1 : into[0].width,height:into[0].height,depth:1)}
        static let group = MTLSize(width:8,height:8,depth:1)
    }
    /// The one pass that writes the screen.
    struct End {
        let state: MTLRenderPipelineState
        let from: [(slot: Int, texture: MTLTexture)]
    }
    static let made = 10, slots = 12
    /// Pictures of one size of the screen.
    private struct Plates {
        let width, height: Int
        let scene, depth, half, range, near, rays, calm, grid, close, guide, line: MTLTexture
        let down, up, exposure: [MTLTexture]
        var all: [MTLTexture] {[scene,depth,half,range,near,rays,calm,grid,close,guide,line]+down+up+exposure}
    }
    private let device: MTLDevice
    private var plates: Plates?
    private let half, shafts, calm, first, down, up, grid, guide, guideSoft, exposure, near: MTLComputePipelineState
    /// By the format of what is drawn into, and of the samples by their number.
    private let finish: [MTLPixelFormat:MTLRenderPipelineState]
    /// The same for the glide from the start screen, with what is far off out of focus. See Stage.swift.
    private let gliding: [MTLPixelFormat:MTLRenderPipelineState]
    var stage: StageModel?
    /// Whether anything of the start screen is left, and whether its camera is on the way.
    private var staged = false, glides = false
    private let resolves: [Int:MTLRenderPipelineState]
    var pipelines: [MTLRenderPipelineState] {
        Array(finish.values)+Array(gliding.values)+Array(resolves.values)
    }
    var kernels: [MTLComputePipelineState] {[half,shafts,calm,first,down,up,grid,guide,guideSoft,exposure,near]+(stage?.kernels ?? [])}
    private(set) var frame = LensFrame()
    /// 1 with everything, 0 without rays, softness and movement. A late or hot phone goes there by small steps.
    var plenty: Float = 1
    /// The most points of the wood that are drawn. A phone has a few more than it can fill sixty times a second, so
    /// the wood is drawn smaller there and the last pass brings it to the size of the screen. See lensGrown in Lens.h.
    var most = Lens.given["points"].map {$0*1_000_000} ?? Float.infinity
    private func small(_ width: Int, _ height: Int) -> (width: Int, height: Int) {
        let share = min(1,(most/Float(width*height)).squareRoot())
        if share > 0.97 {return (width,height)}
        return (Int((Float(width)*share/2).rounded())*2,Int((Float(height)*share/2).rounded())*2)
    }
    /// The height of the picture of the wood on a screen of this size.
    func tall(_ width: Int, _ height: Int) -> Int {small(width,height).height}
    /// How many times brighter than white the screen gets just now.
    var room: Float = WideLight.on ? WideLight.most : 1

    init?(_ library: MTLLibrary) throws {
        guard Self.on else {return nil}
        device = library.device
        func pipeline(_ name: String, _ formats: [MTLPixelFormat], from: String = "lensVertex") throws -> MTLRenderPipelineState {
            let d = MTLRenderPipelineDescriptor()
            d.label = name
            d.vertexFunction = library.makeFunction(name:from)
            d.fragmentFunction = library.makeFunction(name:name)
            for (i,format) in formats.enumerated() {d.colorAttachments[i].pixelFormat = format}
            return try library.device.makeRenderPipelineState(descriptor:d)
        }
        func kernel(_ name: String) throws -> MTLComputePipelineState {
            guard let function = library.makeFunction(name:name) else {throw Renderer.Failure.noShader}
            return try library.device.makeComputePipelineState(function:function)
        }
        half = try kernel("lensHalf")
        shafts = try kernel("lensShafts")
        calm = try kernel("lensCalm")
        first = try kernel("lensFirst")
        down = try kernel("lensDown")
        up = try kernel("lensUp")
        grid = try kernel("lensGrid")
        guide = try kernel("lensGuide")
        guideSoft = try kernel("lensGuideSoft")
        exposure = try kernel("lensExposure")
        near = try kernel("lensNear")
        var ends = [MTLPixelFormat:MTLRenderPipelineState](), ways = ends, tiles = [Int:MTLRenderPipelineState]()
        for format in [MTLPixelFormat.bgra8Unorm_srgb,.rgba16Float] {ends[format] = try pipeline("lensFinish",[format],from:"lensLast");ways[format] = try pipeline("stageFinish",[format],from:"lensLast")}
        if let tile = library.makeFunction(name:"lensResolve") {
            for samples in [2,4] {
                let d = MTLTileRenderPipelineDescriptor()
                d.label = "lensResolve"
                d.tileFunction = tile
                d.rasterSampleCount = samples
                d.threadgroupSizeMatchesTileSize = true
                d.colorAttachments[0].pixelFormat = Self.sceneFormat
                tiles[samples] = try library.device.makeRenderPipelineState(tileDescriptor:d,options:[],reflection:nil)
            }
        }
        (finish,gliding,resolves) = (ends,ways,tiles)
    }

    /// The pictures for a screen of this size: where the wood goes, and whether they are new. `old` may be let go
    /// once no frame can use it any more.
    func prepare(_ width: Int, _ height: Int) throws -> (scene: MTLTexture, depth: MTLTexture, fresh: [MTLTexture], old: [MTLTexture]) {
        let (width,height) = small(width,height)
        if let plates, plates.width == width, plates.height == height {return (plates.scene,plates.depth,[],[])}
        func make(_ format: MTLPixelFormat, _ part: Int, _ name: String) throws -> MTLTexture {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:format,width:max(1,(width+part-1)/part),height:max(1,(height+part-1)/part),mipmapped:false)
            // Only the wood itself is drawn. Everything smaller is written by kernels.
            d.usage = part == 1 ? [.renderTarget,.shaderRead] : [.shaderWrite,.shaderRead]
            d.storageMode = .private
            guard let made = device.makeTexture(descriptor:d) else {throw Renderer.Failure.noBuffer}
            made.label = "Lens "+name
            return made
        }
        let old = plates?.all ?? []
        func one() throws -> MTLTexture {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.r32Float,width:1,height:1,mipmapped:false)
            d.usage = [.shaderWrite,.shaderRead]
            d.storageMode = .private
            guard let made = device.makeTexture(descriptor:d) else {throw Renderer.Failure.noBuffer}
            made.label = "Lens exposure"
            return made
        }
        let made = Plates(width:width,height:height,scene:try make(Self.sceneFormat,1,"light"),depth:try make(.depth32Float,1,"depth"),
                          half:try make(.rg11b10Float,2,"half"),range:try make(.r16Float,2,"range"),near:try make(.rgba16Float,2,"near"),
                          rays:try make(.rg16Float,4,"rays"),calm:try make(.rg16Float,4,"calm rays"),
                          grid:try make(.rg16Float,16,"stops"),close:try make(.r16Float,16,"nearest"),
                          guide:try make(.rg16Float,16,"guide"),line:try make(.rg16Float,16,"soft guide"),
                          down:try [4,8,16,32,64].map {try make(.rg11b10Float,$0,"glow \($0)")},
                          up:try [4,8,16,32].map {try make(.rg11b10Float,$0,"glow up \($0)")},exposure:[try one(),try one()])
        plates = made
        last = nil
        return (made.scene,made.depth,made.all,old)
    }

    /// One number: the stops that the latest picture is brighter than its hour has it.
    var exposureNow: MTLTexture? {plates?.exposure[turn]}

    // MARK: What it knows of the picture before

    private struct Moment {
        var time: Float, tree: Int
        var eye, right, up, ahead: F4
    }
    private var last: Moment?
    private var turn = 0, count = 0

    /// Asked once for each picture, before its steps. `chest` is what nothing may blur.
    func see(_ pose: ViewPose, _ f: ForestFrame, chest: SIMD3<Float>, height: Int, samples: Int, grown: Bool) {
        let u = pose.crossing?.progress ?? 0, arrived = pose.crossing != nil && u >= Flight.rebase
        let foot = pose.crossing == nil ? SIMD3<Float>.zero : pose.next.map {Flight.offset(top:pose.course.length,angle:$0.angle)} ?? .zero
        let id = pose.tree+(arrived ? 1 : 0)
        var now = LensFrame()

        // The light that fell through the old crown goes over into that of the new one while the squirrel flies.
        let over = max(0,min(1,(u-0.15)/0.7)), share = over*over*(3-2*over)
        now.foot = F4(arrived ? -foot : .zero,1-share)
        now.other = F4(arrived ? .zero : foot,share)
        if pose.crossing == nil {(now.foot.w,now.other.w) = (1,0)}
        now.shaft = F4(Self.share("shafts",max(0,-1-f.laid.w))*plenty,Self.share("reach",20),Self.share("thin",0.05),Self.share("steps",now.other.w > 0 ? 9 : 14))

        // In the axes of this picture. They move from the foot of one tree to that of the next.
        let moment = Moment(time:pose.time,tree:id,eye:f.eyeTime,right:f.rightX,up:f.upY,ahead:f.look)
        var before = moment, passed: Float = 0
        if let last, last.tree == id || last.tree == id-1 {
            passed = pose.time-last.time
            before = last
            if last.tree != id {before.eye -= F4(foot,0)}
        }
        let known = passed > 0 && passed < 0.3
        (now.eye,now.right,now.up,now.ahead) = (before.eye,before.right,before.up,before.ahead)
        now.eye.w = samples == 1 ? -1 : 0
        now.body = F4(chest,0.20)
        // From behind the brush of the animal is what comes nearest, in its own eyes the paws do.
        let chase = min(1,max(pose.chase,pose.menu)), size = Float(height)/2622
        // A shutter that is open for a 125th of a second.
        let moves = known && !pose.reduced && pose.menu == 0 ? Self.share("motion",min(1,(1/125)/passed)) : 0
        now.blur = F4(0.082+0.208*chase,Self.share("near",3.0)*size*plenty,Self.share("far",0.16),moves*plenty)

        // How bright a picture of this hour is as a rule. Only what differs from it moves the exposure.
        let sky = Air.light(f.skylight)*f.ground.w
        let usual = log2(max(sky,0.02))+Self.share("usual",-2.6)
        let follow: Float = passed == 0 && last != nil && last!.tree == id ? 0 : known ? 1-exp(-passed/1.3) : 1
        now.light = F4(follow,usual,Self.share("exposure",-0.40),Self.share("exposure",0.45))
        now.tone = F4(Self.share("open",0.15),Self.share("hold",0.24),Self.share("bloom",0.045),Self.share("grain",0.010))
        count = pose.reduced || Self.without.contains("grain") ? 0 : (count+1)%64
        now.small.x = grown ? 1 : 0
        staged = pose.menu > 0 && stage != nil
        glides = staged && !StageModel.holds(pose)
        now.look = F4(room,Float(count),Self.share("corners",0.16),Self.share("colour",1))
        frame = now
        last = moment
        if follow > 0 {turn = 1-turn}
    }
    /// How much water and dust hangs in the air for the sun to show. Much of it early and after rain, next to nothing
    /// at noon. It lies in banks, so that there are rays now and then and not at every step.
    static func haze(_ pose: ViewPose, weather: F4, air mist: F4, sun: Float, night: Float) -> Float {
        let rain = weather.x, wet = weather.y
        func lump(_ x: Float) -> Float {
            func at(_ n: Int) -> Float {
                var k = UInt32(truncatingIfNeeded:n) &* 2654435761 &+ pose.wood &* 40503
                k = (k ^ (k >> 15)) &* 0x2c1b3c6d
                return Float((k ^ (k >> 13)) >> 8)/16777216
            }
            let n = floor(x), t = x-n, s = t*t*(3-2*t)
            return at(Int(n))*(1-s)+at(Int(n)+1)*s
        }
        if let asked = given["haze"] {return asked}
        let bank = lump(pose.climbed/4.5+0.5), many = min(1,max(0,(bank-0.28)/0.40)), gift = 0.12+0.88*many*many*(3-2*many)
        let air = 0.05+0.70*mist.z+0.40*wet
        return max(0,sun*(1-rain)*(1-0.75*night)*air*gift)*(1-0.6*pose.menu)
    }

    // MARK: The passes

    /// Puts the samples together inside the tile. Without a state for them the plain mean has to do.
    func resolve(samples: Int) -> MTLRenderPipelineState? {resolves[samples]}

    /// Everything after the wood but the last pass, in order. The glow goes down through the sizes while the rays are
    /// followed, and what is short waits beside what is long.
    func steps(shadow: MTLTexture, dapple: MTLTexture, crown: MTLTexture) -> [Step] {
        guard let p = plates else {return []}
        var list = [Step]()
        func add(_ name: String, _ state: MTLComputePipelineState, _ into: [MTLTexture], _ from: [(Int,MTLTexture)], waits: Bool = true) {
            list.append(Step(name:name,state:state,into:into,from:from.map {(slot:$0.0,texture:$0.1)},waits:waits))
        }
        let shining = frame.shaft.x > 0.002
        add("half",half,[p.half,p.range],[(0,p.scene),(1,p.depth)])
        add("glow",first,[p.down[0]],[(0,p.half)])
        if glides, let stage {list += stage.steps(p.half,p.range)}
        if shining {add("rays",shafts,[p.rays],[(0,p.range),(3,crown),(6,shadow),(8,dapple)],waits:false)}
        add("stops",grid,[p.grid,p.close],[(0,p.down[0]),(1,p.range)])
        add("glow",down,[p.down[1]],[(0,p.down[0])],waits:false)
        if shining {add("calm rays",calm,[p.calm],[(0,p.rays)],waits:false)}
        add("guide",guide,[p.guide],[(0,p.grid)])
        if frame.light.x > 0 {add("exposure",exposure,[p.exposure[turn]],[(0,p.grid),(1,p.exposure[1-turn])],waits:false)}
        if frame.blur.y > 0 {add("near",near,[p.near],[(0,p.half),(1,p.range),(2,p.close)],waits:false)}
        add("glow",down,[p.down[2]],[(0,p.down[1])],waits:false)
        add("soft guide",guideSoft,[p.line],[(0,p.guide)])
        add("glow",down,[p.down[3]],[(0,p.down[2])],waits:false)
        add("glow",down,[p.down[4]],[(0,p.down[3])])
        for k in p.up.indices.reversed() {
            add("glow",up,[p.up[k]],[(0,k == p.up.count-1 ? p.down[k+1] : p.up[k+1]),(1,p.down[k])])
        }
        return list
    }
    /// The last pass, which puts all of it together and writes a picture of this format.
    func end(_ format: MTLPixelFormat) -> End? {
        guard let p = plates, let state = (staged ? gliding : finish)[format] else {return nil}
        return End(state:state,from:(staged ? [(9,stage!.soft)] : [])+[(0,p.scene),(1,p.depth),(2,p.half),(3,p.range),(4,p.near),(5,p.exposure[turn]),(6,p.calm),(7,p.up[0]),(8,p.line)])
    }

    func encode(_ command: MTLCommandBuffer, _ target: MTLTexture, shadow: MTLTexture, dapple: MTLTexture, crown: MTLTexture, forest: inout ForestFrame,
                begin: (MTLComputePassDescriptor) -> Void = {_ in}, finish: (MTLRenderPassDescriptor) -> Void = {_ in}) throws {
        guard let end = end(target.pixelFormat) else {throw Renderer.Failure.encoding}
        let way = MTLComputePassDescriptor()
        way.dispatchType = .concurrent
        begin(way)
        guard let c = command.makeComputeCommandEncoder(descriptor:way) else {throw Renderer.Failure.encoding}
        c.label = "Lens"
        c.setBytes(&frame,length:MemoryLayout<LensFrame>.stride,index:0)
        c.setBytes(&forest,length:MemoryLayout<ForestFrame>.stride,index:1)
        for step in steps(shadow:shadow,dapple:dapple,crown:crown) {
            if step.waits {c.memoryBarrier(scope:.textures)}
            c.setComputePipelineState(step.state)
            for (slot,texture) in step.from {c.setTexture(texture,index:slot)}
            for (i,texture) in step.into.enumerated() {c.setTexture(texture,index:Self.made+i)}
            c.dispatchThreads(step.grid,threadsPerThreadgroup:Step.group)
        }
        c.endEncoding()
        let pass = MTLRenderPassDescriptor()
        (pass.colorAttachments[0].texture,pass.colorAttachments[0].loadAction,pass.colorAttachments[0].storeAction) = (target,.dontCare,.store)
        finish(pass)
        guard let e = command.makeRenderCommandEncoder(descriptor:pass) else {throw Renderer.Failure.encoding}
        e.label = "Film"
        e.setRenderPipelineState(end.state)
        for (slot,texture) in end.from {
            e.setFragmentTexture(texture,index:slot)
            e.setVertexTexture(texture,index:slot)
        }
        e.setFragmentBytes(&frame,length:MemoryLayout<LensFrame>.stride,index:0)
        e.setFragmentBytes(&forest,length:MemoryLayout<ForestFrame>.stride,index:1)
        e.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3)
        e.endEncoding()
    }
}

/// Light brighter than white paper, on a screen that can show it. The picture then goes to the screen in 16-bit
/// float, and only the sun, glints, wet edges and the brightest gaps in the crown go up there. "HDR" in Options
/// switches it, and there is no such row where the screen has no room above white.
enum WideLight {
    /// Tests ask for it with NUTTY_WIDE=1. The game asks its screen.
    static let on = ProcessInfo.processInfo.environment["NUTTY_WIDE"] == "1"
    /// Times as bright as white, at the most. More than that dazzles in a dark room.
    static let most: Float = 4
    static let format: MTLPixelFormat = .rgba16Float, plain: MTLPixelFormat = .bgra8Unorm_srgb

    /// Whether the screen of `view` ever gets brighter than white.
    @MainActor static func possible(_ view: MTKView) -> Bool {
        // The enlarger of MetalFX, which only a test asks for, takes ordinary pictures.
        let asked = ProcessInfo.processInfo.environment
        guard Lens.on, asked["NUTTY_WIDE"] != "0", asked["NUTTY_METALFX"] ?? "0" == "0" else {return false}
        #if os(iOS)
        return (view.window?.screen ?? UIScreen.main).potentialEDRHeadroom > 1.2
        #elseif os(macOS)
        return (view.window?.screen ?? NSScreen.main).map {$0.maximumPotentialExtendedDynamicRangeColorComponentValue > 1.2} ?? false
        #else
        return false
        #endif
    }
    /// The room above white at this moment. It shrinks as the screen gets brighter or the phone hotter.
    @MainActor static func room(_ view: MTKView) -> Float {
        #if os(iOS)
        return min(most,max(1,Float((view.window?.screen ?? UIScreen.main).currentEDRHeadroom)))
        #elseif os(macOS)
        return min(most,max(1,Float((view.window?.screen ?? NSScreen.main)?.maximumExtendedDynamicRangeColorComponentValue ?? 1)))
        #else
        return 1
        #endif
    }
    /// Tells the view and its layer what its pictures hold from now on.
    @MainActor static func dress(_ view: MTKView, _ wide: Bool) {
        view.colorPixelFormat = wide ? format : plain
        #if !os(tvOS)
        guard let layer = view.layer as? CAMetalLayer else {return}
        layer.colorspace = wide ? CGColorSpace(name:CGColorSpace.extendedLinearSRGB) : nil
        // The camera keeps to the room there is. The system must not press the picture together once more.
        if #available(iOS 18, macOS 15, *) {layer.toneMapMode = wide ? .never : .automatic}
        if #available(iOS 26, macOS 26, *) {
            layer.preferredDynamicRange = wide ? .high : .standard
            layer.contentsHeadroom = wide ? CGFloat(most) : 0
        } else {layer.wantsExtendedDynamicRangeContent = wide}
        #endif
    }
}

extension Daylight {
    /// Sunlit against shaded bark on the side of a trunk that looks to the sun, with the arithmetic of sceneLight in
    /// Forest.metal, for a spot that nothing covers.
    func contrast(rain: Float) -> Float {
        let L = OakSun.direction, facing = hypotf(L.x,L.z)
        let sun = SIMD3(sun.x,sun.y,sun.z), sky = SIMD3(skylight.x,skylight.y,skylight.z), low = SIMD3(ground.x,ground.y,ground.z)
        let grey = simd_dot(sun,SIMD3(0.25,0.62,0.13)), strewn = SIMD3(repeating:grey)*0.38+sun*0.62
        var shade = (low+(sky-low)*0.55)*SIMD3(1,0.95,0.90)
        shade += strewn*SIMD3(0.037,0.031,0.023)*((1-0.6*rain)*(0.5+0.68*(0.5+0.5*facing)))
        let late = min(1,max(0,((sun.x-sun.z)/max(sun.x,0.001)-0.40)*3)), side = min(1,0.42+0.62*facing/hypotf(facing,0.12))
        shade += sun*(late*0.105*side*side)
        return Air.light(shade+sun*facing)/Air.light(shade)
    }
    /// The same light with as much between sun and shade as photographs of a wood have: about 4 to 1 at midday, 3 to 1
    /// under a low sun and 2 to 1 under cloud. Before anything is done to a picture its light must be right. Where it
    /// is right already nothing changes, and the night is left alone.
    func balanced(rain: Float) -> Daylight {
        let day = min(1,max(0,(high+2)/6))
        guard day > 0 else {return self}
        let up = min(1,max(0,(high-15)/40)), fair = 3+up*up*(3-2*up), goal = fair+(2-fair)*min(1,rain*1.3)
        let k = powf((goal-1)/max(0.05,contrast(rain:rain)-1),day), s = powf(k,0.40), a = powf(k,-0.60)
        return Daylight(sun:SIMD4(sun.x*s,sun.y*s,sun.z*s,sun.w),skylight:SIMD4(skylight.x*a,skylight.y*a,skylight.z*a,skylight.w),
                        ground:SIMD4(ground.x*a,ground.y*a,ground.z*a,ground.w),high:high,mist:mist)
    }
}
