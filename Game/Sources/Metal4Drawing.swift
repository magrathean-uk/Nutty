#if !targetEnvironment(simulator)
import MetalKit
import MetalFX

/// One line for every mesh a frame draws, written once and read by both stages.
final class PlaceList {
    static let limit = 8192
    /// The most that any picture has asked for, for the checks.
    static nonisolated(unsafe) var most = 0
    let buffer: MTLBuffer
    var count = 0
    /// What the recorder wants to know: triangles, calls and groups of the object stage.
    var triangles = 0, draws = 0, groups = 0
    init(_ device: MTLDevice) throws {
        guard let buffer = device.makeBuffer(length: Self.limit * MemoryLayout<Placement>.stride, options: .storageModeShared)
        else { throw Renderer.Failure.noBuffer }
        buffer.label = "Places"
        self.buffer = buffer
    }
    func add(_ place: Placement) -> MTLGPUAddress {
        // More things than this never lie within one view. GraphicsChecks looks at how many there are.
        assert(count < Self.limit)
        let offset = min(count, Self.limit - 1) * MemoryLayout<Placement>.stride
        buffer.contents().storeBytes(of: place, toByteOffset: offset, as: Placement.self)
        count += 1
        if count > Self.most { Self.most = count }
        return buffer.gpuAddress + UInt64(offset)
    }
}

/// The command encoder snapshots the table at each draw. Mesh indices use
/// byte offsets, while the base vertex remains an index in the full grid.
@available(iOS 26, macOS 26, tvOS 27.2, *)
private struct BoundDrawing: ForestDrawing {
    let encoder: MTL4RenderCommandEncoder
    let table: MTL4ArgumentTable
    /// All zeros, the wind weight of a rigid mesh.
    let still: MTLGPUAddress
    let places: PlaceList
    let twins: PipelineTwins?

    func pipeline(_ state: MTLRenderPipelineState) { encoder.setRenderPipelineState(twins?[state] ?? state) }
    func depth(_ state: MTLDepthStencilState) { encoder.setDepthStencilState(state) }
    func mesh(_ vertices: MTLBuffer, offset: Int, place: Placement, wind: MTLBuffer?) {
        table.setAddress(vertices.gpuAddress + UInt64(offset), index: 0)
        table.setAddress(places.add(place), index: 2)
        table.setAddress(wind?.gpuAddress ?? still, index: 4)
    }
    func indexed(_ buffer: MTLBuffer, count: Int, type: MTLIndexType, offset: Int, base: Int, instances: Int) {
        guard count > 0, instances > 0 else { return }
        places.triangles += count / 3 * instances; places.draws += 1
        encoder.drawIndexedPrimitives(primitiveType: .triangle, indexCount: count, indexType: type,
                                      indexBuffer: buffer.gpuAddress + UInt64(offset),
                                      indexBufferLength: buffer.length - offset, instanceCount: instances,
                                      baseVertex: base, baseInstance: 0)
    }
    func draw(_ type: MTLPrimitiveType, count: Int, instances: Int) {
        guard count > 0, instances > 0 else { return }
        places.triangles += (type == .triangle ? count / 3 : max(0, count - 2)) * instances; places.draws += 1
        encoder.drawPrimitives(primitiveType: type, vertexStart: 0, vertexCount: count, instanceCount: instances)
    }
    func clusters(_ vertices: MTLBuffer, _ batch: ClusterBatch, wind: MTLBuffer?, threads: Int) {
        table.setAddress(vertices.gpuAddress, index: 0)
        table.setAddress(batch.buffer.gpuAddress + UInt64(batch.places), index: 2)
        table.setAddress(wind?.gpuAddress ?? still, index: 4)
        table.setAddress(batch.buffer.gpuAddress + UInt64(batch.tasks), index: 5)
        places.groups += batch.groups; places.draws += 1
        encoder.drawMeshThreadgroups(threadgroupsPerGrid: MTLSize(width: batch.groups, height: 1, depth: 1),
                                     threadsPerObjectThreadgroup: MTLSize(width: Clusters.size, height: 1, depth: 1),
                                     threadsPerMeshThreadgroup: MTLSize(width: threads, height: 1, depth: 1))
    }
}

