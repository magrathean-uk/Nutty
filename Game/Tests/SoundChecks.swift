import AVFAudio
import Foundation

/// Standalone PCM checks. The AUDIO_PROOF build also exercises the
/// player graph in offline mode without sending audio to the speakers.
///   xcrun swiftc -O -swift-version 6 -j 2 -parse-as-library \
///       Sources/{World,Climb,Paws,Oak,Renderer,WoodlandAudio}.swift \
///       Sources/{SampleRun,RunRecord}.swift Tests/{Replay,SoundChecks}.swift -o <out> && <out> Assets
/// The folder holds the wav files. Damaged copies go in a temporary folder that is then removed.
@main @MainActor
struct SoundChecks {
    static var checks = 0, failures = 0
    static func expect(_ condition: Bool, _ message: String, line: Int = #line) {
        checks += 1
        if !condition { failures += 1; print("FAIL line \(line): \(message)") }
    }

    static let clips = ["forest", "crack", "friction", "grip1", "grip2", "grip3", "grip4"]
    static let paws = [false, true]

    static func main() throws {
        guard CommandLine.arguments.count > 1, let real = Bundle(path: CommandLine.arguments[1]),
              clips.allSatisfy({ real.url(forResource: $0, withExtension: "wav") != nil }) else {
            print("usage: sound <folder with the wav files>"); exit(2)
        }
        let files = FileManager.default
        let scratch = files.temporaryDirectory.appendingPathComponent("nutty-sound-" + UUID().uuidString)
        defer { try? files.removeItem(at: scratch) }
        let empty = scratch.appendingPathComponent("empty"), damaged = scratch.appendingPathComponent("damaged")
        for folder in [empty, damaged] { try files.createDirectory(at: folder, withIntermediateDirectories: true) }
        for (n, clip) in clips.enumerated() {
            // Some are not audio at all, others stop just after the header.
            let start = try Data(contentsOf: real.url(forResource: clip, withExtension: "wav")!).prefix(60)
            try (n.isMultiple(of: 2) ? Data("not a sound".utf8) : start)
                .write(to: damaged.appendingPathComponent(clip + ".wav"))
        }

        try assets(real)
        surfaces()
        branchDistances()
        #if AUDIO_PROOF
        passages()
        #endif
        guard let recorded = SoundBank.load(real), let made = Bundle(path: empty.path).flatMap({ SoundBank.load($0) }),
              let rescued = Bundle(path: damaged.path).flatMap({ SoundBank.load($0) }),
              let again = SoundBank.load(real) else {
            print("FAIL: a sound bank did not load"); exit(1)
        }
        expect(all(recorded).map(samples) == all(again).map(samples), "the bank is not the same twice")
        expect(all(made).map(samples) == all(rescued).map(samples), "a damaged clip did not get its fallback")
        expect(samples(recorded.forest) != samples(made.forest), "the recorded forest was not used")
        expect(samples(recorded.collisions[1]) != samples(made.collisions[1]), "the recorded crack was not used")
        for (name, bank) in [("assets", recorded), ("fallback", made)] {
            inspect(name, bank, recorded: name == "assets")
            cues(name, bank)
            try runs(name, bank, Bark(real))
        }
        print("\(checks - failures)/\(checks) sound checks passed")
        if failures > 0 { try? files.removeItem(at: scratch); exit(1) }
    }

    // MARK: - Measures

