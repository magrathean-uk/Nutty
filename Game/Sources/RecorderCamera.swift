import CoreVideo
import Foundation
import Metal
import os
import QuartzCore

/// Takes a copy of every finished picture at a quarter of each side, and a tiny one of 24 by 52 points beside it. The
/// small one goes to the encoder chip and into the ring of RecorderFilm.swift, the tiny one is compared with its
/// neighbours: a single picture that looks like neither the one before nor the one after is a flash or a hole.
///
/// The two kernels are compiled from the text below when a recorder starts, so that a build for the store holds
/// nothing of them.
final class RecorderCamera: PictureTaker, @unchecked Sendable {
    static let across = 24, down = 52
    private static let text = """
    #include <metal_stdlib>
    using namespace metal;
    kernel void recorderSmall(texture2d<half> from [[texture(0)]],texture2d<half,access::write> to [[texture(1)]],uint2 at [[thread_position_in_grid]]) {
        constexpr sampler s(filter::linear,address::clamp_to_edge);
        float2 one=1.f/float2(to.get_width(),to.get_height());
        half3 c=0.h;
        for(uint k=0;k<4;k++)c+=from.sample(s,(float2(at)+.25f+.5f*float2(k&1u,k>>1))*one).rgb;
        // What is brighter than white is white here. The picture itself turns it into the numbers of a screen.
        to.write(half4(saturate(c*.25h),1.h),at);
    }
    kernel void recorderTiny(texture2d<float> from [[texture(1)]],device uchar4* to [[buffer(0)]],uint2 at [[thread_position_in_grid]]) {
        constexpr sampler s(filter::linear,address::clamp_to_edge);
        float3 c=0.f;
        for(uint k=0;k<16;k++)c+=from.sample(s,(float2(at)+(float2(k&3u,k>>2)+.5f)/4.f)/float2(24.f,52.f)).rgb;
        to[at.y*24u+at.x]=uchar4(uchar3(round(sqrt(c/16.f)*255.f)),255);
    }
    """
    /// One small picture on its way: drawn, looked at, pressed, and free again.
    private final class Plate: @unchecked Sendable {
        let picture: CVPixelBuffer, small: MTLTexture, tiny: MTLBuffer
        var table: AnyObject?
        init(_ picture: CVPixelBuffer, _ small: MTLTexture, _ tiny: MTLBuffer) {(self.picture,self.small,self.tiny) = (picture,small,tiny)}
    }
    /// All that belongs to one size of the screen.
    private final class Set: @unchecked Sendable {
        let wide, high: Int, plates: [Plate], ring: FilmRing
        /// Changed on the film queue only.
        var press: FilmPress
        /// Metal 4 wants to be told what a picture uses. Nothing on the older path.
        var home: AnyObject?
        init(_ wide: Int, _ high: Int, _ plates: [Plate], _ ring: FilmRing, _ press: FilmPress) {
            (self.wide,self.high,self.plates,self.ring,self.press) = (wide,high,plates,ring,press)
        }
    }
    private struct State {
        var set: Set?, making = (0,0)
        var free: [Plate] = []
        var missed = 0, last = 0.0
    }
    private let device: MTLDevice, folder: URL
    private var small: MTLComputePipelineState?, tiny: MTLComputePipelineState?
    private let state = OSAllocatedUnfairLock(uncheckedState:State())
    /// Everything that is not the chip's work. Nothing on it can hold up the game.
    private let queue = DispatchQueue(label:"dev.nutty.recorder.film",qos:.userInitiated)
    private let tell: @Sendable (String,[String:any Sendable]) -> Void
    private var joined: ObjectIdentifier?, homes: [AnyObject] = []

    init(_ device: MTLDevice, _ folder: URL, tell: @escaping @Sendable (String,[String:any Sendable]) -> Void) {
        (self.device,self.folder,self.tell) = (device,folder,tell)
        queue.async {[self] in
            guard let library = try? device.makeLibrary(source:Self.text,options:nil),
                  let a = library.makeFunction(name:"recorderSmall"), let b = library.makeFunction(name:"recorderTiny"),
                  let a = try? device.makeComputePipelineState(function:a), let b = try? device.makeComputePipelineState(function:b) else {
                tell("recorder",["problem":"no kernels for pictures"])
                return
            }
            state.withLock {_ in (small,tiny) = (a,b)}
        }
    }

    // MARK: On the main thread

