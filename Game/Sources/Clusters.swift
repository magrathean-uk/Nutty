import MetalKit
import simd

/// Object and mesh shaders, for chips that have them in hardware: the graphics chip itself throws away what lies
/// outside of the picture or behind the trunk, and works out only the corners of what is left. Older chips and the
/// simulators draw the same with the vertex stage. NUTTY_CLUSTERS=0 shows that way on any chip, and names out of
/// ring, leaves, needles and hair with commas between them show only those parts in the new way.
/// Hair stays with the vertex stage unless it is named: nearly all of it is seen, and there the new way takes longer.
enum Clusters {
    /// Things that one group of the object stage looks at. Clusters.h has the same number.
    static let size = 64
    /// It is asked for in every picture, and to look up a setting takes long.
    private static let wish = ProcessInfo.processInfo.environment["NUTTY_CLUSTERS"]
    static func on(_ device: MTLDevice) -> Bool {
        #if targetEnvironment(simulator)
        return false
        #else
        // A17 Pro and M3 are the first that do this in hardware. On those before them it is slower than plain draws.
        return device.supportsFamily(.apple9) && wish != "0"
        #endif
    }
    static func has(_ part: String) -> Bool {
        guard let wish, wish != "1" else {return part != "hair"}
        return wish.split(separator:",").contains {$0 == part}
    }
}

/// One draw of the object stage: where its places and its tasks lie, and how many groups it takes.
struct ClusterBatch {
    let buffer: MTLBuffer
    let places, tasks, groups: Int
}
/// The lists that the object stage works through. A mesh draw costs the chip much more than a plain one, so all that
/// has one sort of picture goes out in one draw, and each group finds in the list what it belongs to.
final class ClusterTasks {
    let buffer: MTLBuffer
    /// Room for dozens of pictures, so none is written over that is still being drawn.
    private static let size = 12<<20
    private var end = 0
    private var places: [Placement] = [], tasks: [SIMD2<UInt32>] = []
    init?(_ device: MTLDevice) {
        guard Clusters.on(device), let made = device.makeBuffer(length:Self.size,options:.storageModeShared) else {return nil}
        made.label = "Clusters"
        buffer = made
    }
    /// Things side by side in a list that belong to one place.
    func add(_ place: Placement) {places.append(place)}
    /// They belong to the place that was added last.
    func add(first: Int, count: Int) {
        let place = UInt32(places.count-1)
        var from = first, left = count
        while left > 0 {
            let some = min(Clusters.size,left)
            tasks.append(SIMD2(place | UInt32(some)<<16,UInt32(from)))
            from += some
            left -= some
        }
    }
    private func store<T>(_ list: [T]) -> Int {
        list.withUnsafeBytes { bytes in
            if end+bytes.count > Self.size {end = 0}
            let at = end
            (buffer.contents()+at).copyMemory(from:bytes.baseAddress!,byteCount:bytes.count)
            end = (at+bytes.count+255) & ~255
            return at
        }
    }
    /// All that was added since the last time, or nothing.
    func batch() -> ClusterBatch? {
        defer {places.removeAll(keepingCapacity:true);tasks.removeAll(keepingCapacity:true)}
        guard !tasks.isEmpty else {return nil}
        return ClusterBatch(buffer:buffer,places:store(places),tasks:store(tasks),groups:tasks.count)
    }
}

/// The trunk that is climbed, which hides what lies behind it, as `Post` in Clusters.h has it.
struct TrunkPost {
    var core: Float = 0, low: Float = 0, top: Float = 0
    static let none = TrunkPost()
    /// Adds it to where something is drawn.
    func within(_ place: Placement) -> Placement {
        var place = place
        // Rounded away from the wood, so that nothing goes that could be seen.
        (place.grow.z,place.grow.w) = (UInt32(Float16(core).nextDown.bitPattern) | UInt32(Float16(low).nextUp.bitPattern)<<16,top.bitPattern)
        return core > 0 ? place : {var none = place;(none.grow.z,none.grow.w) = (0,0);return none}()
    }
}

/// The same post for whole pieces that the processor sorts out, on every chip. `behindPost` in Clusters.h has the sums.
struct PostStand {
    private let stand: TrunkStand, eye: SIMD3<Float>, post: TrunkPost
    init(_ frame: ForestFrame, _ post: TrunkPost) {
        (stand,self.post) = (frame.trunk(1),post)
        eye = SIMD3(frame.eyeTime.x,frame.eyeTime.y,frame.eyeTime.z)
    }
    /// Whether nothing within `wide` metres of a place can be seen. `way` leads there from the eye.
    func hides(_ way: SIMD3<Float>, _ wide: Float) -> Bool {
        guard post.core > 0 else {return false}
        let flat = SIMD2(way.x,way.z), along = max(simd_length_squared(flat),1e-6)
        var t: Float = 0, off = SIMD2<Float>.zero
        func aside(_ t: Float) -> SIMD2<Float> {SIMD2(eye.x-stand.foot.x,eye.z-stand.foot.z)-stand.at(eye.y+way.y*t).place}
        for _ in 0..<3 {
            off = aside(t)
            t = min(1,max(0,-simd_dot(off,flat)/along))
        }
        let y = eye.y+way.y*t
        // Rays to the rim of the round thing pass the trunk a little higher or lower, where it stands elsewhere.
        return t*simd_length(way)+wide < simd_length(way) && y+wide*t < post.top && y-wide*t > eye.y+post.low
            && simd_length(aside(t)+flat*t)+wide*t*(1+2*simd_length(way)/along.squareRoot()*0.05) < post.core
    }
}

extension SceneKit {
    /// The same picture as `pipeline(vertex,pixel)` out of the two new stages, or nothing where the chip has none.
    func clusters(_ part: String, _ object: String, _ mesh: String, _ pixel: String, blended: Bool = false) throws -> MTLRenderPipelineState? {
        guard Clusters.on(device), Clusters.has(part) else {return nil}
        let desc = MTLMeshRenderPipelineDescriptor()
        desc.label = pixel
        guard let o = library.makeFunction(name:object), let m = library.makeFunction(name:mesh), let p = library.makeFunction(name:pixel)
        else {throw Renderer.Failure.noShader}
        (desc.objectFunction,desc.meshFunction,desc.fragmentFunction) = (o,m,p)
        desc.rasterSampleCount = samples
        desc.isAlphaToCoverageEnabled = Self.covers(pixel) && samples > 1 && !blended
        desc.isAlphaToOneEnabled = desc.isAlphaToCoverageEnabled
        let a = desc.colorAttachments[0]!
        a.pixelFormat = Lens.sceneFormat
        if blended {
            a.isBlendingEnabled = true
            (a.sourceRGBBlendFactor,a.destinationRGBBlendFactor) = (.sourceAlpha,.oneMinusSourceAlpha)
            (a.sourceAlphaBlendFactor,a.destinationAlphaBlendFactor) = (.zero,.one)
        }
        desc.depthAttachmentPixelFormat = .depth32Float
        return try book.make(device,desc)
    }
}

/// Some of the limbs of a tree. Every piece of a crown asks for its own in every picture, so it is a row of bits.
struct LimbSet {
    private var bits = SIMD8<UInt64>.zero
    init(_ limbs: some Sequence<Int>) {
        for limb in limbs {
            precondition(limb >= 0 && limb < 512)
            bits[limb>>6] |= 1<<UInt64(limb&63)
        }
    }
    func contains(_ limb: Int) -> Bool {limb < 512 && bits[limb>>6]>>UInt64(limb&63)&1 == 1}
}