    static func samples(_ buffer: AVAudioPCMBuffer) -> [[Float]] {
        (0 ..< Int(buffer.format.channelCount)).map {
            Array(UnsafeBufferPointer(start: buffer.floatChannelData![$0], count: Int(buffer.frameLength)))
        }
    }
    static func peak(_ x: some Sequence<Float>) -> Float { x.reduce(0) { max($0, abs($1)) } }
    static func rms(_ x: some Collection<Float>) -> Float {
        Float((x.reduce(0.0) { $0 + Double($1 * $1) } / Double(max(x.count, 1))).squareRoot())
    }
    static func decibels(_ a: Float, over b: Float) -> Float { 20 * log10(max(a, 1e-9) / max(b, 1e-9)) }
    /// Positive when the right ear is louder.
    static func lean(_ buffer: AVAudioPCMBuffer) -> Float {
        let x = samples(buffer)
        return decibels(rms(x[1]), over: rms(x[0]))
    }
    /// Rises with the share of high frequencies.
    static func brightness(_ x: [Float]) -> Float { rms(zip(x.dropFirst(), x).map { $0 - $1 }) / max(rms(x), 1e-9) }
    static func below(_ hertz: Float, _ x: [Float]) -> [Float] {
        let k = 1 - exp(-2 * Float.pi * hertz / 48_000)
        var y: Float = 0
        return x.map { y += k * ($0 - y); return y }
    }
    static func longestRun(_ x: some Sequence<Float>, where test: (Float) -> Bool) -> Int {
        var run = 0, longest = 0
        for value in x { run = test(value) ? run + 1 : 0; longest = max(longest, run) }
        return longest
    }
    static func windows(_ x: [Float], _ length: Int) -> [Float] {
        stride(from: 0, through: x.count - length, by: length).map { rms(x[$0 ..< $0 + length]) }
    }
    /// Greatest normalised correlation of two openings, within 2 ms of each other.
    static func likeness(_ a: [Float], _ b: [Float]) -> Float {
        var best: Float = 0
        for lag in -96 ... 96 {
            let x = a.dropFirst(max(lag, 0)).prefix(1_200), y = b.dropFirst(max(-lag, 0)).prefix(1_200)
            let dot = zip(x, y).reduce(Float(0)) { $0 + $1.0 * $1.1 }
            best = max(best, abs(dot) / (rms(x) * rms(y) * 1_200))
        }
        return best
    }

    static func grips(_ bank: SoundBank, right: Bool, growth: Int) -> [AVAudioPCMBuffer] {
        (0 ..< SoundBank.gripTakes).map { bank.grip(right: right, take: $0, growth: growth) }
    }
    static func contacts(_ bank: SoundBank) -> [AVAudioPCMBuffer] {
        paws.flatMap { right in SoundBank.growthLevels.indices.flatMap { grips(bank, right: right, growth: $0) } }
            + bank.scrapesLeft + bank.scrapesCentre + bank.scrapesRight + bank.collisions + bank.clears + [bank.finish]
    }
    static func all(_ bank: SoundBank) -> [AVAudioPCMBuffer] { [bank.forest, bank.lowAir, bank.highAir] + contacts(bank) }

    // MARK: - Files

