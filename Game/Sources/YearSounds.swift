import AVFoundation
import Foundation
import os

/// What the year adds to the sound of the wood: birds by their month and hour, twigs, litter, drops, claws on ice
/// and moss, and the squirrel's own breath and voice.
///
/// The recordings hold no owl, no woodpecker, no tit and no blackbird that stands alone, so those are made here
/// from what is known of their voices: how high, how long and how many. The robin, the bee, the pigeon and the
/// chorus of the dawn are real. Small sounds are made anew each time they are heard, so none comes back.
enum YearSynth {
    typealias V = SIMD3<Float>
    static let rate = Float(SoundBank.sampleRate)

    // MARK: - The way through the wood

    /// Mist takes the top off a sound.
    static func hazy(_ x: [Float], _ haze: Float) -> [Float] {
        guard haze > 0.02 else { return x }
        var one = LowPass(9_000 - 7_000 * min(1, haze)), two = one
        return x.map { two.process(one.process($0)) }
    }
    /// The same sound a little higher or lower, and as much shorter or longer.
    static func turned(_ x: [Float], _ pitch: Float) -> [Float] {
        let count = Int(Float(x.count - 1) / pitch)
        guard count > 1 else { return x }
        return (0 ..< count).map { i in
            let place = Float(i) * pitch, j = min(x.count - 2, Int(place))
            return x[j] + (x[j + 1] - x[j]) * (place - Float(j))
        }
    }
    /// A sound and its answer from two trunks near the place it comes from. The same place always answers alike.
    static func answered(_ x: [Float], at place: V) -> [Float] {
        // A gust is everywhere at once and has no answer.
        guard x.count > 0, x.count < 144_000 * 2 - 24_000 else { return x }
        let spot = Int((place.x * 7).rounded()) &* 73_856_093 ^ Int((place.z * 7).rounded()) &* 19_349_663
        var random = Noise(seed: UInt64(truncatingIfNeeded: spot))
        let taps = [(random.index(700) + 820, random.range(0.13, 0.21)), (random.index(1_100) + 1_600, random.range(0.08, 0.14))]
        var out = x + [Float](repeating: 0, count: taps[1].0), dull = LowPass(3_200)
        for i in x.indices {
            let back = dull.process(x[i])
            for (late, level) in taps { out[late + i] += back * level }
        }
        return out
    }
    /// What a whole wood gives back to a sound far off: many dull answers that thin out.
    private static func wooded(_ x: [Float], _ random: inout Noise, seconds: Float = 0.9, level: Float = 0.5) -> [Float] {
        let tail = Int(seconds * rate)
        var out = x + [Float](repeating: 0, count: tail), dull = LowPass(2_800)
        let back = x.map { dull.process($0) }
        for n in 0 ..< 40 {
            let u = (Float(n) + random.unit()) / 40, late = Int(Float(tail) * powf(u, 1.4) * 0.97) + 480
            let gain = level * 0.34 * exp(-4.2 * u) * (random.unit() < 0.5 ? -1 : 1)
            for i in 0 ..< min(back.count, out.count - late) { out[late + i] += back[i] * gain }
        }
        for i in 0 ..< 2_400 { out[out.count - 1 - i] *= Float(i) / 2_400 }
        for i in 0 ..< min(96, out.count) { out[i] *= Float(i) / 96 }
        return levelled(out)
    }
    static func levelled(_ x: [Float], _ top: Float = 0.9) -> [Float] {
        let most = max(1e-6, x.reduce(Float(0)) { max($0, abs($1)) })
        return x.map { $0 * top / most }
    }
    /// One note of a throat or a syrinx, sliding through `hertz` evenly over its length.
    private static func note(_ x: inout [Float], at start: Float, seconds: Float, hertz: [Float], level: Float, second: Float = 0.04,
                             rise: Float = 0.012, tremble: (hertz: Float, depth: Float) = (0, 0)) {
        let first = Int(start * rate), count = min(Int(seconds * rate), x.count - first)
        guard first >= 0, count > 8 else { return }
        var phase: Float = 0
        for i in 0 ..< count {
            let u = Float(i) / Float(count), t = Float(i) / rate, along = u * Float(hertz.count - 1), k = min(hertz.count - 2, Int(along))
            let f = along - Float(k), pitch = hertz.count < 2 ? hertz[0] : hertz[k] + (hertz[k + 1] - hertz[k]) * (f * f * (3 - 2 * f))
            phase += 2 * .pi * pitch / rate
            if phase > 2 * .pi { phase -= 2 * .pi }
            let body = min(1, t / rise) * min(1, (seconds - t) / (rise * 1.6)), shake = 1 - tremble.depth * (0.5 + 0.5 * sin(2 * .pi * tremble.hertz * t))
            x[first + i] += (sin(phase) + second * sin(2 * phase + 0.4)) * level * max(0, body) * shake
        }
    }

