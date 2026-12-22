import Foundation
import MetalKit
import simd

struct ViewPose {
    var height: Float
    var angle: Float
    var stride: Float
    var time: Float
    var turning: Float = 0
    /// Without holds, the paws are placed as if this height, angle and turn had been steady.
    var leftHold: Climb.Hold? = nil
    var rightHold: Climb.Hold? = nil
}

extension ViewPose {
    static let pitch: Float = 0.34
    static let eyeOffset: Float = 0.116

    /// The narrowest phones need extra horizontal room to read the gripping paw.
    static func projectionScale(aspect: Float) -> Float {
        max(tan(Float.pi*38/180), min(0.96,0.42/max(aspect,0.1)))
    }
    init(run: Climb) { self.init(from: run, to: run, blend: 1) }

    /// Part way through one simulation step, `blend` in 0...1.
    init(from previous: Climb, to run: Climb, blend: Float) {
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
        leftHold = hold(-1, \.leftHold)
        rightHold = hold(1, \.rightHold)
    }

    /// Counts the same half-cycle edges as the simulation's `.left` and `.right`.
    private static func landings(_ side: Float, _ stride: Float) -> Int {
        (Int(stride * 2) + (side < 0 ? 1 : 0)) / 2
    }

    /// The paw's place on the bark and its lift in metres; `side` is -1 or 1.
    /// It stays on its hold while loaded, then swings to where the body will be at its next contact.
    func paw(_ side: Float) -> (angle: Float, height: Float, lift: Float) {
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

        // Leaves early, so that the paw does not trail out of the picture, and sooner still
        // sideways, so that it clears the other arm in a hard turn.
        let t = min(1, (phase - Climb.Gait.loaded) / (1 - Climb.Gait.loaded))
        func ease(_ w: Float) -> Float { w * w * (3 - 2 * w) }
        let along = ease(pow(t, 0.75)), across = ease(t.squareRoot()), arch = sin(.pi * t)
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
}

private struct GpuMesh {
    let vertices: MTLBuffer
    let indices: MTLBuffer
    let count: Int

    init(_ device: MTLDevice, _ mesh: OakMesh, label: String) throws {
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

    func draw(_ e: MTLRenderCommandEncoder, part: UInt32 = 0, span: Range<Int>? = nil) {
        var index = part
        e.setVertexBuffer(vertices, offset: 0, index: 0)
        e.setVertexBytes(&index, length: 4, index: 2)
        let slice = span ?? 0..<count
        e.drawIndexedPrimitives(type: .triangle, indexCount: slice.count, indexType: .uint32,
                                indexBuffer: indices, indexBufferOffset: slice.lowerBound * 4)
    }
}

final class Renderer {
    enum Failure: Error { case noDevice, noBuffer, noShader, missingAsset(String), encoding }
    static let colourFormat: MTLPixelFormat = .bgra8Unorm_srgb
    let device: MTLDevice
    private let queue: MTLCommandQueue
    let bark: Bark
    private let sky, main, shade: MTLRenderPipelineState
    private let depthState: MTLDepthStencilState
    private let shadow: MTLTexture
    let radialSamples: MTLBuffer
    private let wood, trunk, leaves, left, right: GpuMesh
    private let textures: [MTLTexture]

    init(device: MTLDevice, bundle: Bundle = .main) throws {
        self.device = device
        guard let queue = device.makeCommandQueue() else { throw Failure.noDevice }
        self.queue = queue
        let library = try device.makeDefaultLibrary(bundle: bundle)
        func pipeline(_ vertex: String, _ pixel: String? = nil) throws -> MTLRenderPipelineState {
            let desc = MTLRenderPipelineDescriptor()
            desc.label = vertex
            guard let v = library.makeFunction(name: vertex) else { throw Failure.noShader }
            desc.vertexFunction = v
            if let name = pixel {
                guard let f = library.makeFunction(name: name) else { throw Failure.noShader }
                desc.fragmentFunction = f
                desc.colorAttachments[0].pixelFormat = Self.colourFormat
            }
            desc.depthAttachmentPixelFormat = .depth32Float
            return try device.makeRenderPipelineState(descriptor: desc)
        }
        sky = try pipeline("skyVertex", "skyPixel")
        main = try pipeline("sceneVertex", "scenePixel")
        shade = try pipeline("depthVertex")
        let ds = MTLDepthStencilDescriptor()
        ds.depthCompareFunction = .less
        ds.isDepthWriteEnabled = true
        let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .depth32Float, width: 1536, height: 1536, mipmapped: false)
        desc.usage = [.renderTarget, .shaderRead]
        desc.storageMode = .private
        guard let state = device.makeDepthStencilState(descriptor: ds),
              let z = device.makeTexture(descriptor: desc) else { throw Failure.noBuffer }
        shadow = z
        shadow.label = "Near sun"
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
        bark = Bark(bundle)
        guard bark.complete else { throw Failure.missingAsset("Height or Growth") }
        let grove = Grove(bark: bark)
        let samples = grove.trunk.vertices.map { hypotf($0.position.x,$0.position.z) }
        guard let radii = device.makeBuffer(bytes:samples,length:samples.count * MemoryLayout<Float>.stride) else {
            throw Failure.noBuffer
        }
        radii.label = "Bark radii for claw placement"
        radialSamples = radii
        trunk = try GpuMesh(device, grove.trunk, label: "Climbing oak")
        wood = try GpuMesh(device, grove.wood, label: "Boughs")
        leaves = try GpuMesh(device, grove.leaves, label: "Canopy")
        left = try GpuMesh(device,Paws.make(side: -1), label: "Left paw")
        right = try GpuMesh(device,Paws.make(side: 1), label: "Right paw")
    }

