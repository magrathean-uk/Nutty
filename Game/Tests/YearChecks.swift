import AVFAudio
import Foundation
import simd

/// The year in the ear: what `Season` says reaches the mix, everything glides, each bird keeps to its month and
/// hour, and no sound with a shape of its own comes back within a minute.
extension SoundChecks {
    /// A year of the wood at full pace, 1,800 metres in six minutes, for a few woods.
    static func year() {
        var step: Float = 0, stepped = "", gusts = 0, leads = [Float](), showers = [Float]()
        for seed in [UInt32(3), 8, 21] {
            var levels = MixLevels(), last: [Float]?, crownAt: Float?, washAt: Float?, was = (gust: Float(0), crown: Float(0), rain: Float(0), wash: Float(0))
            for tick in 0 ..< 360 * 50 {
                let time = Float(tick) / 50, metres = time * 5, now = Season(metres: metres, seed: seed)
                let light = Daylight(hour: Daylight.hour(metres: metres / 3))
                let around = Surroundings(now, hour: Daylight.hour(metres: metres / 3), night: light.skylight.w, rainAhead: Season(metres: metres + Season.herald, seed: seed).rain)
                levels.advance(0.02, running: true, ducked: false, contactsOpen: true, air: Passage(Climb(), forestTime: time), surroundings: around)
                let gains = levels.gains
                if let last, time > 4 {
                    for (k, pair) in zip(last, gains).enumerated() where abs(pair.0 - pair.1) > step { (step, stepped) = (abs(pair.0 - pair.1), "bed \(k) in wood \(seed) at \(metres) m") }
                }
                last = gains
                if now.crown > 0.25 && was.crown <= 0.25 { crownAt = time }
                if now.gust > 0.25 && was.gust <= 0.25, let at = crownAt { leads.append(time - at);gusts += 1;crownAt = nil }
                if gains[7] > 0.02 && was.wash <= 0.02 { washAt = time }
                if now.rain > 0.02 && was.rain <= 0.02, let at = washAt { showers.append(time - at) }
                was = (now.gust, now.crown, now.rain, gains[7])
                expect(gains.allSatisfy { $0.isFinite && $0 >= 0 && $0 < 0.95 }, "a bed leaves its range at \(metres) m, \(gains)")
            }
        }
        expect(step < 0.05, "the year steps by \(step), \(stepped)")
        expect(gusts > 20 && leads.allSatisfy { $0 > 1.4 && $0 < 2.3 }, "\(gusts) gusts are heard \(leads.min() ?? 0) to \(leads.max() ?? 0) s ahead")
        expect(!showers.isEmpty && showers.allSatisfy { $0 > 0.3 }, "a shower is heard \(showers) s before it falls")
        print("A year steps by", step, stepped, "| gusts", gusts, "heard ahead by", leads.min()!, leads.max()!, "s | showers by", showers)

        func share(_ bird: YearLife.Bird, year: Float, hour: Float, night: Float = 0) -> Float {
            var around = Surroundings(night: night)
            (around.year, around.hour) = (year, hour)
            return YearLife.share(bird, around)
        }
        expect(share(.drum, year: 0.1, hour: 8) > 0.7 && share(.drum, year: 1.5, hour: 8) == 0 && share(.drum, year: 0.1, hour: 1, night: 1) == 0, "the woodpecker drums out of season")
        expect(share(.blackbird, year: 0.6, hour: 5, night: 0.4) > 0.7 && share(.blackbird, year: 2.5, hour: 5) == 0 && share(.blackbird, year: 3.3, hour: 5) == 0, "the blackbird sings out of season")
        expect(share(.tit, year: 0.3, hour: 8) > 0.7 && share(.tit, year: 0.3, hour: 1, night: 1) == 0 && share(.tit, year: 1.7, hour: 12) < 0.2, "the tit sings out of season")
        expect(share(.owl, year: 2.6, hour: 1, night: 1) > 0.7 && YearLife.Bird.allCases.allSatisfy { $0 == .owl || share($0, year: 3.4, hour: 1, night: 1) == 0 } && share(.owl, year: 2.6, hour: 12) == 0, "the owl calls by day")

        // The game's own places reach the paw, and what is not there is not heard.
        var dry = Season(), icy = Season()
        dry.wet = 0
        icy.frost = 1
        let seep = Patch(id: 0, kind: .seep, height: 10, angle: 1, halfWidth: 0.8, halfLength: 1), moss = Patch(id: 1, kind: .moss, height: 20, angle: 2, halfWidth: 0.8, halfLength: 1)
        let paw = ContactSurface()
        expect(paw.lying([seep, moss], icy, at: .init(height: 10, angle: 1)).ice > 0.9 && paw.lying([seep, moss], icy, at: .init(height: 14, angle: 1)).ice < 0.2, "ice is not where the patch is")
        expect(paw.lying([seep], dry, at: .init(height: 10, angle: 1)).ice == 0 && paw.lying([seep], icy, at: .init(height: 10, angle: 1), skid: seep).slippery == .ice, "a dry seep is icy")
        expect(paw.lying([moss], dry, at: .init(height: 20, angle: 2)).moss > 0.8 && paw.slippery == nil, "a cushion is hard")
    }

