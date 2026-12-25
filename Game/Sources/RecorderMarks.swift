import Foundation
import Metal
import QuartzCore

// What the drawing tells the recorder of Recorder.swift. Everything here does nothing at all unless a recorder has
// put something into `Watch`, so tools and builds for the store pay one look at an empty place.

/// The account of one picture: 384 bytes in a file that is mapped into memory. The main thread, the graphics chip's
/// feedback and the display each write their own numbers, whenever they come. Nobody waits and nothing is allocated,
/// and what was written is on the disk even if the game crashes in the next moment. Tools/phone-report.py reads it,
/// so a number that moves here has to move there.
struct FrameSlot: @unchecked Sendable {
    static let size = 384, spans = 192, mostSpans = 32
    /// Steps of the marks of the graphics chip, in seconds. 16 bits of them hold 131 ms.
    static let step = 2e-6
    enum Time: Int {case began = 0, drawn = 8, handed = 16, shown = 24, chipStart = 32, chipEnd = 40}
    enum Number: Int {
        // Milliseconds of the main thread. See Watch.Part.
        case rules = 56, drawable = 60, pose = 64, semaphore = 68, build = 72, rest = 76, other = 80
        case compute = 88, computeBegan = 92
        // Where it was.
        case height = 96, angle = 100, climbed = 104, metres = 108, speed = 112, steer = 116, chase = 120, menu = 124
        case time = 128, crossing = 132, hour = 136, turning = 84
    }
    enum Count: Int {case number = 48, flags = 52, seed = 140, triangles = 168, shadowTriangles = 172}
    enum Short: Int {
        case tree = 144, wide = 160, high = 162, sceneWide = 164, sceneHigh = 166, draws = 176, shadowDraws = 178, places = 180, groups = 182
    }
    enum Byte: Int {
        case kind = 146, tempo = 147, phase = 148, page = 149, rain = 150, wet = 151, year = 152, hearts = 153, samples = 154, rays = 155
        case plenty = 156, relief = 157, rate = 158, heat = 159, light = 184, flash = 185, pictured = 186, spanCount = 187, blaze = 188, room = 189
        case modern = 190, burning = 191
    }
    let at: UnsafeMutableRawPointer
    func put(_ value: Double, _ place: Time) {at.storeBytes(of:value,toByteOffset:place.rawValue,as:Double.self)}
    func put(_ value: Float, _ place: Number) {at.storeBytes(of:value,toByteOffset:place.rawValue,as:Float.self)}
    func put(_ value: Int, _ place: Count) {at.storeBytes(of:UInt32(truncatingIfNeeded:max(0,value)),toByteOffset:place.rawValue,as:UInt32.self)}
    func put(_ value: Int, _ place: Short) {at.storeBytes(of:UInt16(min(65535,max(0,value))),toByteOffset:place.rawValue,as:UInt16.self)}
    func put(_ value: Int, _ place: Byte) {at.storeBytes(of:UInt8(min(255,max(0,value))),toByteOffset:place.rawValue,as:UInt8.self)}
    /// A share from 0 to 1.
    func share(_ value: Float, _ place: Byte) {put(value.isFinite ? Int((min(1,max(0,value))*255).rounded()) : 0,place)}
    func add(_ value: Float, _ place: Number) {put(at.load(fromByteOffset:place.rawValue,as:Float.self)+value,place)}
    func time(_ place: Time) -> Double {at.load(fromByteOffset:place.rawValue,as:Double.self)}
    func number(_ place: Number) -> Float {at.load(fromByteOffset:place.rawValue,as:Float.self)}
    func count(_ place: Count) -> Int {Int(at.load(fromByteOffset:place.rawValue,as:UInt32.self))}
    func short(_ place: Short) -> Int {Int(at.load(fromByteOffset:place.rawValue,as:UInt16.self))}
    func byte(_ place: Byte) -> Int {Int(at.load(fromByteOffset:place.rawValue,as:UInt8.self))}

