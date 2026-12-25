import AVFAudio
import Accelerate
import Foundation

/// Writes what the player hears in ten situations, offline and without a picture, and prints
/// where the sound lies. `Tools/sound-film.sh` builds it and draws the spectrograms.
///   <out> <Assets> <output folder> [name of one situation]
@main
struct SoundFilm {
    /// Everything the mixer wants to know about a stretch of a run, one entry a tick.
    struct Take {
        var hits = [Replay.Hit](), motion = [Passage](), air = [Float?](), quick = [Bool]()
        var around = [Surroundings](), cues = [(tick:Int,cue:RunCue,side:Float)]()

        /// A stretch of it, with everything counted from its own beginning.
        func part(from start: Int, seconds: Int, before: Int) -> Take {
            let low = max(0,start-before*120), high = min(motion.count,low+(seconds+before)*120)
            var cut = Take()
            cut.motion = Array(motion[low..<high])
            cut.air = Array(air[low..<high])
            cut.quick = Array(quick[low..<high])
            cut.around = Array(around[low..<high])
            cut.hits = hits.filter {(low..<high).contains($0.tick)}.map {
                .init(tick:$0.tick-low,contact:$0.contact,surface:$0.surface)}
            cut.cues = cues.filter {(low..<high).contains($0.tick)}.map {($0.tick-low,$0.cue,$0.side)}
            return cut
        }
    }

    static func surface(_ contact: Contact, _ run: Climb, _ bark: Bark) -> ContactSurface {
        #if SOUND_BEFORE
        ContactSurface(contact,in:run,growth:bark.growth)
        #else
        ContactSurface(contact,in:run,growth:bark.growth,relief:bark.radius)
        #endif
    }

    /// The even walk on the practice oak.
    static func walk(_ bark: Bark) -> Take {
        var run = Climb(), take = Take()
        run.start()
        while run.phase == .climbing && run.ticks < 13*120 {
            take.motion.append(Passage(run,forestTime:Float(take.motion.count)/120))
            take.air.append(nil)
            take.quick.append(false)
            take.around.append(Surroundings())
            for contact in run.step(steer:traceSteer(run.ticks)) {
                take.hits.append(.init(tick:take.motion.count,contact:contact,surface:surface(contact,run,bark)))
            }
        }
        return take
    }

    static func endless(_ bark: Bark, seed: UInt32, seconds: Int) -> Take {
        var run = Ascent(.endless,seed:seed), last = run, take = Take()
        var trees = [Int:Bark]()
        func tree(_ number: Int) -> Bark {
            if let ready = trees[number] {return ready}
            let fresh = Bark(bark,course:Forest(seed:seed).tree(number))
            trees[number] = fresh
            return fresh
        }
        run.start()
        while run.ticks < seconds*120 && run.phase == .climbing {
            take.motion.append(run.crossing == nil ? Passage(run.climb,forestTime:Float(take.motion.count)/120) : .still)
            take.air.append(run.crossing?.progress)
            take.quick.append(run.boostLeft > 0)
            take.around.append(Surroundings(ViewPose(from:last,to:run,blend:1)))
            last = run
            let news = run.step(steer:AuditDriver.steer(run))
            for event in news {
                if case .contact(let contact) = event {
                    take.hits.append(.init(tick:take.motion.count,contact:contact,surface:surface(contact,run.climb,tree(run.tree))))
                }
            }
            for item in run.cues(news) {take.cues.append((take.motion.count,item.cue,item.side))}
        }
        return take
    }

    /// Energy in bands, in dB of the whole, from overlapping windows.
    static let edges: [Float] = [40,150,300,900,2_000,5_000,9_000,18_000]
    static func bands(_ x: [Float]) -> [Float] {
        let n = 2_048, setup = vDSP.FFT(log2n:11,radix:.radix2,ofType:DSPSplitComplex.self)!
        let window = vDSP.window(ofType:Float.self,usingSequence:.hanningDenormalized,count:n,isHalfWindow:false)
        var power = [Float](repeating:0,count:n/2)
        for start in stride(from:0,to:max(1,x.count-n),by:n/2) where start+n <= x.count {
            let part = vDSP.multiply(x[start..<start+n],window)
            var re = [Float](repeating:0,count:n/2), im = re
            re.withUnsafeMutableBufferPointer { r in im.withUnsafeMutableBufferPointer { i in
                var split = DSPSplitComplex(realp:r.baseAddress!,imagp:i.baseAddress!)
                part.withUnsafeBytes {vDSP.convert(interleavedComplexVector:Array($0.bindMemory(to:DSPComplex.self)),toSplitComplexVector:&split)}
                setup.forward(input:split,output:&split)
                r[0] = 0;i[0] = 0
                for k in 0..<n/2 {power[k] += r[k]*r[k]+i[k]*i[k]}
            }}
        }
        let scale = Float(x.count)/Float(n/2)*Float(n)*Float(n)*0.75
        return zip(edges,edges.dropFirst()).map { low, high in
            let sum = power.enumerated().reduce(Float(0)) { total, bin in
                let hertz = Float(bin.offset)*48_000/Float(n)
                return hertz >= low && hertz < high ? total+bin.element : total
            }
            return 10*log10(max(1e-12,sum/scale))
        }
    }
    static func show(_ name: String, _ x: [Float]) {
        let values = bands(x).map {String(format:"%6.1f",$0)}.joined(separator:" ")
        let top = x.reduce(Float(0)) {max($0,abs($1))}
        print(name.padding(toLength:26,withPad:" ",startingAt:0),values,String(format:"  peak %.2f",top))
    }

