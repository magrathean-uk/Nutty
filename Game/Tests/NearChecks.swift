import AVFAudio
#if canImport(CoreHaptics)
import CoreHaptics
#endif
import Foundation
import simd

/// Other trees, snow, the seasons, sounds that have a place, and touch.
extension SoundChecks {
    typealias V = SIMD3<Float>

    // MARK: - The head in the wood

    static func ears() {
        for angle in [Float(0), 1.3, -2.8] {
            let ear = Ear(angle: angle, height: 5)
            expect(abs(simd_dot(ear.right, ear.ahead)) < 1e-5 && abs(simd_dot(ear.up, ear.ahead)) < 1e-5
                   && simd_length(simd_cross(ear.right, ear.up) + ear.ahead) < 1e-4, "the head is not square at \(angle)")
            let right = ear.place + ear.right * 3, left = ear.place - ear.right * 3
            expect(ear.side(right) > 0.95 && ear.side(left) < -0.95 && abs(ear.side(ear.place + V(0, 4, 0))) < 0.01, "left and right at \(angle)")
            expect(ear.shelter(right) == 0 && ear.shelter(-Course.radial(angle) * 6 + V(0, 5, 0)) > 0.9, "the trunk hides nothing at \(angle)")
        }
        expect(Ear.fall(0) == 1 && Ear.fall(2) == 1 && abs(Ear.fall(20) - 0.2) < 0.01, "distance")
        // Over a whole leap the head moves as smoothly as the squirrel, and the foot of the new tree changes once.
        var run = Ascent(.endless, seed: 7), last: Ear?, most: Float = 0, turns: Float = 1, changes = 0, slips = 0
        run.start()
        while run.ticks < 120 * 90 && run.phase == .climbing {
            _ = run.step(steer: AuditDriver.steer(run))
            let ear = Ear(run)
            if let last {
                let before = ear.tree == last.tree ? last.place : last.place - ear.foot
                changes += ear.tree == last.tree ? 0 : 1
                if ear.tree != last.tree && ear.foot == .zero { slips += 1 }
                most = max(most, simd_length(ear.place - before))
                turns = min(turns, simd_dot(ear.right, last.right))
            }
            last = ear
        }
        expect(changes >= 2 && slips == 0, "the wood was measured anew \(changes) times, \(slips) without saying how far")
        expect(most < 0.16 && turns > 0.98, "the head jumps by \(most) m or turns by \(turns)")
        print("Ear over", changes, "leaps: longest way in a tick", most, "m")
    }

    // MARK: - Seasons and kinds of tree