    // MARK: - Birds

    /// A great tit saws its two notes, or a blue tit begins thin and high and ends in a trill.
    static func tit(_ number: Int) -> [Float] {
        var random = Noise(seed: UInt64(11_000 + number)), x = [Float](repeating: 0, count: Int(2.6 * rate)), at: Float = 0.02
        if number % 3 < 2 {
            let high = random.range(4_600, 6_100), low = high * random.range(0.66, 0.8), beat = random.range(0.085, 0.12), rest = random.range(0.035, 0.06)
            for _ in 0 ..< 4 + random.index(4) {
                note(&x, at: at, seconds: beat, hertz: [high * 1.02, high, high * 0.985], level: random.range(0.75, 0.95))
                at += beat + rest
                note(&x, at: at, seconds: beat * 1.15, hertz: [low * 0.98, low, low * 0.97], level: random.range(0.85, 1))
                at += beat * 1.15 + rest * 1.3
            }
        } else {
            let high = random.range(7_000, 7_700)
            for _ in 0 ..< 2 + random.index(2) {
                note(&x, at: at, seconds: 0.13, hertz: [high, high * 0.97], level: 0.7)
                at += 0.19
            }
            let low = high * random.range(0.62, 0.7)
            for k in 0 ..< 9 + random.index(7) {
                note(&x, at: at, seconds: 0.040, hertz: [low * 1.08, low * 0.9], level: 0.95 - 0.03 * Float(k), rise: 0.006)
                at += 0.060
            }
        }
        return wooded(Array(x.prefix(Int((at + 0.05) * rate))), &random, seconds: 0.55, level: 0.34)
    }

    /// The first half of a blackbird's phrase: three to six slow fluted notes.
    static func flutes(_ number: Int) -> [Float] {
        var random = Noise(seed: UInt64(12_000 + number)), x = [Float](repeating: 0, count: Int(2 * rate)), at: Float = 0.02
        let home = random.range(1_750, 2_250), steps: [Float] = [0.75, 0.84, 0.89, 1, 1.12, 1.19, 1.33]
        var last = 3
        for _ in 0 ..< 3 + random.index(4) {
            var step = random.index(steps.count)
            if step == last { step = (step + 2) % steps.count }
            let from = home * steps[step], long = random.range(0.09, 0.30), bend = random.range(0.90, 1.11)
            // Now and then two notes at once, which rub against each other.
            note(&x, at: at, seconds: long, hertz: [from * random.range(0.96, 1.05), from, from * bend], level: random.range(0.7, 1), second: 0.07, rise: 0.016)
            if random.unit() < 0.2 { note(&x, at: at, seconds: long, hertz: [from * 1.26, from * 1.25], level: 0.25, rise: 0.02) }
            at += long + random.range(0.012, 0.07)
            last = step
        }
        return Array(x.prefix(min(x.count, Int((at + 0.02) * rate))))
    }
    /// The second half, squeezed and scratchy, much softer.
    static func twitter(_ number: Int) -> [Float] {
        var random = Noise(seed: UInt64(12_500 + number)), x = [Float](repeating: 0, count: Int(1.2 * rate)), at: Float = 0.01
        for _ in 0 ..< 5 + random.index(8) {
            let from = random.range(3_000, 6_200), long = random.range(0.022, 0.07)
            note(&x, at: at, seconds: long, hertz: [from, from * random.range(0.7, 1.4), from * random.range(0.8, 1.2)], level: random.range(0.12, 0.36), second: 0.12, rise: 0.005,
                 tremble: (random.range(60, 140), 0.5))
            at += long + random.range(0.004, 0.03)
        }
        return Array(x.prefix(min(x.count, Int((at + 0.02) * rate))))
    }
    static func blackbird(_ head: [Float], _ tail: [Float], _ random: inout Noise) -> [Float] {
        wooded(turned(head + tail, random.range(0.97, 1.03)), &random, seconds: 0.8, level: 0.42)
    }