    static func main() throws {
        guard let assets = Bundle(path:CommandLine.arguments[1]) else {fatalError("no assets")}
        let folder = URL(fileURLWithPath:CommandLine.arguments[2])
        let only = CommandLine.arguments.count > 3 ? CommandLine.arguments[3] : nil
        let clock = ContinuousClock()
        var loaded: SoundBank?
        print("Bank in",clock.measure {loaded = SoundBank.load(assets)})
        let bank = loaded!, bark = Bark(assets)
        let seed = UInt32(ProcessInfo.processInfo.environment["SOUND_SEED"] ?? "") ?? 7
        let run = endless(bark,seed:seed,seconds:150), slow = walk(bark)
        let leaps = run.cues.filter {$0.cue == .leap}.map(\.tick), lands = run.cues.filter {$0.cue == .land}.map(\.tick)
        func has(_ start: Int, _ test: (Int) -> Bool) -> Bool {(start..<start+1_200).contains(where:test)}
        // The longest dry stretch at speed without a leap, a hit or a graze.
        func calm(_ start: Int) -> Bool {
            !run.air[start..<start+1_200].contains {$0 != nil}
                && !run.hits.contains {(start..<start+1_200).contains($0.tick) && ($0.contact == .collision || $0.contact == .scrape)}
        }
        let starts = stride(from:15*120,to:max(15*120+1,run.motion.count-1_200),by:60).map {$0}
        let fast = starts.first(where:calm) ?? leaps[0]+300
        let turn = starts.filter(calm).max {a,b in swing(run,a) < swing(run,b)} ?? fast
        func first(_ contact: Contact) -> Int? {run.hits.first {$0.contact == contact && $0.tick > 600}?.tick}
        func weather(_ rain: @escaping (Float) -> Float, night: Float = 0) -> (Take) -> Take {{ take in
            var take = take, wet: Float = 0
            for i in take.around.indices {
                let r = rain(Float(i)/120-3)
                wet = r > 0 ? min(1,wet+1/240) : max(0,wet-1/2_400)
                take.around[i] = Surroundings(rain:r,wet:wet,night:night)
            }
            return take
        }}
        let clear = weather {_ in 0}
        var gusty = 0, most: Float = -1
        for second in 0..<200 {
            let value = (0..<10).map {OakBreeze.rustle(time:Float(second)+Float($0)/2,height:6,angle:0)}.max()!
                - OakBreeze.rustle(time:Float(second),height:6,angle:0)
            if value > most {(gusty,most) = (second,value)}
        }
        var breeze = Take(), waiting = Take()
        for i in 0..<13*120 {
            breeze.motion.append(Passage(Climb(),forestTime:Float(gusty)+Float(i)/120-3))
            waiting.motion.append(Passage(Climb(),forestTime:Float(i)/120))
        }
        for k in [0,1] {
            var t = k == 0 ? breeze : waiting
            t.air = Array(repeating:nil,count:t.motion.count)
            t.quick = Array(repeating:false,count:t.motion.count)
            t.around = Array(repeating:Surroundings(),count:t.motion.count)
            if k == 0 {breeze = t} else {waiting = t}
        }
        let situations: [(name:String,take:Take)] = [
            ("walk",slow.part(from:0,seconds:12,before:0)),
            ("speed",clear(run.part(from:fast,seconds:10,before:3))),
            ("turn",clear(run.part(from:turn,seconds:10,before:3))),
            ("graze",clear(run.part(from:(first(.scrape) ?? fast)-480,seconds:10,before:3))),
            ("hit",clear(run.part(from:(first(.collision) ?? fast)-360,seconds:10,before:3))),
            ("leap",clear(run.part(from:(leaps.first ?? fast)-420,seconds:10,before:3))),
            ("rain",weather({$0 < 1 ? 0 : $0 < 6 ? min(1,($0-1)/4) : max(0,1-($0-6)/1.5)})(run.part(from:fast,seconds:10,before:3))),
            ("night",weather({_ in 0},night:1)(run.part(from:fast,seconds:10,before:3))),
            ("gust",breeze),("start",waiting)]
        print("fast from",fast/120,"s, leaps",leaps.map {$0/120},"landings",lands.map {$0/120},"gust at",gusty)
        print("dB per band".padding(toLength:26,withPad:" ",startingAt:0),edges.dropLast().map {String(format:"%6.0f",$0)}.joined(separator:" "))
        for (name,take) in situations where only == nil || only == name {
            let count = take.motion.count*400, skip = name == "walk" ? 0 : 3*48_000
            func mixed(_ hits: [Replay.Hit], _ cues: [(tick:Int,cue:RunCue,side:Float)]) throws -> (track:AVAudioPCMBuffer,peak:Float,cues:[(start:Int,cue:ContactCues.Cue)]) {
                try Replay.mix(hits,take.motion,count:count,bank:bank,air:take.air,quick:take.quick,around:take.around,runCues:cues)
            }
            let whole = try mixed(take.hits,take.cues), bed = try mixed([],[])
            #if SOUND_BEFORE
            // Nothing sounded before the climb began.
            if name == "start" {for ch in 0..<2 {for i in 0..<count {whole.track.floatChannelData![ch][i] = 0}}}
            #endif
            let out = AVAudioPCMBuffer(pcmFormat:bank.format,frameCapacity:AVAudioFrameCount(count-skip))!
            out.frameLength = out.frameCapacity
            for ch in 0..<2 {out.floatChannelData![ch].update(from:whole.track.floatChannelData![ch]+skip,count:count-skip)}
            var settings = bank.format.settings
            settings[AVLinearPCMIsNonInterleaved] = false
            try AVAudioFile(forWriting:folder.appendingPathComponent(name+".wav"),settings:settings).write(from:out)
            func mono(_ b: AVAudioPCMBuffer) -> [Float] {
                (skip..<count).map {(b.floatChannelData![0][$0]+b.floatChannelData![1][$0])/2}}
            let a = mono(whole.track), b = mono(bed.track)
            show(name,a)
            show("  background",b)
            show("  close",zip(a,b).map {$0-$1})
            if name == "speed" {steps(whole.cues.filter {$0.cue.voice == .grips})}
        }
    }