    static func seasons() {
        func gusty(_ around: Surroundings) -> MixLevels {
            var levels = MixLevels()
            for tick in 0 ..< 900 {
                levels.advance(0.02, running: true, ducked: false, contactsOpen: true,
                               air: Passage(Climb(), forestTime: Float(tick) / 50), surroundings: around)
            }
            return levels
        }
        let oak = gusty(Surroundings()), pine = gusty(Surroundings(pine: 1)), birch = gusty(Surroundings(birch: 1))
        expect(oak.needles == 0 && oak.patterLeaves == 0 && oak.dryLeaves == 0 && oak.chorus == 0, "an oak in summer hisses")
        expect(pine.needles > 1.5 * pine.leaves && pine.patterLeaves == 0 && pine.leaves < 0.2 * oak.leaves, "a pine rustles")
        expect(birch.patterLeaves > 1.5 * birch.leaves && birch.needles == 0, "a birch does not patter")
        let autumn = gusty(Surroundings(autumn: 1)), soaked = gusty(Surroundings(wet: 1, autumn: 1)), winter = gusty(Surroundings(winter: 1))
        expect(autumn.dryLeaves > 0.02 && soaked.dryLeaves < 0.2 * autumn.dryLeaves && autumn.forest < 0.7 * oak.forest, "autumn")
        expect(winter.leaves == 0 && winter.forest < 0.12 * oak.forest && winter.dusk > 0, "winter has leaves or birds")
        // An oak keeps some of its dead leaves, a birch and a cherry none.
        var cherry = Surroundings(winter: 1)
        cherry.cherry = 1
        expect(winter.dryLeaves > 0.02 && winter.dryLeaves < autumn.dryLeaves && gusty(Surroundings(birch: 1, winter: 1)).dryLeaves == 0
               && gusty(Surroundings(pine: 1, winter: 1)).dryLeaves == 0 && gusty(cherry).dryLeaves == 0, "dead leaves on the wrong tree in winter, \(winter.dryLeaves)")
        expect(gusty(Surroundings(pine: 1, winter: 1)).needles == pine.needles, "a pine loses its needles")
        let snow = gusty(Surroundings(snow: 1, winter: 1))
        expect(snow.dusk < 0.7 * winter.dusk && snow.crowns < 0.8 * winter.crowns, "snow does not hush the wood")
        expect(gusty(Surroundings(snow: 1, thaw: 1)).drips > 0.1 && snow.drips == 0, "a thaw does not drip")
        let morning = gusty(Surroundings(spring: 1, dawn: 1))
        expect(morning.chorus > 0.15 && gusty(Surroundings(dawn: 1)).chorus == 0 && gusty(Surroundings(spring: 1)).chorus == 0,
               "the chorus does not keep to spring mornings")
        // The kind of tree glides, as fast as a game could change it.
        var levels = oak, step: Float = 0
        for around in [Surroundings(pine: 1), Surroundings(birch: 1), Surroundings(snow: 1, crust: 1, ice: 1, winter: 1),
                       Surroundings(autumn: 1), Surroundings(spring: 1, dawn: 1), Surroundings()] {
            for tick in 0 ..< 800 {
                let old = levels.gains
                levels.advance(0.02, running: true, ducked: false, contactsOpen: true,
                               air: Passage(Climb(), forestTime: 18 + Float(tick) / 50), surroundings: around)
                step = max(step, zip(old, levels.gains).map { abs($0 - $1) }.max()!)
            }
        }
        expect(step < 0.06, "the seasons step by \(step)")
        expect(levels.around == Surroundings(), "a summer's day does not come back")
        print("Gust in an oak: leaves", oak.leaves, "in a pine: needles", pine.needles, "in a birch:", birch.patterLeaves, "steps", step)
    }

