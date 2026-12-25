import AVFoundation
import Foundation

/// The sound of the fire on the squirrel, of a burning clot on the bark and of a limb that bursts.
///
/// There is no recording of a fire, so all of it is made here from what is known of flames: a dull roar that flutters,
/// and gas that breaks out of hair, bark and resin in pops of every size, a few big ones and very many small. The
/// hard edge of a pop is cut from the recorded wood. Pops are made anew each time, so none comes back.
enum EmberSynth {
    static let rate = Float(SoundBank.sampleRate)

    /// A slow wandering about 0, as strong as 1 most of the time.
    private static func wander(_ noise: inout Noise, _ count: Int, _ hertz: Float) -> [Float] {
        var one = LowPass(hertz), two = one
        // Lets the filters fill first.
        for _ in 0 ..< Int(rate / hertz) { _ = two.process(one.process(noise.next())) }
        let x = (0 ..< count).map { _ in two.process(one.process(noise.next())) }
        let size = (x.reduce(Float(0)) { $0 + $1 * $1 } / Float(max(1, count))).squareRoot()
        return x.map { min(2, max(-2, $0 / max(size, 1e-9))) }
    }
    private static func loop(_ seed: UInt64, seconds: Float, _ side: (inout Noise, Int) -> [Float]) -> Clip {
        var noise = Noise(seed: seed)
        let count = Int((seconds + 0.6) * rate), left = side(&noise, count), right = side(&noise, count)
        return Synth.rounded(Clip(left: left, right: right).loopable(fade: Int(0.6 * rate)), rms: SoundBank.bedLevel)
    }
    /// Flames that stand about the body. Deep, and with enough above 200 Hz to be heard from a phone.
    static func roar() -> Clip {
        loop(17_001, seconds: 17.9) { noise, count in
            let slow = wander(&noise, count, 3.5), quick = wander(&noise, count, 10)
            var deep = Band(50, 190), body = Band(170, 620), edge = Band(500, 1_500)
            return (0 ..< count).map { i in
                let puff = exp(0.34 * slow[i] + 0.36 * quick[i])
                return deep.process(noise.next()) * exp(0.3 * slow[i]) * 1.5 + body.process(noise.next()) * puff * 1.5 + edge.process(noise.next()) * puff * puff * 0.28
            }
        }
    }
    /// Flames torn by the air of the run and of a leap: brighter, and flapping.
    static func flare() -> Clip {
        loop(17_002, seconds: 13.3) { noise, count in
            let slow = wander(&noise, count, 5), quick = wander(&noise, count, 21)
            var body = Band(280, 1_100), edge = Band(900, 3_400)
            return (0 ..< count).map { i in
                let flap = exp(0.26 * slow[i] + 0.44 * quick[i])
                return body.process(noise.next()) * flap * 1.4 + edge.process(noise.next()) * flap * flap * 0.36
            }
        }
    }

    /// One pop. A small one is a tick of a fifth of a millisecond, a big one has a body and may spit after it.
    private static func pop(_ clip: inout Clip, _ noise: inout Noise, _ wood: [[Float]], at: Float, size: Float, pan: Float = 0) {
        Synth.burst(&clip, &noise, at: at, decay: noise.range(0.0002, 0.0007) + 0.0022 * size * size, low: noise.range(900, 3_200) * (1 - 0.6 * size),
                    high: noise.range(5_000, 11_000) - 3_000 * size, level: 0.16 + 1.1 * size, pan: pan)
        guard size > 0.22 else { return }
        Synth.grain(&clip, wood[noise.index(wood.count)], at: at, pitch: noise.range(1.7, 2.9) - 0.7 * size, decay: 0.002 + 0.004 * size, low: 500, high: 7_000, level: 0.9 * size, pan: pan)
        Synth.ring(&clip, at: at, hertz: noise.range(620, 1_900) * (1.2 - 0.5 * size), decay: 0.0015 + 0.003 * size, level: 0.4 * size, pan: pan, drop: 0.3)
        guard size > 0.5, noise.unit() < 0.5 else { return }
        // Resin boils out of the hole.
        var t = at + noise.range(0.004, 0.02)
        let end = t + noise.range(0.04, 0.16)
        while t < end {
            Synth.burst(&clip, &noise, at: t, decay: noise.range(0.0006, 0.002), low: 2_600, high: 8_500, level: noise.range(0.06, 0.24) * (end - t) / 0.16, pan: pan)
            t += noise.range(0.0012, 0.005)
        }
    }
    /// Many small and few big, as they are counted at a real fire.
    private static func size(_ noise: inout Noise) -> Float { min(1, 0.055 * powf(max(0.004, noise.unit()), -0.62)) }

