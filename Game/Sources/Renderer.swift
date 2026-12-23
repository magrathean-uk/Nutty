import Foundation
import MetalKit
import simd

struct ViewPose {
    var height: Float
    var angle: Float
    var stride: Float
    var time: Float
    var turning: Float = 0
    /// Eye shift in the local frame (across, up, away from trunk) and pitch.
    var reaction: SIMD4<Float> = .zero
    /// Without holds, the paws are placed as if this height, angle and turn had been steady.
    var leftHold: Climb.Hold? = nil
    var rightHold: Climb.Hold? = nil
    var boughs: [Limb] = []
    var liftFactor: Float = 1
}

extension ViewPose {
    static let pitch: Float = 0.34
    static let eyeOffset: Float = 0.116

    /// The narrowest phones need extra horizontal room to read the gripping paw.
    static func projectionScale(aspect: Float) -> Float {
        max(tan(Float.pi*38/180), min(0.96,0.42/max(aspect,0.1)))
    }
    init(run: Climb, tail: Float = 0, reduced: Bool = false) {
        self.init(from:run,to:run,blend:1,tail:tail,reduced:reduced)
    }

    static let reactionLength: Float = 0.36
    static func recoil(_ hit: Climb.Blow, at time: Float) -> SIMD4<Float> {
        // Displacement of a critically damped spring after a velocity impulse.
        // Use a single quiet deflection with no oscillating camera shake.
        let age = time-hit.time
        guard age > 0 && age < reactionLength else {return .zero}
        let decay: Float = hit.fatal ? 25 : 33
        let fade = min(1,(reactionLength-age)*20)
        let travel = hit.lostSpeed * age * exp(-decay * age) * fade * fade * (3-2*fade)
        // Positive side means the bough was on our right, so glance left.
        return SIMD4(-hit.side * 0.31,-0.44,0.115,hit.fatal ? 0.82 : 0.49)*travel
    }

    /// Part way through one simulation step, `blend` in 0...1.
    init(from previous: Climb, to run: Climb, blend: Float, tail: Float = 0, reduced: Bool = false) {
        func between(_ a: Float, _ b: Float) -> Float { a + (b - a) * blend }
        let stride = between(previous.stride, run.stride)
        self.init(height: between(previous.height, run.height), angle: between(previous.angle, run.angle),
                  stride: stride, time: between(previous.elapsed, run.elapsed),
                  turning: between(previous.lean, run.lean))
        // A paw that lands during this step keeps its old hold until the drawn stride gets there.
        func hold(_ side: Float, _ path: KeyPath<Climb, Climb.Hold>) -> Climb.Hold {
            let landed = Self.landings(side, stride) == Self.landings(side, run.stride)
            return (landed ? run : previous)[keyPath: path]
        }
        leftHold = hold(-1, \.leftTarget)
        rightHold = hold(1, \.rightTarget)
        boughs = run.boughs
        if run.phase == .impact || run.phase == .summit {
            // The returning paw catches up and closes on the bark. A
            // loaded claw stays on its original point through the stop.
            let gather = min(1,max(0,tail / 0.093))
            liftFactor = 1-gather*gather*(3-2*gather)
        }
        if !reduced {
            if run.phase == .impact || run.phase == .summit {time += max(0,tail)}
            // If a second contact replaces a scrape partway through the tick,
            // retain the old impulse until the new contact time.
            let hit = run.blow.flatMap { time < $0.time ? previous.blow : $0 }
            if let hit {reaction = Self.recoil(hit,at:time)}
        }
    }

    /// Counts the same half-cycle edges as the simulation's `.left` and `.right`.
    private static func landings(_ side: Float, _ stride: Float) -> Int {
        (Int(stride * 2) + (side < 0 ? 1 : 0)) / 2
    }

    /// A grip on the bark. Heights and lift use metres. Angles use radians.
    /// It stays on its hold while loaded, then swings to where the body will be at its next contact.
    typealias Grip = (angle: Float, height: Float, lift: Float)
    func paw(_ side: Float) -> Grip {
        let pair = grips()
        return side<0 ? pair.0 : pair.1
    }

    /// The reaching paw must stay on its side of a planted paw, even
    /// in a tight turn. Weight by the unscaled lift so stopping cannot
    /// pull either hand sideways while the tips close on the bark.
    func grips() -> (Grip,Grip) {
        let left = unrestrictedPaw(-1), right = unrestrictedPaw(1)
        let wl = left.lift*left.lift, wr = right.lift*right.lift
        let sum = max(1e-10,wl+wr)
        var a = Climb.Hold(height:left.height,angle:left.angle)
        var b = Climb.Hold(height:right.height,angle:right.angle)
        // Ease through five millimetres before either forearm reaches its limit.
        let x = 0.057 - (b.angle-a.angle)*Course.radius
        let band: Float = 0.005
        let fade = max(0,min(1,(x+band)/(2*band)))
        let gap = (band*fade*fade+max(0,x-band))/Course.radius
        a.angle -= gap*wl/sum
        b.angle += gap*wr/sum
        a = a.braced(-1,against:boughs,lift:left.lift)
        b = b.braced(1,against:boughs,lift:right.lift)
        return ((a.angle,a.height,left.lift*liftFactor),(b.angle,b.height,right.lift*liftFactor))
    }