    /// A plate for this picture, or nothing: while all are in use, and until those for its size are made.
    private func plate(_ picture: MTLTexture, at now: Double) -> (Set,Plate)? {
        let (wide,high) = (picture.width/4 & ~1,picture.height/4 & ~1)
        guard wide >= 64, high >= 64, !picture.isFramebufferOnly else {return nil}
        return state.withLockUnchecked { s in
            guard small != nil else {return nil}
            guard let set = s.set, set.wide == wide, set.high == high else {
                if s.making != (wide,high) {
                    s.making = (wide,high)
                    queue.async {[self] in make(wide,high)}
                }
                return nil
            }
            // Sixty a second are enough, also where the display shows twice as many.
            guard now-s.last > 0.0125 else {return nil}
            guard let plate = s.free.popLast() else {s.missed += 1;return nil}
            s.last = now
            return (set,plate)
        }
    }
    private func done(_ set: Set, _ plate: Plate, _ frame: FrameSlot) -> @Sendable () -> Void {
        frame.put(1,.pictured)
        return {[self] in queue.async {[self] in look(set,plate,frame)}}
    }
    func shoot(_ command: MTLCommandBuffer, _ picture: MTLTexture, _ frame: FrameSlot) -> (@Sendable () -> Void)? {
        guard let (set,plate) = plate(picture,at:frame.time(.began)), let small, let tiny, let e = command.makeComputeCommandEncoder() else {return nil}
        e.label = "Recorder"
        e.setComputePipelineState(small)
        e.setTexture(picture,index:0)
        e.setTexture(plate.small,index:1)
        e.dispatchThreads(MTLSize(width:set.wide,height:set.high,depth:1),threadsPerThreadgroup:MTLSize(width:16,height:16,depth:1))
        e.setComputePipelineState(tiny)
        e.setBuffer(plate.tiny,offset:0,index:0)
        e.dispatchThreads(MTLSize(width:Self.across,height:Self.down,depth:1),threadsPerThreadgroup:MTLSize(width:8,height:8,depth:1))
        e.endEncoding()
        return done(set,plate,frame)
    }
    #if !targetEnvironment(simulator)
    @available(iOS 26, macOS 26, tvOS 27.2, *)
    func shoot(_ command: MTL4CommandBuffer, _ queue: MTL4CommandQueue, _ picture: MTLTexture, _ frame: FrameSlot, _ marks: Marks4?) -> (@Sendable () -> Void)? {
        guard let (set,plate) = plate(picture,at:frame.time(.began)), let small, let tiny, let home = set.home as? MTLResidencySet,
              let table = plate.table as? MTL4ArgumentTable, let e = command.makeComputeCommandEncoder() else {return nil}
        if joined != ObjectIdentifier(set) {
            // A queue takes 32 of them. The one before stays until the next change: a picture under way may still need it.
            queue.addResidencySet(home)
            homes.append(home)
            if homes.count > 2 {queue.removeResidencySet(homes.removeFirst() as! MTLResidencySet)}
            joined = ObjectIdentifier(set)
        }
        e.label = "Recorder"
        e.barrier(afterQueueStages:[.fragment,.dispatch],beforeStages:.dispatch,visibilityOptions:.device)
        let mark = marks?.open(e,"recorder") ?? -1
        table.setTexture(picture.gpuResourceID,index:0)
        e.setArgumentTable(table)
        e.setComputePipelineState(small)
        e.dispatchThreads(threadsPerGrid:MTLSize(width:set.wide,height:set.high,depth:1),threadsPerThreadgroup:MTLSize(width:16,height:16,depth:1))
        e.barrier(afterEncoderStages:.dispatch,beforeEncoderStages:.dispatch,visibilityOptions:.device)
        e.setComputePipelineState(tiny)
        e.dispatchThreads(threadsPerGrid:MTLSize(width:Self.across,height:Self.down,depth:1),threadsPerThreadgroup:MTLSize(width:8,height:8,depth:1))
        marks?.close(e,mark)
        e.endEncoding()
        return done(set,plate,frame)
    }
    #endif

    // MARK: On its own queue