@available(iOS 26, macOS 26, tvOS 27.2, *)
@MainActor
final class Metal4Drawing: ModernDrawing {
    /// Metal 4 does not retain the resources it references. A slot stays
    /// alive through commit feedback and is never rewritten while in flight.
    private final class Slot {
        let available = DispatchSemaphore(value: 1)
        let allocator: MTL4CommandAllocator
        let command: MTL4CommandBuffer
        let table: MTL4ArgumentTable
        let frame: MTLBuffer
        let attachments: MTLResidencySet
        let places: PlaceList
        /// For the passes of the camera, one after the other. The encoder takes what is in it at each draw.
        let view: MTL4ArgumentTable
        let lens: MTLBuffer
        var scaling: ScaledImage?
        var destination: MTLTexture?
        var depth: MTLTexture?

        init(_ device: MTLDevice) throws {
            let bindings = MTL4ArgumentTableDescriptor()
            bindings.maxBufferBindCount = 6
            bindings.maxTextureBindCount = Renderer.textureSlots
            bindings.initializeBindings = true
            table = try device.makeArgumentTable(descriptor: bindings)
            attachments = try device.makeResidencySet(descriptor: MTLResidencySetDescriptor())
            places = try PlaceList(device)
            let one = MTL4ArgumentTableDescriptor()
            (one.maxTextureBindCount, one.maxBufferBindCount) = (Lens.slots, 2)
            view = try device.makeArgumentTable(descriptor: one)
            guard let allocator = device.makeCommandAllocator(),
                  let command = device.makeCommandBuffer(),
                  let frame = device.makeBuffer(length: Renderer.frames, options: .storageModeShared),
                  let lens = device.makeBuffer(length: MemoryLayout<LensFrame>.stride, options: .storageModeShared)
            else { throw Renderer.Failure.noBuffer }
            self.allocator = allocator
            self.command = command
            self.frame = frame
            self.lens = lens
            view.setAddress(lens.gpuAddress, index: 0)
            view.setAddress(frame.gpuAddress, index: 1)
        }
    }

    private let scene: Renderer
    private let queue: MTL4CommandQueue
    private let slots: [Slot]
    private var next = 0
    /// Rays are followed on the renderer's own queue. This one waits for them.
    private let traced: MTLSharedEvent
    private let finished: MTLSharedEvent
    /// Frames handed over so far, the value of `finished` after the last of them.
    private var drawn: UInt64 = 0
    private let constants: MTLBuffer
    private let resident: MTLResidencySet
    /// Metal 4 does not keep buffers alive. A tree that is let go waits until no frame can still use it.
    private var trees: [(model: OakModel, set: MTLResidencySet, unusedFor: Int)] = []
    private let shadowMap: MTLTexture
    private var backedDepth: MTLTexture?
    /// Pictures of the camera for a size of the screen that is no more.
    private var retired: [(textures: [MTLTexture], age: Int)] = []
    private var effects: Effects?
    private var currentScale: ScaledImage?
    /// Marks of time for the recorder, or nothing.
    private lazy var marks = Watch.marks ? Marks4(scene.device, pages: slots.count) : nil