    private func unrestrictedPaw(_ side: Float) -> (angle: Float, height: Float, lift: Float) {
        let landings = Self.landings(side, stride), cycle = Climb.Tuning.strideLength
        let phase = stride + (side < 0 ? 0.5 : 0) - Float(landings)
        func landing(after distance: Float) -> Climb.Hold {
            Climb.Gait.landing(side, body: Climb.Hold(height: height, angle: angle), lean: turning * min(1, 2*stride), after: distance)
        }
        var hold = (side < 0 ? leftHold : rightHold) ?? landing(after: -cycle * phase)
        if leftHold == nil && rightHold == nil && landings == 0 {
            // A still from before this paw's first contact.
            let start = side < 0 ? Climb.Gait.leftStart : Climb.Gait.rightStart
            hold = Climb.Hold(height: start.height + height - cycle * stride, angle: start.angle + angle)
        }
        guard phase > Climb.Gait.loaded else { return (hold.angle, hold.height, 0) }

        // Both forearms are in their first swing while the
        // shoulders are still accelerating. Use the quicker opening
        // there, then ease lateral release after each full grip.
        let t = min(1, (phase - Climb.Gait.loaded) / (1 - Climb.Gait.loaded))
        func ease(_ w: Float) -> Float { w * w * (3 - 2 * w) }
        let along = ease(pow(t, 0.75)), arch = sin(.pi * t)
        let across = ease(landings==0 ? t.squareRoot() : pow(t,0.70))
        // The body's remaining travel shrinks to nothing at contact, so the paw meets still bark.
        let next = landing(after: cycle * (1 - phase))
        return (hold.angle + (next.angle - hold.angle) * across + side * arch * 0.005 / Course.radius,
                hold.height + (next.height - hold.height) * along, 0.012 * arch)
    }
}

typealias F4 = SIMD4<Float>
struct ForestFrame {
    var eyeTime: F4
    var rightX: F4
    var upY: F4
    var look: F4
    var light: F4
    var left: F4
    var right: F4
    var focus: F4
    var feedback: F4
    var grid: F4
    var rootLeft, rootRight: F4
    var sunX, sunY, breeze: F4
}

/// Expand every moving batch by the largest combined branch and blade swing.
private struct SectionBounds {
    let slice: Range<Int>
    let centre, half: SIMD3<Float>
    init(_ mesh: OakMesh, _ slice: Range<Int>, allowance:Float) {
        var lo = SIMD3<Float>(repeating:Float.infinity), hi = -lo
        for index in mesh.indices[slice] {
            let p = mesh.vertices[Int(index)].position
            let q = SIMD3(p.x,p.y,p.z)
            lo = simd_min(lo,q)
            hi = simd_max(hi,q)
        }
        self.slice = slice
        centre = (hi+lo)*0.5
        half = (hi-lo)*0.5+SIMD3(repeating:allowance)
    }
}

private struct ClipVolume {
    private typealias V = SIMD3<Float>
    private struct Plane {
        let axis, absolute: V
        let distance: Float
        init(_ axis: V, _ distance: Float = 0) {
            self.axis = axis
            absolute = abs(axis)
            self.distance = distance
        }
        func includes(_ offset: V, _ span: V) -> Bool {
            simd_dot(axis,offset)+simd_dot(absolute,span)+distance >= 0
        }
    }
    private let origin: V
    private let a,b,c,d,e,g: Plane
    init(_ f: ForestFrame, shadow: Bool) {
        func xyz(_ p: F4) -> V { V(p.x,p.y,p.z) }
        if shadow {
            // Same basis as shadowNdc in Forest.metal.
            origin = xyz(f.focus)
            let z = xyz(f.light), x = simd_normalize(simd_cross(V(0,1,0),z))
            let y = simd_cross(z,x)
            a = Plane(x,2.05); b = Plane(-x,2.05)
            c = Plane(y,2.05); d = Plane(-y,2.05)
            e = Plane(z,0.5/0.071); g = Plane(-z,0.5/0.071)
        } else {
            origin = xyz(f.eyeTime)
            let z = xyz(f.look), x = xyz(f.rightX), y = xyz(f.upY)
            a = Plane(z*f.rightX.w+x); b = Plane(z*f.rightX.w-x)
            c = Plane(z*f.upY.w+y); d = Plane(z*f.upY.w-y)
            e = Plane(z); g = Plane(-z,40.1)
        }
    }
    func touches(_ box: SectionBounds) -> Bool {
        let p = box.centre-origin, h = box.half
        return a.includes(p,h) && b.includes(p,h) && c.includes(p,h)
            && d.includes(p,h) && e.includes(p,h) && g.includes(p,h)
    }
}