    static func yearSounds(_ name: String, _ bank: SoundBank, _ near: NearSounds) {
        for sound in near.year.all {
            expect(sound.allSatisfy(\.isFinite) && peak(sound) <= 0.905 && peak(sound) > 0.5 && abs(sound[0]) < 0.01 && abs(sound[sound.count - 1]) < 0.01, "\(name): a voice of the year is unfit, \(peak(sound))")
        }
        for ground in ContactSurface.Slippery.allCases { for take in 0 ..< SoundBank.skidTakes {
            let x = samples(bank.skid(ground, take: take))
            expect(x.allSatisfy { $0.allSatisfy(\.isFinite) && peak($0) < 0.75 && abs($0[0]) < 0.001 && abs($0[$0.count - 1]) < 0.001 }, "\(name): a skid on \(ground) clicks")
        } }
        func bright(_ ground: ContactSurface.Slippery) -> Float { brightness(samples(bank.skid(ground, take: 0))[0]) }
        expect(bright(.ice) > 1.4 * bright(.moss) && bright(.ice) > 1.2 * bright(.leaves), "\(name): ice does not scratch, \(bright(.ice)) \(bright(.moss)) \(bright(.leaves))")

        // Ten minutes of each state. Whatever has a shape must be another one for a minute.
        var states: [(name: String, around: Surroundings)] = []
        func state(_ name: String, _ change: (inout Surroundings) -> Void) { var one = Surroundings();change(&one);states.append((name, one)) }
        state("spring dawn") { ($0.year, $0.hour, $0.spring, $0.dawn, $0.night, $0.height) = (0.5, 6, 1, 1, 0.1, 12) }
        state("autumn night") { ($0.year, $0.hour, $0.autumn, $0.night, $0.naked, $0.wind) = (2.6, 1, 1, 1, 0.5, 0.5) }
        state("winter night") { ($0.year, $0.hour, $0.winter, $0.night, $0.naked, $0.snow) = (3.4, 1, 1, 1, 1, 1) }
        state("thaw") { ($0.year, $0.hour, $0.winter, $0.naked, $0.thaw, $0.snow, $0.wet) = (3.8, 11, 0.6, 1, 1, 0.5, 0.8) }
        for (label, around) in states {
            var wood = Nearby(seed: 17), levels = settled(around), all = [Placed.Voice: Int](), loud = [(from: Float, to: Float)](), last = [Int: Float](), again = [Float](), highest: Float = 0
            for tick in 0 ..< 600 * 50 {
                let time = Float(tick) / 50, air = Passage(Climb(), forestTime: time)
                levels.advance(0.02, running: true, ducked: false, contactsOpen: true, air: air, surroundings: around)
                for sound in wood.advance(0.02, levels, ear: Ear(angle: 0, height: 5), air: air, from: near).sounds {
                    all[sound.voice, default: 0] += 1
                    highest = max(highest, peak(sound.sound))
                    var hash = Hasher()
                    for i in stride(from: 0, to: min(sound.sound.count, 24_000), by: 97) { hash.combine(sound.sound[i]) }
                    let id = hash.finalize()
                    if let before = last[id] { again.append(time - before) }
                    last[id] = time
                    if [.song, .call, .wood].contains(sound.voice) { loud.append((time, time + min(sound.seconds, 1.5))) }
                }
            }
            let clash = zip(loud.dropFirst(), loud).filter { $0.from < $1.to }.count
            expect(clash == 0, "\(name): in \(label) two loud things speak at once \(clash) times")
            expect(again.allSatisfy { $0 > 60 }, "\(name): in \(label) a sound comes back after \(again.min() ?? 0) s")
            expect(highest <= 1, "\(name): in \(label) a sound peaks at \(highest)")
            print("\(name): ten minutes of \(label):", all.map { "\($0.key) \($0.value)" }.sorted().joined(separator: ", "), "| the same again after", again.min() ?? 0, "s at the soonest")
        }
    }

