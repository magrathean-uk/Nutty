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
        if let seed = env["REPLAY_ENDLESS"].flatMap({UInt32($0)}) {
            return try exportRun(renderer,pass,texture,folder,encoder:encoder,seed:seed,
                                 trees:Int(env["REPLAY_TREES"] ?? "") ?? 3)
        }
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
        guard let bank = SoundBank.load() else { throw Failure.soundBank }
        let sound = try mix(events, motion, count:frames.count * 800, bank:bank)
        try film(renderer,pass,texture,folder,name:name,encoder:encoder,frames:frames,sound:sound,bank:bank)
    }

    /// An endless run with the pilot at the controls: tree after tree, with every sound of it.
    private static func exportRun(_ renderer: Renderer, _ pass: MTLRenderPassDescriptor, _ texture: MTLTexture,
                                  _ folder: URL, encoder: String, seed: UInt32, trees: Int) throws {
        // REPLAY_YEAR="metres,share" places the run in the year: it begins there, and the year goes by at that share of
        // its pace. It is seen from behind for a minute. Tools/year-film.sh lays its own sound under it.
        let year = ProcessInfo.processInfo.environment["REPLAY_YEAR"].map {$0.split(separator:",").compactMap {Float($0)}}
        // REPLAY_SPAN="second,seconds" keeps only that part of it, with the pilot that keeps clear of everything.
        let span = ProcessInfo.processInfo.environment["REPLAY_SPAN"].map {$0.split(separator:",").compactMap {Int($0)}} ?? []
        let kept = span.count == 2 ? span[0]*120..<(span[0]+span[1])*120 : 0..<Int.max
        func placed(_ pose: ViewPose) -> ViewPose {
            guard let year, year.count == 2 else {return pose}
            var pose = pose
            pose.climbed = (year[0]+pose.climbed*3*year[1])/3
            pose.light = Daylight(hour:Daylight.hour(metres:pose.climbed)).under(rain:pose.shaded)
            return pose
        }
        var run = Ascent(.endless,seed:seed,weather:year != nil), last = run, motion = [Passage](), hits = [Hit]()
        var air = [Float?](), quick = [Bool](), around = [Surroundings](), frames = [ViewPose](), runCues = [(tick:Int,cue:RunCue,side:Float)]()
        var models = [Int:OakModel](), tail = 0
        // Every second tree from behind, or the whole run through the squirrel's eyes.
        let both = ProcessInfo.processInfo.environment["REPLAY_BOTH"] == "1"
        var chase: Float = 0
        func model(_ number: Int) throws -> OakModel {
            if let ready = models[number] {return ready}
            let fresh = try OakModel(renderer.device,bark:Bark(renderer.bark,course:Forest(seed:seed).tree(number)))
            models[number] = fresh
            return fresh
        }
        // Three seconds of the start screen and the way into the climb come first.
        let waiting = 3*120, gliding = Int(MenuView.glide*120)
        for i in 0..<(ProcessInfo.processInfo.environment["REPLAY_START"] == "1" ? waiting+gliding : 0) {
            var pose = ViewPose(from:run,to:run,blend:1)
            let along = Float(i-waiting)/Float(gliding)
            pose.time = Float(i)/120
            (pose.menu,pose.perch) = MenuView.moving(along)
            chase = along < 0.62 ? 1 : ChaseView.changing(chase,towards:0,seconds:1/120)
            pose.chase = chase
            if i.isMultiple(of:2) {frames.append(pose)}
            motion.append(.still)
            air.append(nil)
            quick.append(false)
            around.append(Surroundings(pose))
        }
        run.start()
        while run.ticks < (span.count == 2 ? kept.upperBound : 120*(year == nil ? 240 : 60)) && tail < 170 {
            if kept.contains(run.ticks) && (motion.count.isMultiple(of:2) || run.phase != .climbing) {
                frames.append(placed(ViewPose(from:last,to:run,blend:1,tail:Float(tail)/120)))
                frames[frames.count-1].time = Float(motion.count)/120
                let behind = both && !run.tree.isMultiple(of:2) && run.climb.height > 3
                    || both && run.tree.isMultiple(of:2) && run.tree > 0 && run.climb.height < 3
                chase = ChaseView.changing(chase,towards:behind ? 1 : 0,seconds:1/60)
                frames[frames.count-1].chase = year == nil ? chase : 1
            }
            if run.phase != .climbing {
                tail += 2
                for _ in 0..<2 {motion.append(.still);air.append(nil);quick.append(false);around.append(around.last ?? Surroundings())}
                continue
            }
            motion.append(run.crossing == nil ? Passage(run.climb,forestTime:Float(motion.count)/120) : .still)
            air.append(run.crossing?.progress)
            quick.append(run.boostLeft > 0)
            around.append(Surroundings(placed(ViewPose(from:last,to:run,blend:1))))
            if run.next == nil {run.expect(Forest(seed:seed).tree(run.tree+1),number:run.tree+1)}
            last = run
            let news = run.step(steer:run.tree >= trees ? 0 : AuditDriver.steer(run,lapses:span.count != 2))
            let bark = try model(run.tree).bark
            for event in news {
                if case .contact(let contact) = event {
                    hits.append(Hit(tick:motion.count,contact:contact,surface:ContactSurface(contact,in:run,growth:bark.growth)))
                }
            }
            for item in run.cues(news) {runCues.append((motion.count,item.cue,item.side))}
        }
        print("Endless run, seed",seed,"metres",run.metres,"trees",run.tree+1,"acorns",run.acorns,"s",Float(run.ticks)/120)
        guard let bank = SoundBank.load() else {throw Failure.soundBank}
        let sound = try mix(hits,motion,count:frames.count*800,bank:bank,air:air,quick:quick,around:around,runCues:runCues)
        try film(renderer,pass,texture,folder,name:"Endless-\(seed)",encoder:encoder,frames:frames,sound:sound,bank:bank) { pose in
            let number = models.first {$0.value.course == pose.course}?.key ?? 0
            renderer.keep([pose.course]+(pose.next.map {[$0.course]} ?? []),adding:try model(number))
            if pose.next != nil {renderer.keep([pose.course,pose.next!.course],adding:try model(number+1))}
        }
    }

    private static func film(_ renderer: Renderer, _ pass: MTLRenderPassDescriptor, _ texture: MTLTexture, _ folder: URL,
                             name: String, encoder: String, frames: [ViewPose],
                             sound: (track:AVAudioPCMBuffer,peak:Float,cues:[(start:Int,cue:ContactCues.Cue)]),
                             bank: SoundBank, before: (ViewPose) throws -> Void = {_ in}) throws {
        let wav = folder.appendingPathComponent(name+".wav")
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
                    try before(frame)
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
    static func mix(_ hits:[Hit], _ motion:[Passage], count:Int, bank:SoundBank, seed:UInt64 = 2026,
                    air:[Float?] = [], quick:[Bool] = [], around:[Surroundings] = [], runCues:[(tick:Int,cue:RunCue,side:Float)] = []) throws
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
        let weather = around.isEmpty ? nil : bank.makeWeather()
        var birds = FarCalls(seed:seed)

        for start in stride(from:0,to:count,by:block) {
            let old = levels, end = min(count,start+block)
            levels.advance(Float(MixLevels.tick),running:true,ducked:start < duckUntil,contactsOpen:true,
                           air:motion[min(start/perTick,motion.count-1)],
                           flight:air.isEmpty ? nil : air[min(start/perTick,air.count-1)],
                           boosted:!quick.isEmpty && quick[min(start/perTick,quick.count-1)],
                           surroundings:around.isEmpty ? Surroundings() : around[min(start/perTick,around.count-1)])
            for item in runCues where item.cue == .breakLimb && (start..<end).contains(item.tick*perTick) {
                let at = item.tick*perTick
                duckUntil = at + Int(MixLevels.duck * SoundBank.sampleRate)
                chooser.brace(at:Double(at)/SoundBank.sampleRate)
            }
            while next < hits.count, hits[next].tick*perTick < end {
                let hit = hits[next], at = hit.tick*perTick
                next += 1
                guard let cue = chooser.cue(hit.contact,hit.surface,at:Double(at)/SoundBank.sampleRate,
                                            speed:levels.speed,rush:levels.haste,
                                            boosted:!quick.isEmpty && quick[min(start/perTick,quick.count-1)],
                                            wet:levels.around.wet,from:bank) else { continue }
                cues.append((at,cue))
                if hit.contact == .collision { duckUntil = at + Int(MixLevels.duck * SoundBank.sampleRate) }
            }
            if weather != nil, let call = birds.cue(Float(MixLevels.tick),levels,from:bank) {cues.append((start,call))}
            for ch in 0..<2 {
                for i in start..<end { data[ch][i] = 0 }
                for (loop,before,now) in zip(bank.beds,zip(old.dry(ch),levels.dry(ch))).map({($0,$1.0,$1.1)}) {
                    let from = before*old.ambience, to = now*levels.ambience
                    let pcm = loop.floatChannelData![ch], length = Int(loop.frameLength)
                    let slope = (to-from)/Float(block)
                    for i in start..<end { data[ch][i] += pcm[i % length]*(from+slope*Float(i-start)) }
                }
                guard let weather else {continue}
                // Rain and night, after the three that every climb has.
                for (from,to) in zip(old.beds(bank,weather,channel:ch),levels.beds(bank,weather,channel:ch)).dropFirst(3) {
                    let pcm = to.loop.floatChannelData![ch], length = Int(to.loop.frameLength)
                    let first = from.level*old.ambience, slope = (to.level*levels.ambience-first)/Float(block)
                    if first == 0 && slope == 0 {continue}
                    for i in start..<end { data[ch][i] += pcm[i % length]*(first+slope*Float(i-start)) }
                }
            }
        }
        var moments = RunCues(seed:seed)
        for item in runCues where item.tick*perTick < count {
            cues.append((item.tick*perTick,moments.cue(item.cue,side:item.side,from:bank)))
        }
        cues.sort {$0.start < $1.start}
        for (n,item) in cues.enumerated() {
            // A player taken again cuts off what it was playing.
            let voice = item.cue.voice, start = item.start
            let taken = cues[(n+1)...].lazy.filter { $0.cue.voice == voice }.dropFirst(voice.players-1).first?.start
            // A limb that breaks cuts off the scrape and the steps before it.
            let broken = voice == .grips || voice == .scrapes ? cues[(n+1)...].first {$0.cue.endsScrape}?.start : nil
            let end = min(taken ?? count,broken ?? count,count,start+Int(item.cue.buffer.frameLength))
            guard start < end else { continue }
            for ch in 0..<2 {
                let pcm = item.cue.buffer.floatChannelData![ch]
                let ear = AudioGraph.Voices.ear(ch,item.cue.side)
                for i in start..<end { data[ch][i] += pcm[i-start]*item.cue.volume*ear }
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