/// Both command APIs consume the same mesh ranges and draw order. Only binding
/// resources and submitting the commands differ.
protocol ForestDrawing {
    func pipeline(_ state: MTLRenderPipelineState)
    func mesh(_ vertices: MTLBuffer, offset: Int, part: UInt32, wind: MTLBuffer?)
    func indexed(_ buffer: MTLBuffer, count: Int, type: MTLIndexType, offset: Int, base: Int)
    func draw(_ type: MTLPrimitiveType, count: Int, instances: Int)
    func depth(_ state: MTLDepthStencilState)
}

private struct MetalDrawing: ForestDrawing {
    let encoder: MTLRenderCommandEncoder
    func pipeline(_ state: MTLRenderPipelineState) { encoder.setRenderPipelineState(state) }
    func depth(_ state: MTLDepthStencilState) { encoder.setDepthStencilState(state) }
    func mesh(_ vertices: MTLBuffer, offset: Int, part: UInt32, wind: MTLBuffer?) {
        var index = part
        encoder.setVertexBuffer(vertices, offset: offset, index: 0)
        encoder.setVertexBytes(&index, length: MemoryLayout<UInt32>.stride, index: 2)
        if let wind {
            encoder.setVertexBuffer(wind, offset: 0, index: 4)
        } else {
            var still = OakBreeze.Weight.zero
            encoder.setVertexBytes(&still, length: MemoryLayout<OakBreeze.Weight>.stride, index: 4)
        }
    }
    func indexed(_ buffer: MTLBuffer, count: Int, type: MTLIndexType, offset: Int, base: Int) {
        encoder.drawIndexedPrimitives(type: .triangle, indexCount: count, indexType: type,
                                      indexBuffer: buffer, indexBufferOffset: offset,
                                      instanceCount: 1, baseVertex: base, baseInstance: 0)
    }
    func draw(_ type: MTLPrimitiveType, count: Int, instances: Int) {
        encoder.drawPrimitives(type: type, vertexStart: 0, vertexCount: count, instanceCount: instances)
    }
}

/// Draw the regular trunk in narrow strips. Every strip has the same
/// index pattern and starts at its own vertex in the full grid.
private struct TrunkStrips {
    static let width = 16, rows = 432
    static let upperEye = Course.length + 0.1
    private let vertices, indices: MTLBuffer
    struct Band {
        let low, high:Int
        let core, edge:Float
    }
    private let bands:[Band]
    private let centres:[Float]

    init(_ device: MTLDevice, _ radii: [Float], grid: [OakVertex]) throws {
        let cols = Grove.trunkColumns, strideCount = cols+1
        precondition(cols.isMultiple(of:Self.width) && Self.rows*strideCount+Self.width<=Int(UInt16.max))
        var order = [UInt16]()
        order.reserveCapacity(Self.rows*Self.width*6)
        for j in 0..<Self.rows {
            for k in 0..<Self.width {
                let a = UInt16(j*strideCount+k), b = a+UInt16(strideCount)
                order.append(contentsOf:[a,a+1,b,b,a+1,b+1])
            }
        }
        guard let v = device.makeBuffer(bytes:grid,length:grid.count*MemoryLayout<OakVertex>.stride),
              let buf = device.makeBuffer(bytes:order,length:order.count*MemoryLayout<UInt16>.stride) else {
            throw Renderer.Failure.noBuffer
        }
        v.label = "Climbing oak"
        vertices = v
        buf.label = "Reusable oak strip"
        indices = buf
        let n = cols/Self.width
        centres = (0..<n).map {((Float($0)+0.5)/Float(n)-0.5)*2*Float.pi}
        bands = stride(from:0,to:Grove.trunkRows,by:Self.rows).map { base in
            let end = min(Grove.trunkRows,base+Self.rows)
            // An entire triangle lies outside the inscribed cylinder
            // through the two angular endpoints. Include all heights
            // between it and any position of the eye during the climb.
            let limit = Int(ceil((Self.upperEye-Grove.trunkBase)*Float(Grove.trunkRows)/Grove.trunkHeight))
            let stop = min(Grove.trunkRows,max(limit,end))
            let inner = radii.prefix((stop+1)*strideCount).min()!
            let core = inner*cos(.pi/Float(cols))-0.001
            let outer = radii[base*strideCount..<(end+1)*strideCount].max()!
            return Band(low:base,high:end,core:core,edge:acos(core/outer))
        }
    }

