import Foundation
import AVFAudio

/// An offline listening experiment. The app keeps its original sound bank.
/// Pass the uncompressed Full-climb.wav, the new source folder and a fresh
/// output folder. Use the clean trace so the exact contact ticks agree.
@main
struct ForestFoley {
    static func read(_ url: URL) throws -> AVAudioPCMBuffer {
        let file = try AVAudioFile(forReading:url)
        let format = file.processingFormat
        precondition(format.channelCount==2 && format.sampleRate==48000 && !format.isInterleaved)
        let samples = AVAudioPCMBuffer(pcmFormat:format,frameCapacity:AVAudioFrameCount(file.length))!
        try file.read(into:samples)
        precondition(samples.frameLength==file.length && samples.floatChannelData != nil)
        return samples
    }

    static func main() throws {
        precondition(CommandLine.arguments.count==4)
        let input = URL(fileURLWithPath:CommandLine.arguments[1])
        let raw = URL(fileURLWithPath:CommandLine.arguments[2])
        let output = URL(fileURLWithPath:CommandLine.arguments[3])
        let original = try read(input)
        let n = Int(original.frameLength)
        precondition(n==633600)
        let bough = try read(raw.appendingPathComponent("Bough.wav"))
        let claws = try read(raw.appendingPathComponent("Claws.wav"))
        let crown = try read(raw.appendingPathComponent("Crown.wav"))
        let bark = Bark()
        precondition(bark.complete)
        var bed = [SIMD2<Float>](repeating:.zero,count:n)
        var chart = "source,start_s,end_s,at_sample,rate,gain,pan\n"
        func layer(_ wave:AVAudioPCMBuffer,_ name:String,_ a:Double,_ b:Double,
                   at:Int,rate:Double=1,gain:Float,pan:Float=0,fade:Double=0.012) {
            let pcm = wave.floatChannelData!
            let first = Int(48000*a), count = Int((b-a)*48000/rate)
            precondition(first>=0 && count>0 && Int(b*48000)+2<Int(wave.frameLength))
            chart += "\(name),\(a),\(b),\(at),\(rate),\(gain),\(pan)\n"
            let side = SIMD2(1-max(0,pan),1+min(0,pan))
            for i in 0..<count where (0..<n).contains(at+i) {
                let t = Double(i)*rate, j = first+Int(t)
                let f = Float(t-Double(Int(t)))
                let x = SIMD2(pcm[0][j],pcm[1][j])
                let y = SIMD2(pcm[0][j+1],pcm[1][j+1])
                let e = min(1,Float(min(i,count-i-1))/Float(48000*fade))
                bed[at+i] += side*(x+(y-x)*f)*(gain*e*e*(3-2*e))
            }
        }
        var run = Climb(), motion = [Float](), contacts = 0, scratches = 0, nextLimb = 0
        let grain = [(0.36,1.62),(3.12,3.79),(5.34,6.58),(6.73,7.52)]
        let scratch = [(0.944,1.09),(3.70,3.85),(6.96,7.095)]
        var hits = [Replay.Hit](), air = [Passage]()
        run.start()
        while run.phase == .climbing {
            motion.append(OakBreeze.rustle(time:run.elapsed,height:run.height,angle:run.angle))
            air.append(Passage(run))
            let events = run.step(steer:traceSteer(run.ticks))
            for event in events {
                hits.append(.init(tick:run.ticks,contact:event,surface:ContactSurface(event,in:run,growth:bark.growth)))
            }
            for event in events where event == .left || event == .right {
                contacts += 1
                // Only the softer scrapes survived audition. No hard click
                // on the other steps. Suppress the layer over deep moss.
                let hold = event == .left ? run.leftHold : run.rightHold
                let moss = bark.growth(hold.angle,hold.height)
                if [1,6,10,17].contains(contacts%19) && moss<0.35 {
                    let clip = scratch[scratches%3]
                    layer(claws,"Claws",clip.0,clip.1,at:run.ticks*400,
                          rate:0.91+Double(contacts%9)*0.027,gain:0.95*(1-moss),
                          pan:event == .left ? -0.34 : 0.34,fade:0.003)
                    scratches += 1
                }
            }
            if nextLimb<Course.limbs.count {
                let limb = Course.limbs[nextLimb]
                if run.height>=limb.height {
                    let side = Climb.wrap(limb.angle-run.angle)
                    let clip = grain[nextLimb]
                    let rate = [0.84,0.96,0.78,0.91][nextLimb]
                    let lead = [0.24,0.11,0.33,0.28][nextLimb]
                    layer(bough,"Bough",clip.0,clip.1,at:run.ticks*400-Int(lead*48000/rate),
                          rate:rate,gain:0.60,pan:side>0 ? 0.52 : -0.52)
                    nextLimb += 1
                }
            }
        }
        precondition(run.phase == .summit && run.ticks==1500 && contacts==86 && nextLimb==4)
        air.append(Passage(run))
        let bank = SoundBank.load()!
        let reference = try Replay.mix(hits,air,count:n,bank:bank).track
        let originalData = original.floatChannelData!
        var error:Float = 0
        for c in 0..<2 {
            let src = reference.floatChannelData![c]
            for i in 0..<n {error = max(error,abs(src[i]-originalData[c][i]))}
        }
        print("Baseline regeneration maximum sample error",error)
        precondition(error < 0.000001)
        // Rebalance the isolated loops only in this disposable bank.
        for (sound,scale) in [(bank.forest,Float(0.38)),(bank.lowAir,0.66),(bank.highAir,0.58)] {
            for c in 0..<2 {
                let samples = sound.floatChannelData![c]
                for i in 0..<Int(sound.frameLength) {samples[i] *= scale}
            }
        }
        let baseline = try Replay.mix(hits,air,count:n,bank:bank).track
        let outputFile = output.appendingPathComponent("Breeze-mix.wav")
        let layersFile = output.appendingPathComponent("Layers.wav")
        for file in [outputFile,layersFile] {precondition(!FileManager.default.fileExists(atPath:file.path))}
        var gusts = [SIMD2<Float>](repeating:.zero,count:n)
        swap(&gusts,&bed)
        layer(crown,"Crown",0.27,2.0,at:2400,gain:1,fade:0.06)
        layer(crown,"Crown",3.17,8.19,at:2*48000,gain:1,fade:0.16)
        layer(crown,"Crown",10.13,14.87,at:365000,gain:1.55,fade:0.13)
        swap(&gusts,&bed)
        let base = baseline.floatChannelData!
        let extra = AVAudioPCMBuffer(pcmFormat:baseline.format,frameCapacity:baseline.frameCapacity)!
        extra.frameLength = baseline.frameLength
        var peak:Float = 0, maximum:Float = 0
        var inputPower:Double = 0, outputPower:Double = 0
        for i in 0..<n {
            let j = min(motion.count-1,i/400)
            let value = motion[j]+(motion[min(j+1,motion.count-1)]-motion[j])*Float(i%400)/400
            // Give the close bark a clearer voice over the birds in the
            // daylight bed. This level belongs to the audition only.
            let sum = bed[i]*7.2+gusts[i]*(3.0+6.72*value)
            for c in 0..<2 {
                extra.floatChannelData![c][i] = sum[c]
                maximum = max(maximum,abs(sum[c]))
                inputPower += Double(originalData[c][i]*originalData[c][i])
                base[c][i] += sum[c]
                peak = max(peak,abs(base[c][i]))
                outputPower += Double(base[c][i]*base[c][i])
            }
        }
        let match = min(sqrt(inputPower/outputPower),0.86/Double(peak))
        for c in 0..<2 {
            for i in 0..<n {base[c][i] *= Float(match)}
        }
        peak *= Float(match)
        let change = 10*log10(outputPower*match*match/inputPower)
        print("Level match",match)
        print("Samples",n,"contacts",contacts,"scratches",scratches,"creaks",nextLimb,
              "layers peak",maximum,"mix peak",peak,"RMS change dB",change)
        precondition(peak<0.94 && maximum>0.1 && maximum<0.4 && abs(change)<1)
        var settings = baseline.format.settings
        settings[AVLinearPCMIsNonInterleaved] = false
        try AVAudioFile(forWriting:outputFile,settings:settings).write(from:baseline)
        try AVAudioFile(forWriting:layersFile,settings:settings).write(from:extra)
        try Data(chart.utf8).write(to:output.appendingPathComponent("cues.csv"),options:.withoutOverwriting)
    }
}