    init(_ scene: Renderer, allowScaling: Bool) throws {
        self.scene = scene
        let device = scene.device
        guard let queue = device.makeMTL4CommandQueue(), let traced = device.makeSharedEvent(), let finished = device.makeSharedEvent(),
              let constants = device.makeBuffer(length: 16, options: .storageModeShared)
        else { throw Renderer.Failure.noDevice }
        self.queue = queue
        self.traced = traced
        self.finished = finished
        self.constants = constants
        // Element zero doubles as the all-zero wind weight on rigid meshes.
        constants.contents().initializeMemory(as: UInt8.self, repeating: 0, count: constants.length)
        slots = try (0..<3).map { _ in try Slot(device) }
        shadowMap = try scene.makeShadow()
        resident = try device.makeResidencySet(descriptor: MTLResidencySetDescriptor())
        for allocation in scene.sceneBuffers { resident.addAllocation(allocation) }
        for state in scene.scenePipelines { resident.addAllocation(state) }
        for state in scene.lens?.kernels ?? [] { resident.addAllocation(state) }
        resident.addAllocation(constants)
        let textures = scene.sceneTextures(shadowMap: shadowMap)
        for texture in scene.everyLap { resident.addAllocation(texture) }
        for (_, texture) in textures { resident.addAllocation(texture) }
        for slot in slots {
            resident.addAllocation(slot.frame)
            resident.addAllocation(slot.lens)
            resident.addAllocation(slot.places.buffer)
            for (index, texture) in textures {
                slot.table.setTexture(texture.gpuResourceID, index: index)
            }
            slot.table.setAddress(slot.frame.gpuAddress, index: 1)
        }
        if allowScaling, !WideLight.on, MTLFXSpatialScalerDescriptor.supportsMetal4FX(device) {
            effects = try? Effects(scene)
            if let effects { resident.addAllocation(effects.copy) }
        }
        resident.commit()
        resident.requestResidency()
        queue.addResidencySet(resident)
    }

    /// Pipelines that came later than the renderer. They stay from then on.
    func take(_ twins: PipelineTwins) {
        for state in twins.all { resident.addAllocation(state) }
        resident.commit()
    }

    private func attend(to models: [OakModel]) throws {
        for model in models where !trees.contains(where: { $0.model === model }) {
            // The tree brings its set along, at hand since it was built. Making one here takes the main thread
            // as long as several frames.
            let set: MTLResidencySet
            if let ready = model.residency as? MTLResidencySet { set = ready } else {
                set = try scene.device.makeResidencySet(descriptor: MTLResidencySetDescriptor())
                for buffer in model.buffers { set.addAllocation(buffer) }
                set.commit()
            }
            queue.addResidencySet(set)
            trees.append((model, set, 0))
        }
        for i in trees.indices { trees[i].unusedFor = models.contains { $0 === trees[i].model } ? 0 : trees[i].unusedFor + 1 }
        for tree in trees where tree.unusedFor > slots.count { queue.removeResidencySet(tree.set) }
        trees.removeAll { $0.unusedFor > slots.count }
    }