    var buffers: [MTLBuffer] { [vertices, indices] }

    func draw(_ e: some ForestDrawing, from bottom:Int, to top:Int, eye:F4, shadow:Bool) {
        e.mesh(vertices, offset: 0, part: 0, wind: nil)
        let lowerEye = Grove.trunkBase + Float(bottom)*Grove.trunkHeight/Float(Grove.trunkRows)
        let theta = atan2(eye.x,eye.z)
        let radius = hypotf(eye.x,eye.z)
        for band in bands {
            let first = max(band.low,bottom), end = min(top,band.high)
            if end<=first {continue}
            // Two tangents to the inner cylinder bound all visible
            // points. Beyond that angle the sightline crosses solid
            // trunk first. Keep one extra half-strip for the corners.
            let hide = !shadow && radius>band.core && eye.y<=Self.upperEye && eye.y>=lowerEye
            let limit = hide ? acos(band.core/radius)+band.edge+Float.pi/Float(centres.count) : Float.pi
            for k in centres.indices where !hide || abs(Climb.wrap(centres[k]-theta))<=limit {
                let base = first*(Grove.trunkColumns+1)+k*Self.width
                e.indexed(indices, count: (end-first)*Self.width*6, type: .uint16, offset: 0, base: base)
            }
        }
    }
}

private struct GpuMesh {
    private let sections: [SectionBounds]
    let vertices: MTLBuffer
    let indices: MTLBuffer
    let count: Int
    private let movement: MTLBuffer?

    init(_ device:MTLDevice,_ mesh:OakMesh,label:String,batchSize:Int = 0,
         wind:[OakBreeze.Weight] = []) throws {
        if wind.isEmpty {
            movement = nil
        } else {
            guard wind.count == mesh.vertices.count,
                  let data = device.makeBuffer(bytes:wind,length:wind.count*MemoryLayout<OakBreeze.Weight>.stride)
            else {throw Renderer.Failure.noBuffer}
            data.label = label + " wind weights"
            movement = data
        }
        if batchSize > 0 {
            let strideCount = batchSize * 3
            sections = stride(from:0,to:mesh.indices.count,by:strideCount).map {
                SectionBounds(mesh, $0..<min(mesh.indices.count,$0+strideCount),
                              allowance:wind.isEmpty ? 0.02 : OakBreeze.extent)
            }
        } else {sections = []}
        guard let v = device.makeBuffer(bytes: mesh.vertices, length: mesh.vertices.count * MemoryLayout<OakVertex>.stride),
              let i = device.makeBuffer(bytes: mesh.indices, length: mesh.indices.count * MemoryLayout<UInt32>.stride) else {
            throw Renderer.Failure.noBuffer
        }
        v.label = label
        i.label = label + " indices"
        vertices = v
        indices = i
        count = mesh.indices.count
    }

    var buffers: [MTLBuffer] { [vertices, indices] + (movement.map { [$0] } ?? []) }

    func draw(_ e: some ForestDrawing, part: UInt32 = 0, span: Range<Int>? = nil,
              volume: ClipVolume? = nil) {
        e.mesh(vertices, offset: 0, part: part, wind: movement)
        func send(_ slice: Range<Int>) {
            e.indexed(indices, count: slice.count, type: .uint32, offset: slice.lowerBound * 4, base: 0)
        }
        guard let volume, !sections.isEmpty else {send(span ?? 0..<count);return}
        // Keep submission order. Batch across short gaps so a tiny discarded
        // section cannot cost more in draw calls than it saves on screen.
        var start = -1, end = 0
        for chunk in sections where volume.touches(chunk) {
            if start < 0 { start = chunk.slice.lowerBound }
            else if chunk.slice.lowerBound-end > 850 {
                send(start..<end)
                start = chunk.slice.lowerBound
            }
            end = chunk.slice.upperBound
        }
        if start >= 0 { send(start..<end) }
    }
}

final class Renderer {
    enum Failure: Error { case noDevice, noBuffer, noShader, missingAsset(String), encoding }
    static let colourFormat: MTLPixelFormat = .bgra8Unorm_srgb
    let device: MTLDevice
    private let queue: MTLCommandQueue
    #if PROFILE_SCENE
    var stageCounters: MTLCounterSampleBuffer?
    private func measure(_ descriptor: MTLRenderPassDescriptor, at base: Int) {
        guard let counters = stageCounters, let slot = descriptor.sampleBufferAttachments[0] else { return }
        slot.sampleBuffer = counters
        slot.startOfVertexSampleIndex = base
        slot.endOfVertexSampleIndex = base + 1
        slot.startOfFragmentSampleIndex = base + 2
        slot.endOfFragmentSampleIndex = base + 3
    }
    #endif
    let bark: Bark
    let samples: Int
    #if CHECK_FOREST
    var skyOnly = false
    #endif
    private var aaColour, aaDepth: MTLTexture?
    private let sky, main, plants: MTLRenderPipelineState
    let shade: MTLRenderPipelineState
    let library: MTLLibrary
    let libraryName: String
    private let mossBuffer: MTLBuffer
    private let sprigs, dapple, cloudNoise: MTLTexture
    private let bedStarts: [Int]
    private let depthState: MTLDepthStencilState
    private static let shadowEdge = 1536
    private var classicShadow: MTLTexture?
    let radialSamples: MTLBuffer
    private let wood, leaves, left, right: GpuMesh
    private let strips: TrunkStrips
    #if CHECK_CULLING
    private let trunk: GpuMesh
    #endif
    private let textures: [MTLTexture]