    /// Every kind of ground through the game's own choice of steps.
    static func grounds(_ name: String, _ bank: SoundBank) {
        func walk(_ ground: Surroundings) -> (bright: Float, long: Float, level: Float, top: Float, clicks: Int, layers: Int) {
            var chooser = ContactCues(seed: 71), bright = [Float](), long: Float = 0, level: Float = 0, top: Float = 0, clicks = 0
            for n in 0 ..< 240 {
                guard let cue = chooser.cue([Contact.left, .right, .hind][n % 3], ContactSurface(), at: Double(n) * 0.2, speed: 1, rush: 1,
                                            ground: ground, from: bank), let source = cue.source else { return (0, 0, 0, 9, 99, 0) }
                let x = samples(cue.buffer), take = samples(source)
                let mono = zip(x[0], x[1]).map { $0 + $1 }
                bright.append(brightness(mono))
                long += cue.dressed ? 1 : 0
                level += rms(mono.prefix(3_000)) / rms(zip(take[0], take[1]).map { $0 + $1 }.prefix(3_000)) / 240
                top = max(top, max(peak(x[0]), peak(x[1])) / max(peak(take[0]), peak(take[1])))
                clicks += x.contains { abs($0[0]) > 0.001 || abs($0[$0.count - 1]) > 0.001 || !$0.allSatisfy(\.isFinite) } ? 1 : 0
            }
            return (bright.sorted()[120], long / 240, level, top, clicks, 0)
        }
        let oak = walk(Surroundings()), pine = walk(Surroundings(pine: 1)), birch = walk(Surroundings(birch: 1))
        let powder = walk(Surroundings(snow: 1)), crust = walk(Surroundings(snow: 1, crust: 1)), packed = walk(Surroundings(snow: 1, packed: 1))
        let ice = walk(Surroundings(ice: 1))
        for (kind, x) in [("oak", oak), ("pine", pine), ("birch", birch), ("powder", powder), ("crust", crust), ("packed", packed), ("ice", ice)] {
            expect(x.clicks == 0 && x.top < 1.5, "\(name): \(kind) clicks \(x.clicks) times or peaks at \(x.top) of its take")
            expect(x.level > 0.45 * oak.level && x.level < 1.7 * oak.level, "\(name): a step on \(kind) is \(x.level / oak.level) of one on oak")
            print("\(name): \(kind)", String(format: "brightness %.3f, level %.2f, peak %.2f, dressed %.2f", x.bright, x.level, x.top, x.long))
        }
        expect(birch.bright > 1.08 * oak.bright, "\(name): a birch is no brighter")
        expect(pine.long > 0.4 && oak.long == 0 && powder.long == 1, "\(name): no scale comes off a pine")
        expect(ice.bright > oak.bright && crust.bright != powder.bright && packed.bright != crust.bright, "\(name): snow and ice sound alike")
        // Nothing changes for an oak: the very same steps as without a ground.
        var a = ContactCues(seed: 5), b = ContactCues(seed: 5)
        for n in 0 ..< 30 {
            let x = a.cue(.left, ContactSurface(), at: Double(n), speed: 1, from: bank)!
            let y = b.cue(.left, ContactSurface(), at: Double(n), speed: 1, ground: Surroundings(), from: bank)!
            expect(samples(x.buffer) == samples(y.buffer), "\(name): an oak has changed")
        }
        // Snow swallows the claws, so there is less of them the more there is of it.
        var none = 0
        var chooser = ContactCues(seed: 8)
        for n in 0 ..< 400 where !chooser.cue(.left, ContactSurface(), at: Double(n), speed: 1, ground: Surroundings(snow: 0.5), from: bank)!.dressed {
            none += 1
        }
        expect(none > 120 && none < 280, "\(name): half a cover lies under \(400 - none) of 400 paws")
    }

    /// The densest second once more in a full gust, with the loudest phrase of a robin close by.
    static func windy(_ name: String, _ bank: SoundBank, _ weather: WeatherLoops) throws {
        // The pace of the endless run in the strongest wind of ten minutes.
        var run = Ascent(.endless, seed: 7)
        run.start()
        for _ in 0 ..< 1_800 { _ = run.step(steer: AuditDriver.steer(run)) }
        let gust = (0 ..< 1_200).map { Passage(run.climb, forestTime: Float($0) / 2) }.max { $0.rustle + $0.coming < $1.rustle + $1.coming }!
        for around in [Surroundings(), Surroundings(pine: 1), Surroundings(birch: 1, spring: 1, dawn: 1), Surroundings(autumn: 1),
                       Surroundings(pine: 1, snow: 1), Surroundings(rain: 1, wet: 1), Surroundings(rain: 1, wet: 1, pine: 1)] {
            try busiest(name, bank, around: around, weather: weather, air: gust, song: around.rain > 0 ? nil : weather.near)
        }
        print("\(name): gust with rustle", gust.rustle, "coming", gust.coming, "rush", gust.rush)
    }

    // MARK: - Robin, bee and the rest