    func submit(_ pose: ViewPose, into pass: MTLRenderPassDescriptor, drawable: CAMetalDrawable?,
                scaled: Bool, minimumDuration: Double?, completion: @escaping GPUCompletion) throws -> Double {
        let pose = pose.staged
        guard let target = pass.colorAttachments[0].texture,
              let depth = pass.depthAttachment.texture else { throw Renderer.Failure.encoding }
        let slot = slots[next]
        let gate = slot.available
        Watch.lap(.pose)
        guard gate.wait(timeout: .now() + Presentation.patience(drawable)) == .success else { Watch.lap(.semaphore); throw Renderer.Failure.busy }
        Watch.lap(.semaphore)
        let seen = Watch.frame, marks = seen == nil ? nil : marks, page = next
        marks?.turn(page)
        var submitted = false
        defer { if !submitted { gate.signal() } }
        let image = selectImage(target: target, enabled: scaled)
        // Resizing can replace currentScale while older work is still queued.
        slot.scaling = image
        let output = image?.colour ?? target
        // With the camera the wood goes into its picture of light and only the last of its passes into the output.
        let light = try scene.lens.map { try own($0, output) }
        let colourTarget = light?.scene ?? output
        let depthTarget = try light?.depth ?? image?.depth ?? sceneDepth(depth)
        let command = slot.command
        slot.allocator.reset()
        command.beginCommandBuffer(allocator: slot.allocator)
        command.label = "Climb"
        // Only resources that can change on resize or between draws belong here.
        slot.destination = drawable == nil ? target : nil
        slot.depth = depthTarget
        slot.attachments.removeAllAllocations()
        if let drawable {
            command.useResidencySet(drawable.layer.residencySet)
        } else {
            slot.attachments.addAllocation(target)
        }
        if depthTarget.storageMode != .memoryless { slot.attachments.addAllocation(depthTarget) }
        if let image {
            slot.attachments.addAllocation(image.input)
            slot.attachments.addAllocation(image.output)
        }
        slot.attachments.commit()
        command.useResidencySet(slot.attachments)

        scene.pixels = colourTarget.height
        var frame = scene.uniforms(pose, aspect: Float(target.width) / Float(target.height))
        let rays = scene.trace(pose, frame: &frame, signalling: traced)
        for (index, texture) in scene.laps { slot.table.setTexture(texture.gpuResourceID, index: index) }
        Renderer.pair(frame).withUnsafeBytes { slot.frame.contents().copyMemory(from: $0.baseAddress!, byteCount: $0.count) }
        try attend(to: scene.trees)
        slot.places.count = 0
        (slot.places.triangles, slot.places.draws, slot.places.groups) = (0, 0, 0)
        var shot: (@Sendable () -> Void)?
        slot.table.setAddress(scene.radii(pose).gpuAddress, index: 3)
        do {
            let shadow = MTL4RenderPassDescriptor()
            shadow.depthAttachment.texture = shadowMap
            shadow.depthAttachment.loadAction = .clear
            shadow.depthAttachment.storeAction = .store
            shadow.depthAttachment.clearDepth = 1
            let sun = try drawing(slot, shadow, "Contact and limb shadow")
            let sunMark = marks?.open(sun.encoder, "shadow", whole: true) ?? -1
            // Finish sampling last frame's shadow before overwriting it.
            // The squirrel's fur reads it in the vertex stage. The CPU-written frames stay separate.
            sun.encoder.barrier(afterQueueStages: Clusters.on(scene.device) ? [.vertex, .fragment, .object, .mesh] : [.vertex, .fragment], beforeStages: .fragment,
                                visibilityOptions: .device)
            sun.pipeline(scene.shade)
            sun.encoder.setDepthBias(0.0001, slopeScale: 1.2, clamp: 0.002)
            scene.drawWorld(sun, pose: pose, frame: frame, near: true)
            marks?.close(sun.encoder, sunMark, whole: true)
            seen?.put(slot.places.triangles, .shadowTriangles); seen?.put(slot.places.draws, .shadowDraws)
            sun.encoder.endEncoding()

            let view = MTL4RenderPassDescriptor()
            view.colorAttachments[0].texture = colourTarget
            view.colorAttachments[0].loadAction = .clear
            view.colorAttachments[0].clearColor = pass.colorAttachments[0].clearColor
            view.colorAttachments[0].storeAction = .store
            view.depthAttachment.texture = depthTarget
            if let layers = try scene.layers(for:colourTarget) {
                // The samples live only within the pass, so they need no residency.
                view.colorAttachments[0].texture = layers.colour
                view.colorAttachments[0].resolveTexture = colourTarget
                view.colorAttachments[0].storeAction = .multisampleResolve
                view.depthAttachment.texture = layers.depth
            }
            view.depthAttachment.clearDepth = 1
            view.depthAttachment.loadAction = .clear
            view.depthAttachment.storeAction = light == nil ? .dontCare : .store
            if let light, view.depthAttachment.texture !== light.depth {
                view.depthAttachment.resolveTexture = light.depth
                view.depthAttachment.depthResolveFilter = .min
                view.depthAttachment.storeAction = .multisampleResolve
            }
            let oak = try drawing(slot, view, "Up the oak")
            let oakMark = marks?.open(oak.encoder, "scene", whole: true) ?? -1
            // Fragment shading, and the fur at its vertices, sample the depth written by the sun pass.
            // With MetalFX, also wait for the previous scaler to finish
            // reading the shared colour input before it is rendered again.
            oak.encoder.barrier(afterQueueStages: image == nil ? .fragment : .all,
                                beforeStages: Clusters.on(scene.device) ? [.vertex, .fragment, .object, .mesh] : [.vertex, .fragment],
                                visibilityOptions: .device)
            scene.drawColour(oak, pose: pose, frame: frame)
            if let state = scene.lens?.resolve(samples: scene.sampling) {
                oak.encoder.setRenderPipelineState(state)
                oak.encoder.dispatchThreadsPerTile(MTLSize(width: oak.encoder.tileWidth, height: oak.encoder.tileHeight, depth: 1))
            }
            if let image, light == nil { oak.encoder.updateFence(image.fence, afterEncoderStages: .fragment) }
            marks?.close(oak.encoder, oakMark, whole: true)
            seen?.drew(triangles: slot.places.triangles, draws: slot.places.draws, places: slot.places.count, groups: slot.places.groups, into: colourTarget)
            oak.encoder.endEncoding()
            if let lens = scene.lens {
                scene.look(pose, frame, width: output.width, height: output.height)
                try develop(lens, into: output, slot, then: image?.fence, marks)
            }
            if let image { try image.present(on: command, target: target) }
            if let seen, drawable != nil { shot = Watch.camera?.shoot(command, queue, target, seen, marks) }
        } catch {
            command.endCommandBuffer()
            throw error
        }
        command.endCommandBuffer()
        let didScale = image != nil
        let taken = shot, options = MTL4CommitOptions()
        options.addFeedbackHandler { [self] data in
            let result = GPUResult(start: data.gpuStartTime, end: data.gpuEndTime,
                                   error: data.error?.localizedDescription, scaled: didScale)
            if let seen { seen.put(result.start, .chipStart); seen.put(result.end, .chipEnd); marks?.read(page, seen); taken?() }
            gate.signal()
            completion(result)
            withExtendedLifetime(self) {}
        }
        if let rays { queue.waitForEvent(traced, value: rays) }
        // With the wait for the rays alone, overlapping frames showed blocks of wrong shade. The barriers
        // between frames no longer seemed to hold, so the order of whole frames is asked for here.
        if drawn > 0 { queue.waitForEvent(finished, value: drawn) }
        if let drawable { queue.waitForDrawable(drawable) }
        let stamp = CACurrentMediaTime()
        queue.commit([command], options: options)
        drawn += 1
        queue.signalEvent(finished, value: drawn)
        submitted = true
        next = (next + 1) % slots.count
        if let drawable {
            queue.signalDrawable(drawable)
            if let minimumDuration { drawable.present(afterMinimumDuration: minimumDuration) }
            else { drawable.present() }
        }
        Watch.lap(.build)
        return stamp
    }