    private func make(_ wide: Int, _ high: Int) {
        guard let small, let tiny, let ring = FilmRing(folder.appendingPathComponent("ring.bin"),wide:wide,high:high), let press = FilmPress(wide:wide,high:high) else {
            tell("recorder",["problem":"no film of \(wide) by \(high)"])
            return
        }
        var plates = [Plate]()
        // The encoder keeps some for a while when the Mac or the phone is busy.
        for _ in 0..<12 {
            var picture: CVPixelBuffer?
            CVPixelBufferCreate(nil,wide,high,kCVPixelFormatType_32BGRA,[kCVPixelBufferIOSurfacePropertiesKey:[:] as CFDictionary,
                                                                        kCVPixelBufferMetalCompatibilityKey:true] as CFDictionary,&picture)
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.bgra8Unorm_srgb,width:wide,height:high,mipmapped:false)
            d.usage = [.shaderRead,.shaderWrite]
            d.storageMode = .shared
            guard let picture, let surface = CVPixelBufferGetIOSurface(picture)?.takeUnretainedValue(),
                  let texture = device.makeTexture(descriptor:d,iosurface:surface,plane:0),
                  let tiny = device.makeBuffer(length:Self.across*Self.down*4,options:.storageModeShared) else {return}
            CVBufferSetAttachment(picture,kCVImageBufferTransferFunctionKey,kCVImageBufferTransferFunction_sRGB,.shouldPropagate)
            CVBufferSetAttachment(picture,kCVImageBufferColorPrimariesKey,kCVImageBufferColorPrimaries_ITU_R_709_2,.shouldPropagate)
            texture.label = "Small picture"
            plates.append(Plate(picture,texture,tiny))
        }
        let set = Set(wide,high,plates,ring,press)
        ring.playing = true
        #if !targetEnvironment(simulator)
        if #available(iOS 26, macOS 26, tvOS 27.2, *), device.supportsFamily(.metal4) {
            guard let home = try? device.makeResidencySet(descriptor:MTLResidencySetDescriptor()) else {return}
            home.addAllocation(small)
            home.addAllocation(tiny)
            let d = MTL4ArgumentTableDescriptor()
            (d.maxTextureBindCount,d.maxBufferBindCount) = (2,1)
            for plate in plates {
                home.addAllocation(plate.small)
                home.addAllocation(plate.tiny)
                guard let table = try? device.makeArgumentTable(descriptor:d) else {return}
                table.setTexture(plate.small.gpuResourceID,index:1)
                table.setAddress(plate.tiny.gpuAddress,index:0)
                plate.table = table
            }
            home.commit()
            set.home = home
        }
        #endif
        waiting.removeAll()
        seen.removeAll()
        state.withLockUnchecked {($0.set,$0.free) = (set,plates)}
    }

    /// The brightness of the tiny pictures that came last, newest last.
    private var seen: [(tiny: [Float], frame: FrameSlot, time: Double)] = []
    private var told = -100.0
    private func look(_ set: Set, _ plate: Plate, _ frame: FrameSlot) {
        let count = Self.across*Self.down, bytes = plate.tiny.contents().bindMemory(to:SIMD4<UInt8>.self,capacity:count)
        let time = frame.time(.began), number = frame.count(.number)
        seen.append(((0..<count).map {let c = bytes[$0];return (0.25*Float(c.x)+0.62*Float(c.y)+0.13*Float(c.z))/255},frame,time))
        if seen.count > 5 {seen.removeFirst()}
        // One picture alone, or two or three together that are gone again.
        for long in 1...3 where seen.count >= long+2 {
            let before = seen[seen.count-long-2], odd = seen[(seen.count-long-1)..<(seen.count-1)], after = seen[seen.count-1]
            guard after.time-before.time < 0.034*Double(long+1)+0.03 else {continue}
            let worst = Self.stands(before.tiny,odd.map(\.tiny),after.tiny)
            for one in odd {one.frame.put(max(one.frame.byte(.flash),Int(worst.share*255)),.flash)}
            if worst.flash && time-told > 1 {
                told = time
                tell("flash",["at":odd.first!.time,"frame_of":odd.first!.frame.count(.number),"pictures":long,"share":Double(worst.share),"brighter":Double(worst.brighter)])
                keep("flash",from:odd.first!.time-1,to:time+1)
            }
        }
        // While it is pressed the plate belongs to the encoder.
        set.press.press(plate.picture,at:time) {[self] sample, key in
            nonisolated(unsafe) let sample = sample
            queue.async {[self] in
                if let sample {set.ring.add(sample,number:number,key:key)}
                state.withLockUnchecked {if $0.set === set {$0.free.append(plate)}}
            }
        }
        develop(set.ring,now:time)
    }
    /// How much of a picture stands out from both its neighbours although those agree with each other, and by how much
    /// it is brighter there. Branches that rush by are odd as well, but then the neighbours differ just as much.
    static func stands(_ a: [Float], _ odd: [[Float]], _ c: [Float]) -> (share: Float, brighter: Float, flash: Bool) {
        var cells: Float = 0, more: Float = 0, least = Float(1), apart: Float = 0
        for i in a.indices {apart += abs(a[i]-c[i])}
        apart /= Float(a.count)
        for b in odd {
            var many: Float = 0, sum: Float = 0
            for i in a.indices {
                let left = b[i]-a[i], right = b[i]-c[i], both = min(abs(left),abs(right))
                guard left*right > 0, both > 0.055, both > 2.5*abs(a[i]-c[i]) else {continue}
                many += 1
                sum += left
            }
            if many/Float(a.count) <= least {(least,cells,more) = (many/Float(a.count),many,sum/max(1,many))}
        }
        return (least,cells > 0 ? more : 0,least > 0.14 && least > 3*apart)
    }

    // MARK: Films

    private struct Wish {var why: [String], from, to: Double}
    private var waiting: [Wish] = [], made = 0, recent: [String:[Double]] = [:]
    /// Keeps what was on the screen between two moments, the second of which may be still to come. Whatever overlaps
    /// becomes one film.
    func keep(_ why: String, from: Double, to: Double) {
        queue.async {[self] in
            if let i = waiting.firstIndex(where:{from <= $0.to && to >= $0.from}), max(to,waiting[i].to)-min(from,waiting[i].from) < 9 {
                (waiting[i].from,waiting[i].to) = (min(from,waiting[i].from),max(to,waiting[i].to))
                if !waiting[i].why.contains(why) {waiting[i].why.append(why)}
            } else {
                // One slow minute must not fill the disk. What the player does by hand always counts.
                let lately = (recent[why] ?? []).filter {$0 > from-60}
                if (why == "gap" || why == "flash") && lately.count >= 6 {return}
                recent[why] = lately+[from]
                waiting.append(Wish(why:[why],from:from,to:to))
            }
            // Pictures may stop coming, as when the game leaves the screen.
            queue.asyncAfter(deadline:.now()+max(0,to-CACurrentMediaTime())+0.7) {[self] in
                if let ring = state.withLockUnchecked({$0.set?.ring}) {develop(ring,now:CACurrentMediaTime())}
            }
        }
    }
    private func develop(_ ring: FilmRing, now: Double, all: Bool = false) {
        guard !waiting.isEmpty else {return}
        let ready = waiting.filter {all || now > $0.to+0.15}
        guard !ready.isEmpty else {return}
        waiting.removeAll {all || now > $0.to+0.15}
        for wish in ready {
            made += 1
            Self.write(ring,ring.between(wish.from,wish.to),folder,String(format:"film-%04d.mov",made),wish.why,tell)
        }
    }
    private static func write(_ ring: FilmRing, _ list: [FilmRing.Picture], _ folder: URL, _ name: String, _ why: [String],
                              _ tell: @escaping @Sendable (String,[String:any Sendable]) -> Void) {
        guard let first = list.first, let last = list.last, list.count > 1 else {tell("film",["why":why,"problem":"no pictures"]);return}
        let (from,to,count,start) = (first.time,last.time,list.count,first.number)
        ring.write(list,to:folder.appendingPathComponent(name)) { good in
            tell("film",["why":why,"file":good ? name : "","from":from,"to":to,"pictures":count,"first":start])
        }
    }
    /// Everything is made while the game still loads, so that the first change in Options has its film.
    func ready(_ wide: Int, _ high: Int) {
        let (wide,high) = (wide/4 & ~1,high/4 & ~1)
        guard wide >= 64, high >= 64 else {return}
        state.withLockUnchecked {$0.making = (wide,high)}
        queue.async {[self] in make(wide,high)}
    }
    /// The app ends now, and whoever calls this waits for the little that is left to do.
    func ends() {queue.sync {state.withLockUnchecked({$0.set?.ring})?.playing = false}}
    /// The game leaves the screen or comes back to it. `then` is called when nothing is left to write.
    func playing(_ on: Bool, then: (@Sendable () -> Void)? = nil) {
        queue.async {[self] in
            if let set = state.withLockUnchecked({$0.set}) {
                set.ring.playing = on
                if !on {develop(set.ring,now:CACurrentMediaTime(),all:true)}
                // An iPhone takes the encoder away from a game that is not on the screen.
                if on, let press = FilmPress(wide:set.wide,high:set.high) {set.press = press}
            }
            // The writer needs a moment of its own.
            if let then {queue.asyncAfter(deadline:.now()+0.3,execute:then)}
        }
    }
    /// How many pictures found no free plate.
    var missed: Int {state.withLockUnchecked {$0.missed}}

    /// A film of what an earlier start had on the screen when it ended without a word.
    static func rescue(_ folder: URL, tell: @escaping @Sendable (String,[String:any Sendable]) -> Void) {
        guard let ring = FilmRing(left:folder.appendingPathComponent("ring.bin")), ring.playing else {return}
        let all = ring.between(-.infinity,.infinity)
        guard let last = all.last else {return}
        write(ring,ring.between(last.time-5,last.time),folder,"film-last.mov",["ended without a word"],tell)
    }
}