    /// A handful of pops that set each other off. As loud as its own biggest one.
    static func crackle(_ noise: inout Noise, wood: [[Float]]) -> [Float] {
        var clip = Clip(seconds: 0.85), at: Float = 0.001
        for _ in 0 ..< 2 + noise.index(15) {
            pop(&clip, &noise, wood, at: at, size: size(&noise))
            // Close together at times, and then a gap.
            at += noise.unit() < 0.7 ? noise.range(0.001, 0.022) : noise.range(0.03, 0.11)
            if at > 0.55 { break }
        }
        return ended(clip.left, Int((at + 0.26) * rate), top: nil)
    }
    /// A drop or a flake in the flames.
    static func sizzle(_ noise: inout Noise) -> [Float] { steam(&noise, seconds: noise.range(0.12, 0.42), rise: 0.006) }
    /// Water on what glows: a hiss that spits and dies away.
    static func steam(_ noise: inout Noise, seconds: Float, rise: Float = 0.03) -> [Float] {
        let count = Int(seconds * rate), shake = wander(&noise, count, 32)
        var band = Band(noise.range(1_700, 2_600), noise.range(6_500, 9_000)), soft = LowPass(9_500)
        let x = (0 ..< count).map { i -> Float in
            let t = Float(i) / rate, u = t / seconds
            return soft.process(band.process(noise.next())) * min(1, t / rise) * exp(-2.6 * u) * (1 - u) * exp(0.5 * shake[i])
        }
        return ended(x, count, top: 0.9)
    }
    /// The last flames flap, one weaker and later than the other.
    static func flutter(_ noise: inout Noise) -> [Float] {
        var x = [Float](repeating: 0, count: Int(1.25 * rate)), at: Float = 0.004, gap = noise.range(0.055, 0.075), level: Float = 1
        while at < 1.02 {
            let long = noise.range(0.045, 0.085), first = Int(at * rate), count = min(Int(long * rate), x.count - first)
            var body = Band(150, noise.range(600, 1_000)), edge = Band(800, 2_600)
            for i in 0 ..< count {
                let swell = powf(sin(.pi * powf(Float(i) / Float(count), 0.6)), 1.5), value = noise.next()
                x[first + i] += (body.process(value) * 1.8 + edge.process(value) * 0.45) * swell * level
            }
            at += gap * noise.range(0.8, 1.25)
            gap *= 1.17
            level *= noise.range(0.80, 0.95)
        }
        return ended(x, x.count, top: 0.9)
    }
    /// A burnt hair that cools: one tick, now and then two.
    static func tick(_ noise: inout Noise) -> [Float] {
        var clip = Clip(seconds: 0.09)
        for n in 0 ..< (noise.unit() < 0.25 ? 2 : 1) {
            let at = 0.001 + Float(n) * noise.range(0.012, 0.05)
            Synth.burst(&clip, &noise, at: at, decay: noise.range(0.0002, 0.0006), low: 2_000, high: 9_000, level: noise.range(0.5, 1))
            Synth.ring(&clip, at: at, hertz: noise.range(2_600, 5_600), decay: noise.range(0.0006, 0.0016), level: 0.35)
        }
        return ended(clip.left, clip.count, top: 0.9)
    }

    /// A limb goes up in embers: the thud of the gas, then a spray that flies off to both sides and rains down behind.
    /// `strength` runs from 0 to 1 and makes it fuller, not only louder.
    static func burst(_ noise: inout Noise, strength: Float, wood: [[Float]]) -> Clip {
        var clip = Clip(seconds: Double(0.75 + 0.45 * strength))
        let end = Float(clip.count) / rate - 0.12
        // After both snaps of the crack, when its wood has stopped ringing. The gas takes that long to catch.
        let at = noise.range(0.088, 0.102)
        Synth.burst(&clip, &noise, at: at, decay: 0.05 + 0.03 * strength, low: 110, high: noise.range(520, 720), level: 1.5 + 1.1 * strength, rise: 0.014)
        Synth.ring(&clip, at: at, hertz: noise.range(82, 104), decay: 0.055, level: 0.5 + 0.4 * strength, drop: 0.5)
        Synth.burst(&clip, &noise, at: at + 0.01, decay: 0.09, low: 700, high: 3_800, level: 0.40 + 0.35 * strength, rise: 0.03)
        for _ in 0 ..< 60 + Int(90 * strength) {
            let u = noise.unit(), t = at + 0.01 + (end - at) * powf(u, 1.7), side: Float = noise.unit() < 0.5 ? -1 : 1
            pop(&clip, &noise, wood, at: t, size: size(&noise) * (1 - 0.6 * u), pan: side * noise.range(0.1, 0.4 + 0.6 * u))
        }
        clip = clip.firm(2.6)
        clip.fadeEdges(head: 24, tail: 4_800)
        return clip.levelled(peak: loudest * (0.50 + 0.50 * strength))
    }
    /// Of a burst after many others. It comes on top of the crack.
    static let loudest: Float = 0.24