    /// A great spotted woodpecker drums on a dead limb: ten to sixteen blows that quicken and fade.
    static func drum(_ number: Int, wood: [[Float]]) -> [Float] {
        var random = Noise(seed: UInt64(13_000 + number)), clip = Clip(seconds: 1.1), at: Float = 0.01
        let count = 10 + random.index(6), limb = random.range(880, 1_350)
        var gap = random.range(0.050, 0.056)
        for blow in 0 ..< count {
            let u = Float(blow) / Float(count - 1), level = (blow == 0 ? 0.75 : 1) * (1 - 0.72 * u * u) * random.range(0.92, 1)
            Synth.grain(&clip, wood[random.index(wood.count)], at: at, pitch: 1.5, decay: 0.006, low: 500, high: 6_000, level: level * 0.7, pan: 0)
            // The limb rings the same at every blow. That is how one knows it for one bird on one limb.
            Synth.ring(&clip, at: at, hertz: limb, decay: 0.011, level: level * 0.62)
            Synth.ring(&clip, at: at, hertz: limb * 1.63, decay: 0.007, level: level * 0.36)
            Synth.ring(&clip, at: at, hertz: limb * 0.52, decay: 0.014, level: level * 0.30)
            at += gap
            gap *= 0.972
        }
        return wooded(Array(clip.left.prefix(Int((at + 0.08) * rate))), &random, seconds: 1.0, level: 0.55)
    }

    /// The tawny owl. He gives one long hoot, waits, then a short one and a long one that trembles.
    static func hoot(_ number: Int) -> [Float] {
        var random = Noise(seed: UInt64(14_000 + number)), x = [Float](repeating: 0, count: Int(6.4 * rate))
        let voice = random.range(760, 880), wait = random.range(2.2, 3.1), first = random.range(0.75, 1.0)
        note(&x, at: 0.02, seconds: first, hertz: [voice * 0.93, voice, voice * 1.01, voice * 0.90], level: 0.85, second: 0.05, rise: 0.09)
        let soon = first + wait
        note(&x, at: soon, seconds: 0.11, hertz: [voice * 0.90, voice * 0.94], level: 0.35, second: 0.05, rise: 0.03)
        note(&x, at: soon + 0.42, seconds: random.range(1.2, 1.5), hertz: [voice * 0.94, voice * 1.02, voice * 1.03, voice * 0.99, voice * 0.86], level: 1, second: 0.05, rise: 0.07,
             tremble: (random.range(13, 16), 0.55))
        var air = LowPass(1_700)
        return wooded(x.prefix(Int((soon + 2.1) * rate)).map { air.process($0) }, &random, seconds: 1.4, level: 0.75)
    }
    /// She answers with a sharp double call.
    static func kewick(_ number: Int) -> [Float] {
        var random = Noise(seed: UInt64(14_500 + number)), x = [Float](repeating: 0, count: Int(0.8 * rate)), voice = random.range(1_050, 1_250)
        note(&x, at: 0.01, seconds: 0.11, hertz: [voice * 0.9, voice * 1.25], level: 0.6, second: 0.22, rise: 0.02)
        voice *= 1.18
        note(&x, at: 0.17, seconds: 0.30, hertz: [voice, voice * 1.75, voice * 1.5, voice * 0.95], level: 1, second: 0.24, rise: 0.02)
        return wooded(x, &random, seconds: 1.2, level: 0.6)
    }

    // MARK: - The squirrel

    /// One short bark: a click of the throat with a hoarse, falling body. Cross ones are harder and longer.
    static func chuk(_ random: inout Noise, cross: Bool) -> [Float] {
        let long: Float = cross ? 0.10 : 0.055
        var clip = Clip(seconds: Double(long) + 0.03), phase: Float = 0, throat = Band(900, 4_200), breath = LowPass(5_200)
        let voice = random.range(cross ? 1_050 : 1_350, cross ? 1_300 : 1_750), harsh: Float = cross ? 0.75 : 0.45
        for i in 0 ..< Int(long * rate) {
            let t = Float(i) / rate, u = t / long, body = min(1, t / 0.004) * powf(1 - u, 1.6)
            phase += 2 * .pi * voice * (1 + 0.35 * exp(-t / 0.012) - 0.25 * u) / rate
            if phase > 2 * .pi { phase -= 2 * .pi }
            // A narrow pulse, so that it has the overtones of a throat and not the ring of a bell.
            let pulse = powf(max(0, 0.5 + 0.5 * sin(phase)), 5) * 2 - 0.55
            clip.left[i] = breath.process(throat.process(pulse * (1 - 0.4 * harsh) + random.next() * harsh) * body)
        }
        Synth.burst(&clip, &random, at: 0.0005, decay: 0.0016, low: 1_400, high: 7_000, level: cross ? 0.5 : 0.25)
        clip.fadeEdges(head: 24, tail: 480)
        return levelled(clip.left)
    }
    /// A few soft ones in a row, for itself.
    static func chatter(_ random: inout Noise, cross: Bool) -> [Float] {
        let count = cross ? 5 + random.index(5) : 3 + random.index(4)
        var x = [Float](repeating: 0, count: Int((Float(count) * 0.30 + 0.3) * rate)), at: Float = 0
        for n in 0 ..< count {
            let one = chuk(&random, cross: cross), first = Int(at * rate), level = (n == 0 ? 0.7 : 1) * random.range(0.7, 1)
            for i in one.indices where first + i < x.count { x[first + i] += one[i] * level }
            at += cross ? random.range(0.13, 0.24) : random.range(0.075, 0.13)
        }
        return Array(x.prefix(min(x.count, Int((at + 0.14) * rate))))
    }
    /// Air through a small nose, in or out. In is higher and thinner.
    static func breath(_ random: inout Noise, inwards: Bool) -> [Float] {
        let long = random.range(0.085, 0.12), count = Int(long * rate)
        var band = inwards ? Band(2_300, 5_600) : Band(1_100, 3_600), soft = LowPass(5_500)
        let x = (0 ..< count).map { i -> Float in
            let u = Float(i) / Float(count), swell = sin(.pi * powf(u, inwards ? 1.3 : 0.7))
            return soft.process(band.process(random.next())) * swell * swell
        }
        return levelled(x)
    }

