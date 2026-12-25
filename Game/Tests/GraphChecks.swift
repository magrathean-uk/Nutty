#if AUDIO_PROOF
import AVFAudio
import Accelerate
import Foundation

extension SoundChecks {
    static func passages() {
        let root = Limb(height:6,angle:0,halfWidth:0.51,radius:0.136)
        let spacing = root.halfWidth+Climb.Tuning.bodyHalfWidth
        func near(_ a:Float,_ h:Float,_ speed:Float = 1.5) -> Passage {
            Passage(speed:speed,height:h,angle:a,limbs:[root])
        }
        let centre = near(0,6)
        expect(centre.proximity==1 && centre.side==0,"Straight contact")
        expect(near(0,6,0) == .still && near(0,6,.nan) == .still,"No air at rest")
        expect(near(0,.nan) == .still && near(.infinity,6) == .still,"Invalid pose")
        expect(near(0,5).proximity==0 && near(.pi,6).proximity==0,"Outside the branch")
        let against = Limb(height:6,angle:2*spacing,halfWidth:root.halfWidth,radius:root.radius)
        let pair = Passage(speed:1.5,height:6,angle:spacing,limbs:[root,against])
        expect(abs(pair.side)<0.00001 && pair.proximity>0.99,"Opposing sides did not balance")
        var peak:Float = 0, when:Float = 0, last:Float = 0
        var levels = MixLevels(), sideDB:Float = 0
        for i in -80...80 {
            let height = 6+Float(i)*0.03
            let right = near(-spacing,height), left = near(spacing,height)
            expect(abs(left.side+right.side)<0.00001 && left.proximity==right.proximity,"Unbalanced edges")
            expect(abs(near(-spacing+2*Float.pi,height).side-right.side)<0.00001,"Turn seam")
            levels.advance(0.02,running:true,ducked:false,contactsOpen:true,air:right)
            expect(levels.balance>=0 && levels.balance<=0.38,"Invalid air balance")
            expect(abs(levels.balance-last)<0.05,"Abrupt stereo movement")
            last = levels.balance
            if last>peak {
                peak = last
                when = height
                sideDB = decibels(levels.airLevel(1),over:levels.airLevel(0))
            }
        }
        expect(peak>0.26 && (6...6.12).contains(when) && last<0.001,"Wash did not follow the bough")
        // Hold the player still. Moving branches should be audible on
        // the bed, without implying a passing branch on either ear.
        var breeze = MixLevels()
        var low:Float = 1, high:Float = 0
        for j in 0..<500 {
            let passage = Passage(Climb(),forestTime:Float(j)/50)
            breeze.advance(0.02,running:true,ducked:false,contactsOpen:true,air:passage)
            if j>80 {
                low = min(low,breeze.lowAir)
                high = max(high,breeze.lowAir)
            }
            expect(breeze.balance==0 && breeze.highAir==0 && breeze.lowAir<0.12,"Wind gave a false turn cue")
        }
        expect(high-low>0.013,"No audible wind envelope")
        print("Stationary canopy rustle low air",low,high)
        print("Passing air peak",sideDB,"dB at",when,"m, root 6 m. Final balance",last)
    }

