import Foundation
import Metal
import AVFAudio

/// Offline proof only. Advance the same simulation twice per output frame and send
/// the resulting BGRA pixels directly to FFmpeg. No UI, wall clock or device claims.
enum Replay {
    enum Failure: Error { case route, soundBank, encoding(Int32) }

    /// A contact `tick` steps into the run, with what it touched.
    struct Hit {
        let tick: Int
        let contact: Contact
        let surface: ContactSurface
    }

    static func export(_ renderer: Renderer, _ pass: MTLRenderPassDescriptor,
                       _ texture: MTLTexture, _ folder: URL, encoder: String) throws {
        let env = ProcessInfo.processInfo.environment
        let lead = env["REPLAY_BREEZE"] == "1" ? 480 : 0
        let impact = env["REPLAY_IMPACT"] == "1"
        let graze = env["REPLAY_GRAZE"] == "1"
        let recording = try env["REPLAY_CSV"].map { try RunRecord.replay(String(contentsOfFile:$0,encoding:.utf8)) }
        guard [impact,graze,recording != nil,lead>0].filter({$0}).count<=1 else {throw Failure.route}
        let name = lead>0 ? "Breeze-and-climb" : recording != nil ? "Recorded-climb" : impact ? "First-impact" : graze ? "Close-pass" : "Full-climb"
        var run = Climb(), events = [Hit](), frames = [ViewPose]()
        var motion = [Passage]()
        // Hold the eye still to show the moving canopy. This optional
        // study includes the forest bed throughout the four-second lead.
        func pose(_ current:Climb,at tick:Int,tail:Float = 0) -> ViewPose {
            var view = ViewPose(run:current,tail:tail)
            view.time = Float(tick)/120
            return view
        }
        for i in 0..<lead {
            if i.isMultiple(of:2) {frames.append(pose(run,at:i))}
            motion.append(Passage(run,forestTime:Float(i)/120))
        }
        run.start()
        for tick in 0..<2400 {
            if tick.isMultiple(of: 2) { frames.append(pose(run,at:lead+tick)) }
            motion.append(Passage(run,forestTime:Float(lead+tick)/120))
            let value: Float
            if let recording {
                guard tick < recording.count else {throw Failure.route}
                value = recording[tick]
            } else {value = impact ? 0 : graze ? grazeSteer(tick) : traceSteer(tick)}
            for event in run.step(steer:value) {
                events.append(Hit(tick:lead+tick+1,contact:event,surface:ContactSurface(event,in:run,growth:renderer.bark.growth)))
            }
            if run.phase != .climbing { break }
        }
        motion.append(Passage(run,forestTime:Float(lead+run.ticks)/120))
        if let recording {
            guard recording.count+1 == motion.count && (run.phase == .impact || run.phase == .summit)
            else {throw Failure.route}
        } else {
            guard impact ? run.phase == .impact : run.phase == .summit && run.passed == 4 else { throw Failure.route }
            guard events.filter({$0.contact == .scrape}).count == (graze ? 1 : 0) else {throw Failure.route}
        }
        print("Replay", name, "m",run.height, "s",run.elapsed, "limbs",run.passed, "events",events.count)
        // Match the live camera and foliage while the last sound dies away.
        // An odd number of ticks puts the next video frame half a frame later.
        let extra = (motion.count-1)%2
        for i in 0..<42 {frames.append(pose(run,at:lead+run.ticks+2*i+extra,tail:Float(2*i+extra)/120))}
        let wav = folder.appendingPathComponent(name+".wav")
        guard let bank = SoundBank.load() else { throw Failure.soundBank }
        let sound = try mix(events, motion, count:frames.count * 800, bank:bank)
        print("Sound peak",sound.peak,sound.peak > 1 ? "CLIPPED" : "")
        var settings = bank.format.settings
        settings[AVLinearPCMIsNonInterleaved] = false
        try AVAudioFile(forWriting:wav,settings:settings).write(from:sound.track)
        let pipe = Pipe()
        let ff = Process()
        ff.executableURL = URL(fileURLWithPath: encoder)
        let w = texture.width, h = texture.height
        ff.arguments = ["-nostdin","-loglevel","error","-y","-f","rawvideo","-pixel_format","bgra",
                        "-video_size","\(w)x\(h)","-framerate","60","-i","pipe:0","-i",wav.path,
                        "-vf","scale=out_color_matrix=bt709,format=yuv420p","-colorspace","bt709",
                        "-color_primaries","bt709","-color_trc","bt709","-c:v","libx264","-threads","3",
                        "-crf","18","-preset","veryfast","-c:a","aac","-b:a","256k","-movflags","+faststart",
                        folder.appendingPathComponent(name+".mp4").path]
        ff.standardInput = pipe
        try ff.run()
        do {
            var bytes = Data(count: w*h*4)
            for frame in frames {
                try autoreleasepool {
                    let cmd = try renderer.encode(frame, into:pass, aspect:Float(w)/Float(h))
                    cmd.commit()
                    cmd.waitUntilCompleted()
                    if let error = cmd.error { throw error }
                    bytes.withUnsafeMutableBytes { raw in
                        texture.getBytes(raw.baseAddress!,bytesPerRow:w*4,from:MTLRegionMake2D(0,0,w,h),mipmapLevel:0)
                    }
                    try pipe.fileHandleForWriting.write(contentsOf:bytes)
                }
            }
        } catch {
            try? pipe.fileHandleForWriting.close()
            ff.waitUntilExit()
            throw error
        }
        try pipe.fileHandleForWriting.close()
        ff.waitUntilExit()
        guard ff.terminationStatus == 0 else { throw Failure.encoding(ff.terminationStatus) }
        print("Exported",frames.count,"frames at",w,h)
    }