    // A failed submission may switch to the original queue while earlier
    // Metal 4 frames finish. Only pass-local, memoryless depth can be shared.
    private func sceneDepth(_ supplied: MTLTexture) throws -> MTLTexture {
        if supplied.storageMode == .memoryless { return supplied }
        if let backedDepth, backedDepth.width == supplied.width, backedDepth.height == supplied.height,
           backedDepth.pixelFormat == supplied.pixelFormat { return backedDepth }
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: supplied.pixelFormat,
            width: supplied.width, height: supplied.height, mipmapped: false)
        d.storageMode = .private
        d.usage = .renderTarget
        guard let depth = supplied.device.makeTexture(descriptor: d) else { throw Renderer.Failure.noBuffer }
        backedDepth = depth
        return depth
    }

    private func drawing(_ slot: Slot, _ pass: MTL4RenderPassDescriptor, _ title: String) throws -> BoundDrawing {
        guard let encoder = slot.command.makeRenderCommandEncoder(descriptor: pass) else { throw Renderer.Failure.encoding }
        encoder.label = title
        encoder.setArgumentTable(slot.table, stages: Clusters.on(scene.device) ? [.vertex, .fragment, .object, .mesh] : [.vertex, .fragment])
        return BoundDrawing(encoder: encoder, table: slot.table, still: constants.gpuAddress, places: slot.places, twins: scene.twins)
    }

    /// The pictures of the camera. Old ones stay with the residency set until no frame can still use them.
    private func own(_ lens: Lens, _ output: MTLTexture) throws -> (scene: MTLTexture, depth: MTLTexture) {
        let there = try lens.prepare(output.width, output.height)
        for i in retired.indices { retired[i].age += 1 }
        for old in retired where old.age > slots.count { for texture in old.textures { resident.removeAllocation(texture) } }
        let gone = retired.contains { $0.age > slots.count }
        retired.removeAll { $0.age > slots.count }
        if !there.old.isEmpty { retired.append((there.old, 0)) }
        for texture in there.fresh { resident.addAllocation(texture) }
        if gone || !there.fresh.isEmpty { resident.commit() }
        return (there.scene, there.depth)
    }

    /// The kernels of Lens.swift and the pass after them.
    private func develop(_ lens: Lens, into output: MTLTexture, _ slot: Slot, then fence: MTLFence?, _ marks: Marks4? = nil) throws {
        slot.lens.contents().storeBytes(of: lens.frame, as: LensFrame.self)
        guard let end = lens.end(output.pixelFormat), let kernels = slot.command.makeComputeCommandEncoder() else { throw Renderer.Failure.encoding }
        kernels.label = "Lens"
        kernels.barrier(afterQueueStages: [.fragment, .tile], beforeStages: .dispatch, visibilityOptions: .device)
        kernels.setArgumentTable(slot.view)
        let mark = marks?.open(kernels, "lens") ?? -1
        for (i, step) in lens.steps(shadow: shadowMap, dapple: scene.shadeOfLeaves, crown: scene.shadeOfWood).enumerated() {
            if step.waits && i > 0 { kernels.barrier(afterEncoderStages: .dispatch, beforeEncoderStages: .dispatch, visibilityOptions: .device) }
            for (index, texture) in step.from { slot.view.setTexture(texture.gpuResourceID, index: index) }
            for (k, texture) in step.into.enumerated() { slot.view.setTexture(texture.gpuResourceID, index: Lens.made + k) }
            kernels.setComputePipelineState(step.state)
            kernels.dispatchThreads(threadsPerGrid: step.grid, threadsPerThreadgroup: Lens.Step.group)
        }
        marks?.close(kernels, mark)
        kernels.endEncoding()
        let pass = MTL4RenderPassDescriptor()
        pass.colorAttachments[0].texture = output
        pass.colorAttachments[0].loadAction = .dontCare
        pass.colorAttachments[0].storeAction = .store
        guard let encoder = slot.command.makeRenderCommandEncoder(descriptor: pass) else { throw Renderer.Failure.encoding }
        encoder.label = "Film"
        encoder.barrier(afterQueueStages: [.dispatch, .fragment], beforeStages: [.vertex, .fragment], visibilityOptions: .device)
        let filmMark = marks?.open(encoder, "film") ?? -1
        for (index, texture) in end.from { slot.view.setTexture(texture.gpuResourceID, index: index) }
        encoder.setArgumentTable(slot.view, stages: [.vertex, .fragment])
        encoder.setRenderPipelineState(end.state)
        encoder.drawPrimitives(primitiveType: .triangle, vertexStart: 0, vertexCount: 3)
        if let fence { encoder.updateFence(fence, afterEncoderStages: .fragment) }
        marks?.close(encoder, filmMark)
        encoder.endEncoding()
    }

    private func selectImage(target: MTLTexture, enabled: Bool) -> ScaledImage? {
        if let previous = currentScale, previous.output.width != target.width || previous.output.height != target.height {
            currentScale = nil
        }
        guard enabled, let effects, min(target.width, target.height) >= 64 else { return nil }
        if let currentScale { return currentScale }
        do {
            let image = try ScaledImage(target, effects: effects)
            currentScale = image
            return image
        } catch {
            // Preserve the native path if the optional scaler rejects the format or allocation.
            self.effects = nil
            print("MetalFX unavailable, retaining native resolution", error)
            return nil
        }
    }
}