    private static func modernLibrary(device: MTLDevice, bundle: Bundle) -> MTLLibrary? {
        #if !targetEnvironment(simulator)
        if #available(iOS 27, macOS 27, tvOS 27, *), device.supportsFamily(.metal4),
           ProcessInfo.processInfo.environment["NUTTY_METAL"] != "legacy",
           let url = bundle.url(forResource: "Forest41", withExtension: "metallib") {
            return try? device.makeLibrary(URL: url)
        }
        #endif
        return nil
    }

    init(device: MTLDevice, bundle: Bundle = .main, colourSamples: Int? = nil, shaders:MTLLibrary? = nil,
         preferModernShaders: Bool = true) throws {
        self.device = device
        guard let queue = device.makeCommandQueue() else { throw Failure.noDevice }
        self.queue = queue
        // A small repeatable noise tile drives three scales of cloud cover.
        // Only open sky uses it. No timer or texture uploads per frame.
        let tile = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.r8Unorm,width:128,height:128,mipmapped:false)
        tile.storageMode = .shared
        tile.usage = .shaderRead
        guard let cloud = device.makeTexture(descriptor:tile) else {throw Failure.noBuffer}
        var seed:UInt32 = 0x9a41be1
        let noise = (0..<16384).map { _ -> UInt8 in
            seed = seed &* 1664525 &+ 1013904223
            return UInt8(seed >> 24)
        }
        cloud.label = "High cloud"
        noise.withUnsafeBytes { cloud.replace(region:MTLRegionMake2D(0,0,128,128),mipmapLevel:0,withBytes:$0.baseAddress!,bytesPerRow:128) }
        cloudNoise = cloud
        let requested = colourSamples ?? Int(ProcessInfo.processInfo.environment["NUTTY_SAMPLES"] ?? "1") ?? 1
        let sampleCount = ([2,4].contains(requested) && device.supportsTextureSampleCount(requested)
                           && device.supportsFamily(.apple1)) ? requested : 1
        self.samples = sampleCount
        // OS 27 devices get a separate MSL 4.1 library. Keep the deployment
        // target library for older systems, simulators and reference tests.
        let library: MTLLibrary
        if let shaders {
            library = shaders
            libraryName = "reference"
        } else if preferModernShaders, let modern = Self.modernLibrary(device: device, bundle: bundle) {
            library = modern
            libraryName = "Forest41"
        } else {
            library = try device.makeDefaultLibrary(bundle: bundle)
            libraryName = "default"
        }
        self.library = library
        func pipeline(_ vertex: String, _ pixel: String? = nil) throws -> MTLRenderPipelineState {
            let desc = MTLRenderPipelineDescriptor()
            desc.label = vertex
            guard let v = library.makeFunction(name: vertex) else { throw Failure.noShader }
            desc.vertexFunction = v
            if let name = pixel {
                guard let f = library.makeFunction(name: name) else { throw Failure.noShader }
                desc.fragmentFunction = f
                desc.rasterSampleCount = sampleCount
                desc.isAlphaToCoverageEnabled = sampleCount > 1 && name != "skyPixel"
                desc.isAlphaToOneEnabled = desc.isAlphaToCoverageEnabled
                desc.colorAttachments[0].pixelFormat = Self.colourFormat
            }
            desc.depthAttachmentPixelFormat = .depth32Float
            return try device.makeRenderPipelineState(descriptor: desc)
        }
        sky = try pipeline("skyVertex", "skyPixel")
        main = try pipeline("sceneVertex", "scenePixel")
        shade = try pipeline("depthVertex")
        plants = try pipeline("sprigVertex","sprigPixel")
        let ds = MTLDepthStencilDescriptor()
        ds.depthCompareFunction = .less
        ds.isDepthWriteEnabled = true
        guard let state = device.makeDepthStencilState(descriptor: ds) else { throw Failure.noBuffer }
        depthState = state
        let loader = MTKTextureLoader(device: device)
        textures = try ["Bark","Grain","Detail","Canopy","Leaf","Coat"].map { name in
            try autoreleasepool {
                let leaf = name == "Leaf"
                guard let url = bundle.url(forResource:name, withExtension:leaf ? "png" : "ktx") else {
                    throw Failure.missingAsset(name)
                }
                // KTX files already contain all levels, the orientation and sRGB flag.
                // Asking MetalKit to flip a compressed texture makes loading fail.
                var options: [MTKTextureLoader.Option:Any] = [.textureUsage: MTLTextureUsage.shaderRead.rawValue]
                if leaf {
                    options[.SRGB] = true
                    options[.generateMipmaps] = true
                    options[.origin] = MTKTextureLoader.Origin.topLeft
                }
                let tex = try loader.newTexture(URL:url,options:options)
                tex.label = name
                return tex
            }
        }
        guard let mossURL = bundle.url(forResource:"Sprigs",withExtension:"ktx") else {
            throw Failure.missingAsset("Sprigs")
        }
        sprigs = try loader.newTexture(URL:mossURL,options:[.textureUsage:MTLTextureUsage.shaderRead.rawValue])
        sprigs.label = "Moss fronds"
        let vol = MTLTextureDescriptor()
        let w = OakSun.width, h = OakSun.height, count = OakSun.slices
        vol.textureType = .type3D
        vol.width = w
        vol.height = h
        vol.depth = count
        vol.pixelFormat = .r8Unorm
        vol.storageMode = .shared
        vol.usage = .shaderRead
        guard let stamp = bundle.url(forResource:"Dapple",withExtension:"bin"),
              let data = try? Data(contentsOf:stamp,options:.mappedIfSafe), data.count==w*h*count
        else {throw Failure.missingAsset("Dapple")}
        guard let field = device.makeTexture(descriptor:vol) else {throw Failure.noBuffer}
        data.withUnsafeBytes { bytes in
            field.replace(region:MTLRegionMake3D(0,0,0,w,h,count),mipmapLevel:0,slice:0,
                          withBytes:bytes.baseAddress!,bytesPerRow:w,bytesPerImage:w*h)
        }
        dapple = field
        dapple.label = "Transmitted sunlight through the oak crown"
        bark = Bark(bundle)
        guard bark.complete else { throw Failure.missingAsset("Height or Growth") }
        let grove = Grove(bark: bark)
        let samples = grove.trunk.vertices.map { hypotf($0.position.x,$0.position.z) }
        guard let radii = device.makeBuffer(bytes:samples,length:samples.count * MemoryLayout<Float>.stride) else {
            throw Failure.noBuffer
        }
        radii.label = "Bark radii for claw placement"
        radialSamples = radii
        let bed = MossBeds(bark:bark,radii:samples)
        guard !bed.shoots.isEmpty,
              let fronds = device.makeBuffer(bytes:bed.shoots,length:bed.shoots.count*MemoryLayout<MossBeds.Shoot>.stride)
        else {throw Failure.noBuffer}
        fronds.label = "Moss by height"
        mossBuffer = fronds
        bedStarts = bed.starts
        strips = try TrunkStrips(device,samples,grid:grove.trunk.vertices)
        #if CHECK_CULLING
        trunk = try GpuMesh(device, grove.trunk, label: "Reference oak")
        #endif
        wood = try GpuMesh(device, grove.wood, label: "Boughs", batchSize:384, wind:grove.woodWind)
        leaves = try GpuMesh(device, grove.leaves, label: "Canopy", batchSize:192, wind:grove.leafWind)
        left = try GpuMesh(device,Paws.make(side: -1), label: "Left paw")
        right = try GpuMesh(device,Paws.make(side: 1), label: "Right paw")
    }

    func parameters(_ pose: ViewPose, aspect: Float) -> ForestFrame {
        let a = pose.angle
        let h = pose.height
        let radial = Course.radial(a), axis = SIMD3<Float>(0,1,0)
        let shift = pose.reaction
        let pitch = ViewPose.pitch + shift.w
        let forward = axis*cos(pitch) - radial*sin(pitch)
        let up = radial*cos(pitch) + axis*sin(pitch)
        let fov = ViewPose.projectionScale(aspect:aspect)
        let eyeRadius = max(Course.radius, bark.radius(a,h)) + ViewPose.eyeOffset
        let eye = radial * (eyeRadius+shift.z) + axis*(h+shift.y) + Course.tangent(a)*shift.x
        let grips = pose.grips()
        func paw(_ side: Float) -> F4 {
            let p = side<0 ? grips.0 : grips.1
            return F4(p.angle,p.height,bark.radius(p.angle,p.height),p.lift)
        }
        // In a narrow gap each arm can face a different root. Keep both
        // influences across the centre. Zero width disables that side.
        var left = F4.zero, right = F4.zero
        var leftGap:Float = 0.56, rightGap:Float = 0.56
        for limb in pose.boughs where abs(limb.height-h) < limb.radius + 0.28 {
            let offset = Climb.wrap(limb.angle-a)
            let gap = abs(offset)-limb.halfWidth
            if offset<0 {
                guard gap<leftGap else {continue}
                left = F4(a+offset,limb.height,limb.halfWidth,1/limb.radius)
                leftGap = gap
            } else if gap<rightGap {
                right = F4(a+offset,limb.height,limb.halfWidth,1/limb.radius)
                rightGap = gap
            }
        }
        let light = OakSun.direction
        // Move the shadow camera in whole light-plane pixels. This keeps
        // branch shadows on the same piece of bark between steps.
        let step = 4.10 / (Float(Self.shadowEdge)*OakSun.vertical.y)
        let focus = axis * (round((h + 1.17)/step)*step)
        let x = OakSun.across * (OakSun.scale/Float(OakSun.width))
        let y = OakSun.vertical * (OakSun.scale/Float(OakSun.height))
        let phase = pose.time * (OakSun.wind/(2 * .pi)) + 0.5/Float(OakSun.slices)
        return ForestFrame(eyeTime:F4(eye,pose.time),rightX:F4(Course.tangent(a),aspect*fov),
                           upY:F4(up,fov),look:F4(forward,0),light:F4(light,0),
                           left:paw(-1),right:paw(1),focus:F4(focus,0),
                           feedback:F4(a,eyeRadius-ViewPose.eyeOffset,1/Course.radius,0),
                           grid:F4(Float(Grove.trunkColumns),Float(Grove.trunkRows),Grove.trunkBase,
                                   Float(Grove.trunkRows)/Grove.trunkHeight),rootLeft:left,rootRight:right,
                           sunX:F4(x,phase),sunY:F4(y,0.5*Float(OakSun.width)/Float(OakSun.height)),
                           breeze:OakBreeze.clock(pose.time*OakSun.wind))
    }

    #if CHECK_CULLING
    var checkAll = false
    private var marking = false
    func markCollars() {
        // Only used by the isolated visibility test after all colour frames.
        let data = wood.vertices.contents().bindMemory(to:OakVertex.self,capacity:wood.vertices.length/MemoryLayout<OakVertex>.stride)
        for (index,collar) in Grove(bark:bark).collars.enumerated() {
            for j in collar.base..<(collar.base+(Grove.shoulderEnd+5)*(Grove.collarSides+1)) {
                data[j].normal.w = -Float(index+1)
            }
        }
        marking = true
    }
    #endif

    /// Resolve into the original full-resolution colour attachment.
    /// The per-sample colour and depth live only inside the render pass.
    private func antialiased(_ pass: MTLRenderPassDescriptor) throws -> MTLRenderPassDescriptor {
        if samples == 1 {return pass}
        guard let target = pass.colorAttachments[0].texture else {throw Failure.encoding}
        if aaColour?.width != target.width || aaColour?.height != target.height {
            func temporary(_ format: MTLPixelFormat) -> MTLTexture? {
                let desc = MTLTextureDescriptor()
                desc.textureType = .type2DMultisample
                desc.width = target.width
                desc.height = target.height
                desc.pixelFormat = format
                desc.sampleCount = samples
                desc.usage = .renderTarget
                desc.storageMode = .memoryless
                return device.makeTexture(descriptor:desc)
            }
            aaColour = temporary(Self.colourFormat)
            aaDepth = temporary(.depth32Float)
        }
        guard let aaColour, let aaDepth else {throw Failure.noBuffer}
        let ms = MTLRenderPassDescriptor()
        let attachment = ms.colorAttachments[0]!
        attachment.texture = aaColour
        attachment.resolveTexture = target
        attachment.clearColor = pass.colorAttachments[0].clearColor
        attachment.loadAction = .clear
        attachment.storeAction = .multisampleResolve
        ms.depthAttachment.texture = aaDepth
        ms.depthAttachment.loadAction = .clear
        ms.depthAttachment.storeAction = .dontCare
        ms.depthAttachment.clearDepth = 1
        return ms
    }

    // A shadow map belongs to one command queue. Allocate the compatibility
    // queue's map only when that path is actually used.
    func makeShadow() throws -> MTLTexture {
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .depth32Float,
            width: Self.shadowEdge, height: Self.shadowEdge, mipmapped: false)
        d.usage = [.renderTarget, .shaderRead]
        d.storageMode = .private
        guard let shadow = device.makeTexture(descriptor: d) else { throw Failure.noBuffer }
        shadow.label = "Near sun"
        return shadow
    }

    var sceneBuffers: [MTLBuffer] {
        var list = strips.buffers + [mossBuffer, radialSamples]
        for mesh in [wood, leaves, left, right] { list += mesh.buffers }
        return list
    }
    var scenePipelines: [MTLRenderPipelineState] { [sky, main, shade, plants] }
    func fragmentTextures(shadowMap: MTLTexture) -> [MTLTexture] {
        textures + [shadowMap, sprigs, dapple, cloudNoise]
    }

    func uniforms(_ pose: ViewPose, aspect: Float) -> ForestFrame {
        var frame = parameters(pose,aspect:aspect)
        #if CHECK_CULLING
        frame.feedback.w = marking ? 1 : (samples > 1 ? -1 : 0)
        #else
        frame.feedback.w = samples > 1 ? -1 : 0
        #endif
        return frame
    }

    func drawWorld(_ encoder: some ForestDrawing, pose: ViewPose, frame: ForestFrame, near: Bool) {
        encoder.depth(depthState)
        let bottom = max(0,Int((pose.height - Grove.trunkBase - (near ? 2 : 0.2))*Float(Grove.trunkRows)/Grove.trunkHeight))
        let top = near ? min(Grove.trunkRows,bottom+Int(7.4*Float(Grove.trunkRows)/Grove.trunkHeight)) : Grove.trunkRows
        #if CHECK_CULLING
        if checkAll {
            let row = Grove.trunkColumns*6
            trunk.draw(encoder,span:bottom*row..<top*row)
        }
        let drawStrips = !checkAll
        let clip: ClipVolume? = checkAll ? nil : ClipVolume(frame,shadow:near)
        #else
        let drawStrips = true
        let clip = ClipVolume(frame,shadow:near)
        #endif
        if drawStrips {
            strips.draw(encoder,from:bottom,to:top,eye:frame.eyeTime,shadow:near)
        }
        wood.draw(encoder,volume:clip)
        left.draw(encoder,part:1)
        right.draw(encoder,part:2)
        if !near { leaves.draw(encoder,volume:clip) }
    }

    func drawColour(_ encoder: some ForestDrawing, pose: ViewPose, frame: ForestFrame) {
        encoder.pipeline(sky)
        encoder.draw(.triangle, count: 3, instances: 1)
        #if CHECK_FOREST
        if skyOnly { return }
        #endif
        encoder.pipeline(main)
        drawWorld(encoder, pose: pose, frame: frame, near: false)
        let first = bedStarts[max(0,min(MossBeds.rows,Int((pose.height-0.16)*128)))]
        let end = bedStarts[max(0,min(MossBeds.rows,Int((pose.height+0.86)*128)))]
        if end > first {
            encoder.pipeline(plants)
            encoder.mesh(mossBuffer, offset: first*MemoryLayout<MossBeds.Shoot>.stride, part: 0, wind: nil)
            encoder.draw(.triangleStrip, count: 4, instances: end-first)
        }
    }

    /// Offscreen captures and the interactive view share the same two passes.
    func encode(_ pose: ViewPose, into pass: MTLRenderPassDescriptor, aspect: Float) throws -> MTLCommandBuffer {
        guard let command = queue.makeCommandBuffer() else { throw Failure.encoding }
        command.label = "Climb"
        let shadow = try classicShadow ?? makeShadow()
        if classicShadow == nil { classicShadow = shadow }
        var frame = uniforms(pose, aspect: aspect)
        func bind(_ encoder: MTLRenderCommandEncoder) {
            encoder.setVertexBytes(&frame, length: MemoryLayout<ForestFrame>.stride, index: 1)
            encoder.setVertexBuffer(radialSamples, offset: 0, index: 3)
        }
        let depth = MTLRenderPassDescriptor()
        depth.depthAttachment.texture = shadow
        depth.depthAttachment.loadAction = .clear
        depth.depthAttachment.storeAction = .store
        depth.depthAttachment.clearDepth = 1
        #if PROFILE_SCENE
        measure(depth,at:0)
        #endif
        guard let sun = command.makeRenderCommandEncoder(descriptor:depth) else { throw Failure.encoding }
        sun.label = "Contact and limb shadow"
        sun.setRenderPipelineState(shade)
        sun.setDepthBias(0.0001,slopeScale:1.2,clamp:0.002)
        bind(sun)
        drawWorld(MetalDrawing(encoder: sun), pose: pose, frame: frame, near: true)
        sun.endEncoding()
        let colour = try antialiased(pass)
        #if PROFILE_SCENE
        measure(colour,at:4)
        #endif
        guard let render = command.makeRenderCommandEncoder(descriptor:colour) else { throw Failure.encoding }
        render.label = "Up the oak"
        render.setFragmentBytes(&frame,length:MemoryLayout<ForestFrame>.stride,index:1)
        for (i, t) in fragmentTextures(shadowMap: shadow).enumerated() {
            render.setFragmentTexture(t, index: i)
        }
        bind(render)
        drawColour(MetalDrawing(encoder: render), pose: pose, frame: frame)
        render.endEncoding()
        return command
    }
}