    /// The stereo track as the live graph would play it: same bank, cues, bus levels, ducking and
    /// voice limits, at exact 120 Hz contact times. `motion[n]` describes the air after n steps.
    /// Three things differ. The seed is fixed; the device's own delay (one render quantum, and
    /// contacts of one frame sent together) is left out; and the last 50 ms fade, because the
    /// video ends just before `Session` fades the woodland at 0.72 s. In the game the longer
    /// summit sound plays on to its end.
    /// `peak` is measured before samples past full scale are clamped, as they would be live.
    static func mix(_ hits:[Hit], _ motion:[Passage], count:Int, bank:SoundBank, seed:UInt64 = 2026) throws
        -> (track:AVAudioPCMBuffer, peak:Float, cues:[(start:Int,cue:ContactCues.Cue)]) {
        guard !motion.isEmpty, count > 0,
              let track = AVAudioPCMBuffer(pcmFormat:bank.format,frameCapacity:AVAudioFrameCount(count)),
              let data = track.floatChannelData else { throw Failure.soundBank }
        track.frameLength = AVAudioFrameCount(count)
        let perTick = Int(SoundBank.sampleRate) / 120
        let block = Int((MixLevels.tick * SoundBank.sampleRate).rounded())
        var chooser = ContactCues(seed:seed), levels = MixLevels(), duckUntil = -1
        var cues = [(start:Int,cue:ContactCues.Cue)](), next = 0
        levels.contacts = 1

        for start in stride(from:0,to:count,by:block) {
            let old = levels, end = min(count,start+block)
            levels.advance(Float(MixLevels.tick),running:true,ducked:start < duckUntil,contactsOpen:true,
                           air:motion[min(start/perTick,motion.count-1)])
            while next < hits.count, hits[next].tick*perTick < end {
                let hit = hits[next], at = hit.tick*perTick
                next += 1
                guard let cue = chooser.cue(hit.contact,hit.surface,at:Double(at)/SoundBank.sampleRate,
                                            speed:levels.speed,from:bank) else { continue }
                cues.append((at,cue))
                if hit.contact == .collision { duckUntil = at + Int(MixLevels.duck * SoundBank.sampleRate) }
            }
            for ch in 0..<2 {
                for i in start..<end { data[ch][i] = 0 }
                for (loop,from,to) in [(bank.forest,old.forest*old.ambience,levels.forest*levels.ambience),
                                       (bank.lowAir,old.lowAir*old.ambience,levels.lowAir*levels.ambience),
                                       (bank.highAir,old.airLevel(ch)*old.ambience,levels.airLevel(ch)*levels.ambience)] {
                    let pcm = loop.floatChannelData![ch], length = Int(loop.frameLength)
                    let slope = (to-from)/Float(block)
                    for i in start..<end { data[ch][i] += pcm[i % length]*(from+slope*Float(i-start)) }
                }
            }
        }
        for (n,item) in cues.enumerated() {
            // A player taken again cuts off what it was playing.
            let voice = item.cue.voice, start = item.start
            let taken = cues[(n+1)...].lazy.filter { $0.cue.voice == voice }.dropFirst(voice.players-1).first?.start
            let end = min(taken ?? count,count,start+Int(item.cue.buffer.frameLength))
            guard start < end else { continue }
            for ch in 0..<2 {
                let pcm = item.cue.buffer.floatChannelData![ch]
                for i in start..<end { data[ch][i] += pcm[i-start]*item.cue.volume }
            }
        }
        var peak: Float = 0
        for ch in 0..<2 {
            for i in 0..<count {
                let value = data[ch][i]
                guard value.isFinite else { throw Failure.soundBank }
                peak = max(peak,abs(value))
                data[ch][i] = min(1,max(-1,value))*min(1,Float(count-i)/2400)
            }
        }
        guard peak > 0.01 else { throw Failure.soundBank }
        return (track,peak,cues)
    }
}
