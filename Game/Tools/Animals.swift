import AVFAudio
import Foundation

/// Cuts the short hits of small paws out of three recordings of boots in snow, and puts the seven
/// songs of the robin in slots of one length. `Tools/animals.sh` filters the recordings first.
///   <out> snow <powder.wav> <crust.wav> <packed.wav> <to.wav>
///   <out> songs <to.wav> <song.wav> ...
@main
struct Animals {
    static let rate = 48_000.0

    static func read(_ path: String) -> [Float] {
        let file = try! AVAudioFile(forReading: URL(fileURLWithPath: path))
        let pcm = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length))!
        try! file.read(into: pcm)
        precondition(file.processingFormat.sampleRate == rate && file.processingFormat.channelCount == 1)
        return Array(UnsafeBufferPointer(start: pcm.floatChannelData![0], count: Int(pcm.frameLength)))
    }
    static func write(_ x: [Float], _ path: String) {
        let settings: [String: Any] = [AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: rate, AVNumberOfChannelsKey: 1,
                                       AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false]
        let file = try! AVAudioFile(forWriting: URL(fileURLWithPath: path), settings: settings)
        let pcm = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(x.count))!
        pcm.frameLength = pcm.frameCapacity
        x.withUnsafeBufferPointer { pcm.floatChannelData![0].update(from: $0.baseAddress!, count: x.count) }
        try! file.write(from: pcm)
    }
    static func rms(_ x: ArraySlice<Float>) -> Float { (x.reduce(0) { $0 + $1 * $1 } / Float(max(1, x.count))).squareRoot() }

    static let slot = 9_600, takes = 12

    /// A paw is a hundredth of a boot: of a long step only the moment in which the snow gives.
    static func pressed(_ x: [Float]) -> [[Float]] {
        let hop = 480
        let level = stride(from: 0, to: x.count - hop, by: hop).map { rms(x[$0 ..< $0 + hop]) }
        let floor = 0.35 * level.max()!
        var places = [Int](), k = 0
        while k < level.count {
            guard level[k] > floor else { k += 1; continue }
            var end = k
            while end < level.count && level[end] > floor * 0.6 { end += 1 }
            // Two or three from each step, as it begins to give and as it is pressed home.
            if end - k > 12 { places += [k + 1, k + (end - k) / 2] }
            k = end + 10
        }
        return places.map { place in
            let first = place * hop
            return (0 ..< slot).map { i in
                guard first + i < x.count else { return 0 }
                let t = Float(i) / Float(rate)
                return x[first + i] * min(t / 0.006, 1) * exp(-max(0, t - 0.018) / 0.024)
            }
        }
    }

    /// The single brittle ticks of a crust, each with the crumbs that follow it.
    static func broken(_ x: [Float], tail: Float) -> [[Float]] {
        let hop = 48
        let level = stride(from: 0, to: x.count - hop, by: hop).map { x[$0 ..< $0 + hop].reduce(Float(0)) { max($0, abs($1)) } }
        let strong = level.sorted()[level.count * 995 / 1_000]
        var places = [Int](), k = 12
        while k < level.count - 200 {
            let before = level[(k - 10) ..< (k - 1)].reduce(0, +) / 9
            if level[k] > strong * 0.7 && level[k] > 4 * before { places.append(k); k += 140 } else { k += 1 }
        }
        return places.map { place in
            let first = max(0, place * hop - 48)
            return (0 ..< slot).map { i in
                guard first + i < x.count else { return 0 }
                let t = Float(i) / Float(rate)
                return x[first + i] * min(t / 0.0008, 1) * exp(-max(0, t - 0.012) / tail)
            }
        }
    }

    /// Evenly picked over the recording, equally loud, and silent at both ends.
    static func chosen(_ all: [[Float]], _ name: String) -> [Float] {
        print(name, all.count, "found")
        precondition(all.count >= takes)
        return (0 ..< takes).flatMap { n -> [Float] in
            var x = all[n * all.count / takes]
            let top = x.reduce(Float(0)) { max($0, abs($1)) }
            for i in x.indices { x[i] *= 0.8 / top * min(1, Float(x.count - 1 - i) / 960) }
            return x
        }
    }

    static func main() {
        let a = CommandLine.arguments
        if a[1] == "snow" {
            write(chosen(pressed(read(a[2])), "powder") + chosen(broken(read(a[3]), tail: 0.022), "crust")
                  + chosen(broken(read(a[4]), tail: 0.034), "packed"), a[5])
        } else {
            let length = Int(3.3 * rate)
            write(a[3...].flatMap { path -> [Float] in
                var x = read(path)
                let top = x.reduce(Float(0)) { max($0, abs($1)) }
                x = x.map { $0 * 0.8 / top }
                for i in 0 ..< 480 { x[i] *= Float(i) / 480 }
                for i in 0 ..< 4_800 { x[x.count - 1 - i] *= Float(i) / 4_800 }
                precondition(x.count <= length)
                return x + [Float](repeating: 0, count: length - x.count)
            }, a[2])
        }
    }
}
