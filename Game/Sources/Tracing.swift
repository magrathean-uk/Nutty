import MetalKit
import simd

/// Whether light is followed by rays here. A simulator says that it can, and then takes minutes for one tree.
private enum Rays {
    static func wanted(_ device: MTLDevice) -> Bool {
        #if targetEnvironment(simulator)
        return false
        #else
        return device.supportsRaytracing && ProcessInfo.processInfo.environment["NUTTY_RAYS"] != "0"
        #endif
    }
}

/// Follows light through one tree while it is made, on the chip's own ray hardware where it has any. The
/// sun stands still and only its colour changes with the hour, so this holds for every hour, costs a
/// frame nothing and cannot flicker. Without it every corner is given the open sky, as before.
final class LightTracer: @unchecked Sendable {
    /// Rays for each corner. They are the same ones everywhere, so more would only smooth, not calm.
    private static let trunkRays: UInt32 = 192, limbRays: UInt32 = 96
    /// Every so many rows and columns of the trunk, and corners in one go. A small go lets a picture in between.
    private static let rows = 4, columns = 3, go = 16_384
    /// How far a ray looks, in metres. What is further away belongs to the wood round about.
    private static let reach: Float = 7
    /// All open sky, nothing thrown back.
    static let open: UInt32 = 0xff

    private struct Job {
        var count = SIMD4<UInt32>(), grid = SIMD4<UInt32>(), sun = SIMD4<Float>(OakSun.direction,LightTracer.reach)
    }
    private let device: MTLDevice
    private let queue: MTLCommandQueue
    private let limbs, trunk, spread: MTLComputePipelineState

    /// The renderer hands in its library, and every tree that is made later finds the tracer here.
    static func shared(_ device: MTLDevice) -> LightTracer? {lock.withLock {made?.device === device ? made : nil}}
    static func prepare(_ library: MTLLibrary) {
        let tracer = LightTracer(library)
        lock.withLock {made = tracer}
    }
    private static let lock = NSLock()
    nonisolated(unsafe) private static var made: LightTracer?

    private init?(_ library: MTLLibrary) {
        device = library.device
        guard Rays.wanted(device),
              let queue = device.makeCommandQueue(),
              let a = library.makeFunction(name:"traceLimbs"), let b = library.makeFunction(name:"traceTrunk"),
              let c = library.makeFunction(name:"spreadTrunk"),
              let limbs = try? device.makeComputePipelineState(function:a),
              let trunk = try? device.makeComputePipelineState(function:b),
              let spread = try? device.makeComputePipelineState(function:c) else {return nil}
        queue.label = "Light of a tree"
        (self.queue,self.limbs,self.trunk,self.spread) = (queue,limbs,trunk,spread)
    }

    struct Wood {
        /// The packed trunk: eight words a corner, `rows` rows above the first.
        let trunk: MTLBuffer, rows: Int
        let limbs, order: MTLBuffer, corners: Int, triangles: Int
        let leaves: [OakVertex]
    }
    /// Fills in the light of the trunk and of the limbs, each from its own word on. Waits until it is done.
    func light(_ wood: Wood, trunk trunkLight: (MTLBuffer,Int), limbs limbLight: (MTLBuffer,Int)) {
        guard let structure = build(wood) else {return}
        let span = Grove.trunkColumns, wide = span/Self.columns, tall = wood.rows/Self.rows+1
        guard let some = device.makeBuffer(length:wide*tall*16,options:.storageModePrivate) else {return}
        var job = Job()
        job.grid = SIMD4(UInt32(wood.rows),UInt32(span),UInt32(Self.rows),UInt32(Self.columns))
        func run(_ state: MTLComputePipelineState, _ count: Int, _ bind: (MTLComputeCommandEncoder) -> Void) {
            for first in stride(from:0,to:count,by:Self.go) {
                autoreleasepool {
                    guard let command = queue.makeCommandBuffer(), let e = command.makeComputeCommandEncoder() else {return}
                    job.count.x = UInt32(count)
                    job.count.z = UInt32(first)
                    e.setComputePipelineState(state)
                    e.setBytes(&job,length:MemoryLayout<Job>.stride,index:0)
                    e.setAccelerationStructure(structure,bufferIndex:1)
                    e.setBuffer(wood.limbs,offset:0,index:2)
                    e.setBuffer(wood.order,offset:0,index:3)
                    bind(e)
                    e.dispatchThreads(MTLSize(width:min(Self.go,count-first),height:1,depth:1),
                                      threadsPerThreadgroup:MTLSize(width:state.threadExecutionWidth,height:1,depth:1))
                    e.endEncoding()
                    command.commit()
                    command.waitUntilCompleted()
                }
            }
        }
        job.count.y = Self.trunkRays
        run(trunk,wide*tall) {e in
            e.setBuffer(some,offset:0,index:4)
            e.setBuffer(wood.trunk,offset:0,index:5)
        }
        job.count.y = Self.limbRays
        job.count.w = UInt32(limbLight.1)
        run(limbs,wood.corners) {e in e.setBuffer(limbLight.0,offset:0,index:4)}
        guard let command = queue.makeCommandBuffer(), let e = command.makeComputeCommandEncoder() else {return}
        job.count = SIMD4(UInt32(wide*tall),0,0,UInt32(trunkLight.1))
        e.setComputePipelineState(spread)
        e.setBytes(&job,length:MemoryLayout<Job>.stride,index:0)
        e.setBuffer(some,offset:0,index:1)
        e.setBuffer(trunkLight.0,offset:0,index:2)
        e.dispatchThreads(MTLSize(width:(span+1)*(wood.rows+1),height:1,depth:1),
                          threadsPerThreadgroup:MTLSize(width:spread.threadExecutionWidth,height:1,depth:1))
        e.endEncoding()
        command.commit()
        command.waitUntilCompleted()
    }