    /// From when to when the chip was at each step, in seconds after the first of them began.
    func passes(_ list: [(id: Int, start: Double, end: Double)]) {
        func steps(_ t: Double) -> UInt16 {UInt16(min(65535,max(0,(t/Self.step).rounded())))}
        for (i,one) in list.prefix(Self.mostSpans).enumerated() {
            let to = at+Self.spans+i*6
            to.storeBytes(of:UInt16(one.id),as:UInt16.self)
            to.storeBytes(of:steps(one.start),toByteOffset:2,as:UInt16.self)
            to.storeBytes(of:steps(one.end),toByteOffset:4,as:UInt16.self)
        }
        put(min(list.count,Self.mostSpans),Byte.spanCount)
    }
}

/// Takes a small copy of the finished picture. See RecorderCamera.swift.
protocol PictureTaker: AnyObject {
    /// Each gives back what has to be called once the chip is done, or nothing if this picture is not taken.
    func shoot(_ command: MTLCommandBuffer, _ picture: MTLTexture, _ frame: FrameSlot) -> (@Sendable () -> Void)?
    #if !targetEnvironment(simulator)
    @available(iOS 26, macOS 26, tvOS 27.2, *)
    func shoot(_ command: MTL4CommandBuffer, _ queue: MTL4CommandQueue, _ picture: MTLTexture, _ frame: FrameSlot, _ marks: Marks4?) -> (@Sendable () -> Void)?
    #endif
}

/// Where the recorder listens in. Set by the main thread at the start of each picture and read by it alone.
enum Watch {
    nonisolated(unsafe) static var frame: FrameSlot?
    nonisolated(unsafe) static var camera: (any PictureTaker)?
    /// Whether the steps of the chip are timed. NUTTY_DIAGNOSTICS_WITHOUT=marks leaves it out, to see what it costs.
    nonisolated(unsafe) static var marks = false
    /// Whether there is a recorder at all.
    nonisolated(unsafe) static var marked = false
    private nonisolated(unsafe) static var clock = 0.0

    typealias Part = FrameSlot.Number
    /// The stopwatch of the main thread: all time since the last call goes to `part`.
    static func lap(_ part: Part) {
        guard let frame else {return}
        let now = CACurrentMediaTime()
        frame.add(Float((now-clock)*1000),part)
        clock = now
    }
    static func start(_ frame: FrameSlot, at now: Double) {(self.frame,clock) = (frame,now)}

    /// The names of the steps, in the order of their numbers. Whatever has another name is "other".
    static let names = ["other","shadow vertex","shadow pixel","scene vertex","scene pixel","half","rays","calm rays","glow","stops","guide",
                        "soft guide","exposure","near","film","lens","upscale","recorder","fire","tidy"]
    private static let numbers = Dictionary(uniqueKeysWithValues:names.enumerated().map {($1,$0)})
    static func id(_ name: String) -> Int {numbers[name] ?? 0}

    /// The work ahead of the picture has a command of its own on the other queue.
    static func ahead(_ command: MTLCommandBuffer) {
        guard let frame else {return}
        command.addCompletedHandler { done in
            frame.put(Float((done.gpuEndTime-done.gpuStartTime)*1000),.compute)
            // When it began, in seconds of the running thousand, which is as fine as so small a number can be.
            frame.put(Float(done.gpuStartTime.truncatingRemainder(dividingBy:1000)),.computeBegan)
        }
    }
}

#if !targetEnvironment(simulator)
extension FrameSlot {
    /// What the pass of the picture was given, and how large the picture was that it drew.
    func drew(triangles: Int, draws: Int, places: Int, groups: Int, into: MTLTexture) {
        put(triangles-count(.shadowTriangles),.triangles)
        put(draws-short(.shadowDraws),.draws)
        put(places,.places)
        put(groups,.groups)
        put(into.width,.sceneWide)
        put(into.height,.sceneHigh)
        put(1,.modern)
    }
}

/// Marks of time in the passes of Metal 4. The relaxed kind sits at the borders that the chip has anyway, between
/// corners and pixels of a pass, and so does not cut a pass in two. One page for each picture under way.
@available(iOS 26, macOS 26, tvOS 27.2, *)
final class Marks4: @unchecked Sendable {
    private static let most = 96
    private struct Page {
        let heap: any MTL4CounterHeap
        /// The number of each step, and where its two marks are.
        var steps = [(id: Int, first: Int)](), used = 0
    }
    private var pages: [Page] = []
    private var page = 0
    private let second: Double