    /// Compare both sides of each loop seam against direct sample
    /// indexing. The first tail, a full cycle and the following wrap
    /// must all line up, regardless of the clock at graph creation.
    static func ambientContinuity(_ bank:SoundBank) throws {
        let loops = [bank.forest,bank.lowAir,bank.highAir]
        for loop in loops {
            let frames = UInt64(loop.frameLength)
            expect(AudioGraph.remainder(of:loop,at:0)==nil,"At the exact start queue the full loop")
            expect(AudioGraph.remainder(of:loop,at:frames)==nil,"A whole turn returns to zero")
            for first in [1,frames/2,frames-1] {
                guard let part = AudioGraph.remainder(of:loop,at:first+frames*5) else {
                    throw Replay.Failure.soundBank
                }
                expect(UInt64(part.frameLength)==frames-first,"Length of the remaining loop")
                expect(part.frameLength==part.frameCapacity,"Tail beyond the allocated range")
                for channel in 0...1 {
                    let base = loop.floatChannelData![channel]+Int(first)
                    expect(part.floatChannelData![channel]==base,"Unexpected copy of the bed")
                }
            }
        }
        // Keep the source until its last subrange is no longer in use.
        weak var original:AVAudioPCMBuffer?
        var last:AVAudioPCMBuffer?
        autoreleasepool {
            let buffer = AVAudioPCMBuffer(pcmFormat:bank.format,frameCapacity:98)!
            buffer.frameLength = 98
            buffer.floatChannelData![1][97] = 0.131
            original = buffer
            last = AudioGraph.remainder(of:buffer,at:97)
        }
        expect(original != nil && last?.floatChannelData?[1][0]==0.131,"Owned loop data released early")
        last = nil
        expect(original==nil,"Loop slice retained its source after release")

        var levels = MixLevels()
        for _ in 0..<320 {
            levels.advance(0.02,running:true,ducked:false,contactsOpen:true,
                           air:Passage(speed:1.5,height:0,angle:0,limbs:[]))
        }
        let span = loops.map{Int($0.frameLength)}.max()!
        for offset in [span/3+131,span-1,span*11+38_445] {
            guard let graph = AudioGraph(bank:bank,ambientFrame:UInt64(offset)),
                  graph.engine.isInManualRenderingMode,
                  let target = AVAudioPCMBuffer(pcmFormat:bank.format,frameCapacity:512)
            else {throw Replay.Failure.soundBank}
            defer {graph.shutDown()}
            graph.setLevels(levels)
            guard graph.run() else {throw Replay.Failure.soundBank}
            var worst:Float = 0, readings = 0, maximum:Float = 0
            let gains = [levels.forest,levels.lowAir,levels.highAir]
            let data = loops.map { $0.floatChannelData! }
            let periods = loops.map { Int($0.frameLength) }
            let count = 2*span+6144
            for j in stride(from:0,to:count,by:512) {
                let n = AVAudioFrameCount(min(count-j,512))
                let state = try graph.engine.renderOffline(n,to:target)
                guard state == .success && target.frameLength==n else {throw Replay.Failure.soundBank}
                if j<5120 {continue} // allow the bus volume ramp to finish
                for ch in 0...1 {
                    let samples = target.floatChannelData![ch]
                    for i in 0..<Int(n) {
                        var want:Float = 0
                        for layer in 0..<3 {
                            let index = (offset+j+i) % periods[layer]
                            want += data[layer][ch][index]*gains[layer]
                        }
                        worst = max(worst,abs(samples[i]-want*levels.ambience))
                        maximum = max(maximum,abs(samples[i]))
                        readings += 1
                    }
                }
            }
            print("Ambient clock",offset,"samples checked",readings,"max difference",worst,"peak",maximum)
            expect(maximum>0.01 && maximum<1 && worst<0.00001,"Jump or lost sample at offset \(offset)")
        }
    }

    static func airBalance(_ bank:SoundBank) throws {
        let root = Limb(height:6,angle:0,halfWidth:0.51,radius:0.136)
        for side:Float in [-1,0,1] {
            var levels = MixLevels()
            let route = Passage(speed:1.5,height:6,angle:-side*0.66,limbs:[root])
            for _ in 0..<320 {
                levels.advance(0.02,running:true,ducked:false,contactsOpen:true,air:route)
            }
            guard let graph = AudioGraph(bank:bank), graph.engine.isInManualRenderingMode,
                  let target = AVAudioPCMBuffer(pcmFormat:bank.format,frameCapacity:512)
            else {throw Replay.Failure.soundBank}
            defer {graph.shutDown()}
            graph.setLevels(levels)
            guard graph.run() else {throw Replay.Failure.soundBank}
            var energy = 0.0, residual = 0.0
            for part in 0..<50 {
                let status = try graph.engine.renderOffline(512,to:target)
                guard status == .success && target.frameLength==512 else {throw Replay.Failure.soundBank}
                if part<10 {continue}
                for ch in 0...1 {
                    let samples = target.floatChannelData![ch]
                    let woods = bank.forest.floatChannelData![ch]
                    let wind = bank.lowAir.floatChannelData![ch]
                    let hiss = bank.highAir.floatChannelData![ch]
                    for i in 0..<512 {
                        let j = part*512+i
                        let projected = woods[j]*levels.forest + wind[j]*levels.lowAir + hiss[j]*levels.airLevel(ch)
                        let reference = Double(projected*levels.ambience)
                        let delta = Double(samples[i])-reference
                        energy += reference*reference
                        residual += delta*delta
                    }
                }
            }
            let error = 10*log10(max(1e-20,residual)/max(1e-20,energy))
            print("Engine air side",side,"balance",levels.balance,"relative error dB",error)
            expect(energy>0 && error < -60,"The rendered stereo wind differs from the replay")
        }
    }

