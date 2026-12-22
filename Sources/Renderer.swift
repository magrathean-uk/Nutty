import Foundation
import MetalKit
import simd

struct ViewPose {
    var height: Float
    var angle: Float
    var stride: Float
    var time: Float
    var turning: Float = 0
}

private typealias F4 = SIMD4<Float>
private struct ForestFrame {
    var eyeTime: F4
    var rightX: F4
    var upY: F4
    var look: F4
    var light: F4
    var left: F4
    var right: F4
    var focus: F4
    var feedback: F4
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
    private let bark: Bark
    private let sky, main, shade: MTLRenderPipelineState
    private let depthState: MTLDepthStencilState
    private let shadow: MTLTexture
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
        textures = try ["Bark","Grain","Detail","Canopy","Leaf"].map { name in
            try autoreleasepool {
                guard let url = bundle.url(forResource: name, withExtension: name == "Leaf" ? "png" : "jpg") else {
                    throw Failure.missingAsset(name)
                }
                let tex = try loader.newTexture(URL: url, options: [
                    .SRGB: name != "Grain" && name != "Detail", .generateMipmaps: true,
                    .origin: MTKTextureLoader.Origin.topLeft, .textureUsage: MTLTextureUsage.shaderRead.rawValue
                ])
                tex.label = name
                return tex
            }
        }
        bark = Bark(bundle)
        let grove = Grove(bark: bark)
        trunk = try GpuMesh(device, grove.trunk, label: "Climbing oak")
        wood = try GpuMesh(device, grove.wood, label: "Boughs")
        leaves = try GpuMesh(device, grove.leaves, label: "Canopy")
        left = try GpuMesh(device,Paws.make(side: -1), label: "Left paw")
        right = try GpuMesh(device,Paws.make(side: 1), label: "Right paw")
    }

    private func parameters(_ pose: ViewPose, aspect: Float) -> ForestFrame {
        let a = pose.angle
        let h = pose.height
        let radial = Course.radial(a), axis = SIMD3<Float>(0,1,0)
        let pitch: Float = 0.32
        let forward = axis*cos(pitch) - radial*sin(pitch)
        let up = radial*cos(pitch) + axis*sin(pitch)
        let fov = tan(Float.pi*38/180)
        let eyeRadius = max(Course.radius, bark.radius(a,h)) + 0.095
        let eye = radial * eyeRadius + axis*h
        func paw(_ side: Float) -> F4 {
            // Plant for the early stance. Return the wrist above the bark for the next plant.
            let cycle = pose.stride + (side < 0 ? 0.5 : 0)
            let phase = cycle - floor(cycle)
            let lift = max(0, (phase-0.24)/0.76)
            let step = lift*lift*(3-2*lift)
            let slide = (step - phase) * 0.28
            let reach = h + 0.128 + slide
            let t = a + (0.034 + 0.005*sin(lift * .pi)) * side / Course.radius
                + pose.turning * slide / 1.5
            let r = bark.radius(t, reach)
            return F4(t,reach,r+0.0015,0.012*sin(.pi*lift))
        }
        let light = simd_normalize(SIMD3<Float>(-0.59,0.66,0.61))
        let focus = axis * (round((h + 1.17) * 256)/256)
        return ForestFrame(eyeTime:F4(eye,pose.time),rightX:F4(Course.tangent(a),aspect*fov),
                           upY:F4(up,fov),look:F4(forward,0),light:F4(light,0),
                           left:paw(-1),right:paw(1),focus:F4(focus,0),feedback:.zero)
    }

    /// Offscreen captures and the interactive view share the same two passes.
    func encode(_ pose: ViewPose, into pass: MTLRenderPassDescriptor, aspect: Float) throws -> MTLCommandBuffer {
        guard let command = queue.makeCommandBuffer() else { throw Failure.encoding }
        command.label = "Climb"
        var frame = parameters(pose,aspect:aspect)
        func world(_ encoder: MTLRenderCommandEncoder, near: Bool) {
            encoder.setVertexBytes(&frame,length:MemoryLayout<ForestFrame>.stride,index:1)
            encoder.setDepthStencilState(depthState)
            let row = 144*6
            let bottom = max(0,Int((pose.height + 0.5 - (near ? 2 : 0.2))*1152/25))
            let top = near ? min(1152,bottom+340) : 1152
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
        render.setFragmentTexture(shadow,index:5)
        render.setRenderPipelineState(sky)
        render.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3)
        render.setRenderPipelineState(main)
        world(render,near:false)
        render.endEncoding()
        return command
    }
}
