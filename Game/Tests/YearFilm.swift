import AVFAudio
import Foundation
import simd

/// A minute at one place of the year through the game's own playback graph, with whatever the season, the hour, the
/// trees and the patches bring. `Tools/year-film.sh` builds it, draws the spectrogram and joins the two.
///   <out> <Assets> <folder> <name> speaker|headphones
@main
struct YearFilm {
    typealias V = SIMD3<Float>
    struct Scene {
        let name: String, from: Float, to: Float, hours: ClosedRange<Float>, rain: ClosedRange<Float>, snow: ClosedRange<Float>
        /// Twenty seconds round a fire, and not a minute.
        var fire = false
        var seconds: Int { fire ? 20 : 60 }
    }
    /// Seconds of the run before the fire of such a film.
    static let ahead = 4
    static let scenes = [
        Scene(name: "spring-dawn", from: 0.15, to: 0.6, hours: 4.8 ... 6.2, rain: 0 ... 0, snow: 0 ... 0.02),
        Scene(name: "summer-morning", from: 1.02, to: 1.25, hours: 5 ... 7, rain: 0 ... 0, snow: 0 ... 0),
        Scene(name: "autumn-gale", from: 2.3, to: 2.7, hours: 9 ... 17, rain: 0.5 ... 1, snow: 0 ... 0),
        Scene(name: "winter-night", from: 3.25, to: 3.5, hours: 0 ... 2, rain: 0 ... 0, snow: 0.6 ... 1),
        Scene(name: "thaw", from: 3.72, to: 3.9, hours: 9 ... 15, rain: 0 ... 0.1, snow: 0.1 ... 1),
        Scene(name: "fire-summer", from: 1.1, to: 1.6, hours: 9 ... 17, rain: 0 ... 0, snow: 0 ... 0, fire: true),
        Scene(name: "fire-snow", from: 3.05, to: 3.5, hours: 9 ... 15, rain: 0 ... 0, snow: 0.7 ... 1, fire: true),
        Scene(name: "fire-rain", from: 2.0, to: 2.7, hours: 9 ... 17, rain: 0.7 ... 1, snow: 0 ... 0, fire: true)]

    /// The first fire of the pilot's run in this wood that bursts three limbs and is outlived by twelve seconds. Fire
    /// lies no lower than the third tree, so this pilot keeps clear of everything else.
    static func fire(_ seed: UInt32) -> (second: Int, metres: Float)? {
        var run = Ascent(.endless, seed: seed, weather: true), caught: (tick: Int, metres: Float)?, bursts = 0
        run.start()
        for tick in 0 ..< 240 * 120 {
            for event in run.step(steer: AuditDriver.steer(run, lapses: false)) {
                if event == .fire(true), caught == nil, tick > ahead * 120 { caught = (tick, Float(run.metres)) }
                if case .broke = event, caught != nil { bursts += 1 }
            }
            if run.phase != .climbing { return nil }
            if let caught, tick > caught.tick + 17 * 120 { return bursts > 2 ? (caught.tick / 120, caught.metres) : nil }
        }
        return nil
    }

    /// The first place of the first wood that has all of it, and for the gale also the most gusts on the way.
    static func find(_ scene: Scene) -> (seed: UInt32, metres: Float, second: Int) {
        var best: (seed: UInt32, metres: Float, gusts: Float)?
        for seed in UInt32(1) ... 60 {
            let blaze = scene.fire ? fire(seed) : nil
            if scene.fire && blaze == nil { continue }
            for step in 0 ..< 360 {
                let metres = Float(step) * 5 + 30, now = Season(metres: metres, seed: seed)
                guard now.year > scene.from, now.year < scene.to, scene.hours.contains(Daylight.hour(metres: metres / 3)), scene.rain.contains(now.rain), scene.snow.contains(now.snow), now.fog < 0.1 else { continue }
                if let blaze, metres < blaze.metres / 6 + 10 { continue }
                if let blaze { return (seed, metres - blaze.metres / 6, blaze.second - ahead) }
                if scene.name != "autumn-gale" { return (seed, metres, 0) }
                // It must go on for the whole film, which is fifty metres of the slower year.
                guard Season(metres: metres + 50, seed: seed).rain > 0.4 else { continue }
                let gusts = (0 ..< 60).reduce(Float(0)) { $0 + Season(metres: metres + Float($1) * 5, seed: seed).gust }
                if gusts > (best?.gusts ?? 0) { best = (seed, metres, gusts) }
            }
        }
        guard let best else { fatalError("no such place") }
        return (best.seed, best.metres, 0)
    }