@available(iOS 26, macOS 26, tvOS 27.2, *)
private struct Effects {
    let compiler: MTL4Compiler
    let copy: MTLRenderPipelineState

    init(_ scene: Renderer) throws {
        compiler = try scene.device.makeCompiler(descriptor: MTL4CompilerDescriptor())
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.label = "Display scaled image"
        descriptor.vertexFunction = scene.library.makeFunction(name: "skyVertex")
        descriptor.fragmentFunction = scene.library.makeFunction(name: "presentScaled")
        descriptor.colorAttachments[0].pixelFormat = Renderer.colourFormat
        copy = try scene.device.makeRenderPipelineState(descriptor: descriptor)
    }
}

@available(iOS 26, macOS 26, tvOS 27.2, *)
private final class ScaledImage {
    let input, output, colour, depth: MTLTexture
    let fence: MTLFence
    private let scaler: MTL4FXSpatialScaler
    private let copy: MTLRenderPipelineState
    private let table: MTL4ArgumentTable
    private let display: MTLTexture

    init(_ target: MTLTexture, effects: Effects) throws {
        let device = target.device
        let descriptor = MTLFXSpatialScalerDescriptor()
        // Use the same camera projection and a fixed 85% linear scale.
        descriptor.inputWidth = (target.width * 85 + 50) / 100
        descriptor.inputHeight = (target.height * 85 + 50) / 100
        descriptor.outputWidth = target.width
        descriptor.outputHeight = target.height
        // MetalFX expects gamma-encoded bytes in unorm views. The render
        // passes use sRGB views of the same storage for linear lighting.
        descriptor.colorProcessingMode = .perceptual
        descriptor.colorTextureFormat = .bgra8Unorm
        descriptor.outputTextureFormat = .bgra8Unorm
        guard let scaler = descriptor.makeSpatialScaler(device: device, compiler: effects.compiler),
              let fence = device.makeFence() else { throw Renderer.Failure.noDevice }
        self.scaler = scaler
        self.fence = fence
        copy = effects.copy

        func texture(_ format: MTLPixelFormat, _ usage: MTLTextureUsage, full: Bool = false) throws -> MTLTexture {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format,
                width: full ? target.width : descriptor.inputWidth,
                height: full ? target.height : descriptor.inputHeight, mipmapped: false)
            d.storageMode = format == .depth32Float ? .memoryless : .private
            d.usage = usage
            guard let texture = device.makeTexture(descriptor: d) else { throw Renderer.Failure.noBuffer }
            return texture
        }
        input = try texture(.bgra8Unorm, [scaler.colorTextureUsage, .renderTarget, .pixelFormatView])
        output = try texture(.bgra8Unorm, [scaler.outputTextureUsage, .shaderRead, .pixelFormatView], full: true)
        depth = try texture(.depth32Float, .renderTarget)
        guard let colour = input.makeTextureView(pixelFormat: Renderer.colourFormat),
              let display = output.makeTextureView(pixelFormat: Renderer.colourFormat) else { throw Renderer.Failure.noBuffer }
        self.colour = colour
        self.display = display
        scaler.colorTexture = input
        scaler.outputTexture = output
        scaler.inputContentWidth = descriptor.inputWidth
        scaler.inputContentHeight = descriptor.inputHeight
        scaler.fence = fence
        let bindings = MTL4ArgumentTableDescriptor()
        bindings.maxTextureBindCount = 1
        table = try device.makeArgumentTable(descriptor: bindings)
        table.setTexture(display.gpuResourceID, index: 0)
    }

    func present(on command: MTL4CommandBuffer, target: MTLTexture) throws {
        scaler.encode(commandBuffer: command)
        let pass = MTL4RenderPassDescriptor()
        pass.colorAttachments[0].texture = target
        pass.colorAttachments[0].loadAction = .dontCare
        pass.colorAttachments[0].storeAction = .store
        guard let encoder = command.makeRenderCommandEncoder(descriptor: pass) else { throw Renderer.Failure.encoding }
        encoder.label = "Display MetalFX output"
        encoder.waitForFence(fence, beforeEncoderStages: .fragment)
        encoder.setArgumentTable(table, stages: .fragment)
        encoder.setRenderPipelineState(copy)
        encoder.drawPrimitives(primitiveType: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()
    }
}
#endif