    init?(_ device: MTLDevice, pages count: Int) {
        let d = MTL4CounterHeapDescriptor()
        (d.type,d.count) = (.timestamp,Self.most)
        second = 1/Double(max(1,device.queryTimestampFrequency()))
        for _ in 0..<count {
            guard let heap = try? device.makeCounterHeap(descriptor:d) else {return nil}
            heap.label = "Marks of the recorder"
            var page = Page(heap:heap)
            page.steps.reserveCapacity(Self.most/2)
            pages.append(page)
        }
    }
    /// Only for a page whose picture is done.
    func turn(_ k: Int) {
        page = k
        pages[k].steps.removeAll(keepingCapacity:true)
        pages[k].used = 0
        pages[k].heap.invalidateCounterRange(0..<Self.most)
    }
    private func place(_ id: Int) -> Int? {
        let at = pages[page].used
        guard at+2 <= Self.most else {return nil}
        pages[page].steps.append((id,at))
        pages[page].used = at+2
        return at
    }
    /// Straight after an encoder was made. `whole` keeps corners and pixels apart, with two names that follow each other.
    func open(_ e: MTL4RenderCommandEncoder, _ name: String, whole: Bool = false) -> Int {
        let id = Watch.id(whole ? name+" vertex" : name)
        guard let first = place(id) else {return -1}
        let heap = pages[page].heap
        if whole {
            guard let second = place(id+1) else {return -1}
            e.writeTimestamp(granularity:.relaxed,after:.vertex,counterHeap:heap,index:first)
            e.writeTimestamp(granularity:.relaxed,after:.fragment,counterHeap:heap,index:second)
        } else {e.writeTimestamp(granularity:.relaxed,after:.fragment,counterHeap:heap,index:first)}
        return first
    }
    /// Right before it ends.
    func close(_ e: MTL4RenderCommandEncoder, _ first: Int, whole: Bool = false) {
        guard first >= 0 else {return}
        let heap = pages[page].heap
        if whole {
            e.writeTimestamp(granularity:.relaxed,after:.vertex,counterHeap:heap,index:first+1)
            e.writeTimestamp(granularity:.relaxed,after:.fragment,counterHeap:heap,index:first+3)
        } else {e.writeTimestamp(granularity:.relaxed,after:.fragment,counterHeap:heap,index:first+1)}
    }
    func open(_ e: MTL4ComputeCommandEncoder, _ name: String) -> Int {
        guard let first = place(Watch.id(name)) else {return -1}
        e.writeTimestamp(granularity:.relaxed,counterHeap:pages[page].heap,index:first)
        return first
    }
    func close(_ e: MTL4ComputeCommandEncoder, _ first: Int) {
        if first >= 0 {e.writeTimestamp(granularity:.relaxed,counterHeap:pages[page].heap,index:first+1)}
    }
    /// On the thread that hears that the chip is done with page `k`, before the page may be used again.
    func read(_ k: Int, _ frame: FrameSlot) {
        let page = pages[k]
        guard page.used > 0, let data = try? page.heap.resolveCounterRange(0..<page.used) else {return}
        let length = MemoryLayout<MTL4TimestampHeapEntry>.stride
        guard data.count >= page.used*length else {return}
        data.withUnsafeBytes { raw in
            func tick(_ i: Int) -> UInt64 {raw.loadUnaligned(fromByteOffset:i*length,as:UInt64.self)}
            let good = page.steps.filter {tick($0.first) > 0 && tick($0.first+1) >= tick($0.first)}
            guard let zero = good.map({tick($0.first)}).min() else {return}
            frame.passes(good.map {($0.id,Double(tick($0.first)-zero)*second,Double(tick($0.first+1)-zero)*second)})
        }
    }
}
#endif