    // MARK: - Small things

    /// A drop on a leaf, on bark or into water that stands in a fork. From far off only its note is left.
    static func drop(_ random: inout Noise, far: Bool) -> [Float] {
        var clip = Clip(seconds: 0.16)
        let tone = random.range(550, 1_600), wet = random.unit() < 0.3
        Synth.burst(&clip, &random, at: 0.001, decay: random.range(0.0008, 0.0022), low: 900, high: far ? 2_800 : 6_000, level: far ? 0.35 : 0.65)
        Synth.ring(&clip, at: 0.002, hertz: tone, decay: random.range(0.005, 0.016), level: 0.5, drop: wet ? -0.4 : -0.2)
        if random.unit() < 0.4 { Synth.ring(&clip, at: random.range(0.05, 0.1), hertz: tone * random.range(1.2, 1.6), decay: 0.005, level: 0.2, drop: -0.2) }
        clip.fadeEdges()
        return levelled(clip.left)
    }
    /// Bare twigs that touch in the wind: one to five small dry clicks, no two alike.
    static func twigs(_ random: inout Noise) -> [Float] {
        var clip = Clip(seconds: 0.62), at: Float = 0.002
        let thin = random.range(1_500, 3_300)
        for _ in 0 ..< 1 + random.index(5) {
            let level = random.range(0.3, 1), tone = thin * random.range(0.85, 1.2)
            Synth.burst(&clip, &random, at: at, decay: random.range(0.0007, 0.0018), low: 1_300, high: 7_500, level: level * 0.6)
            Synth.ring(&clip, at: at, hertz: tone, decay: random.range(0.002, 0.006), level: level * 0.5)
            Synth.ring(&clip, at: at, hertz: tone * 0.43, decay: random.range(0.003, 0.007), level: level * 0.35)
            at += random.range(0.018, 0.13)
        }
        clip.fadeEdges()
        return levelled(clip.left)
    }
    /// A few dead leaves that still hang on a limb near by, shaken once.
    static func dead(_ random: inout Noise) -> [Float] {
        let long = random.range(0.5, 1.1)
        var clip = Clip(seconds: Double(long)), at: Float = 0.004
        while at < long * 0.9 {
            let swell = sin(.pi * at / long)
            Synth.burst(&clip, &random, at: at, decay: random.range(0.0004, 0.002), low: random.range(1_100, 2_400), high: random.range(4_200, 8_500), level: swell * random.range(0.1, 1))
            at += random.range(0.004, 0.034)
        }
        clip.fadeEdges()
        return levelled(clip.left)
    }
    /// Something small goes about in the litter down on the floor.
    static func litter(_ random: inout Noise) -> [Float] {
        var clip = Clip(seconds: 1.3), at: Float = 0.01
        for _ in 0 ..< 2 + random.index(4) {
            for _ in 0 ..< 5 + random.index(8) {
                Synth.burst(&clip, &random, at: at, decay: random.range(0.001, 0.005), low: random.range(500, 1_200), high: random.range(1_800, 3_400), level: random.range(0.15, 0.8))
                at += random.range(0.003, 0.014)
            }
            at += random.range(0.05, 0.22)
        }
        clip.fadeEdges()
        return levelled(clip.left)
    }
    /// The floor of the wood from high above: litter that stirs, without a single leaf that one could know again.
    static func floor(_ recording: [Float]?) -> Clip {
        var random = Noise(seed: 15_001)
        let seconds: Float = 31.3
        func side() -> [Float] {
            if let recording { return Synth.woven(&random, recording, seconds: seconds + 0.6, piece: 0.45) }
            var band = Band(300, 1_600)
            return (0 ..< Int((seconds + 0.6) * rate)).map { _ in band.process(random.next()) }
        }
        let clip = Clip(left: side(), right: side()).loopable(fade: Int(0.6 * rate))
        return Synth.rounded(Synth.muffled(Synth.muffled(clip, 1_500), 2_200), rms: SoundBank.bedLevel)
    }