    // MARK: - The squirrel, afterwards

    /// It shakes the soot out of its coat: some eight turns of the skin, quick and then slower.
    static func shake(_ noise: inout Noise) -> [Float] {
        let seconds = noise.range(0.50, 0.62), count = Int(seconds * rate)
        var fur = Band(700, 4_600), skin = Band(160, 520), turn: Float = 0
        let x = (0 ..< count).map { i -> Float in
            let u = Float(i) / Float(count)
            turn += 2 * .pi * (17 - 6 * u) / rate
            let slap = powf(0.5 + 0.5 * sin(turn), 2.4), value = noise.next()
            return (fur.process(value) * slap + skin.process(value) * slap * slap * 0.8) * powf(sin(.pi * powf(u, 0.6)), 0.7)
        }
        return ended(x, count, top: 0.9)
    }
    /// One small sneeze: two quick breaths in, and out it goes.
    static func sneeze(_ noise: inout Noise) -> [Float] {
        var clip = Clip(seconds: 0.62)
        for (at, long, level) in [(0.004, 0.055, 0.16), (0.085, 0.085, 0.24)] as [(Float, Float, Float)] {
            var nose = Band(2_200, 6_000)
            let first = Int(at * rate), count = Int(long * rate)
            for i in 0 ..< count { clip.left[first + i] += nose.process(noise.next()) * powf(sin(.pi * powf(Float(i) / Float(count), 1.5)), 2) * level }
        }
        let out = noise.range(0.205, 0.225), voice = noise.range(1_500, 1_900)
        Synth.ring(&clip, at: out - 0.004, hertz: voice, decay: 0.012, level: 0.30, drop: 0.5)
        Synth.burst(&clip, &noise, at: out, decay: 0.030, low: 1_300, high: 7_500, level: 1.6, rise: 0.0025)
        Synth.burst(&clip, &noise, at: out + 0.004, decay: 0.045, low: 450, high: 1_900, level: 0.7, rise: 0.006)
        return ended(clip.left, clip.count, top: 0.9)
    }

    /// Cut to length and faded at both ends. `top` is the new peak, or nil to keep every size as it is.
    private static func ended(_ x: [Float], _ count: Int, top: Float?) -> [Float] {
        let part = Array(x.prefix(max(1, min(x.count, count))))
        var clip = Clip(left: part, right: part)
        clip.fadeEdges(head: 24, tail: 720)
        let peak = clip.peak
        return top.map { YearSynth.levelled(clip.left, $0) } ?? (peak > 0.9 ? YearSynth.levelled(clip.left) : clip.left)
    }
}

extension Surroundings {
    /// So near a clot of burning resin is heard, in metres up the trunk.
    static let clotReach: Float = 4

    /// The fire on the squirrel, and the nearest clot that still lies on the bark.
    mutating func burn(_ blaze: Blaze, finds: [Find], height: Float, angle: Float) {
        (heat, flames, embers) = (blaze.heat, blaze.left, blaze.embers)
        clot = finds.filter { $0.kind == .fireball && (-0.9 ... Self.clotReach).contains($0.height - height) }
            .min { abs($0.height - height) < abs($1.height - height) }
            .map { Course.radial($0.angle) * (Course.radius + 0.05) + SIMD3(0, $0.height, 0) }
    }
    /// Bark, birds and wind draw back by 4 dB from a full fire.
    var aside: Float { 1 - 0.37 * heat }
}

/// Decides which of the small sounds of a fire is heard, where and when. The two loops of the flames and the catch are
/// the mix's and the cues' own. The live conductor and the films both ask it.
struct FireLife {
    typealias V = SIMD3<Float>
    /// Limbs burst since it caught.
    private(set) var row = 0
    private var burning = false, fluttered = false
    /// Seconds since the last flame, and what is still to come.
    private var out: Float = .infinity, shaken = true, sneezed = true
    private var popWait: Float = 0, dropWait: Float = 0, tickWait: Float = 0, clotWait: Float = 0
    /// The squirrel is busy with the fire and with itself, so it neither pants nor chatters.
    var busy: Bool { burning || out < 3.4 }