    static func songs(_ name: String, _ near: NearSounds) {
        for sound in near.heads + near.tails + near.wings + near.creaks + near.drops + near.slides + near.gusts + (near.bee.map { [$0] } ?? []) {
            expect(sound.allSatisfy(\.isFinite) && peak(sound) <= 1 && peak(sound) > 0.02, "\(name): a near sound peaks at \(peak(sound))")
        }
        for sound in near.heads + near.tails + near.wings + near.creaks + near.drops + near.slides + near.gusts {
            expect(abs(sound[0]) < 0.002 && abs(sound[sound.count - 1]) < 0.002, "\(name): a near sound clicks")
        }
        expect(near.sings == (name == "assets") && (near.bee != nil) == (name == "assets"), "\(name): an animal is made up or missing")
        var heads = [Int](), tails = [Int](), heard = Set<[Int]>(), pauses = [Float]()
        for n in 0 ..< 300 {
            let phrase = RobinSong.phrase(n, seed: 4)
            expect(phrase == RobinSong.phrase(n, seed: 4), "one seed gives two songs")
            expect(!heads.suffix(3).contains(phrase.head) && !tails.suffix(3).contains(phrase.tail), "a phrase comes back too soon")
            heads.append(phrase.head)
            tails.append(phrase.tail)
            heard.insert([phrase.head, phrase.tail])
            pauses.append(phrase.pause)
        }
        expect(heard.count > 40 && pauses.max()! > 5 && pauses.min()! < 1.8, "\(heard.count) phrases in 300")
        expect((0 ..< 12).map { RobinSong.phrase($0, seed: 4) } != (0 ..< 12).map { RobinSong.phrase($0, seed: 5) }, "two robins sing one song")
        for n in 0 ..< 60 {
            let wanted = 1.7 + 0.9 * Float(n) / 60, phrase = RobinSong.phrase(n * 37, lasting: wanted)
            expect(abs(phrase.seconds - wanted) < 0.13, "a song of \(wanted) s lasts \(phrase.seconds) s")
        }
        guard near.sings else { return }
        print("Heads", near.heads.map { Float(Int(Float($0.count) / 480)) / 100 }, "tails", near.tails.map { Float(Int(Float($0.count - Synth_breath) / 480)) / 100 })
        for n in 0 ..< 40 {
            let phrase = RobinSong.phrase(n, seed: 4), x = near.song(phrase, distance: 5)!
            expect(abs(Float(x.count) / 48_000 - phrase.seconds) < 0.03, "a phrase lasts \(Float(x.count) / 48_000) s and says \(phrase.seconds)")
            let steps = zip(x.dropFirst(), x).map { abs($0 - $1) }, cut = Int(RobinSong.heads[phrase.head] / phrase.pitch * 48_000)
            expect(peak(steps[max(0, cut - 1_200) ..< min(steps.count, cut + 200)]) < 0.5 * peak(steps), "the join of a phrase is heard")
        }
        let far = near.song(RobinSong.phrase(1), distance: 20)!, close = near.song(RobinSong.phrase(1), distance: 2)!
        expect(brightness(far) < 0.95 * brightness(close), "distance does not dull the song")
    }
    private static var Synth_breath: Int { 960 }

    /// Ten minutes in each state of the wood: what sounds near by, and how often.
    static func neighbours(_ name: String, _ near: NearSounds) {
        func count(_ around: Surroundings, seconds: Int = 600) -> [Placed.Voice: Int] {
            var wood = Nearby(seed: 9), levels = settled(around), all = [Placed.Voice: Int]()
            for tick in 0 ..< seconds * 50 {
                let air = Passage(Climb(), forestTime: Float(tick) / 50)
                levels.advance(0.02, running: true, ducked: false, contactsOpen: true, air: air, surroundings: around)
                for sound in wood.advance(0.02, levels, ear: Ear(angle: 0, height: 5), air: air, from: near).sounds {
                    all[sound.voice, default: 0] += 1
                    expect(sound.level <= 0.62 && simd_length(sound.place) < 60, "\(name): \(sound.voice) at \(sound.place), level \(sound.level)")
                }
            }
            return all
        }
        let day = count(Surroundings()), night = count(Surroundings(night: 1)), winter = count(Surroundings(snow: 1, winter: 1))
        let dawn = count(Surroundings(night: 0.4, spring: 1, dawn: 1)), rain = count(Surroundings(rain: 1, wet: 1)), wet = count(Surroundings(wet: 1))
        if near.sings {
            expect(day[.song, default: 0] > 20 && dawn[.song]! > day[.song]! && winter[.song]! < day[.song]! && winter[.song]! > 5,
                   "songs by day \(day), at dawn \(dawn), in winter \(winter)")
        }
        expect(night[.song] == nil && rain[.song] == nil && rain[.drop] == nil && day[.drop] == nil && wet[.drop, default: 0] > 100, "\(night) \(rain) \(wet)")
        expect(day[.gust, default: 0] > 10 && winter[.wood, default: 0] > 15 && day[.bee] == nil, "\(day) \(winter)")
        print("\(name): in ten minutes by day \(day), at dawn \(dawn), in the snow \(winter), after rain \(wet)")

        // It falls silent as the squirrel comes up, and the game's own robin silences the far one.
        guard near.sings else { return }
        var wood = Nearby(seed: 3), levels = settled(Surroundings()), perch: V?, silenced = false
        for tick in 0 ..< 3_000 where !silenced {
            levels.advance(0.02, running: true, ducked: false, contactsOpen: true, air: .still)
            var ear = Ear(angle: 0, height: 5)
            if let perch { ear.place += (perch - ear.place) * min(1, Float(tick % 500) / 400) }
            let step = wood.advance(0.02, levels, ear: ear, air: .still, from: near)
            perch = perch ?? step.sounds.first { $0.voice == .song }?.place
            silenced = step.hush
        }
        expect(perch != nil && silenced, "a robin sings on beside the squirrel")
        var guest = Nearby(seed: 3), songs = 0
        for tick in 0 ..< 3_000 {
            if tick % 400 == 0 { _ = guest.sing(at: V(4, 5, 0), phrase: tick / 400, ear: Ear(angle: 0, height: 5), from: near) }
            songs += guest.advance(0.02, levels, ear: Ear(angle: 0, height: 5), air: .still, from: near).sounds.filter { $0.voice == .song }.count
        }
        expect(songs == 0, "a far robin sings over the one that is seen")
    }