    // MARK: - Under the claws

    /// What lies on the bark of the year, drawn into a clip of a fifth of a second.
    static func layer(_ kind: StepLayer.Kind, _ clip: inout Clip, _ noise: inout Noise, claws: [[Float]]) {
        switch kind {
        case .scratch:
            // Two or three hard points that stick and slip, a millisecond or two apart.
            for _ in 0 ..< 2 + noise.index(2) {
                var at = noise.range(0.001, 0.012), gap = noise.range(0.0013, 0.0022)
                let tone = noise.range(2_800, 5_200), long = noise.range(0.025, 0.055), end = at + long
                while at < end {
                    let level = noise.range(0.3, 1) * (1 - 0.6 * (end - at) / long)
                    Synth.burst(&clip, &noise, at: at, decay: 0.0005, low: 3_000, high: 11_000, level: level)
                    Synth.ring(&clip, at: at, hertz: tone, decay: 0.0009, level: level * 0.30)
                    at += gap * noise.range(0.8, 1.3)
                    gap *= 1.02
                }
            }
        case .squelch:
            Synth.burst(&clip, &noise, at: 0.002, decay: noise.range(0.012, 0.022), low: 260, high: noise.range(1_100, 1_900), level: 1, rise: 0.006)
            for _ in 0 ..< 3 + noise.index(4) {
                Synth.ring(&clip, at: noise.range(0.006, 0.070), hertz: noise.range(520, 1_350), decay: noise.range(0.003, 0.008), level: noise.range(0.10, 0.34), drop: -0.45)
            }
        case .leaf:
            for _ in 0 ..< 12 + noise.index(8) {
                let at = noise.unit() * noise.unit() * 0.075
                Synth.burst(&clip, &noise, at: at, decay: noise.range(0.0015, 0.006), low: noise.range(500, 1_300), high: noise.range(2_300, 4_600), level: noise.range(0.15, 0.9), rise: 0.0008)
            }
        case .slush:
            Synth.burst(&clip, &noise, at: 0.002, decay: 0.014, low: 350, high: 1_700, level: 0.9, rise: 0.004)
            for _ in 0 ..< 22 {
                let at = noise.unit() * noise.unit() * 0.08
                Synth.burst(&clip, &noise, at: at, decay: noise.range(0.001, 0.004), low: noise.range(500, 1_500), high: noise.range(2_400, 5_200), level: noise.range(0.1, 0.55))
            }
            Synth.ring(&clip, at: noise.range(0.02, 0.05), hertz: noise.range(600, 1_100), decay: 0.006, level: 0.2, drop: -0.4)
        default:
            // A claw that slides a hair's breadth over a tight skin.
            var at = noise.range(0.001, 0.004)
            for _ in 0 ..< 6 + noise.index(8) {
                Synth.grain(&clip, claws[noise.index(claws.count)], at: at, pitch: noise.range(1.2, 1.7), decay: 0.0012, low: 2_200, high: 8_000, level: noise.range(0.25, 1), pan: 0)
                at += noise.range(0.0018, 0.0042)
            }
        }
    }