    static func assets(_ bundle: Bundle) throws {
        for clip in clips {
            let file = try AVAudioFile(forReading: bundle.url(forResource: clip, withExtension: "wav")!)
            expect(file.processingFormat.sampleRate == 48_000, "\(clip) is not 48 kHz")
            guard let pcm = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length))
            else { expect(false, "\(clip) has no samples"); continue }
            try file.read(into: pcm)
            for channel in samples(pcm) {
                expect(longestRun(channel) { abs($0) > 0.9999 } < 3, "\(clip) is clipped")
            }
        }
    }

    // MARK: - Bank

    static func inspect(_ name: String, _ bank: SoundBank, recorded: Bool) {
        for buffer in all(bank) {
            let x = samples(buffer)
            expect(buffer.format.sampleRate == 48_000 && x.count == 2, "\(name): a buffer is not 48 kHz stereo")
            expect(x.allSatisfy { $0.allSatisfy(\.isFinite) }, "\(name): a sample is not finite")
            let top = max(peak(x[0]), peak(x[1]))
            expect(top <= 0.905 && top > 0.02, "\(name): a buffer peaks at \(top)")
        }
        for buffer in contacts(bank) {
            for x in samples(buffer) {
                expect(abs(x[0]) < 0.001 && abs(x[x.count - 1]) < 0.001, "\(name): a clip starts or ends with a click")
            }
        }
        for loop in [bank.forest, bank.lowAir, bank.highAir] {
            for x in samples(loop) {
                let level = windows(x, 2_400).sorted()
                expect(level[0] > 0.1 * level[level.count / 2], "\(name): a loop drops out")
                let steps = zip(x.dropFirst(), x).map { abs($0 - $1) }
                expect(abs(x[0] - x[x.count - 1]) <= peak(steps), "\(name): a loop jumps at its seam")
            }
        }
        // Synthetic crumbs of bark fall singly, so only the recording must have no gaps.
        for buffer in bank.scrapesCentre + bank.clears + (recorded ? bank.collisions : []) {
            let x = samples(buffer)[0], loud = peak(x) * 0.01
            let end = x.lastIndex { abs($0) > loud } ?? 0
            expect(longestRun(x[...end]) { abs($0) < 1e-5 } < 960, "\(name): a sound pauses")
        }

        var openings = [[Float]](), peaks = [Float](), leans = [Float]()
        for right in paws {
            let near = right ? 1 : 0
            for (bare, mossy) in zip(grips(bank, right: right, growth: 0), grips(bank, right: right, growth: 2)) {
                let x = samples(bare)[near], soft = samples(mossy)[near]
                let top = peak(x)
                peaks.append(top)
                openings.append(x)
                let onset = x.firstIndex { abs($0) > 0.1 * top }!, summit = x.firstIndex { abs($0) == top }!
                expect(onset < 144, "\(name): a grip starts after \(onset) samples")
                expect(summit < 1_440, "\(name): a grip peaks after \(summit) samples")
                let release = peak(x[2_050 ..< 4_400]) / top
                expect(release > 0.02 && release < 0.7, "\(name): a release is \(release) of its catch")
                expect(x.count < 5_760, "\(name): a grip outlasts the 140 ms between contacts")
                expect(peak(soft) < 0.8 * top, "\(name): moss does not soften a grip")
                expect(brightness(soft) < 0.85 * brightness(x), "\(name): moss does not dull a grip")
            }
            for growth in SoundBank.growthLevels.indices {
                for grip in grips(bank, right: right, growth: growth) {
                    let toward = right ? lean(grip) : -lean(grip)
                    leans.append(toward)
                    expect(toward > 2 && toward < 10, "\(name): a paw leans \(toward) dB")
                }
            }
        }
        expect(peaks.max()! / peaks.min()! > 1.4, "\(name): every strike is equally strong")
        var alike: Float = 0
        for i in openings.indices { for j in 0 ..< i { alike = max(alike, likeness(openings[i], openings[j])) } }
        expect(alike < 0.8, "\(name): two grips are \(alike) alike")

        for (left, right) in zip(bank.scrapesLeft, bank.scrapesRight) {
            expect(lean(left) < -5 && lean(right) > 5, "\(name): a scrape is on the wrong side")
            expect(abs(lean(left) + lean(right)) < 0.1, "\(name): the scrapes are not balanced")
        }
        for scrape in bank.scrapesCentre {
            expect(abs(lean(scrape)) < 0.1, "\(name): a central scrape leans")
            let x = samples(scrape)[0]
            expect(rms(below(150, x)) < 0.3 * rms(x), "\(name): a scrape is mostly rumble")
        }
        let bytes = all(bank).reduce(0) { $0 + Int($1.frameLength) * 8 }
        let contactBytes = contacts(bank).reduce(0) { $0 + Int($1.frameLength) * 8 }
        expect(contactBytes < 9_000_000, "\(name): the contacts take \(contactBytes) bytes")
        print("\(name): grip peaks \(peaks.min()!) to \(peaks.max()!), lean \(leans.min()!) to \(leans.max()!) dB,",
              "most alike \(alike), bank \(bytes / 1_000) kB of which contacts \(contactBytes / 1_000) kB")
    }

    // MARK: - Choices

    static func cues(_ name: String, _ bank: SoundBank) {
        directions(name,bank)
        var first = ContactCues(seed: 5), second = ContactCues(seed: 5)
        var recent: [[AVAudioPCMBuffer]] = [[], []], volumes = [Float](), heard = Set<ObjectIdentifier>()
        for n in 0 ..< 4_000 {
            let right = n % 2 == 1, now = Double(n) * 0.14
            guard let cue = first.cue(right ? .right : .left, ContactSurface(), at: now, speed: 1, from: bank),
                  let same = second.cue(right ? .right : .left, ContactSurface(), at: now, speed: 1, from: bank) else {
                expect(false, "\(name): a grip is missing"); return
            }
            expect(cue.buffer === same.buffer && cue.volume == same.volume, "\(name): one seed gives two climbs")
            expect(!recent[n % 2].contains { $0 === cue.buffer }, "\(name): a grip repeats too soon")
            recent[n % 2] = (recent[n % 2] + [cue.buffer]).suffix(ContactCues.memory)
            heard.insert(ObjectIdentifier(cue.buffer))
            volumes.append(cue.volume)
        }
        expect(heard.count == 2 * SoundBank.gripTakes, "\(name): only \(heard.count) grips are used")
        expect(volumes.max()! < 0.34 && volumes.min()! > 0.2, "\(name): grip volume leaves its range")

        for (moss, share) in [(0, 0), (0.25, 0.5), (0.5, 1), (0.75, 1.5), (1, 2)] as [(Float, Float)] {
            var chooser = ContactCues(seed: 9), sum: Float = 0
            for n in 0 ..< 2_000 {
                guard let cue = chooser.cue(.left, ContactSurface(moss: moss), at: Double(n), speed: 1, from: bank),
                      let level = SoundBank.growthLevels.indices.first(where: { growth in
                          grips(bank, right: false, growth: growth).contains { $0 === cue.buffer }
                      }) else { expect(false, "\(name): a mossy grip is missing"); return }
                sum += Float(level)
            }
            expect(abs(sum / 2_000 - share) < 0.06, "\(name): moss \(moss) sounds like level \(sum / 2_000)")
        }

        var chooser = ContactCues(seed: 3)
        for (n, (side, bankSide)) in [(-1, bank.scrapesLeft), (0, bank.scrapesCentre), (1, bank.scrapesRight)].enumerated() {
            let cue = chooser.cue(.scrape, ContactSurface(side: Float(side)), at: Double(n), speed: 1, from: bank)
            expect(cue.map { cue in bankSide.contains { $0 === cue.buffer } } == true, "\(name): scrape \(side) is misplaced")
        }
        for (n, contact) in [Contact.left, .right, .scrape, .clear, .finish, .collision].enumerated() {
            let cue = chooser.cue(contact, ContactSurface(), at: 10 + Double(n), speed: 1, from: bank)
            let cracks = cue.map { cue in bank.collisions.contains { $0 === cue.buffer } }
            expect(cracks == (contact == .collision), "\(name): \(contact) has the wrong sound")
        }
        expect(chooser.cue(.collision, ContactSurface(), at: 15.1, speed: 1, from: bank) == nil, "\(name): a collision doubles")
    }

    static func directions(_ name:String,_ bank:SoundBank) {
        func choose(_ kind:Contact, side:Float, strength:Float=1, seed:UInt64=45) -> ContactCues.Cue {
            var picker = ContactCues(seed:seed)
            return picker.cue(kind,.init(side:side,strength:strength),at:0,speed:1,from:bank)!
        }
        for contact in [Contact.collision,.clear] {
            var tones = Set<ObjectIdentifier>()
            var leanRange = [Float]()
            for seed:UInt64 in 1...12 {
                let left = choose(contact,side:-0.8,seed:seed), right = choose(contact,side:0.8,seed:seed)
                let mid = choose(contact,side:0,seed:seed)
                let l = samples(left.buffer), r = samples(right.buffer)
                let db = lean(right.buffer)
                tones.insert(ObjectIdentifier(right.buffer))
                leanRange.append(db)
                expect(db>2.9 && db<11,"\(name) \(contact) off-axis level \(db) dB")
                expect(l[0]==r[1] && l[1]==r[0],"\(name) \(contact) does not mirror")
                expect(abs(lean(mid.buffer))<0.01,"\(name) \(contact) off centre")
                expect(left.volume==right.volume,"\(name) \(contact) changes loudness between sides")
            }
            expect(tones.count==2,"\(name) \(contact) should have two variations on each side")
            let loud = choose(contact,side:0.7), soft = choose(contact,side:0.7,strength:0.4)
            expect(loud.buffer===soft.buffer && soft.volume<0.6*loud.volume,"\(name) \(contact) ignored intensity")
            print(name,contact,"directional difference dB",leanRange.min()!,leanRange.max()!)
        }
    }

    /// Direct left, centre and right contacts plus an opening with wood on
    /// both sides. Let the solver decide which event actually occurred.
    static func branchDistances() {
        func probe(_ angle:Float,_ extra:[Float]=[]) -> (Contact,ContactSurface) {
            func bough(_ a:Float)->Limb {Limb(height:3.6,angle:a,halfWidth:0.15,radius:0.14)}
            var run = Climb(limbs:[bough(angle)],sideLimbs:extra.map(bough))
            run.start()
            for _ in 0..<480 {
                for c in run.step(steer:0) where c == .collision || c == .clear {
                    return (c,ContactSurface(c,in:run) {_,_ in fatalError("Branch read a paw surface")})
                }
            }
            fatalError("No branch result")
        }
        let centre = probe(0)
        expect(centre.0 == .collision && centre.1.side==0 && centre.1.strength>0.99,"Full centred contact")
        for sign:Float in [-1,1] {
            let hit = probe(sign*0.13)
            expect(hit.0 == .collision && sign*hit.1.side>0.4 && hit.1.strength>0.99,"Body contact direction")
            let near = probe(sign*0.35), far = probe(sign*1.4)
            let wrap = probe(sign*(0.35-2*Float.pi))
            let both = probe(sign*0.35,[-sign*0.35])
            let other = probe(sign*1.4,[-sign*0.35])
            expect(near.0 == .clear && sign*near.1.side>0.99,"Closest edge")
            expect(far.0 == .clear && far.1.strength<0.5*near.1.strength,"Distant edge")
            expect(abs(near.1.strength-wrap.1.strength)<0.0001 && sign*wrap.1.side>0.99,"Pass across angular seam")
            expect(abs(both.1.side)<0.001,"Matched edges should balance")
            expect(sign*other.1.side < -0.6,"Closer side branch should dominate")
        }
    }

    static func surfaces() {
        expect(ContactSurface(strength:.nan).strength==0 && ContactSurface(strength:3).strength==1,"Intensity range")
        expect(ContactSurface() == ContactSurface(moss: 0, side: 0), "the default surface is not bare and central")
        expect(ContactSurface(moss: 4, side: -3) == ContactSurface(moss: 1, side: -1), "a surface is not clamped")
        expect(ContactSurface(moss: .nan, side: .infinity) == ContactSurface(), "a surface is not finite")

        // Brushes past both edges of the first limb, and compares with where the limb really is.
        var leftward = 0, rightward = 0
        for steer in [Float(-0.75), 0.75] {
            for turn in 10 ..< 130 {
                var run = Climb()
                run.start()
                for tick in 0 ..< 700 where run.phase == .climbing {
                    for contact in run.step(steer: tick >= 60 && tick < 60 + turn ? steer : 0) {
                        var asked: Climb.Hold?
                        let surface = ContactSurface(contact, in: run) { asked = .init(height: $1, angle: $0); return 0.3 }
                        switch contact {
                        case .left: expect(asked == run.leftHold && surface.moss == 0.3, "the left paw reads the wrong bark")
                        case .right: expect(asked == run.rightHold && surface.moss == 0.3, "the right paw reads the wrong bark")
                        case .scrape where abs(run.height - 3.6) < 0.4 && abs(run.angle) < 1:
                            let right = Course.limbs[0].angle > run.angle
                            if right { rightward += 1 } else { leftward += 1 }
                            expect(right ? surface.side > 0.7 : surface.side < -0.7, "a scrape at \(run.angle) sounds from \(surface.side)")
                        default: expect(asked == nil, "\(contact) reads the bark")
                        }
                    }
                }
            }
        }
        expect(leftward > 0 && rightward > 0, "scrapes seen: \(leftward) left, \(rightward) right")
    }

    // MARK: - Whole climbs, through the exporter's own mixer

    static func runs(_ name: String, _ bank: SoundBank, _ bark: Bark) throws {
        expect(bark.complete, "missing growth map")
        for (route, steer) in [("winning", traceSteer), ("graze",grazeSteer), ("impact", { _ in 0 })] as [(String, (Int) -> Float)] {
            var run = Climb(), hits = [Replay.Hit](), motion = [Passage]()
            run.start()
            var tick = 0
            while run.phase == .climbing && tick < 2_400 {
                motion.append(Passage(run))
                for contact in run.step(steer: steer(tick)) {
                    let surface = ContactSurface(contact, in:run, growth:bark.growth)
                    hits.append(.init(tick: tick + 1, contact: contact, surface: surface))
                }
                tick += 1
            }
            motion.append(Passage(run))
            expect(run.phase == (route == "impact" ? .impact : .summit), "\(route) ended as \(run.phase)")

            if route == "winning" {
                let plants = hits.filter { $0.contact == .left || $0.contact == .right }
                let moss = plants.filter { $0.surface.moss > 0.5 }.count
                print("Winning grip locations on strong moss",moss,"of",plants.count)
                expect(moss > 0 && moss < plants.count, "both hard and cushioned grips must be exercised")
            }
            let count = tick * 400 + 33_600
            let sound = try Replay.mix(hits, motion, count: count, bank: bank)
            let again = try Replay.mix(hits, motion, count: count, bank: bank)
            #if AUDIO_PROOF
            if route=="winning" && name=="assets" {
                try airBalance(bank)
                try ambientContinuity(bank)
            }
            try graph(route:name+" "+route,bank:bank,motion:motion,hits:hits,mix:sound)
            #endif
            let x = samples(sound.track)
            expect(x == samples(again.track), "\(name) \(route): the replay is not repeatable")
            expect(sound.cues.count == hits.count, "\(name) \(route): \(hits.count - sound.cues.count) contacts are silent")
            expect(sound.peak < 1, "\(name) \(route): the mix peaks at \(sound.peak)")
            // Skips the opening fade and the closing one.
            let middle = x.map { Array($0[48_000 ..< count - 2_400]) }
            for channel in middle {
                let level = windows(channel, 2_400).sorted()
                expect(level[0] > 0.12 * level[level.count / 2], "\(name) \(route): the mix drops out")
            }
            let balance = decibels(rms(middle[1]), over: rms(middle[0]))
            expect(abs(balance) < 3, "\(name) \(route): the mix leans \(balance) dB")
            for (n, item) in sound.cues.enumerated() where item.cue.voice == .grips {
                let later = sound.cues[(n + 1)...].filter { $0.cue.voice == .grips }.dropFirst(5).first
                expect(later.map { $0.start >= item.start + Int(item.cue.buffer.frameLength) } ?? true,
                       "\(name) \(route): a grip is cut off")
            }
            let times = sound.cues.filter { $0.cue.voice == .grips }.map(\.start)
            let gaps = zip(times.dropFirst(), times).map { ($0 - $1) / 48 }
            print("\(name) \(route): \(hits.count) contacts, grips \(gaps.min() ?? 0) to \(gaps.max() ?? 0) ms apart,",
                  "peak \(sound.peak), balance \(balance) dB")
        }
    }
}