    /// The graph renders every loop at the level the mix gives it, in step with the others,
    /// whether the weather was there from the start or arrived while the wood was playing.
    static func weathers(_ name: String, _ bank: SoundBank, _ weather: WeatherLoops) throws {
        for (around, late) in [(Surroundings(rain: 1, wet: 1), false), (Surroundings(wet: 1, night: 1), false),
                               (Surroundings(), false), (Surroundings(rain: 0.5, night: 1), true)] {
            var levels = settled(Surroundings(rain: 0.5, wet: 0.5, night: 0.5))
            let air = Passage(speed: 1.5, height: 0, angle: 0, limbs: [])
            for _ in 0 ..< 600 {
                levels.advance(0.02, running: true, ducked: false, contactsOpen: true, air: air, surroundings: around)
            }
            let offset = 1_000_003
            guard let graph = AudioGraph(bank: bank, weather: late ? nil : weather, ambientFrame: UInt64(offset)),
                  graph.engine.isInManualRenderingMode,
                  let target = AVAudioPCMBuffer(pcmFormat: bank.format, frameCapacity: 512)
            else { throw Replay.Failure.soundBank }
            defer { graph.shutDown() }
            graph.setLevels(levels)
            guard graph.run() else { throw Replay.Failure.soundBank }
            var worst: Float = 0, top: Float = 0
            for part in 0 ..< 200 {
                if late && part == 40 {
                    expect(graph.add(weather) && graph.add(weather), "\(name): a running graph refused the weather")
                    Thread.sleep(forTimeInterval: 0.05)
                }
                let status = try graph.engine.renderOffline(512, to: target)
                guard status == .success && target.frameLength == 512 else { throw Replay.Failure.soundBank }
                // The bus volume ramps up first, and late weather joins shortly after it is added.
                if part < (late ? 60 : 10) { continue }
                for ch in 0 ... 1 {
                    let got = target.floatChannelData![ch], beds = levels.beds(bank, weather, channel: ch)
                    for i in 0 ..< 512 {
                        var want: Float = 0
                        for (loop, level) in beds {
                            want += loop.floatChannelData![ch][(offset + part * 512 + i) % Int(loop.frameLength)] * level
                        }
                        worst = max(worst, abs(got[i] - want * levels.ambience))
                        top = max(top, abs(got[i]))
                    }
                }
            }
            expect(top > 0.01 && worst < 0.00001, "\(name): the graph is out by \(worst) in \(around), late \(late)")
        }
    }

    /// A new run silences whatever cue was still sounding, and can sound it again at once.
    static func retries(_ name: String, _ bank: SoundBank) throws {
        guard let graph = AudioGraph(bank:bank), graph.engine.isInManualRenderingMode,
              let target = AVAudioPCMBuffer(pcmFormat:bank.format,frameCapacity:1024)
        else {throw Replay.Failure.soundBank}
        defer {graph.shutDown()}
        var levels = MixLevels()
        levels.contacts = 1
        graph.setLevels(levels)
        guard graph.run() else {throw Replay.Failure.soundBank}
        func render(_ blocks:Int) throws -> (left:Float,right:Float) {
            // The players take a schedule asynchronously.
            Thread.sleep(forTimeInterval:0.02)
            var top:(left:Float,right:Float) = (0,0)
            for _ in 0..<blocks {
                let status = try graph.engine.renderOffline(1024,to:target)
                guard status == .success, let data = target.floatChannelData else {throw Replay.Failure.soundBank}
                for i in 0..<Int(target.frameLength) {
                    top = (max(top.left,abs(data[0][i])), max(top.right,abs(data[1][i])))
                }
            }
            return top
        }
        var chooser = RunCues(seed:4)
        for cue in RunCue.all {
            let made = chooser.cue(cue,side:0,from:bank)
            graph.play(made)
            let before = try render(5)
            expect(before.left>0.01,"\(name): \(cue) does not reach the output")
            graph.hush()
            _ = try render(1)
            let after = try render(Int(made.buffer.frameLength)/1024+2)
            expect(max(after.left,after.right)<0.0001,"\(name): \(cue) outlives a retry")
            graph.play(made)
            let again = try render(5)
            expect(again.left>0.9*before.left,"\(name): \(cue) is lost after a retry")
            graph.hush()
            _ = try render(2)
        }
        // A break cuts the scrape short, so the two sound no different from the break alone.
        var picker = ContactCues(seed:6), breaks = RunCues(seed:6)
        let scrape = picker.cue(.scrape,ContactSurface(),at:0,speed:1,from:bank)!
        let crack = breaks.cue(.breakLimb,side:0,from:bank)
        graph.play(crack)
        _ = try render(8)
        let alone = try render(8)
        graph.hush()
        _ = try render(2)
        graph.play(scrape)
        _ = try render(1)
        graph.play(crack)
        _ = try render(8)
        let together = try render(8)
        expect(abs(together.left-alone.left)<0.002,"\(name): a scrape outlasts the limb, \(together.left) \(alone.left)")
        graph.hush()
        _ = try render(2)
        graph.play(chooser.cue(.breakLimb,side:1,from:bank))
        let turned = try render(20)
        expect(turned.right>1.5*turned.left,"\(name): a cue on the right is not heard there")
    }