    /// The trunk with every fourth row, the limbs as they are and each leaf as a lozenge of its own size.
    private func build(_ wood: Wood) -> MTLAccelerationStructure? {
        let span = Grove.trunkColumns+1
        var order = [UInt32](), blades = [SIMD4<Float>]()
        for row in stride(from:0,to:wood.rows-3,by:4) {
            for column in stride(from:0,to:span-1,by:2) {
                let a = UInt32(row*span+column), b = a+UInt32(4*span)
                order += [a,a+2,b,b,a+2,b+2]
            }
        }
        for v in wood.leaves {
            let leaf = LeafRecord(v)
            guard leaf.cell < LeafRecord.shoot else {continue}
            func at(_ x: Float, _ y: Float) -> SIMD4<Float> {SIMD4(leaf.anchor+leaf.pose.act(SIMD3(x,y,0)*leaf.length),0)}
            let foot = at(0,0), left = at(-0.38,0.55), right = at(0.38,0.55), tip = at(0,1)
            blades += [foot,right,left,left,right,tip]
        }
        func triangles(_ vertices: MTLBuffer, _ stride: Int, _ order: MTLBuffer?, _ count: Int) -> MTLAccelerationStructureTriangleGeometryDescriptor {
            let g = MTLAccelerationStructureTriangleGeometryDescriptor()
            (g.vertexBuffer,g.vertexStride,g.vertexFormat) = (vertices,stride,.float3)
            (g.indexBuffer,g.indexType,g.triangleCount) = (order,.uint32,count)
            return g
        }
        guard !order.isEmpty, let trunkOrder = device.makeBuffer(bytes:order,length:order.count*4) else {return nil}
        var parts = [triangles(wood.trunk,MemoryLayout<TrunkVertex>.stride,trunkOrder,order.count/3),
                     triangles(wood.limbs,MemoryLayout<OakVertex>.stride,wood.order,wood.triangles)]
        if !blades.isEmpty {
            guard let list = device.makeBuffer(bytes:blades,length:blades.count*16) else {return nil}
            parts.append(triangles(list,16,nil,blades.count/3))
        }
        let whole = MTLPrimitiveAccelerationStructureDescriptor()
        whole.geometryDescriptors = parts
        let sizes = device.accelerationStructureSizes(descriptor:whole)
        guard let made = device.makeAccelerationStructure(size:sizes.accelerationStructureSize),
              let scratch = device.makeBuffer(length:max(16,sizes.buildScratchBufferSize),options:.storageModePrivate),
              let command = queue.makeCommandBuffer(), let e = command.makeAccelerationStructureCommandEncoder() else {return nil}
        e.build(accelerationStructure:made,descriptor:whole,scratchBuffer:scratch,scratchBufferOffset:0)
        e.endEncoding()
        command.commit()
        command.waitUntilCompleted()
        return command.error == nil ? made : nil
    }
}