/// The same on the older path, with sample buffers at the borders of the stages.
final class ClassicMarks: @unchecked Sendable {
    private static let most = 96
    private var pages: [MTLCounterSampleBuffer] = []
    private var steps: [[(id: Int, first: Int)]] = [], used = [Int](), page = 0
    nonisolated(unsafe) private static var one: ClassicMarks?
    private nonisolated(unsafe) static var asked = false

    /// The marks of the picture that is being put together, if anybody wants them and the chip can.
    static func now(_ device: MTLDevice) -> ClassicMarks? {
        guard Watch.frame != nil, Watch.marks else {return nil}
        if !asked {(asked,one) = (true,ClassicMarks(device))}
        return one
    }
    private init?(_ device: MTLDevice) {
        guard device.supportsCounterSampling(.atStageBoundary),
              let clock = device.counterSets?.first(where:{$0.name == MTLCommonCounterSet.timestamp.rawValue}) else {return nil}
        let d = MTLCounterSampleBufferDescriptor()
        (d.counterSet,d.storageMode,d.sampleCount) = (clock,.shared,Self.most)
        // One more than there are pictures under way, for the handler that reads one may come after the next has begun.
        for _ in 0..<4 {
            guard let made = try? device.makeCounterSampleBuffer(descriptor:d) else {return nil}
            pages.append(made)
        }
        (steps,used) = (Array(repeating:[],count:4),Array(repeating:0,count:4))
    }
    func begin(_ command: MTLCommandBuffer) {
        guard let frame = Watch.frame else {return}
        page = (page+1)%pages.count
        (steps[page],used[page]) = ([],0)
        let k = page
        command.addCompletedHandler {[self] done in read(k,frame,done.gpuEndTime-done.gpuStartTime)}
    }
    func measure(_ pass: MTLRenderPassDescriptor, _ name: String, whole: Bool = false) {
        guard let slot = pass.sampleBufferAttachments[0], used[page]+4 <= Self.most else {return}
        let first = used[page], id = Watch.id(whole ? name+" vertex" : name)
        slot.sampleBuffer = pages[page]
        if whole {
            (slot.startOfVertexSampleIndex,slot.endOfVertexSampleIndex) = (first,first+1)
            (slot.startOfFragmentSampleIndex,slot.endOfFragmentSampleIndex) = (first+2,first+3)
            steps[page] += [(id,first),(id+1,first+2)]
            used[page] += 4
        } else {
            (slot.startOfVertexSampleIndex,slot.endOfVertexSampleIndex) = (MTLCounterDontSample,MTLCounterDontSample)
            (slot.startOfFragmentSampleIndex,slot.endOfFragmentSampleIndex) = (first,first+1)
            steps[page].append((id,first))
            used[page] += 2
        }
    }
    func measure(_ pass: MTLComputePassDescriptor, _ name: String) {
        guard let slot = pass.sampleBufferAttachments[0], used[page]+2 <= Self.most else {return}
        let first = used[page]
        (slot.sampleBuffer,slot.startOfEncoderSampleIndex,slot.endOfEncoderSampleIndex) = (pages[page],first,first+1)
        steps[page].append((Watch.id(name),first))
        used[page] += 2
    }
    private func read(_ k: Int, _ frame: FrameSlot, _ whole: Double) {
        let steps = steps[k], used = used[k]
        guard used > 0, let data = try? pages[k].resolveCounterRange(0..<used), data.count >= used*8 else {return}
        data.withUnsafeBytes { raw in
            func tick(_ i: Int) -> UInt64 {raw.loadUnaligned(fromByteOffset:i*8,as:UInt64.self)}
            func good(_ i: Int) -> Bool {tick(i) > 0 && tick(i) != UInt64.max}
            let list = steps.filter {good($0.first) && good($0.first+1) && tick($0.first+1) >= tick($0.first)}
            guard let zero = list.map({tick($0.first)}).min() else {return}
            // On all chips of this kind the older counter goes in nanoseconds.
            frame.passes(list.map {($0.id,Double(tick($0.first)-zero)*1e-9,Double(tick($0.first+1)-zero)*1e-9)})
        }
    }
}