    /// The claws tear loose, drag and catch again: hard and thin on ice, soft and dull on anything else.
    static func skid(_ ground: ContactSurface.Slippery, _ take: Int, claws: [[Float]], friction: [Float]) -> Clip {
        var random = Noise(seed: UInt64(16_000 + ground.rawValue * 50 + take)), clip = Clip(seconds: 0.62)
        let end = random.range(0.30, 0.40)
        switch ground {
        case .ice:
            for paw in 0 ..< 4 {
                var at = random.range(0.001, 0.03)
                let tone = random.range(2_300, 4_300), pan = (paw % 2 == 0 ? -1 : 1) * random.range(0.2, 0.7), stop = end * random.range(0.8, 1)
                while at < stop {
                    let u = at / stop, level = (0.35 + 0.65 * u) * random.range(0.25, 0.9)
                    Synth.burst(&clip, &random, at: at, decay: 0.0006, low: 2_600, high: 10_000, level: level, pan: pan)
                    // The note falls as the claws lose their way.
                    Synth.ring(&clip, at: at, hertz: tone * (1.1 - 0.3 * u), decay: 0.0012, level: level * 0.30, pan: pan)
                    at += random.range(0.0016, 0.0042) * (1 + 0.5 * u)
                }
            }
        case .moss, .leaves, .snow:
            let low: Float = ground == .snow ? 350 : 280, high: Float = ground == .moss ? 1_500 : ground == .snow ? 3_600 : 3_000
            for _ in 0 ..< 170 {
                let at = end * powf(random.unit(), 0.8), u = at / end
                Synth.burst(&clip, &random, at: at + 0.001, decay: random.range(0.002, 0.009), low: random.range(low, low * 2.4), high: random.range(high * 0.6, high * 1.2),
                            level: random.range(0.06, 0.4) * sin(.pi * powf(u, 0.6)), pan: random.range(-0.7, 0.7), rise: 0.001)
            }
            if ground == .moss {
                for _ in 0 ..< 9 { Synth.ring(&clip, at: random.range(0.02, end), hertz: random.range(480, 1_100), decay: 0.006, level: 0.10, pan: random.range(-0.5, 0.5), drop: -0.4) }
            }
        }
        // They hold again, one after the other.
        for n in 0 ..< 4 {
            let level = random.range(0.4, 0.9) * (ground == .ice ? 1 : 0.6)
            Synth.grain(&clip, claws[random.index(claws.count)], at: end + Float(n) * random.range(0.006, 0.022), pitch: random.range(0.85, 1.2), decay: 0.003, low: 1_300, high: 9_000, level: level, pan: random.range(-0.6, 0.6))
        }
        Synth.burst(&clip, &random, at: end + 0.004, decay: 0.012, low: 180, high: 900, level: 1.1, pan: 0)
        clip.fadeEdges(head: 24, tail: 2_400)
        return clip.levelled(peak: 0.7)
    }
}

/// The voices that take too long to be made while the claws are waiting. Never modified after loading.
final class YearSounds: @unchecked Sendable {
    let tits, flutes, twitters, drums, hoots, answers: [[Float]]

    init(wood: [[Float]]) {
        let made = OSAllocatedUnfairLock(initialState: [[[Float]]](repeating: [], count: 6))
        DispatchQueue.concurrentPerform(iterations: 6) { kind in
            let all: [[Float]] = switch kind {
            case 0: (0 ..< 15).map(YearSynth.tit)
            case 1: (0 ..< 20).map(YearSynth.flutes)
            case 2: (0 ..< 20).map(YearSynth.twitter)
            case 3: (0 ..< 7).map { YearSynth.drum($0, wood: wood) }
            case 4: (0 ..< 4).map(YearSynth.hoot)
            default: (0 ..< 4).map(YearSynth.kewick)
            }
            made.withLock { $0[kind] = all }
        }
        let all = made.withLock { $0 }
        (tits, flutes, twitters, drums, hoots, answers) = (all[0], all[1], all[2], all[3], all[4], all[5])
    }
    /// Everything that is stored, for the checks.
    var all: [[Float]] { tits + drums + hoots + answers }
}

/// Decides what of all this is heard, where and when. The live conductor and the films both ask it.
struct YearLife {
    typealias V = SIMD3<Float>
    enum Bird: Int, CaseIterable, Sendable { case tit, blackbird, drum, owl }
    /// Whatever has takes that must not come back within a minute.
    enum Kind: Int { case tit, flute, twitter, drum, hoot, answer, creak, slide }

    private(set) var clock: Float = 0
    /// Until when somebody is speaking.
    private var taken: Float = 0
    private var heard = [Int: Float]()
    /// A bird on its perch, the phrases it still has in it and when the next is due.
    private var singer: (bird: Bird, place: V, left: Int)?
    private var birdWait: Float = 3, twigWait: Float = 2, litterWait: Float = 6, breathWait: Float = 0, chatterWait: Float = 24, scoldWait: Float = 0
    private var tree: Int?
    /// How long and hard it has been running, 0 to 1.
    private(set) var effort: Float = 0
    private var inwards = false

    var free: Bool { clock >= taken }
    mutating func taken(_ seconds: Float) { taken = max(taken, clock + seconds + 0.7) }
    /// A new run. Its breath is still that of the last one.
    mutating func forget() { (singer, tree, birdWait, taken) = (nil, nil, 3, clock) }

    /// It has other things to do than to pant or to chatter.
    mutating func hold() { (breathWait, chatterWait) = (max(breathWait, 0.2), max(chatterWait, 6)) }

    /// One of `count` takes that has not been heard for a minute. Nil if there is none: silence is better than an echo.
    mutating func take(_ kind: Kind, of count: Int, _ random: inout Noise) -> Int? {
        let first = random.index(count), base = kind.rawValue * 100
        guard let one = (0 ..< count).map({ (first + $0) % count }).first(where: { clock - heard[base + $0, default: -999] > 60 }) else { return nil }
        heard[base + one] = clock
        return one
    }