    // MARK: - Touch

    static func touches(_ name: String, _ bank: SoundBank) throws {
        for cue in RunCue.all where cue.touch != nil {
            for take in 0 ..< RunCue.takes {
                let buffer = bank.run(cue, take: take), shape = TouchShape(buffer)
                expect(!shape.beats.isEmpty && shape.curve.count > 2 && shape.curve.count <= 16, "\(name): \(cue) has \(shape.beats.count) beats and \(shape.curve.count) points")
                expect(zip(shape.curve.dropFirst(), shape.curve).allSatisfy { $0.time > $1.time } && shape.curve.last!.level == 0
                       && Double(shape.curve.last!.time) <= length(buffer) + 0.011, "\(name): the touch of \(cue) does not end with its sound")
                // The strongest blow is felt where it is heard.
                let x = samples(buffer), mono = zip(x[0], x[1]).map { abs($0 + $1) }, top = peak(mono)
                let loud = Float(mono.firstIndex { $0 > 0.5 * top }!) / 48_000
                expect(shape.beats.contains { abs($0.time - loud) < 0.03 }, "\(name): \(cue) is heard at \(loud) s and felt at \(shape.beats.map(\.time))")
                #if canImport(CoreHaptics)
                let pattern = try PawTouch.pattern(shape, strength: cue.touch!)
                expect(pattern.duration > 0.02 && pattern.duration < length(buffer) + 0.1, "\(name): \(cue) is felt for \(pattern.duration) s")
                #endif
            }
        }
        let slip = TouchShape(bank.run(.slip, take: 0)), crack = TouchShape(bank.run(.breakLimb, take: 0)), blow = TouchShape(bank.collisions[2])
        expect(slip.curve.last!.time > 0.5 && blow.beats[0].time < 0.03 && crack.edge > blow.edge, "\(name): slip \(slip.curve.last!), blow \(blow.beats), edges \(crack.edge) \(blow.edge)")
        expect(RunCue.leap.touch == nil && RunCue.acorn(step: 0).touch == nil, "\(name): the phone shakes while it steers")
        #if canImport(CoreHaptics)
        expect(try PawTouch.tick(0.1).duration < 0.05, "\(name): a paw is felt too long")
        #endif
        expect(TouchShape(AVAudioPCMBuffer(pcmFormat: bank.format, frameCapacity: 64)!).beats.isEmpty, "\(name): silence is felt")
        print("\(name): touch of a break", crack.beats.map { ($0.time * 100).rounded() / 100 }, "edge", crack.edge, "of a blow", blow.edge)
    }

    // MARK: - Through the engine