    /// A robin that sings on a spring morning stops in a storm gust, and none begins in one.
    static func shaken(_ name: String, _ near: NearSounds) {
        guard near.sings else { return }
        var calm = Surroundings(spring: 1, dawn: 1)
        (calm.year, calm.hour) = (0.5, 6)
        var storm = calm
        (storm.wind, storm.gust, storm.crown) = (0.6, 1, 1)
        var wood = Nearby(seed: 5), levels = settled(calm), songs = 0, late = 0, hushes = 0
        for tick in 0 ..< 240 * 50 {
            let blows = tick >= 120 * 50, air = Passage(Climb(), forestTime: Float(tick) / 50)
            levels.advance(0.02, running: true, ducked: false, contactsOpen: true, air: air, surroundings: blows ? storm : calm)
            let step = wood.advance(0.02, levels, ear: Ear(angle: 0, height: 5), air: air, from: near)
            let sung = step.sounds.filter { $0.voice == .song }.count
            if levels.storm > Nearby.shaking { late += sung } else { songs += sung }
            if blows && step.hush { hushes += 1 }
        }
        expect(songs > 3 && late == 0 && hushes == 1, "\(name): \(songs) songs in the calm, \(late) in a storm, \(hushes) hushed")
    }

    /// The loudest places of the year, low on the trunk where the floor is heard as well. Birds sing up to the wind
    /// that shakes them, never in rain, and not at night.
    static func busiestYear(_ name: String, _ bank: SoundBank, _ weather: WeatherLoops) throws {
        let gale = Surroundings(rain: 1, wet: 1, autumn: 0.7), dawn = Surroundings(spring: 1, dawn: 1), night = Surroundings(night: 1, winter: 1)
        for (base, gust, sings) in [(gale, Float(1), false), (dawn, 1, false), (night, 1, false), (dawn, 0.69 / 1.45, true)] {
            var around = base
            (around.wind, around.gust, around.crown, around.near, around.height) = (1, gust, gust, 1, 1)
            for kind in 0 ..< 3 {
                (around.pine, around.birch) = (kind == 1 ? 1 : 0, kind == 2 ? 1 : 0)
                try busiest(name, bank, around: around, weather: weather, song: sings ? weather.near : nil)
            }
        }
    }

    // MARK: - Fire

    /// The fire of one ball from the catch to eight seconds after it, tick by tick.
    private static func burnt(_ base: Surroundings, seconds: Float = 16, seed: UInt64 = 5, wood: [[Float]]) -> [(at: Float, sound: Placed)] {
        var life = FireLife(), levels = MixLevels(), random = Noise(seed: seed), heard = [(at: Float, sound: Placed)]()
        let ear = Ear(angle: 0, height: 5)
        for tick in 0 ..< Int(seconds * 50) {
            let t = Float(tick) / 50 - 1
            var around = base
            let blaze = t < 0 ? Blaze() : t < Blaze.burns ? Blaze.at(since: t, left: Blaze.burns - t, out: nil) : Blaze.at(since: nil, left: 0, out: t - Blaze.burns)
            around.burn(blaze, finds: [], height: 5, angle: 0)
            levels.advance(0.02, running: true, ducked: false, contactsOpen: true, air: Passage(speed: 1.5, height: 5, angle: 0, limbs: []), surroundings: around)
            heard += life.advance(0.02, levels, ear: ear, wood: wood, &random).map { (t, $0) }
        }
        return heard
    }

    /// What the mix does with a fire: the flames follow the pace and the leap, and the rest draws back by 4 dB.
    static func fires() {
        func burning(_ heat: Float, flight: Float? = nil, around: Surroundings = Surroundings()) -> MixLevels {
            var levels = MixLevels(), hot = around
            hot.burn(Blaze(heat: heat, age: 2, left: 4), finds: [], height: 5, angle: 0)
            for _ in 0 ..< 400 {
                levels.advance(0.02, running: true, ducked: false, contactsOpen: true, air: Passage(speed: 1.5, height: 5, angle: 0, limbs: []), flight: flight, surroundings: hot)
            }
            return levels
        }
        let cold = burning(0), hot = burning(1), aloft = burning(1, flight: 0.5)
        expect(cold.roar == 0 && cold.flare == 0 && cold.around.aside == 1, "a fire is heard without one")
        let back = decibels(hot.around.aside, over: 1)
        expect(back < -3.5 && back > -4.5, "the wood draws back by \(back) dB")
        expect(hot.roar > 0.3 && aloft.flare > 2 * hot.flare && aloft.roar < hot.roar, "the flames do not follow a leap")
        // It has caught within 0.35 s.
        var levels = cold, first: Float?
        for tick in 0 ..< 50 {
            var around = Surroundings()
            around.burn(Blaze.at(since: Float(tick) / 50, left: 5, out: nil), finds: [], height: 5, angle: 0)
            levels.advance(0.02, running: true, ducked: false, contactsOpen: true, air: .still, surroundings: around)
            if first == nil, levels.around.heat > 0.9 { first = Float(tick) / 50 }
        }
        expect(first.map { $0 < 0.4 } == true, "the flames take \(first ?? 9) s")
        // Only a clot within reach, and the nearest one.
        let balls = [Float(9.5), 7, 3].enumerated().map { Find(id: $0, kind: .fireball, height: $1, angle: 0) }
        var near = Surroundings(), far = Surroundings()
        near.burn(Blaze(), finds: balls, height: 5.2, angle: 0)
        far.burn(Blaze(), finds: Array(balls.prefix(1)), height: 5.2, angle: 0)
        expect(near.clot?.y == 7 && far.clot == nil, "a clot is heard from the wrong place")
        print("Fire: the wood draws back by", back, "dB, the flames stand after", first ?? 9, "s")
    }