/// What the animal keeps from the bark under it, followed with rays against its own skin as it stands in
/// this picture. They set out from a small map that lies on the bark round each hand and under the body,
/// always the same ones from the same place, so it needs no smoothing over time and leaves no trail behind
/// at any speed. Without ray hardware BodyShade.swift and armShadeVertex draw a softer guess instead.
final class ContactTracer {
    /// One skin to be posed: `part` as in Placement.
    struct Skin {
        let part: UInt32
        let vertices, order: MTLBuffer
        let first, count: Int
        let rig: MTLBuffer
    }
    /// One layer of the maps: the left hand, the right hand, the body. Angle, height, then half its size
    /// in radians and metres.
    struct Lap {
        let layer: Int, place: F4
        /// Moved on by whole points of the coarser map only. Otherwise the points would creep over the bark
        /// with the animal, and its shade would shimmer.
        init(layer: Int, angle: Float, height: Float, across: Float, along: Float) {
            let half = SIMD2(across/Course.radius,along), point = 2*half/SIMD2(Float(ContactTracer.sky.wide),Float(ContactTracer.sky.high))
            let at = (SIMD2(angle,height)/point).rounded(.toNearestOrEven)*point
            self.layer = layer
            place = F4(at.x,at.y,half.x,half.y)
        }
    }

    private static let copies = 4
    /// Points of the maps of sky and of sun, and rays from each. A shadow has the finer edge.
    private static let sky = (wide:64,high:104,rays:UInt32(28)), sun = (wide:192,high:312,rays:UInt32(5))
    private struct Copy {let sky, sun: MTLTexture}
    /// The skin of the arms or of the body for the rays. Its tree of boxes is built once. For every picture
    /// that one is drawn over the pose at hand, which is quicker, and always starts from the same tree: a
    /// new one comes out a little different each time, and a ray that only grazes a hair's breadth with it.
    private final class Shape {
        let first: MTLAccelerationStructure
        let skins: [MTLBuffer], posed: [MTLAccelerationStructure], scratch: [MTLBuffer]
        var built = false
        init?(_ device: MTLDevice, corners: Int, descriptor: (MTLBuffer?) -> MTLPrimitiveAccelerationStructureDescriptor) {
            let skins = (0..<ContactTracer.copies).compactMap {_ in device.makeBuffer(length:corners*12,options:.storageModePrivate)}
            let sizes = device.accelerationStructureSizes(descriptor:descriptor(skins.first))
            let room = max(16,sizes.buildScratchBufferSize,sizes.refitScratchBufferSize)
            let scratch = skins.compactMap {_ in device.makeBuffer(length:room,options:.storageModePrivate)}
            let posed = skins.compactMap {_ in device.makeAccelerationStructure(size:sizes.accelerationStructureSize)}
            guard let first = device.makeAccelerationStructure(size:sizes.accelerationStructureSize),
                  scratch.count == ContactTracer.copies, posed.count == ContactTracer.copies else {return nil}
            (self.first,self.skins,self.posed,self.scratch) = (first,skins,posed,scratch)
        }
    }
    /// By the number of corners: the arms, the body, and both while the camera moves from one to the other.
    /// The leap has its own, under the negative number. It was meant to make the first pictures of a leap
    /// quicker, where rays take up to 2.4 ms, and did not. The cause is still to be found.
    private var shapes: [Int:Shape] = [:]
    private let device: MTLDevice
    private let pose, trace: MTLComputePipelineState
    private var list: [Copy]
    private var turn = 0
    var textures: [Int:MTLTexture] {[36:list[turn].sky,37:list[turn].sun]}
    var all: [MTLTexture] {list.flatMap {[$0.sky,$0.sun]}}

    private static func map(_ device: MTLDevice, _ wide: Int, _ high: Int, _ label: String) -> MTLTexture? {
        let d = MTLTextureDescriptor()
        d.textureType = .type2DArray
        (d.width,d.height,d.arrayLength,d.pixelFormat) = (wide,high,3,.r8Unorm)
        d.usage = [.shaderRead,.shaderWrite]
        d.storageMode = .private
        let made = device.makeTexture(descriptor:d)
        made?.label = label
        return made
    }
    init?(_ library: MTLLibrary) {
        device = library.device
        guard Rays.wanted(device),
              let a = library.makeFunction(name:"poseSkin"), let b = library.makeFunction(name:"traceUnder"),
              let pose = try? device.makeComputePipelineState(function:a),
              let trace = try? device.makeComputePipelineState(function:b) else {return nil}
        (self.pose,self.trace) = (pose,trace)
        list = []
        for _ in 0..<Self.copies {
            guard let sky = Self.map(device,Self.sky.wide,Self.sky.high,"Sky under the animal"),
                  let sun = Self.map(device,Self.sun.wide,Self.sun.high,"Sun under the animal") else {return nil}
            list.append(Copy(sky:sky,sun:sun))
        }
    }