    #if AUDIO_PROOF
    /// Sounds in their places as the engine renders them, for the speaker and for headphones.
    static func places(_ name: String, _ bank: SoundBank, _ weather: WeatherLoops) throws {
        let ear = Ear(angle: 0, height: 5), target = AVAudioPCMBuffer(pcmFormat: bank.format, frameCapacity: 1_024)!
        for headphones in [false, true] {
            let kind = name + (headphones ? " headphones" : " speaker")
            guard let graph = AudioGraph(bank: bank, weather: weather, headphones: headphones) else { throw Replay.Failure.soundBank }
            defer { graph.shutDown() }
            // Only what is placed: the wood itself is turned off.
            var levels = MixLevels()
            for _ in 0 ..< 200 { levels.advance(0.02, running: true, ducked: false, contactsOpen: true, air: .still) }
            guard graph.run() else { throw Replay.Failure.soundBank }
            graph.setLevels(levels)
            func render(_ ticks: Int, _ ear: Ear, moved: V = .zero, bee: (place: V, speed: Float)? = nil) throws -> [[Float]] {
                var out = [[Float]](repeating: [], count: 2)
                for tick in 0 ..< ticks {
                    graph.follow(ear, dt: 0.02, moved: tick == 0 ? moved : .zero, bee: bee)
                    for bed in graph.quietBeds { bed.volume = 0 }
                    guard try graph.engine.renderOffline(960, to: target) == .success else { throw Replay.Failure.soundBank }
                    let x = samples(target)
                    for ch in 0 ... 1 { out[ch] += x[ch] }
                }
                return out
            }
            func heard(_ place: V, level: Float = 0.3, from ear: Ear = ear) throws -> (left: Float, right: Float, sound: [[Float]]) {
                var noise = near(12_000)
                for i in 0 ..< 480 { noise[i] *= Float(i) / 480; noise[11_999 - i] *= Float(i) / 480 }
                graph.place(Placed(voice: .drop, sound: noise, place: place, level: level), ear: ear)
                Thread.sleep(forTimeInterval: 0.015)
                let x = try render(24, ear)
                return (rms(x[0]), rms(x[1]), x)
            }
            _ = try render(10, ear)
            let right = try heard(ear.place + ear.right * 3), left = try heard(ear.place - ear.right * 3)
            expect(right.right > 1.8 * right.left && left.left > 1.8 * left.right, "\(kind): right \(right.left) \(right.right), left \(left.left) \(left.right)")
            expect(right.left > 0.05 * right.right, "\(kind): one ear is deaf")
            let front = try heard(ear.place + V(0, 4, 0)), far = try heard(ear.place + V(0, 16, 0)), behind = try heard(V(0, 5, -4))
            // The same way and distance from a head that has no trunk before it.
            let clear = Ear(angle: 0, height: 5, out: 30)
            let open = try heard(clear.place + V(0, 5, -4) - ear.place, from: clear)
            expect(far.left < 0.5 * front.left && far.left > 0.2 * front.left, "\(kind): four times as far is \(far.left / front.left)")
            expect(abs(decibels(front.left, over: front.right)) < 2.5, "\(kind): what is ahead leans")
            expect(behind.left < 0.75 * open.left, "\(kind): the trunk gives no shelter, \(behind.left / open.left)")
            // The delay of twenty metres, to the block of the engine.
            let late = far.sound[0].firstIndex { abs($0) > 0.1 * peak(far.sound[0]) }!, soon = front.sound[0].firstIndex { abs($0) > 0.1 * peak(front.sound[0]) }!
            expect(late - soon > 1_000 && late - soon < 2_600, "\(kind): twelve metres more take \(late - soon) samples")

            // It breaks off without a click, and the place holds when the wood is measured from another tree.
            let tone = (0 ..< 96_000).map { 0.8 * sinf(2 * .pi * 900 * Float($0) / 48_000) * min(1, Float($0) / 960) }
            let perch = ear.place + V(3, 1, 0)
            graph.place(Placed(voice: .song, sound: tone, place: perch, level: 0.3), ear: ear)
            Thread.sleep(forTimeInterval: 0.015)
            let before = try render(20, ear)
            let foot = V(-5, 9, 1)
            var there = ear
            there.place -= foot
            let after = try render(20, there, moved: foot)
            expect(abs(decibels(rms(after[1]), over: rms(before[1].suffix(9_600)))) < 0.5, "\(kind): a sound jumps when the tree changes")
            graph.fade(.song)
            let fading = try render(20, there)
            let slope = peak(zip(after[1].dropFirst(), after[1]).map { $0 - $1 })
            let all = after[1] + fading[1]
            expect(peak(zip(all.dropFirst(), all).map { $0 - $1 }) < 1.15 * slope, "\(kind): a hushed song clicks")
            expect(rms(fading[1].suffix(9_600)) < 1e-4, "\(kind): a hushed song goes on, \(rms(fading[1].suffix(9_600)))")

            // The bee keeps humming while it is told where it is, and goes when it is not.
            guard let hum = near(name, weather) else { continue }
            let place = ear.place + ear.right
            graph.place(Placed(voice: .bee, sound: hum, place: place, level: 0.17, loops: true), ear: ear)
            Thread.sleep(forTimeInterval: 0.015)
            _ = try render(20, ear, bee: (place, 1))
            let buzz = try render(100, ear, bee: (place, 1))
            expect(rms(buzz[1]) > 0.01 && windows(buzz[1], 2_400).min()! > 0.3 * rms(buzz[1]), "\(kind): the bee stops")
            _ = try render(12, ear, bee: (place, 0))
            expect(rms(try render(20, ear, bee: (place, 0))[1]) < 1e-4, "\(kind): a bee hums on its flower")
            _ = try render(20, ear, bee: (place, 1))
            expect(rms(try render(20, ear, bee: (place, 1))[1]) > 0.01, "\(kind): the bee does not fly on")
            _ = try render(10, ear)
            expect(rms(try render(20, ear)[1]) < 1e-4, "\(kind): the bee stays")
            print("\(kind): at the right \(decibels(right.right, over: right.left)) dB, behind the trunk \(decibels(behind.left, over: open.left)) dB, bee \(rms(buzz[1]))")
        }
    }
    private static func near(_ count: Int) -> [Float] {
        var state: UInt64 = 88_172_645_463_325_252
        return (0 ..< count).map { _ in
            state ^= state << 13;state ^= state >> 7;state ^= state << 17
            return 0.7 * (Float(state >> 40) / Float(1 << 23) - 1)
        }
    }
    private static func near(_ name: String, _ weather: WeatherLoops) -> [Float]? { weather.near.bee }

