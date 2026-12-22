import Foundation
import Metal
import AVFAudio

/// Offline proof only. Advance the same simulation twice per output frame and send
/// the resulting BGRA pixels directly to FFmpeg. No UI, wall clock or device claims.
enum Replay {
    enum Failure: Error { case route, soundBank, encoding(Int32) }

    static func export(_ renderer: Renderer, _ pass: MTLRenderPassDescriptor,
                       _ texture: MTLTexture, _ folder: URL, encoder: String) throws {
        let impact = ProcessInfo.processInfo.environment["REPLAY_IMPACT"] == "1"
        let name = impact ? "First-impact" : "Full-climb"
        var run = Climb(), events = [(Int,Contact)](), frames = [ViewPose]()
        var speeds = [Float]()
        run.start()
        for tick in 0..<2400 {
            if tick.isMultiple(of: 2) { frames.append(pose(run)) }
            speeds.append(run.speed)
            for event in run.step(steer: impact ? 0 : traceSteer(tick)) {
                events.append((tick+1,event))
            }
            if run.phase != .climbing { break }
        }
        guard impact ? run.phase == .impact : run.phase == .summit && run.passed == 4 else { throw Failure.route }
        print("Replay", name, "m",run.height, "s",run.elapsed, "limbs",run.passed, "events",events.count)
        frames += Array(repeating: pose(run), count: 42)
        let wav = folder.appendingPathComponent(name+".wav")
        try mix(events, speeds, count:frames.count * 800, to:wav)
        let pipe = Pipe()
        let ff = Process()
        ff.executableURL = URL(fileURLWithPath: encoder)
        let w = texture.width, h = texture.height
        ff.arguments = ["-nostdin","-loglevel","error","-y","-f","rawvideo","-pixel_format","bgra",
                        "-video_size","\(w)x\(h)","-framerate","60","-i","pipe:0","-i",wav.path,
                        "-vf","scale=out_color_matrix=bt709,format=yuv420p","-colorspace","bt709",
                        "-color_primaries","bt709","-color_trc","bt709","-c:v","libx264","-threads","3",
                        "-crf","15","-preset","veryfast","-c:a","aac","-b:a","256k","-movflags","+faststart",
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

    private static func pose(_ run: Climb) -> ViewPose {
        ViewPose(height:run.height,angle:run.angle,stride:run.stride,time:run.elapsed,turning:run.angularVelocity)
    }

    /// Reconstruct the stereo track from the game's decoded samples and exact
    /// 120 Hz contact timestamps. Choose reproducible rates instead of live RNG.
    private static func mix(_ events:[(Int,Contact)], _ speeds:[Float], count:Int, to file:URL) throws {
        guard let bank = SoundBank.load(),
              let track = AVAudioPCMBuffer(pcmFormat:bank.format,frameCapacity:AVAudioFrameCount(count)),
              let data = track.floatChannelData else { throw Failure.soundBank }
        track.frameLength = AVAudioFrameCount(count)
        for ch in 0..<2 {
            for i in 0..<count {
                let speed = min(1,speeds[min(i/400,speeds.count-1)]/1.5)
                func loop(_ pcm: AVAudioPCMBuffer) -> Float {
                    pcm.floatChannelData![ch][i % Int(pcm.frameLength)]
                }
                let bed = loop(bank.forest) * (0.50 - 0.12*speed)
                let air = loop(bank.lowAir) * (0.05 + 0.30*speed) + loop(bank.highAir) * (0.22*speed*speed)
                data[ch][i] = (bed + air) * min(1,Float(i)/6000)
            }
        }
        var grip = 0
        for (tick,event) in events {
            let start = tick*400
            func add(_ pcm:AVAudioPCMBuffer,_ gain:Float) {
                for ch in 0..<2 {
                    let buffer = pcm.floatChannelData![ch]
                    for i in 0..<min(count-start,Int(pcm.frameLength)) {
                        data[ch][start+i] += buffer[i]*gain
                    }
                }
            }
            switch event {
            case .left, .right:
                let clips = event == .right ? bank.gripsRight : bank.gripsLeft
                let rates = SoundBank.gripRates.count
                let index = (grip % bank.gripSources)*rates + ((grip*2) % rates)
                let speed = speeds[min(tick,speeds.count-1)]
                add(clips[index], (0.30+0.08*speed)*(1+0.14*sin(Float(grip)*1.83)))
                grip += 1
            case .collision: add(bank.collisions[1],0.85)
            case .clear: add(bank.clears[tick % bank.clears.count],0.24)
            case .finish: add(bank.finish,0.42)
            case .scrape: add(bank.scrapesLeft[1],0.42)
            }
        }
        var peak: Float = 0
        for ch in 0..<2 {
            for i in 0..<count {
                data[ch][i] *= min(1,Float(count-i)/12000)
                peak = max(peak,abs(data[ch][i]))
            }
        }
        guard peak.isFinite, peak > 0.01 else { throw Failure.soundBank }
        if peak > 0.92 {
            for ch in 0..<2 { for i in 0..<count { data[ch][i] *= 0.92/peak } }
        }
        var settings = bank.format.settings
        settings[AVLinearPCMIsNonInterleaved] = false
        try AVAudioFile(forWriting:file,settings:settings).write(from:track)
    }
}