    func parameters(_ pose: ViewPose, aspect: Float) -> ForestFrame {
        let a = pose.angle
        let h = pose.height
        let radial = Course.radial(a), axis = SIMD3<Float>(0,1,0)
        let pitch = ViewPose.pitch
        let forward = axis*cos(pitch) - radial*sin(pitch)
        let up = radial*cos(pitch) + axis*sin(pitch)
        let fov = ViewPose.projectionScale(aspect:aspect)
        let eyeRadius = max(Course.radius, bark.radius(a,h)) + ViewPose.eyeOffset
        let eye = radial * eyeRadius + axis*h
        func paw(_ side: Float) -> F4 {
            let p = pose.paw(side)
            return F4(p.angle,p.height,bark.radius(p.angle,p.height),p.lift)
        }
        let light = simd_normalize(SIMD3<Float>(-0.59,0.66,0.61))
        let focus = axis * (round((h + 1.17) * 256)/256)
        return ForestFrame(eyeTime:F4(eye,pose.time),rightX:F4(Course.tangent(a),aspect*fov),
                           upY:F4(up,fov),look:F4(forward,0),light:F4(light,0),
                           left:paw(-1),right:paw(1),focus:F4(focus,0),
                           feedback:F4(a,eyeRadius-ViewPose.eyeOffset,1/Course.radius,0),
                           grid:F4(Float(Grove.trunkColumns),Float(Grove.trunkRows),Grove.trunkBase,
                                   Float(Grove.trunkRows)/Grove.trunkHeight))
    }

    /// Offscreen captures and the interactive view share the same two passes.
    func encode(_ pose: ViewPose, into pass: MTLRenderPassDescriptor, aspect: Float) throws -> MTLCommandBuffer {
        guard let command = queue.makeCommandBuffer() else { throw Failure.encoding }
        command.label = "Climb"
        var frame = parameters(pose,aspect:aspect)
        func world(_ encoder: MTLRenderCommandEncoder, near: Bool) {
            encoder.setVertexBytes(&frame,length:MemoryLayout<ForestFrame>.stride,index:1)
            encoder.setDepthStencilState(depthState)
            encoder.setVertexBuffer(radialSamples,offset:0,index:3)
            let row = Grove.trunkColumns*6
            let bottom = max(0,Int((pose.height - Grove.trunkBase - (near ? 2 : 0.2))*Float(Grove.trunkRows)/Grove.trunkHeight))
            let top = near ? min(Grove.trunkRows,bottom+Int(7.4*Float(Grove.trunkRows)/Grove.trunkHeight)) : Grove.trunkRows
            trunk.draw(encoder,span:bottom*row..<top*row)
            wood.draw(encoder)
            left.draw(encoder,part:1)
            right.draw(encoder,part:2)
            if !near { leaves.draw(encoder) }
        }
        let depth = MTLRenderPassDescriptor()
        depth.depthAttachment.texture = shadow
        depth.depthAttachment.loadAction = .clear
        depth.depthAttachment.storeAction = .store
        depth.depthAttachment.clearDepth = 1
        guard let sun = command.makeRenderCommandEncoder(descriptor:depth) else { throw Failure.encoding }
        sun.label = "Contact and limb shadow"
        sun.setRenderPipelineState(shade)
        sun.setDepthBias(0.0001,slopeScale:1.2,clamp:0.002)
        world(sun,near:true)
        sun.endEncoding()
        guard let render = command.makeRenderCommandEncoder(descriptor:pass) else { throw Failure.encoding }
        render.label = "Up the oak"
        render.setFragmentBytes(&frame,length:MemoryLayout<ForestFrame>.stride,index:1)
        for (i, t) in textures.enumerated() {render.setFragmentTexture(t,index:i)}
        render.setFragmentTexture(shadow,index:6)
        render.setRenderPipelineState(sky)
        render.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3)
        render.setRenderPipelineState(main)
        world(render,near:false)
        render.endEncoding()
        return command
    }
}