    /// A loop that has long been silent is stopped, and is there again as soon as it is wanted.
    static func resting(_ name: String, _ bank: SoundBank, _ weather: WeatherLoops) throws {
        guard let graph = AudioGraph(bank: bank, weather: weather), graph.run() else { throw Replay.Failure.soundBank }
        defer { graph.shutDown() }
        let target = AVAudioPCMBuffer(pcmFormat: bank.format, frameCapacity: 1_024)!
        var levels = MixLevels()
        func render(_ ticks: Int, _ around: Surroundings) throws -> [Float] {
            var out = [Float]()
            for _ in 0 ..< ticks {
                levels.advance(0.02, running: true, ducked: false, contactsOpen: true, air: .still, surroundings: around)
                graph.setLevels(levels)
                guard try graph.engine.renderOffline(960, to: target) == .success else { throw Replay.Failure.soundBank }
                out += samples(target)[0]
            }
            return out
        }
        _ = try render(200, Surroundings())
        let stopped = graph.restingBeds
        expect(stopped >= 6, "\(name): only \(stopped) silent loops rest")
        let rain = try render(300, Surroundings(rain: 1, wet: 1))
        expect(graph.restingBeds < stopped && rms(rain.suffix(48_000)) > 0.05, "\(name): the rain stays away, \(rms(rain.suffix(48_000)))")
        let steps = zip(rain.dropFirst(), rain).map { abs($0 - $1) }
        expect(peak(steps) < 0.5, "\(name): a loop comes back with a click of \(peak(steps))")
    }
    #endif
}