    /// Before the picture that reads the maps.
    func encode(_ command: MTLCommandBuffer, skins: [Skin], laps: [Lap], frame: ForestFrame, radii: MTLBuffer, sunlit: Bool, leaping: Bool) {
        let corners = skins.reduce(0) {$0+$1.count}
        guard corners > 0, !laps.isEmpty else {return}
        func descriptor(_ skin: MTLBuffer?) -> MTLPrimitiveAccelerationStructureDescriptor {
            let triangles = MTLAccelerationStructureTriangleGeometryDescriptor()
            (triangles.vertexBuffer,triangles.vertexStride,triangles.vertexFormat,triangles.triangleCount) = (skin,12,.float3,corners/3)
            let whole = MTLPrimitiveAccelerationStructureDescriptor()
            whole.geometryDescriptors = [triangles]
            whole.usage = .refit
            return whole
        }
        let key = leaping ? -corners : corners
        if shapes[key] == nil {shapes[key] = Shape(device,corners:corners,descriptor:descriptor)}
        guard let shape = shapes[key] else {return}
        turn = (turn+1)%Self.copies
        let skin = shape.skins[turn], scratch = shape.scratch[turn], structure = shape.posed[turn]
        guard let e = command.makeComputeCommandEncoder() else {return}
        var frame = frame
        e.label = "Skin of the animal"
        e.setComputePipelineState(pose)
        e.setBytes(&frame,length:MemoryLayout<ForestFrame>.stride,index:1)
        e.setBuffer(radii,offset:0,index:3)
        e.setBuffer(skin,offset:0,index:6)
        var first = 0
        for one in skins {
            var part = SIMD4<UInt32>(one.part,UInt32(one.first),UInt32(first),0)
            e.setBuffer(one.vertices,offset:0,index:0)
            e.setBytes(&part,length:16,index:2)
            e.setBuffer(one.rig,offset:0,index:4)
            e.setBuffer(one.order,offset:0,index:5)
            e.dispatchThreads(MTLSize(width:one.count,height:1,depth:1),
                              threadsPerThreadgroup:MTLSize(width:pose.maxTotalThreadsPerThreadgroup,height:1,depth:1))
            first += one.count
        }
        e.endEncoding()
        let whole = descriptor(skin)
        if !shape.built {
            guard let b = command.makeAccelerationStructureCommandEncoder() else {return}
            b.build(accelerationStructure:shape.first,descriptor:whole,scratchBuffer:scratch,scratchBufferOffset:0)
            b.endEncoding()
            shape.built = true
        }
        guard let b = command.makeAccelerationStructureCommandEncoder() else {return}
        b.refit(sourceAccelerationStructure:shape.first,descriptor:whole,destinationAccelerationStructure:structure,
                scratchBuffer:scratch,scratchBufferOffset:0)
        b.endEncoding()
        guard let t = command.makeComputeCommandEncoder() else {return}
        t.label = "Light under the animal"
        t.setComputePipelineState(trace)
        t.setBytes(&frame,length:MemoryLayout<ForestFrame>.stride,index:1)
        t.setBuffer(radii,offset:0,index:3)
        t.setAccelerationStructure(structure,bufferIndex:4)
        for lap in laps {
            for (map,rays,sun) in [(list[turn].sky,Self.sky.rays,UInt32(0)),(list[turn].sun,Self.sun.rays,1)] where sun == 0 || sunlit {
                var job = SIMD4<UInt32>(UInt32(lap.layer),rays,sun,0)
                t.setBytes(&job,length:16,index:2)
                t.setTexture(map,index:0)
                t.dispatchThreads(MTLSize(width:map.width,height:map.height,depth:1),
                                  threadsPerThreadgroup:MTLSize(width:8,height:8,depth:1))
            }
        }
        t.endEncoding()
    }
}

/// Light brighter than white paper, on a screen that can show it. The picture is then kept in 16-bit float
/// and only the sun, glints and the gaps in the crown go up there. It takes more memory, more power and the
/// smaller picture of MetalFX for a hot phone, so it is asked for with NUTTY_WIDE=1.
enum WideLight {
    static let on = ProcessInfo.processInfo.environment["NUTTY_WIDE"] == "1"
    /// Times as bright as white. The screen itself holds back what it cannot show just then.
    static let room: Float = 2.5
    /// Tells the layer of the game what is in its pictures.
    static func dress(_ layer: CAMetalLayer) {
        #if !os(tvOS)
        guard on else {return}
        layer.colorspace = CGColorSpace(name:CGColorSpace.extendedLinearSRGB)
        if #available(iOS 26, macOS 26, *) {
            layer.preferredDynamicRange = .high
            layer.contentsHeadroom = CGFloat(room)
        } else {layer.wantsExtendedDynamicRangeContent = true}
        #endif
    }
}