    /// How likely each bird is at this time of the year and the day, 0 to 1.
    static func share(_ bird: Bird, _ around: Surroundings) -> Float {
        let ease = Season.ease, hour = around.hour, early = around.year < 2 ? around.year + 4 : around.year
        func hill(_ x: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float { ease(a, b, x) * (1 - ease(c, d, x)) }
        let dry = (1 - 0.9 * around.rain) * (1 - 0.6 * around.gust), day = 1 - ease(0.35, 0.6, around.night)
        switch bird {
        // From the first mild days of January to the end of May, and a word now and then all year.
        case .tit: return dry * day * max(0.05, hill(early, 3.35, 3.8, 4.8, 5.3)) * (0.5 + 0.5 * hill(hour, 4.8, 6.5, 10, 13))
        // From the end of February until July, best at first and last light.
        case .blackbird: return dry * hill(early, 3.85, 4.15, 5.3, 5.55) * max(0.22 * day, hill(hour, 3.2, 4.2, 7.5, 9.5), hill(hour, 17, 18.5, 21, 22))
        // From January to April, in the morning.
        case .drum: return dry * day * hill(early, 3.5, 3.9, 4.5, 4.95) * (0.3 + 0.7 * hill(hour, 5, 6.5, 11, 14))
        // All the year in the dark. In autumn he claims his wood, and towards spring he courts. Rain silences him.
        case .owl: return dry * dry * (1 - around.wind * 0.5) * ease(0.55, 0.85, around.night) * max(0.30, hill(early, 2.0, 2.35, 2.9, 3.2), hill(early, 3.3, 3.6, 4.1, 4.5))
        }
    }

    static func about(_ ear: Ear, distance: Float, round: Float, higher: Float) -> V {
        let flat = simd_normalize(simd_cross(V(0, 1, 0), ear.right))
        return ear.place + (ear.right * sin(round) + flat * cos(round)) * distance + V(0, higher, 0)
    }

    mutating func scold(_ ear: Ear, _ wood: YearSounds, _ random: inout Noise) -> [Placed] {
        guard clock >= scoldWait else { return [] }
        scoldWait = clock + 20
        chatterWait = 40
        let sound = YearSynth.chatter(&random, cross: true)
        taken(Float(sound.count) / YearSynth.rate)
        return [Placed(voice: .own, sound: sound, place: ear.place, level: 0.30, own: true)]
    }

    mutating func advance(_ dt: Float, _ levels: MixLevels, ear: Ear, wood: YearSounds, random: inout Noise) -> [Placed] {
        clock += dt
        let around = levels.around, calm = levels.aloft == 0 && levels.ambience > 0.85
        if let tree, ear.tree == tree + 1 { singer?.place -= ear.foot } else if let tree, tree != ear.tree { singer = nil }
        tree = ear.tree
        var out = [Placed]()
        func put(_ voice: Placed.Voice, _ sound: [Float], _ place: V, _ level: Float) {
            out.append(Placed(voice: voice, sound: YearSynth.hazy(sound, around.fog), place: place, level: level * (1 - 0.55 * around.fog)))
        }

        // One bird at a time, for as many phrases as it has a mind to.
        birdWait -= dt
        bird: if birdWait <= 0 {
            let shares = Bird.allCases.map { Self.share($0, around) }, all = shares.reduce(0, +)
            if !calm || !free {
                birdWait = 0.3
            } else if let now = singer, now.left > 0, shares[now.bird.rawValue] > 0.03, (6 ... 46).contains(ear.distance(now.place)) {
                let found: [Float]?, level: Float, rest: Float
                switch now.bird {
                case .tit: (found, level, rest) = (take(.tit, of: wood.tits.count, &random).map { wood.tits[$0] }, 0.40, random.range(1.6, 4))
                case .blackbird:
                    var phrase: [Float]?
                    if let head = take(.flute, of: wood.flutes.count, &random), let tail = take(.twitter, of: wood.twitters.count, &random) {
                        phrase = YearSynth.blackbird(wood.flutes[head], wood.twitters[tail], &random)
                    }
                    (found, level, rest) = (phrase, 0.52, random.range(1.8, 4.5))
                case .drum: (found, level, rest) = (take(.drum, of: wood.drums.count, &random).map { wood.drums[$0] }, 0.58, random.range(5, 10))
                case .owl:
                    // Now and then it is she who answers.
                    let her = now.left % 2 == 0
                    found = her ? take(.answer, of: wood.answers.count, &random).map { wood.answers[$0] } : take(.hoot, of: wood.hoots.count, &random).map { wood.hoots[$0] }
                    (level, rest) = (her ? 0.40 : 0.60, random.range(4, 10))
                }
                guard let sound = found else {
                    // It has sung all it knows for now.
                    (singer, birdWait) = (nil, 2)
                    break bird
                }
                put(.call, sound, now.place, level)
                let long = Float(sound.count) / YearSynth.rate
                taken(long - 0.7)
                singer?.left -= 1
                birdWait = long + rest
            } else if all > 0.02 {
                var draw = random.unit() * max(1, all), chosen: Bird?
                for bird in Bird.allCases where chosen == nil {
                    if draw < shares[bird.rawValue] { chosen = bird } else { draw -= shares[bird.rawValue] }
                }
                if let bird = chosen {
                    let far: ClosedRange<Float> = bird == .tit ? 9 ... 16 : bird == .blackbird ? 13 ... 22 : 18 ... 28
                    // Ahead of the way, so that it is still there when it has sung.
                    singer = (bird, Self.about(ear, distance: random.range(far.lowerBound, far.upperBound), round: random.range(-2.2, 2.2), higher: random.range(8, 26)),
                              bird == .blackbird ? 3 + random.index(4) : 2 + random.index(3))
                    birdWait = random.range(0.2, 2.5)
                } else {
                    singer = nil
                    birdWait = random.range(2, 6)
                }
            } else {
                singer = nil
                birdWait = random.range(3, 6)
            }
        }

        // Bare twigs click and dead leaves rattle as long as there is wind to move them.
        let blown = max(levels.stirring, 0.12 * around.wind)
        twigWait -= dt * (0.25 + 2.2 * blown)
        if twigWait <= 0 {
            twigWait = random.range(0.7, 2.6)
            let bare = max(around.naked, around.winter) * (1 - around.pine), rattles = bare * max(0, around.oak - around.cherry) * (1 - around.wet) * 0.45
            if calm, random.unit() < bare * (1 - 0.6 * around.snow) {
                let leaves = random.unit() < rattles
                put(.small, leaves ? YearSynth.dead(&random) : YearSynth.twigs(&random),
                    Self.about(ear, distance: random.range(1.2, 6), round: random.range(-2.8, 2.8), higher: random.range(0.5, 5)), random.range(0.10, 0.22) * (0.6 + 0.7 * blown))
            } else if calm, around.night > 0.6, random.unit() < 0.16 {
                // At night a single one, well out in the wood.
                put(.small, YearSynth.twigs(&random), Self.about(ear, distance: random.range(8, 16), round: random.range(-2.8, 2.8), higher: random.range(-4, 2)), random.range(0.14, 0.26))
            }
        }

        // Somebody is about in the litter, as long as the floor is near enough and not white.
        litterWait -= dt
        if litterWait <= 0 {
            litterWait = random.range(7, 19)
            if calm, free, around.height < 24, around.snow < 0.3, around.rain < 0.3 {
                let place = Self.about(ear, distance: random.range(2, 6), round: random.range(-2.8, 2.8), higher: -min(around.height, ear.place.y + 6))
                put(.small, YearSynth.litter(&random), place, random.range(0.16, 0.30) * (0.5 + 0.5 * max(around.autumn, around.spring)))
            }
        }

        // It pants when it slows down after a hard stretch. While it runs the claws cover its breath.
        let pace = min(1, levels.haste)
        effort += (pace - effort) * (1 - exp(-dt / (pace > effort ? 9 : 5)))
        breathWait -= dt
        let eased = effort - pace
        if breathWait <= 0 {
            breathWait = 0.1
            if eased > 0.10, levels.ambience > 0.5, effort > 0.15 {
                inwards.toggle()
                let sound = YearSynth.breath(&random, inwards: inwards)
                out.append(Placed(voice: .own, sound: sound, place: ear.place, level: min(0.13, 0.30 * eased) * random.range(0.75, 1) * (inwards ? 0.7 : 1), own: true))
                breathWait = Float(sound.count) / YearSynth.rate + (inwards ? 0.02 : 0.05) + 0.10 * (1 - effort)
            }
        }

        // Now and then a word for itself.
        chatterWait -= dt
        if chatterWait <= 0 {
            if calm, free, eased < 0.1 {
                let sound = YearSynth.chatter(&random, cross: false)
                taken(Float(sound.count) / YearSynth.rate)
                out.append(Placed(voice: .own, sound: sound, place: ear.place, level: random.range(0.12, 0.19), own: true))
                chatterWait = random.range(38, 80)
            } else {
                chatterWait = 1
            }
        }
        return out
    }
}
