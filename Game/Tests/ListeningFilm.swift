import AVFAudio
import Foundation
import simd

/// Three minutes of one run through the game's own playback graph: a spring day, dusk and autumn,
/// winter from powder to thaw, then a pine. `Tools/listening-film.sh` builds it.
///   <out> <Assets> <to.wav> speaker|headphones
@main
struct ListeningFilm {
    typealias V = SIMD3<Float>
    static let seconds = 180

    /// The state of the wood at a moment of the film. The mix rounds off every change.
    static func around(_ t: Float) -> Surroundings {
        func ease(_ low: Float, _ high: Float) -> Float { let x = min(1, max(0, (t - low) / (high - low))); return x * x * (3 - 2 * x) }
        if t < 52 { return Surroundings(spring: 1, dawn: 1 - ease(8, 20)) }
        if t < 95 { return Surroundings(night: 0.95 * ease(52, 88), autumn: ease(60, 66), spring: 1 - ease(60, 66)) }
        if t < 140 {
            return Surroundings(snow: 1 - 0.4 * ease(132, 139), crust: ease(108, 110) * (1 - ease(119, 121)), packed: 0.5 * ease(119, 121),
                                ice: 0.75 * ease(123, 125) * (1 - ease(134, 137)), thaw: ease(130, 134), winter: 1)
        }
        return Surroundings(pine: 1)
    }

    static func main() throws {
        let arguments = CommandLine.arguments
        guard arguments.count > 3, let assets = Bundle(path: arguments[1]), let bank = SoundBank.load(assets), let weather = bank.makeWeather(),
              let graph = AudioGraph(bank: bank, weather: weather, headphones: arguments[3] == "headphones"),
              let target = AVAudioPCMBuffer(pcmFormat: bank.format, frameCapacity: 1_024) else { fatalError("no sound") }
        let bark = Bark(assets), near = weather.near
        var trees = [Int: Bark]()
        func tree(_ number: Int) -> Bark {
            if let ready = trees[number] { return ready }
            let fresh = Bark(bark, course: Forest(seed: 7).tree(number))
            trees[number] = fresh
            return fresh
        }
        var settings = bank.format.settings
        settings[AVLinearPCMIsNonInterleaved] = false
        settings[AVLinearPCMBitDepthKey] = 24
        settings[AVLinearPCMIsFloatKey] = false
        let file = try AVAudioFile(forWriting: URL(fileURLWithPath: arguments[2]), settings: settings)
        var run = Ascent(.endless, seed: 7), levels = MixLevels(), contacts = ContactCues(seed: 2_026), moments = RunCues(seed: 2_026)
        var birds = FarCalls(seed: 2_026), wood = Nearby(seed: 2_026), duck = -1, mixed = 0, peak: Float = 0
        var counts = [String: Int]()
        // The film's own robin and bee, as the game will place them.
        var perch: V?, phrase = 0, singAt = 0, bee: (from: V, way: V, tick: Int)?
        levels.contacts = 1
        guard graph.run() else { fatalError("no engine") }
        run.start()
        let clock = ProcessInfo.processInfo.systemUptime
        func place(_ sounds: [Placed], _ ear: Ear) {
            for sound in sounds { graph.place(sound, ear: ear);counts["\(sound.voice)", default: 0] += 1 }
        }
        for tick in 0 ..< seconds * 120 {
            let t = Float(tick) / 120
            if run.phase != .climbing { run = Ascent(.endless, seed: 7);run.start();wood.forget() }
            let ear = Ear(run)
            if tick * 50 / 120 != (tick - 1) * 50 / 120 || tick == 0 {
                let air = run.crossing == nil ? Passage(run.climb, forestTime: t) : .still
                levels.advance(0.02, running: tick < seconds * 120 - 60, ducked: tick < duck, contactsOpen: true, air: air,
                               flight: run.crossing?.progress, boosted: run.boostLeft > 0, surroundings: around(t))
                graph.setLevels(levels)
                if let call = birds.cue(0.02, levels, from: bank) { graph.play(call);counts["call", default: 0] += 1 }
                var flying: (place: V, speed: Float)?
                if let bee {
                    let since = Float(tick - bee.tick) / 120
                    flying = (bee.from + bee.way * since, simd_length(bee.way))
                }
                let step = wood.advance(0.02, levels, ear: ear, air: air, bee: flying, from: near)
                perch = perch.map { $0 - step.moved }
                bee?.from -= step.moved
                graph.follow(ear, dt: 0.02, moved: step.moved, bee: step.bee)
                if step.hush { graph.fade(.song) }
                place(step.sounds, ear)
                mixed += 1
            }
            if tick == 22 * 120 { (perch, singAt) = (ear.place + ear.right * 2.4 + V(0, 22, 0), tick) }
            if let place_ = perch {
                if ear.distance(place_) < 5 {
                    graph.fade(.song)
                    place(wood.takeOff(at: place_, towards: ear.right * 5 + V(0, 2, 0), from: near), ear)
                    perch = nil
                } else if tick >= singAt {
                    let next = RobinSong.phrase(phrase)
                    place(wood.sing(at: place_, phrase: phrase, ear: ear, from: near), ear)
                    phrase += 1
                    singAt = tick + Int((next.seconds + next.pause * 0.5) * 120)
                }
            }
            if tick == 40 * 120 { bee = (ear.place - ear.right * 5 + V(0, 12, 0), ear.right * 1.4 + V(0, 1.2, 0), tick) }
            if tick == 47 * 120 { bee = nil }

            let news = run.step(steer: AuditDriver.steer(run))
            let now = Double(tick) / 120
            var played = false
            for (cue, side) in run.cues(news) {
                if cue == .breakLimb { duck = tick + 96;contacts.brace(at: now) }
                graph.play(moments.cue(cue, side: side, from: bank))
                played = true
            }
            for event in news {
                guard case .contact(let contact) = event else { continue }
                let ground = tree(run.tree)
                let surface = ContactSurface(contact, in: run.climb, growth: ground.growth, relief: ground.radius)
                if contact == .collision { duck = tick + 96 }
                if let cue = contacts.cue(contact, surface, at: now, speed: levels.speed, rush: levels.haste, boosted: run.boostLeft > 0,
                                          wet: levels.around.wet, ground: levels.around, from: bank) { graph.play(cue);played = true }
            }
            // The players take a buffer a moment later. Without this wait some would come a tick late.
            if played { Thread.sleep(forTimeInterval: 0.0015) }
            let ahead = clock + Double(tick) / 120 / 8 - ProcessInfo.processInfo.systemUptime
            if ahead > 0 { Thread.sleep(forTimeInterval: ahead) }
            guard try graph.engine.renderOffline(400, to: target) == .success else { fatalError("no sound rendered") }
            for ch in 0 ..< 2 { for i in 0 ..< 400 { peak = max(peak, abs(target.floatChannelData![ch][i])) } }
            try file.write(from: target)
        }
        print(arguments[3], "peak", peak, peak >= 1 ? "OVER FULL SCALE" : "", "placed", counts, "trees", run.tree + 1, "metres", run.metres)
    }
}