    static func fireSounds(_ name: String, _ bank: SoundBank, _ weather: WeatherLoops) {
        let wood = bank.wood
        let dry = burnt(Surroundings(), wood: wood), rain = burnt(Surroundings(rain: 1, wet: 1), wood: wood), snow = burnt(Surroundings(snow: 1), wood: wood)
        for (kind, heard) in [("dry", dry), ("rain", rain), ("snow", snow)] {
            expect(heard.allSatisfy { $0.at >= 0 && $0.sound.sound.allSatisfy(\.isFinite) && peak($0.sound.sound) <= 0.905 }, "\(name): a sound of a \(kind) fire is unfit")
            expect(heard.allSatisfy { abs($0.sound.sound[0]) < 0.001 && abs($0.sound.sound.last!) < 0.001 }, "\(name): a sound of a \(kind) fire clicks")
            expect(Set(heard.map(\.sound.sound)).count == heard.count, "\(name): something in a \(kind) fire is heard twice")
            let sparks = heard.filter { $0.sound.voice == .spark }, own = heard.filter { $0.sound.voice == .own }, flames = heard.filter { $0.sound.voice == .flame }
            expect(sparks.filter { $0.at < 6 }.count > 20, "\(name): a \(kind) fire hardly crackles")
            // It flutters in the last second, hisses at the end, cools, shakes itself and sneezes once.
            expect(flames.count == 2 && flames[0].at > 5 && flames[0].at < 5.4 && abs(flames[1].at - 6) < 0.05, "\(name): a \(kind) fire goes out at \(flames.map(\.at))")
            expect(own.count == 2 && own[0].at > 7 && own[1].at > own[0].at + 0.6 && own[1].at < 9, "\(name): the squirrel shakes and sneezes at \(own.map(\.at))")
            let ticks = sparks.filter { $0.at > 6.1 }.map(\.at)
            expect(ticks.count > 8 && ticks.last! < 12.5, "\(name): the hair cools with \(ticks.count) ticks")
        }
        func hiss(_ heard: [(at: Float, sound: Placed)]) -> Float { heard.last { $0.sound.voice == .flame }!.sound.seconds }
        expect(hiss(rain) > 2 * hiss(dry) && hiss(snow) > 1.5 * hiss(dry), "\(name): water does not hiss longer")

        // The sizes of the pops: a few big ones and very many small.
        var random = Noise(seed: 3), sizes = (0 ..< 300).map { _ in peak(EmberSynth.crackle(&random, wood: wood)) }
        sizes.sort()
        expect(sizes[270] > 2.5 * sizes[60], "\(name): the crackle has one size, \(sizes[60]) \(sizes[270])")
        // Each limb in a row is louder than the one before, and none is as loud as a whole mix.
        var life = FireLife(), last: Float = 0
        for n in 0 ..< 6 {
            guard let cue = life.burst(side: 0, wood: wood, format: bank.format, &random) else { expect(false, "\(name): a burst is missing"); return }
            let force = energy(cue.buffer, cue.volume), top = max(peak(samples(cue.buffer)[0]), peak(samples(cue.buffer)[1]))
            expect(force > 1.08 * last && top <= EmberSynth.loudest + 0.001, "\(name): limb \(n + 1) in a row bursts with \(force) after \(last), peak \(top)")
            last = force
        }
        // The rush of air comes with the flames.
        for take in 0 ..< RunCue.takes {
            let level = windows(samples(bank.run(.charge, take: take))[0], 1_200), rush = level[4...].max()!, at = Float(level.lastIndex(of: rush)!) * 0.025
            expect(level[0] > 0.02 && at > 0.15 && at <= 0.36, "\(name): it catches with a rush at \(at) s")
        }
        // A clot is quiet and gets louder on the way to it.
        var levels = MixLevels(), quiet = [Float](), loud = [Float]()
        life = FireLife()
        for tick in 0 ..< 3_000 {
            let height = tick < 1_500 ? Float(5.3) : 8.2
            var around = Surroundings()
            around.burn(Blaze(), finds: [Find(id: 0, kind: .fireball, height: 9, angle: 0)], height: height, angle: 0)
            levels.advance(0.02, running: true, ducked: false, contactsOpen: true, air: .still, surroundings: around)
            let ear = Ear(angle: 0, height: height)
            for one in life.advance(0.02, levels, ear: ear, wood: wood, &random) { if tick < 1_500 { quiet.append(one.level) } else { loud.append(one.level) } }
        }
        expect(quiet.count > 50 && loud.count > 50 && loud.max()! < 0.23 && quiet.max()! < 0.5 * loud.max()!, "\(name): a clot crackles with \(quiet.max() ?? 0) and \(loud.max() ?? 0)")
        print("\(name): fire with \(dry.count) small sounds, hiss \(hiss(dry)) s dry, \(hiss(snow)) in snow, \(hiss(rain)) in rain")
    }

