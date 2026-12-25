import AVFoundation
import Foundation
import VideoToolbox

/// The last seconds of the picture, already pressed by the encoder chip, in a file that is mapped into memory. It is
/// written round and round. If the game dies, the file still holds what was on the screen before, and the next start
/// makes a film of it.
///
/// The head says how large the pictures are and how the film is coded. A table of 1,024 entries follows, and then
/// the pictures one behind the other. Everything is used on one queue only.
final class FilmRing: @unchecked Sendable {
    private static let magic: UInt32 = 0x3247_4E52, entries = 1024, table = 8192, body = table+entries*32
    static let length = 8<<20
    struct Picture {let offset, length: Int, time: Double, number: Int, key: Bool}
    private let base: UnsafeMutableRawPointer
    private var end = 0
    private(set) var count: Int {
        didSet {base.storeBytes(of:UInt64(count),toByteOffset:16,as:UInt64.self)}
    }
    private(set) var format: CMVideoFormatDescription?
    let wide, high: Int

    /// A new and empty one, or nothing if the disk is full.
    init?(_ file: URL, wide: Int, high: Int) {
        let handle = Darwin.open(file.path,O_RDWR|O_CREAT|O_TRUNC,0o644)
        guard handle >= 0 else {return nil}
        defer {close(handle)}
        guard ftruncate(handle,off_t(Self.length)) == 0,
              let base = mmap(nil,Self.length,PROT_READ|PROT_WRITE,MAP_SHARED,handle,0), base != MAP_FAILED else {return nil}
        (self.base,self.wide,self.high,count) = (base,wide,high,0)
        base.storeBytes(of:Self.magic,as:UInt32.self)
        base.storeBytes(of:UInt32(wide),toByteOffset:4,as:UInt32.self)
        base.storeBytes(of:UInt32(high),toByteOffset:8,as:UInt32.self)
    }
    /// The one that an earlier start left behind.
    init?(left file: URL) {
        let handle = Darwin.open(file.path,O_RDONLY)
        guard handle >= 0 else {return nil}
        defer {close(handle)}
        var info = stat()
        guard fstat(handle,&info) == 0, info.st_size == off_t(Self.length),
              let base = mmap(nil,Self.length,PROT_READ,MAP_PRIVATE,handle,0), base != MAP_FAILED else {return nil}
        guard base.load(as:UInt32.self) == Self.magic else {munmap(base,Self.length);return nil}
        self.base = base
        wide = Int(base.load(fromByteOffset:4,as:UInt32.self))
        high = Int(base.load(fromByteOffset:8,as:UInt32.self))
        count = Int(base.load(fromByteOffset:16,as:UInt64.self))
        let length = Int(base.load(fromByteOffset:24,as:UInt32.self))
        guard count > 0, length > 0, length < Self.table-64 else {munmap(base,Self.length);return nil}
        var made: CMFormatDescription?
        let atoms = [kCMFormatDescriptionExtension_SampleDescriptionExtensionAtoms as String:["hvcC":Data(bytes:base+64,count:length)]]
        CMVideoFormatDescriptionCreate(allocator:nil,codecType:kCMVideoCodecType_HEVC,width:Int32(wide),height:Int32(high),
                                       extensions:atoms as CFDictionary,formatDescriptionOut:&made)
        guard let made else {munmap(base,Self.length);return nil}
        format = made
    }
    deinit {munmap(base,Self.length)}
    /// Whether the game is on the screen. A film of the last moments is only worth making if it was.
    var playing: Bool {
        get {base.load(fromByteOffset:12,as:UInt32.self) == 1}
        set {base.storeBytes(of:newValue ? 1 : 0,toByteOffset:12,as:UInt32.self)}
    }