    /// A limb bursts while it burns. Each in a row is stronger than the one before, up to the sixth.
    mutating func burst(side: Float, wood: [[Float]], format: AVAudioFormat, _ random: inout Noise) -> ContactCues.Cue? {
        row += 1
        // The crackle makes way for it.
        popWait = max(popWait, 0.14)
        let strength = min(1, Float(row - 1) / 5)
        return EmberSynth.burst(&random, strength: strength, wood: wood).buffer(format).map { ContactCues.Cue(buffer: $0, volume: 1, voice: .embers, side: 0.5 * side) }
    }

    /// Something that goes with the head, `right`, `up` and `behind` it in metres.
    private func own(_ voice: Placed.Voice, _ sound: [Float], _ ear: Ear, _ beside: V, _ level: Float) -> Placed {
        Placed(voice: voice, sound: sound, place: ear.point(beside), level: level, own: true, beside: beside)
    }

    mutating func advance(_ dt: Float, _ levels: MixLevels, ear: Ear, wood: [[Float]], _ random: inout Noise) -> [Placed] {
        let around = levels.around, falling = max(around.rain, 0.8 * around.snowing), water = max(falling, 0.6 * around.snow, 0.4 * around.wet)
        var made = [Placed]()
        func beside(_ near: Float, _ far: Float) -> V {
            let round = random.range(-.pi, .pi), distance = random.range(near, far)
            return V(sin(round), random.range(-0.7, 0.5), cos(round)) * distance
        }

        if around.flames > 0 {
            if !burning { (burning, row, popWait) = (true, 0, 0.16) }
            (out, shaken, sneezed) = (.infinity, false, false)
            let pace = min(1, levels.haste)
            popWait -= dt * (0.5 + 0.5 * around.heat)
            if popWait <= 0 {
                popWait = random.unit() < 0.3 ? random.range(0.03, 0.09) : random.range(0.10, 0.36 - 0.12 * pace)
                let sound = EmberSynth.crackle(&random, wood: wood)
                // Small ones by the ear, and others all round. Some fly off and stay behind.
                let near = random.unit() < 0.6, place = near ? beside(0.08, 0.35) : beside(0.5, 1.6), level = (near ? random.range(0.20, 0.42) : random.range(0.26, 0.42)) * (0.35 + 0.65 * around.heat)
                made.append(random.unit() < 0.25 ? Placed(voice: .spark, sound: sound, place: ear.point(place), drift: V(0, -1.5, 0), level: level) : own(.spark, sound, ear, place, level))
            }
            // Drops and flakes that fall into the flames.
            dropWait -= dt * falling
            if dropWait <= 0 {
                dropWait = random.range(0.18, 0.75)
                if falling > 0.1 { made.append(own(.spark, EmberSynth.sizzle(&random), ear, beside(0.1, 0.5), random.range(0.07, 0.17))) }
            }
            if around.flames > 1.2 { fluttered = false }
            if around.flames < 0.95 && !fluttered {
                fluttered = true
                made.append(own(.flame, EmberSynth.flutter(&random), ear, V(0, 0, 0.12), 0.30))
            }
            return made
        }

        if burning {
            (burning, fluttered, out, tickWait) = (false, false, 0, 0.25)
            // Longer in rain and in snow.
            made.append(own(.flame, EmberSynth.steam(&random, seconds: 0.7 + 2.0 * water), ear, V(0.05, 0, 0.12), 0.15 + 0.09 * water))
        }
        if out < 8 {
            out += dt
            tickWait -= dt
            // Close together at first, then ever further apart.
            if tickWait <= 0, out < 6 {
                tickWait = random.range(0.05, 0.24) * (1 + 1.1 * out)
                made.append(own(.spark, EmberSynth.tick(&random), ear, beside(0.05, 0.3), random.range(0.05, 0.13) * (1 - out / 8)))
            }
            // Not in the air, where it needs all four paws.
            if !shaken, out > 1.25, levels.aloft == 0 {
                shaken = true
                made.append(own(.own, EmberSynth.shake(&random), ear, V(0, 0, 0.10), 0.26))
            } else if shaken, !sneezed, out > 2.3, levels.aloft == 0 {
                sneezed = true
                made.append(own(.own, EmberSynth.sneeze(&random), ear, V(0, 0.02, -0.06), 0.34))
            }
        }

        if let clot = around.clot, levels.aloft == 0 {
            clotWait -= dt
            if clotWait <= 0 {
                clotWait = random.range(0.09, 0.42)
                let far = min(1, ear.distance(clot) / (Surroundings.clotReach + 0.4))
                made.append(Placed(voice: .spark, sound: EmberSynth.crackle(&random, wood: wood), place: clot, level: random.range(0.12, 0.22) * (1 - far * far)))
            }
        }
        return made
    }
}
