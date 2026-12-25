import AVFAudio
import Foundation

/// What twenty milliseconds of sound cost to mix, in the states of the wood. Built with SOUND_BEFORE
/// it measures an older state of the game. The quick tenth counts most: other work on the Mac hardly moves it. Steps are made and played as in a fast run.
@main
struct SoundCost {
    static func main() throws {
        guard let assets = Bundle(path: CommandLine.arguments[1]), let bank = SoundBank.load(assets), let weather = bank.makeWeather() else { fatalError("no sound") }
        let target = AVAudioPCMBuffer(pcmFormat: bank.format, frameCapacity: 1_024)!
        #if SOUND_BEFORE
        let states: [(String, Surroundings, Bool)] = [("oak", Surroundings(), false), ("rain", Surroundings(rain: 1, wet: 1), false)]
        #else
        var states: [(String, Surroundings, Bool)] = [false, true].flatMap { phones in
            [("oak", Surroundings(), phones), ("rain", Surroundings(rain: 1, wet: 1), phones), ("pine", Surroundings(pine: 1), phones),
             ("snow", Surroundings(snow: 1, crust: 0.5, ice: 0.5, winter: 1), phones)] }
        #endif
        #if YEAR
        // All that the year adds at once: a gale in a spring night after rain, with trunks near by.
        var full = Surroundings(wet: 1, night: 0.8, spring: 1, dawn: 1)
        (full.near, full.gust, full.crown, full.wind, full.naked, full.year, full.hour, full.height, full.fog) = (1, 1, 1, 0.8, 0.8, 0.3, 5, 10, 0.3)
        states += [("year", full, false), ("year", full, true)]
        // And a fire in the rain, with all its pops.
        #if FIRE
        var burning = Surroundings(rain: 1, wet: 1)
        (burning.heat, burning.flames) = (1, 4)
        states += [("fire", burning, false), ("fire", burning, true)]
        #endif
        #endif
        for (name, around, phones) in states {
            #if SOUND_BEFORE
            let made = AudioGraph(bank: bank, weather: weather)
            #else
            let made = AudioGraph(bank: bank, weather: weather, headphones: phones)
            var wood = Nearby(seed: 2)
            #endif
            guard let graph = made, graph.run() else { fatalError("no engine") }
            defer { graph.shutDown() }
            var levels = MixLevels(), chooser = ContactCues(seed: 3), mix = [Double](), steps = [Double]()
            levels.contacts = 1
            for tick in 0 ..< 3_000 {
                let air = Passage(Climb(), forestTime: Float(tick) / 50)
                levels.advance(0.02, running: true, ducked: false, contactsOpen: true, air: air, surroundings: around)
                graph.setLevels(levels)
                #if !SOUND_BEFORE
                let ear = Ear(angle: 0, height: 5), near = wood.advance(0.02, levels, ear: ear, air: air, from: weather.near)
                graph.follow(ear, dt: 0.02)
                for sound in near.sounds { graph.place(sound, ear: ear) }
                #endif
                if tick % 3 == 0 {
                    let one = DispatchTime.now().uptimeNanoseconds, contact = [Contact.left, .right, .hind][tick / 3 % 3]
                    #if SOUND_BEFORE
                    let cue = chooser.cue(contact, ContactSurface(), at: Double(tick) / 50, speed: 1, rush: 1, wet: around.wet, from: bank)
                    #else
                    let cue = chooser.cue(contact, ContactSurface(), at: Double(tick) / 50, speed: 1, rush: 1, wet: around.wet, ground: around, from: bank)
                    #endif
                    if let cue { graph.play(cue) }
                    steps.append(Double(DispatchTime.now().uptimeNanoseconds - one) / 1_000)
                }
                let from = DispatchTime.now().uptimeNanoseconds
                _ = try graph.engine.renderOffline(960, to: target)
                if tick > 200 { mix.append(Double(DispatchTime.now().uptimeNanoseconds - from) / 1_000) }
            }
            mix.sort()
            steps.sort()
            print(name, phones ? "headphones" : "speaker", String(format: "mix of 20 ms: quick %.1f, middle %.1f us, 95%% %.1f | one step: quick %.1f, middle %.1f us, 95%% %.1f",
                  mix[mix.count / 10], mix[mix.count / 2], mix[mix.count * 19 / 20], steps[steps.count / 10], steps[steps.count / 2], steps[steps.count * 19 / 20]))
        }
    }
}