    static func main() throws {
        let arguments = CommandLine.arguments
        guard arguments.count > 4, let scene = scenes.first(where: { $0.name == arguments[3] }), let assets = Bundle(path: arguments[1]) else { fatalError("usage") }
        let began = ContinuousClock().now
        guard let bank = SoundBank.load(assets), let weather = bank.makeWeather() else { fatalError("no sound") }
        print("loaded in", ContinuousClock().now - began)
        guard let graph = AudioGraph(bank: bank, weather: weather, headphones: arguments[4] == "headphones"),
              let target = AVAudioPCMBuffer(pcmFormat: bank.format, frameCapacity: 1_024) else { fatalError("no graph") }
        let bark = Bark(assets), near = weather.near, (seed, start, opening) = find(scene), seconds = scene.seconds
        // Three seconds more for the mix to settle.
        let first = max(0, opening - 3) * 120
        print("place", seed, start, opening, seconds)
        print(scene.name, "wood", seed, "at", start, "m")
        var trees = [Int: Bark]()
        func tree(_ number: Int) -> Bark {
            if let ready = trees[number] { return ready }
            let fresh = Bark(bark, course: Forest(seed: seed).tree(number))
            trees[number] = fresh
            return fresh
        }
        var settings = bank.format.settings
        settings[AVLinearPCMIsNonInterleaved] = false
        settings[AVLinearPCMBitDepthKey] = 24
        settings[AVLinearPCMIsFloatKey] = false
        let file = try AVAudioFile(forWriting: URL(fileURLWithPath: arguments[2] + "/" + scene.name + "-" + arguments[4] + ".wav"), settings: settings)
        var run = Ascent(.endless, seed: seed, weather: true), levels = MixLevels(), contacts = ContactCues(seed: 2_026), moments = RunCues(seed: 2_026)
        var birds = FarCalls(seed: 2_026), wood = Nearby(seed: 2_026), duck = -1, peak: Float = 0, log = [String](), spent = Duration.zero
        levels.contacts = 1
        guard graph.run() else { fatalError("no engine") }
        run.start()
        let clock = ProcessInfo.processInfo.systemUptime
        for tick in 0 ..< (opening + seconds) * 120 {
            let t = Float(tick) / 120
            if tick < first { _ = run.step(steer: AuditDriver.steer(run, lapses: !scene.fire));continue }
            if run.phase != .climbing { run = Ascent(.endless, seed: seed, weather: true);run.start();wood.forget() }
            // A day of the wood goes by in two minutes. For a film of one hour it goes six times slower, and only the gusts
            // come as they do in the game.
            let gone = Float(run.metres), slow = start + gone / 6, metres = start + gone
            var now = Season(metres: slow, seed: seed)
            let windy = Season(metres: metres, seed: seed)
            (now.gust, now.crown) = (windy.gust, windy.crown)
            let hour = Daylight.hour(metres: slow / 3)
            if tick % 12 == 0 || tick == first || run.crossing != nil {
                var around = Surroundings(now, hour: hour, night: Daylight(hour: hour).skylight.w, rainAhead: Season(metres: slow + Season.herald, seed: seed).rain)
                let kind = run.climb.course.kind
                (around.pine, around.birch, around.cherry, around.beech) = (kind == .pine ? 1 : 0, kind == .birch ? 1 : 0, kind == .cherry ? 1 : 0, kind == .beech ? 1 : 0)
                around.height = run.climb.course.ground + run.climb.height
                if let leap = run.crossing { around.near = abs(1 - 2 * leap.progress) }
                state = around
            }
            let ear = Ear(run)
            if tick * 50 / 120 != (tick - 1) * 50 / 120 || tick == 0 {
                state.burn(run.blaze(), finds: run.crossing == nil ? run.laid.filter { !run.taken.contains($0.id) } : [], height: run.climb.height, angle: run.climb.angle)
                let air = run.crossing == nil ? Passage(run.climb, forestTime: t) : .still
                levels.advance(0.02, running: tick < (opening + seconds) * 120 - 60, ducked: tick < duck, contactsOpen: true, air: air, flight: run.crossing?.progress,
                               boosted: run.boostLeft > 0, surroundings: state)
                graph.setLevels(levels)
                if tick % (scene.fire ? 120 : 600) == 0 {
                    let names = ["forest", "lowAir", "highAir", "dusk", "night", "patter", "downpour", "wash", "drips", "leaves", "crowns", "needles", "birch", "dry", "dawn", "floor", "roar", "flare"]
                    log.append(String(format: "%5.1f beds ", t) + zip(names, levels.gains).filter { $0.1 > 0.01 }.map { $0.0 + String(format: " %.2f", $0.1) }.joined(separator: ", ") + String(format: " | gust %.2f", now.gust))
                }
                if let call = birds.cue(0.02, levels, from: bank) { graph.play(call);log.append(String(format: "%5.1f far call", t)) }
                let from = ContinuousClock().now
                let step = wood.advance(0.02, levels, ear: ear, air: air, from: near)
                spent += ContinuousClock().now - from
                graph.follow(ear, dt: 0.02, moved: step.moved, bee: step.bee)
                if step.hush { graph.fade(.song) }
                for sound in step.sounds {
                    graph.place(sound, ear: ear)
                    log.append(String(format: "%5.1f %@ %.1f s, level %.2f at %.0f m", t, "\(sound.voice)", sound.seconds, sound.level, ear.distance(sound.place)))
                }
            }
            let news = run.step(steer: AuditDriver.steer(run, lapses: !scene.fire)), at = Double(tick) / 120
            var played = false
            for (cue, side) in run.cues(news) {
                if cue == .breakLimb {
                    (duck, played) = (tick + 96, true)
                    contacts.brace(at: at)
                    if let burst = wood.burst(side: side, from: bank) { graph.play(burst) }
                }
                graph.play(moments.cue(cue, side: side, from: bank))
                log.append(String(format: "%5.1f cue %@", t, "\(cue)"))
                played = true
            }
            for event in news {
                guard case .contact(let contact) = event else { continue }
                let ground = tree(run.tree), surface = ContactSurface(contact, in: run, growth: ground.growth, relief: ground.radius, season: now)
                if contact == .collision { duck = tick + 96 }
                if let slid = surface.slippery { log.append(String(format: "%5.1f skid on %@", t, "\(slid)")) }
                if let cue = contacts.cue(contact, surface, at: at, speed: levels.speed, rush: levels.haste, boosted: run.boostLeft > 0, wet: levels.around.wet, ground: levels.around, from: bank) {
                    graph.play(cue)
                    played = true
                }
            }
            // The players take a buffer a moment later. Without this wait some would come a tick late.
            if played { Thread.sleep(forTimeInterval: 0.0015) }
            let ahead = clock + Double(tick - first) / 120 / 8 - ProcessInfo.processInfo.systemUptime
            if ahead > 0 { Thread.sleep(forTimeInterval: ahead) }
            guard try graph.engine.renderOffline(400, to: target) == .success else { fatalError("no sound rendered") }
            for ch in 0 ..< 2 { for i in 0 ..< 400 { peak = max(peak, abs(target.floatChannelData![ch][i])) } }
            if tick >= opening * 120 { try file.write(from: target) }
        }
        print(scene.name, arguments[4], "peak", peak, peak >= 1 ? "OVER FULL SCALE" : "", "trees", run.tree + 1, "| choosing and making the placed sounds took", spent, "of", seconds, "s")
        print(log.joined(separator: "\n"))
    }
    nonisolated(unsafe) static var state = Surroundings()
}