    static func swing(_ run: Take, _ start: Int) -> Float {
        zip(run.motion[start..<start+1_200],run.motion[(start+1)..<start+1_201]).reduce(0) {$0+abs($1.0.side-$1.1.side)}
    }

    /// How the steps differ from one another: level, place, tone and shape.
    static func steps(_ cues: [(start:Int,cue:ContactCues.Cue)]) {
        var levels = [Float](), leans = [Float](), tones = [Float](), lengths = [Float](), waves = [[Float]]()
        for item in cues.prefix(120) {
            let n = Int(item.cue.buffer.frameLength), data = item.cue.buffer.floatChannelData!
            let l = (0..<n).map {data[0][$0]*item.cue.volume}, r = (0..<n).map {data[1][$0]*item.cue.volume}
            let el = l.reduce(0) {$0+$1*$1}, er = r.reduce(0) {$0+$1*$1}
            let x = zip(l,r).map {($0+$1)/2}
            levels.append(10*log10(max(1e-12,el+er)))
            leans.append(10*log10(max(1e-12,er)/max(1e-12,el)))
            tones.append(zip(x.dropFirst(),x).reduce(0) {$0+($1.0-$1.1)*($1.0-$1.1)}.squareRoot()/max(1e-9,x.reduce(0) {$0+$1*$1}.squareRoot())*48_000/(2 * .pi))
            // Until nine tenths of the energy has gone.
            let total = x.reduce(0) {$0+$1*$1}
            var sum: Float = 0
            lengths.append(Float(x.firstIndex {sum += $0*$0;return sum > 0.9*total} ?? 0)/48)
            waves.append(Array((x+[Float](repeating:0,count:2_400)).prefix(2_400)))
        }
        func spread(_ name: String, _ x: [Float]) {
            let s = x.sorted()
            print("  ",name,String(format:"%.1f  %.1f  %.1f",s[s.count/20],s[s.count/2],s[s.count*19/20]),"(5th, middle, 95th)")
        }
        spread("step level dB",levels);spread("step lean dB",leans)
        spread("step centre Hz",tones);spread("step 90% energy ms",lengths)
        var same = 0, pairs = 0
        for i in waves.indices {for j in max(0,i-24)..<i {
            let a = waves[i], b = waves[j]
            let ea = vDSP.sumOfSquares(a), eb = vDSP.sumOfSquares(b)
            var best: Float = 0
            for lag in stride(from:-48,through:48,by:2) {
                best = max(best,abs(vDSP.dot(a[max(0,lag)..<2_400+min(0,lag)],b[max(0,-lag)..<2_400+min(0,-lag)])))
            }
            pairs += 1
            if best/max(1e-12,(ea*eb).squareRoot()) > 0.9 {same += 1}
        }}
        print("   steps",waves.count,"repeats within the last 24:",same,"of",pairs,"pairs")
    }
}