    func add(_ sample: CMSampleBuffer, number: Int, key: Bool) {
        guard let data = CMSampleBufferGetDataBuffer(sample) else {return}
        if format == nil, let made = CMSampleBufferGetFormatDescription(sample) {
            let atoms = CMFormatDescriptionGetExtension(made,extensionKey:kCMFormatDescriptionExtension_SampleDescriptionExtensionAtoms) as? [String:Any]
            guard let hvcC = atoms?["hvcC"] as? Data, hvcC.count < Self.table-64 else {return}
            hvcC.withUnsafeBytes {(base+64).copyMemory(from:$0.baseAddress!,byteCount:$0.count)}
            base.storeBytes(of:UInt32(hvcC.count),toByteOffset:24,as:UInt32.self)
            format = made
        }
        let length = CMBlockBufferGetDataLength(data), room = Self.length-Self.body
        guard length > 0, length < room/4 else {return}
        if end+length > room {end = 0}
        guard CMBlockBufferCopyDataBytes(data,atOffset:0,dataLength:length,destination:base+Self.body+end) == noErr else {return}
        let to = Self.table+(count%Self.entries)*32
        base.storeBytes(of:UInt64(end),toByteOffset:to,as:UInt64.self)
        base.storeBytes(of:UInt32(length),toByteOffset:to+8,as:UInt32.self)
        base.storeBytes(of:UInt32(truncatingIfNeeded:number),toByteOffset:to+12,as:UInt32.self)
        base.storeBytes(of:CMSampleBufferGetPresentationTimeStamp(sample).seconds,toByteOffset:to+16,as:Double.self)
        base.storeBytes(of:key ? 1 : 0,toByteOffset:to+24,as:UInt32.self)
        end += length
        count += 1
    }
    /// All that has not been written over yet, oldest first.
    private func pictures() -> [Picture] {
        var list = [Picture](), used = 0, above = Int.max
        for i in stride(from:count-1,through:max(0,count-Self.entries),by:-1) {
            let at = Self.table+(i%Self.entries)*32
            let one = Picture(offset:Int(base.load(fromByteOffset:at,as:UInt64.self)),length:Int(base.load(fromByteOffset:at+8,as:UInt32.self)),
                              time:base.load(fromByteOffset:at+16,as:Double.self),number:Int(base.load(fromByteOffset:at+12,as:UInt32.self)),
                              key:base.load(fromByteOffset:at+24,as:UInt32.self) == 1)
            guard one.length > 0, one.offset+one.length <= Self.length-Self.body else {break}
            // Going back, a place further up means that the end of the file was passed.
            if one.offset > above {used += Self.length-Self.body-one.offset} else {used += one.length}
            // What the newest has begun to cover is gone.
            guard used < Self.length-Self.body-(1<<18) else {break}
            above = one.offset
            list.append(one)
        }
        return list.reversed()
    }
    /// The pictures between two moments, beginning with one that stands by itself.
    func between(_ from: Double, _ to: Double) -> [Picture] {
        let all = pictures()
        guard let first = all.lastIndex(where:{$0.key && $0.time <= from}) ?? all.firstIndex(where:\.key) else {return []}
        return Array(all[first...].prefix {$0.time <= to})
    }