    /// The densest second once more with a burning squirrel, in any weather.
    static func busiestFire(_ name: String, _ bank: SoundBank, _ weather: WeatherLoops) throws {
        var gale = Surroundings(rain: 1, wet: 1, autumn: 0.7), dawn = Surroundings(spring: 1, dawn: 1)
        for path in [\Surroundings.wind, \.gust, \.crown, \.near, \.height] { gale[keyPath: path] = 1;dawn[keyPath: path] = 1 }
        (gale.birch, dawn.pine) = (1, 1)
        for base in [Surroundings(), gale, dawn, Surroundings(snow: 1, ice: 1, winter: 1)] {
            var around = base
            around.burn(Blaze(heat: 1, age: 2, left: 4), finds: [], height: 5, angle: 0)
            try busiest(name, bank, around: around, weather: weather)
        }
    }

    #if AUDIO_PROOF
    /// With headphones the crown, the rain on it, the chorus and the floor stand round the head, and are as loud there
    /// as the plain loops are on the speaker.
    static func weighed(_ bank: SoundBank, _ weather: WeatherLoops) throws {
        var all = [[Float]](), leans = [Float]()
        let target = AVAudioPCMBuffer(pcmFormat: bank.format, frameCapacity: 1_024)!
        for headphones in [false, true] {
            var row = [Float]()
            for bed in [7, 10, 14, 15] {
                var around = Surroundings()
                switch bed {
                case 7: (around.rain, around.wet) = (1, 1)
                case 14: (around.spring, around.dawn) = (1, 1)
                case 15: around.height = 1
                default: around.crown = 1
                }
                guard let graph = AudioGraph(bank: bank, weather: weather, headphones: headphones) else { throw Replay.Failure.soundBank }
                defer { graph.shutDown() }
                let levels = settled(around)
                guard graph.run() else { throw Replay.Failure.soundBank }
                graph.setLevels(levels)
                var energy: [Float] = [0, 0], count: Float = 0, dull = [LowPass(300), LowPass(300)]
                for part in 0 ..< 200 {
                    graph.mute(allBut: bed)
                    guard try graph.engine.renderOffline(960, to: target) == .success else { throw Replay.Failure.soundBank }
                    guard part > 20 else { continue }
                    for ch in 0 ... 1 { for x in samples(target)[ch] { let y = x - dull[ch].process(x);energy[ch] += y * y } }
                    count += 960
                }
                leans.append(10 * log10(max(1e-9, energy[1]) / max(1e-9, energy[0])))
                row.append(10 * log10(max(1e-12, (energy[0] + energy[1]) / 2 / count)))
            }
            all.append(row)
        }
        let more = zip(all[1], all[0]).map { $0 - $1 }
        print("Round the head against the speaker, above 300 Hz: rain on the crown, crowns, chorus, floor", more, "dB, on the speaker", all[0])
        // A bird sings on its own side, so the recordings lean a little. The places are mirrored and must add little to it.
        print("Lean to the right, speaker and then head", leans)
        expect((0 ..< 4).allSatisfy { abs(leans[$0 + 4] - leans[$0]) < 3 }, "a place round the head leans, \(leans)")
        expect(more.allSatisfy { abs($0) < 1.5 }, "a bed round the head is \(more) dB louder than on the speaker")
    }
    #endif
}