    /// Finds `width` samples of a sound in what was heard, up to 1,024 samples late.
    static func place(_ sound:UnsafePointer<Float>,volume:Float,energy:Float,width:Int,
                      in heard:UnsafePointer<Float>) -> (gain:Float,lag:Int) {
        var gain:Float = 0, lag = 0
        for delay in 0...1024 {
            var dot:Float=0
            vDSP_dotpr(heard+delay,1,sound,1,&dot,vDSP_Length(width))
            let scale = dot/max(1e-12,energy*volume)
            // An exact match is the place, even if a smooth thud matched itself more strongly before it.
            if abs(scale-1)<0.0001 {return (scale,delay)}
            if scale>gain { gain=scale;lag=delay }
        }
        return (gain,lag)
    }

    /// Keep the actual node layout, volumes, queues of reusable players and
    /// loops. Only the last output is replaced by AVAudioEngine's software
    /// renderer. Advance the game mix at 50 Hz and schedule at 120 Hz.
    static func graph(route:String,bank:SoundBank,motion:[Passage],hits:[Replay.Hit],
                      mix:(track:AVAudioPCMBuffer,peak:Float,cues:[(start:Int,cue:ContactCues.Cue)])) throws {
        let pacing = ProcessInfo.processInfo.environment["AUDIO_PROOF_PACED"]
        // Only this check follows the wall clock. A shared Mac can fall behind it,
        // so it alone is left out there. The stereo, loop and wind checks still run.
        if pacing == "skip" {print("Graph clock",route,"skipped");return}
        let count = Int(mix.track.frameLength)
        // AVAudioPlayerNode enqueues asynchronously. In accelerated offline
        // time a single pre-emption can become a missing attack. Keep that
        // stress run available explicitly, with the same strict limits.
        let paced = pacing != "0"
        print("Graph clock",route,paced ? "wall paced" : "accelerated offline")
        let quantum = 240 // five milliseconds of stereo
        let block = Int((MixLevels.tick * SoundBank.sampleRate).rounded())
        typealias Stereo = [[Float]]
        func render(contacts:Bool) throws -> Stereo {
            guard let graph = AudioGraph(bank:bank), graph.engine.isInManualRenderingMode,
                  let target = AVAudioPCMBuffer(pcmFormat:bank.format,frameCapacity:1024)
            else {throw Replay.Failure.soundBank}
            defer {graph.shutDown()}
            var levels = MixLevels()
            levels.contacts = 1
            graph.setLevels(levels)
            guard graph.run() else {throw Replay.Failure.soundBank}
            var result = Stereo(repeating:[Float](repeating:0,count:count),count:2)
            let step = Int(SoundBank.sampleRate/120)
            let clock = ProcessInfo.processInfo.systemUptime
            var worstLag = 0.0
            var start = 0, next = 0, duckUntil = -1
            while start<count {
                if paced && contacts {
                    let due = clock+Double(start)/SoundBank.sampleRate
                    let remaining = due-ProcessInfo.processInfo.systemUptime
                    if remaining>0 {Thread.sleep(forTimeInterval:remaining)}
                    worstLag = max(worstLag,ProcessInfo.processInfo.systemUptime-due)
                }
                if start.isMultiple(of:block) {
                    levels.advance(Float(MixLevels.tick),running:true,ducked:start<duckUntil,
                                   contactsOpen:true,air:motion[min(motion.count-1,start/step)])
                    graph.setLevels(levels)
                }
                while next<mix.cues.count && mix.cues[next].start==start {
                    let cue = mix.cues[next].cue
                    if contacts {graph.play(cue)}
                    if hits.contains(where:{$0.contact == .collision && $0.tick*step == start}) {
                        duckUntil = start+Int(MixLevels.duck*SoundBank.sampleRate)
                    }
                    next += 1
                }
                let event = next<mix.cues.count ? mix.cues[next].start : count
                let stop = min(event,(start/block+1)*block,count,start+quantum)
                let frames = AVAudioFrameCount(stop-start)
                let status = try graph.engine.renderOffline(frames,to:target)
                guard status == .success && target.frameLength == frames,
                      let pcm = target.floatChannelData else {throw Replay.Failure.soundBank}
                for ch in 0...1 {
                    for i in start..<stop {result[ch][i] = pcm[ch][i-start]}
                }
                start = stop
            }
            if contacts && paced {print("Paced",route,"lateness ms",worstLag*1000)}
            expect(next==mix.cues.count,"\(route) did not schedule every sound")
            return result
        }
        let live = try render(contacts:true), bed = try render(contacts:false)
        let ref = samples(mix.track)
        var residual = 0.0, energy = 0.0, scale:Float = 0, detected = 0, worst = Float.infinity
        for ch in 0...1 {
            scale = max(scale,peak(live[ch]))
            for i in 0..<(count-2400) {
                let diff = Double(live[ch][i])-Double(ref[ch][i])
                residual += diff*diff
                energy += Double(ref[ch][i])*Double(ref[ch][i])
            }
        }
        var predicted = bed
        var delays = [Int](), amplitudes = [Float]()
        var missed = 0
        for entry in mix.cues {
            // Compare with the attack of the known original, allowing
            // for a short delay between scheduling and first output.
            let length = min(8192,count-entry.start-1024,Int(entry.cue.buffer.frameLength))
            var energy:Float = 0, mark = 0, channel = 0
            let source = entry.cue.buffer.floatChannelData!
            let width = 384
            for ch in 0...1 {
                for base in stride(from:0,through:length-width,by:width) {
                    let a = source[ch]+base
                    var norm:Float = 0
                    vDSP_dotpr(a,1,a,1,&norm,vDSP_Length(width))
                    if norm>energy { energy=norm;mark=base;channel=ch }
                }
            }
            let observed = (0..<(width+1024)).map { k -> Float in
                let j = entry.start+mark+k
                // Without the sounds already placed, or a scrape under a soft step counts towards it.
                return live[channel][j]-predicted[channel][j]
            }
            let (gain,lag) = observed.withUnsafeBufferPointer {
                place(source[channel]+mark,volume:entry.cue.volume,energy:energy,width:width,in:$0.baseAddress!)
            }
            if gain<0.66 || gain>1.34 {
                if missed<5 {print("Miss",entry.start,entry.cue.voice,gain,lag)}
                missed+=1
            }
            let onset = entry.start+lag
            let duration = min(count-onset,Int(entry.cue.buffer.frameLength))
            for ch in 0...1 {
                for k in 0..<duration {predicted[ch][onset+k] += source[ch][k]*entry.cue.volume}
            }
            amplitudes.append(gain)
            delays.append(lag)
            let n = min(Int(entry.cue.buffer.frameLength),count-entry.start,2048)
            var power:Float = 0
            for ch in 0...1 {
                for i in entry.start..<(entry.start+n) {
                    let diff = live[ch][i]-bed[ch][i]
                    power += diff*diff
                }
            }
            let signal = (power/Float(2*n)).squareRoot()
            if signal>0.00001 {detected+=1}
            worst = min(worst,signal)
        }
        delays.sort()
        amplitudes.sort()
        print("Measured",route,"delay samples",delays.first!,delays[delays.count/2],delays.last!,
              "gain",amplitudes.first!,amplitudes[amplitudes.count/2],amplitudes.last!,"outliers",missed)
        var aligned = 0.0, signal = 0.0
        for ch in 0...1 {
            for i in 0..<count {
                let diff = Double(live[ch][i]-predicted[ch][i])
                let attack = Double(predicted[ch][i]-bed[ch][i])
                aligned += diff*diff
                signal += attack*attack
            }
        }
        let compare = 10*log10(max(1e-18,aligned)/max(signal,1e-12))
        print("Aligned",route,"error dB",compare)
        let error = 10*log10(residual/max(energy,1e-12))
        print("Engine",route,"samples",count,"peak",scale,"relative error dB",error,
              "active contact windows",detected,"of",mix.cues.count,"quietest RMS",worst)
        expect(scale<1 && scale>0.1,"\(route) real engine level")
        expect(compare.isFinite && compare < -24,"\(route) engine contact mismatch after aligning attacks")
        // In a free-running offline render, simulated audio time can
        // run ahead of asynchronous node scheduling. Report that delay
        // separately. Check two quanta when advancing the wall clock.
        expect(missed==0 && delays.last! <= (paced ? 2*quantum : block),"\(route) delay or level mismatch")
        expect(detected==mix.cues.count,"\(route) missing attacks in the engine")
    }
}
#endif