    /// Writes a film of these pictures without touching a single one of them. `then` hears whether it worked.
    func write(_ list: [Picture], to file: URL, then: @escaping @Sendable (Bool) -> Void) {
        guard let format, let first = list.first, list.count > 1, let writer = try? AVAssetWriter(outputURL:file,fileType:.mov) else {then(false);return}
        let input = AVAssetWriterInput(mediaType:.video,outputSettings:nil,sourceFormatHint:format)
        input.expectsMediaDataInRealTime = false
        writer.add(input)
        guard writer.startWriting() else {then(false);return}
        func stamp(_ t: Double) -> CMTime {CMTime(seconds:t,preferredTimescale:90_000)}
        writer.startSession(atSourceTime:.zero)
        for (i,one) in list.enumerated() {
            var block: CMBlockBuffer?, sample: CMSampleBuffer?
            CMBlockBufferCreateWithMemoryBlock(allocator:nil,memoryBlock:nil,blockLength:one.length,blockAllocator:nil,customBlockSource:nil,
                                               offsetToData:0,dataLength:one.length,flags:kCMBlockBufferAssureMemoryNowFlag,blockBufferOut:&block)
            guard let block else {break}
            CMBlockBufferReplaceDataBytes(with:base+Self.body+one.offset,blockBuffer:block,offsetIntoDestination:0,dataLength:one.length)
            let next = i+1 < list.count ? list[i+1].time : one.time+1/60.0
            var timing = CMSampleTimingInfo(duration:stamp(max(0.001,next-one.time)),presentationTimeStamp:stamp(one.time-first.time),decodeTimeStamp:.invalid)
            var size = one.length
            CMSampleBufferCreateReady(allocator:nil,dataBuffer:block,formatDescription:format,sampleCount:1,sampleTimingEntryCount:1,
                                      sampleTimingArray:&timing,sampleSizeEntryCount:1,sampleSizeArray:&size,sampleBufferOut:&sample)
            guard let sample else {break}
            if !one.key, let notes = CMSampleBufferGetSampleAttachmentsArray(sample,createIfNecessary:true) as? [NSMutableDictionary] {
                notes.first?[kCMSampleAttachmentKey_NotSync] = true
            }
            for _ in 0..<200 where !input.isReadyForMoreMediaData {usleep(1000)}
            guard input.isReadyForMoreMediaData, input.append(sample) else {break}
        }
        input.markAsFinished()
        nonisolated(unsafe) let done = writer
        writer.finishWriting {then(done.status == .completed)}
    }
}

/// Presses pictures with the encoder chip, which draws a hundred times less than it could.
final class FilmPress: @unchecked Sendable {
    private let session: VTCompressionSession
    init?(wide: Int, high: Int) {
        var made: VTCompressionSession?
        VTCompressionSessionCreate(allocator:nil,width:Int32(wide),height:Int32(high),codecType:kCMVideoCodecType_HEVC,encoderSpecification:nil,
                                   imageBufferAttributes:nil,compressedDataAllocator:nil,outputCallback:nil,refcon:nil,compressionSessionOut:&made)
        guard let made else {return nil}
        session = made
        for (key,value) in [(kVTCompressionPropertyKey_RealTime,true as CFTypeRef),(kVTCompressionPropertyKey_AllowFrameReordering,false as CFTypeRef),
                            (kVTCompressionPropertyKey_ProfileLevel,kVTProfileLevel_HEVC_Main_AutoLevel),
                            (kVTCompressionPropertyKey_MaxKeyFrameIntervalDuration,0.5 as CFTypeRef),
                            // The ring holds twenty seconds of it, and the disk is spared.
                            (kVTCompressionPropertyKey_AverageBitRate,3_000_000 as CFTypeRef),
                            (kVTCompressionPropertyKey_ExpectedFrameRate,60 as CFTypeRef),
                            (kVTCompressionPropertyKey_ColorPrimaries,kCMFormatDescriptionColorPrimaries_ITU_R_709_2),
                            (kVTCompressionPropertyKey_TransferFunction,kCMFormatDescriptionTransferFunction_sRGB),
                            (kVTCompressionPropertyKey_YCbCrMatrix,kCMFormatDescriptionYCbCrMatrix_ITU_R_709_2)] {
            VTSessionSetProperty(session,key:key,value:value)
        }
        VTCompressionSessionPrepareToEncodeFrames(session)
    }
    deinit {VTCompressionSessionInvalidate(session)}
    /// `then` comes on a thread of the encoder, with nothing if it could not.
    func press(_ picture: CVPixelBuffer, at time: Double, then: @escaping @Sendable (CMSampleBuffer?, Bool) -> Void) {
        let status = VTCompressionSessionEncodeFrame(session,imageBuffer:picture,presentationTimeStamp:CMTime(seconds:time,preferredTimescale:1_000_000),
                                                     duration:.invalid,frameProperties:nil,infoFlagsOut:nil) { status, _, sample in
            guard status == noErr, let sample else {then(nil,false);return}
            let notes = CMSampleBufferGetSampleAttachmentsArray(sample,createIfNecessary:false) as? [[CFString:Any]]
            then(sample,notes?.first?[kCMSampleAttachmentKey_NotSync] as? Bool != true)
        }
        if status != noErr {then(nil,false)}
    }
}
