import AVFAudio
import Foundation

/// Standalone PCM checks. The AUDIO_PROOF build also exercises the
/// player graph in offline mode without sending audio to the speakers.
///   xcrun swiftc -O -swift-version 6 -j 2 -parse-as-library \
///       Sources/{World,Climb,Paws,Oak,FindModels,Flight,Ascent,Forest,Renderer,WoodlandAudio}.swift \
///       Sources/{SampleRun,RunRecord}.swift Tests/{Replay,SoundChecks}.swift -o <out> && <out> Assets
/// The folder holds the wav files. Damaged copies go in a temporary folder that is then removed.
@main @MainActor
struct SoundChecks {
    static var checks = 0, failures = 0
    static func expect(_ condition: Bool, _ message: String, line: Int = #line) {
        checks += 1
        if !condition { failures += 1; print("FAIL line \(line): \(message)") }
    }

    static let clips = ["forest", "crack", "friction", "grip1", "grip2", "grip3", "grip4", "claws", "leaves", "creak", "birds", "robin", "bee", "needles", "dawn", "snow"]
    static let paws = [false, true]
    /// A loop may be packed, and everything else is plain.
    static func file(_ clip: String, _ bundle: Bundle) -> URL? {
        ["m4a", "wav"].lazy.compactMap { bundle.url(forResource: clip, withExtension: $0) }.first
    }

    static func main() throws {
        guard CommandLine.arguments.count > 1, let real = Bundle(path: CommandLine.arguments[1]),
              clips.allSatisfy({ file($0, real) != nil }) else {
            print("usage: sound <folder with the sound files>"); exit(2)
        }
        let files = FileManager.default
        let scratch = files.temporaryDirectory.appendingPathComponent("nutty-sound-" + UUID().uuidString)
        defer { try? files.removeItem(at: scratch) }
        let empty = scratch.appendingPathComponent("empty"), damaged = scratch.appendingPathComponent("damaged")
        for folder in [empty, damaged] { try files.createDirectory(at: folder, withIntermediateDirectories: true) }
        for (n, clip) in clips.enumerated() {
            // Some are not audio at all, others stop just after the header.
            let whole = file(clip, real)!, start = try Data(contentsOf: whole).prefix(60)
            try (n.isMultiple(of: 2) ? Data("not a sound".utf8) : start)
                .write(to: damaged.appendingPathComponent(whole.lastPathComponent))
        }

        try assets(real)
        surfaces()
        branchDistances()
        flights()
        winds()
        clocks()
        plates(Bark(real))
        weatherLevels()
        ears()
        seasons()
        fires()
        year()
        #if AUDIO_PROOF
        passages()
        #endif
        guard let recorded = SoundBank.load(real), let made = Bundle(path: empty.path).flatMap({ SoundBank.load($0) }),
              let rescued = Bundle(path: damaged.path).flatMap({ SoundBank.load($0) }),
              let again = SoundBank.load(real), let weather = recorded.makeWeather(),
              let plain = made.makeWeather(), let weatherAgain = again.makeWeather() else {
            print("FAIL: a sound bank did not load"); exit(1)
        }
        expect(all(recorded).map(samples) == all(again).map(samples), "the bank is not the same twice")
        expect(all(made).map(samples) == all(rescued).map(samples), "a damaged clip did not get its fallback")
        expect(extras(recorded).map(samples) == extras(again).map(samples), "the run sounds are not the same twice")
        expect(extras(made).map(samples) == extras(rescued).map(samples), "a damaged clip did not reach the run sounds' fallback")
        expect(samples(recorded.forest) != samples(made.forest), "the recorded forest was not used")
        expect(samples(recorded.collisions[1]) != samples(made.collisions[1]), "the recorded crack was not used")
        expect(weather.beds.map(samples) == weatherAgain.beds.map(samples), "the weather is not the same twice")
        // The part that knows the year, its birds and its bark, in well under a minute. See Tools/year-check.sh.
        if ProcessInfo.processInfo.environment["SOUND_ONLY"] == "year" {
            inspect("assets", recorded, recorded: true)
            weatherBeds("assets", recorded, weather)
            farCalls("assets", recorded)
            grounds("assets", recorded)
            steps("assets", recorded)
            songs("assets", weather.near)
            neighbours("assets", weather.near)
            yearSounds("assets", recorded, weather.near)
            fireSounds("assets", recorded, weather)
            shaken("assets", weather.near)
            #if AUDIO_PROOF
            try weathers("assets", recorded, weather)
            try places("assets", recorded, weather)
            try resting("assets", recorded, weather)
            try weighed(recorded, weather)
            #endif
            print("\(checks - failures)/\(checks) checks of the year passed")
            if failures > 0 { try? files.removeItem(at: scratch); exit(1) }
            return
        }
        // Everything loud at once, with what the year adds. Three parts, so that they can run side by side.
        if let part = ProcessInfo.processInfo.environment["SOUND_ONLY"], part.hasPrefix("peaks") || part == "cues" {
            // SOUND_BANK=fallback has the sounds that stand in for missing files.
            let spare = ProcessInfo.processInfo.environment["SOUND_BANK"] == "fallback"
            let (name, bank, loops) = spare ? ("fallback", made, plain) : ("assets", recorded, weather)
            switch part {
            case "peaks-wind":
                try busiest(name, bank)
                try windy(name, bank, loops)
            case "peaks-weather": try busiestWeather(name, bank, loops)
            case "peaks-fire": try busiestFire(name, bank, loops)
            // Every step, cue and whole climb.
            case "cues":
                inspect(name, bank, recorded: !spare)
                cues(name, bank)
                try runs(name, bank, Bark(real))
                runSounds(name, bank)
                steps(name, bank)
                wetClaws(name, bank)
                try touches(name, bank)
                #if AUDIO_PROOF
                try retries(name, bank)
                #endif
            default: try busiestYear(name, bank, loops)
            }
            print("\(checks - failures)/\(checks) checks of \(part) passed, \(name)")
            if failures > 0 { try? files.removeItem(at: scratch); exit(1) }
            return
        }
        for (name, bank, weather) in [("assets", recorded, weather), ("fallback", made, plain)] {
            // Two runs may share the work. Without the setting one run does all of it.
            if let only = ProcessInfo.processInfo.environment["SOUND_BANK"], only != name { continue }
            inspect(name, bank, recorded: name == "assets")
            cues(name, bank)
            try runs(name, bank, Bark(real))
            runSounds(name, bank)
            try busiest(name, bank)
            steps(name, bank)
            wetClaws(name, bank)
            farCalls(name, bank)
            weatherBeds(name, bank, weather)
            grounds(name, bank)
            songs(name, weather.near)
            neighbours(name, weather.near)
            yearSounds(name, bank, weather.near)
            fireSounds(name, bank, weather)
            shaken(name, weather.near)
            try touches(name, bank)
            try windy(name, bank, weather)
            try busiestWeather(name, bank, weather)
            try busiestYear(name, bank, weather)
            try busiestFire(name, bank, weather)
            #if AUDIO_PROOF
            try retries(name, bank)
            try weathers(name, bank, weather)
            try places(name, bank, weather)
            try resting(name, bank, weather)
            if name == "assets" { try weighed(bank, weather) }
            #endif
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
    static func feet(_ bank: SoundBank) -> [AVAudioPCMBuffer] {
        (0 ..< SoundBank.footTakes).flatMap { take in SoundBank.growthLevels.indices.map { bank.foot(take: take, growth: $0) } }
    }
    static func contacts(_ bank: SoundBank) -> [AVAudioPCMBuffer] {
        paws.flatMap { right in SoundBank.growthLevels.indices.flatMap { grips(bank, right: right, growth: $0) } }
            + feet(bank) + bank.scrapesLeft + bank.scrapesCentre + bank.scrapesRight + bank.collisions + bank.clears + [bank.finish]
    }
    static func all(_ bank: SoundBank) -> [AVAudioPCMBuffer] { bank.beds + contacts(bank) }
    /// The run cues and the boosted steps.
    static func extras(_ bank: SoundBank) -> [AVAudioPCMBuffer] {
        RunCue.all.flatMap { cue in (0 ..< RunCue.takes).map { bank.run(cue, take: $0) } }
            + paws.flatMap { right in SoundBank.growthLevels.indices.flatMap { growth in
                (0 ..< SoundBank.gripTakes).map { bank.grip(right: right, take: $0, growth: growth, boosted: true) }
            } }
    }

    // MARK: - Files

    static func assets(_ bundle: Bundle) throws {
        for clip in clips {
            let file = try AVAudioFile(forReading: file(clip, bundle)!)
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
            // Every step is made afresh, so the take it came from is what must not come back.
            guard let source = cue.source else { expect(false, "\(name): a grip has no take"); return }
            expect(source === same.source && cue.volume == same.volume, "\(name): one seed gives two climbs")
            if n % 40 < 2 { expect(samples(cue.buffer) == samples(same.buffer), "\(name): one seed gives two steps") }
            expect(!recent[n % 2].contains { $0 === source }, "\(name): a grip repeats too soon")
            recent[n % 2] = (recent[n % 2] + [source]).suffix(ContactCues.memory)
            heard.insert(ObjectIdentifier(source))
            volumes.append(cue.volume)
        }
        expect(heard.count == 2 * SoundBank.gripTakes, "\(name): only \(heard.count) grips are used")
        expect(volumes.max()! < 0.34 && volumes.min()! > 0.2, "\(name): grip volume leaves its range")

        for (moss, share) in [(0, 0), (0.25, 0.5), (0.5, 1), (0.75, 1.5), (1, 2)] as [(Float, Float)] {
            var chooser = ContactCues(seed: 9), sum: Float = 0
            for n in 0 ..< 2_000 {
                guard let cue = chooser.cue(.left, ContactSurface(moss: moss), at: Double(n), speed: 1, from: bank),
                      let level = SoundBank.growthLevels.indices.first(where: { growth in
                          grips(bank, right: false, growth: growth).contains { $0 === cue.source }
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
        // Steps give way to a break for a quarter of a second, and then come back whole.
        var plain = ContactCues(seed: 31), braced = ContactCues(seed: 31)
        braced.brace(at: 1)
        for (at, share) in [(0.9, 1), (1.02, ContactCues.held), (1.2, ContactCues.held), (1.3, 1)] as [(Double, Float)] {
            let free = plain.cue(.left, ContactSurface(), at: at, speed: 1, rush: 1, from: bank)!.volume
            let held = braced.cue(.left, ContactSurface(), at: at, speed: 1, rush: 1, from: bank)!.volume
            expect(abs(held / free - share) < 0.001 && free <= ContactCues.loudestHand, "\(name): a step at \(at) s is held to \(held / free)")
        }
    }

    static func directions(_ name:String,_ bank:SoundBank) {
        func choose(_ kind:Contact, side:Float, strength:Float=1, seed:UInt64=45) -> ContactCues.Cue {
            var picker = ContactCues(seed:seed)
            return picker.cue(kind,.init(side:side,strength:strength),at:0,speed:1,from:bank)!
        }
        for contact in [Contact.collision,.clear] {
            var tones = Set<ObjectIdentifier>()
            var leanRange = [Float]()
            for seed:UInt64 in 1...24 {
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
            expect(tones.count==(contact == .clear ? SoundBank.swishes : 2),"\(name) \(contact) should have several variations on each side")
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

    // MARK: - Run cues

    static func length(_ buffer: AVAudioPCMBuffer) -> Double { Double(buffer.frameLength) / SoundBank.sampleRate }
    static func energy(_ buffer: AVAudioPCMBuffer, _ volume: Float) -> Float {
        samples(buffer).reduce(0) { $0 + $1.reduce(0) { $0 + $1 * $1 } } * volume * volume
    }

    static func runSounds(_ name: String, _ bank: SoundBank) {
        let seconds: [ClosedRange<Double>] = Array(repeating: 0.08...0.2, count: RunCue.acornSteps) + [
            0.4...0.7, 0.45...0.75, 1.0...1.7, 0.8...1.2, 0.9...0.9, 0.9...0.9, 0.12...0.3, 0.3...0.6, 1.0...1.6, 1.2...2.5]
        for (cue, range) in zip(RunCue.all, seconds) {
            var takes = [[[Float]]]()
            for take in 0 ..< RunCue.takes {
                let buffer = bank.run(cue, take: take), x = samples(buffer)
                takes.append(x)
                expect(range.contains(length(buffer)), "\(name): \(cue) lasts \(length(buffer)) s")
                let top = max(peak(x[0]), peak(x[1]))
                expect(x.allSatisfy { $0.allSatisfy(\.isFinite) } && top < 0.8 && top > 0.15, "\(name): \(cue) peaks at \(top)")
                for channel in x {
                    expect(abs(channel[0]) < 0.001 && abs(channel[channel.count - 1]) < 0.001, "\(name): \(cue) clicks")
                }
            }
            expect(takes[0] != takes[1] && takes[1] != takes[2] && takes[0] != takes[2], "\(name): \(cue) has one take")
        }
        for take in 0 ..< RunCue.takes {
            let heights = (0 ..< RunCue.acornSteps).map { brightness(samples(bank.run(.acorn(step: $0), take: take))[0]) }
            expect(zip(heights, heights.dropFirst()).allSatisfy { $0 < $1 }, "\(name): the trail does not rise, \(heights)")
            // A breaking limb has to be bigger than a knock against one, at the levels both are played.
            let crack = bank.run(.breakLimb, take: take)
            for blow in bank.collisions {
                let top = max(peak(samples(blow)[0]), peak(samples(blow)[1])) * 0.72
                expect(max(peak(samples(crack)[0]), peak(samples(crack)[1])) > top
                       && energy(crack, 1) > 1.3 * energy(blow, 0.72), "\(name): a break is smaller than a collision")
            }
            // Claws stay on the bark the whole way down.
            let slide = windows(samples(bank.run(.slip, take: take))[0], 2_400)
            expect(slide.dropLast(2).allSatisfy { $0 > 0.008 }, "\(name): a slip lets go")
        }
        expect(RunCue.acorn(step: -3).slot == 0 && RunCue.acorn(step: 40).slot == 4, "\(name): a step leaves the trail")

        var first = RunCues(seed: 8), second = RunCues(seed: 8)
        var last = [Int: ObjectIdentifier](), heard = Set<ObjectIdentifier>()
        for n in 0 ..< 600 {
            let cue = RunCue.all[(n * 7) % RunCue.all.count]
            let made = first.cue(cue, side: 3, from: bank)
            expect(made.buffer === second.cue(cue, side: 3, from: bank).buffer, "\(name): one seed gives two runs")
            expect(made.side == 1 && made.voice == cue.voice, "\(name): \(cue) is misplaced")
            // Acorns are heard as one series, whatever the step.
            let kind = cue.slot < RunCue.acornSteps ? 0 : cue.slot
            let take = (0 ..< RunCue.takes).first { bank.run(cue, take: $0) === made.buffer }!
            let id = ObjectIdentifier(bank.run(kind == 0 ? .acorn(step: 0) : cue, take: take))
            expect(last[kind] != id, "\(name): \(cue) repeats a take")
            last[kind] = id
            heard.insert(ObjectIdentifier(made.buffer))
        }
        expect(heard.count == RunCue.all.count * RunCue.takes, "\(name): only \(heard.count) takes are used")

        for right in paws {
            for take in 0 ..< SoundBank.gripTakes {
                let step = bank.grip(right: right, take: take, growth: 0)
                let quick = bank.grip(right: right, take: take, growth: 0, boosted: true)
                let ear = right ? 1 : 0, a = samples(step)[ear], b = samples(quick)[ear]
                expect(quick.frameLength < step.frameLength && brightness(b) > 1.05 * brightness(a),
                       "\(name): a boosted step is not quicker and brighter")
                expect(peak(b) < 1.1 * peak(a) && abs(b[0]) < 0.001 && abs(b[b.count - 1]) < 0.001,
                       "\(name): a boosted step is louder or clicks")
            }
        }
        var chooser = ContactCues(seed: 2)
        let step = chooser.cue(.left, ContactSurface(), at: 0, speed: 1, boosted: true, from: bank)!
        expect((0 ..< SoundBank.gripTakes).contains { bank.grip(right: false, take: $0, growth: 0, boosted: true) === step.source },
               "\(name): a boost does not reach the steps")
    }

    static func flights() {
        let air = Passage(speed: 1.5, height: 0, angle: 0, limbs: [])
        var levels = MixLevels(), plain = MixLevels(), bed = [Float](), steps = [Float]()
        func tick(_ flight: Float?, boosted: Bool = false) {
            let old = [levels.forest, levels.lowAir, levels.highAir]
            levels.advance(0.02, running: true, ducked: false, contactsOpen: true, air: air,
                           flight: flight, boosted: boosted)
            steps.append(zip(old, [levels.forest, levels.lowAir, levels.highAir]).map { abs($0 - $1) }.max()!)
            bed.append(levels.forest)
        }
        for _ in 0 ..< 200 { tick(nil); plain.advance(0.02, running: true, ducked: false, contactsOpen: true, air: air) }
        expect(levels.forest == plain.forest && levels.highAir == plain.highAir, "the climb changed without a flight")
        let ground = levels.forest, hiss = levels.highAir
        steps = []
        for n in 0 ..< 70 { tick(Float(n) / 69) }
        expect(bed.last! == 0 && levels.balance == 0, "the wood is still there in mid air")
        expect(levels.lowAir > 0.2 && levels.highAir > 0.1, "no air in flight")
        var back = [Float]()
        for _ in 0 ..< 40 { tick(nil); back.append(levels.forest) }
        expect(back[4] < 0.5 * ground && back[20] > 0.99 * ground, "the bed does not return over 0.4 s: \(back[4]) \(back[20])")
        // No step when it starts or ends: under a tenth of the bed in one tick of the mix.
        expect(steps.max()! < 0.05, "the mix steps by \(steps.max()!)")
        for _ in 0 ..< 100 { tick(nil, boosted: true) }
        expect(levels.highAir > 1.3 * hiss && levels.forest == plain.forest, "a boost does not brighten the air")
        for _ in 0 ..< 100 { tick(.nan) }
        expect(levels.lowAir.isFinite && levels.highAir.isFinite, "a bad progress reached the mix")
    }

    // MARK: - Weather and night

    static func newBeds(_ levels: MixLevels) -> [Float] {
        [levels.dusk, levels.nightBed, levels.patter, levels.downpour, levels.wash, levels.drips,
         levels.needles, levels.patterLeaves, levels.dryLeaves, levels.chorus, levels.leaves, levels.crowns]
    }
    /// The rain among them, which goes on between the trees.
    static func rains(_ levels: MixLevels) -> [Float] { [levels.patter, levels.downpour, levels.wash] }
    static func rest(_ levels: MixLevels) -> [Float] {
        [levels.dusk, levels.nightBed, levels.drips, levels.needles, levels.patterLeaves, levels.dryLeaves, levels.chorus, levels.leaves]
    }
    static func gains(_ levels: MixLevels) -> [Float] {
        [levels.forest, levels.lowAir, levels.highAir] + newBeds(levels)
    }
    static func settled(_ around: Surroundings) -> MixLevels {
        var levels = MixLevels()
        for _ in 0 ..< 600 {
            levels.advance(0.02, running: true, ducked: false, contactsOpen: true, air: .still, surroundings: around)
        }
        return levels
    }

    static func weatherLevels() {
        expect(Surroundings(rain: .nan, wet: 3, night: -1) == Surroundings(wet: 1), "the weather is not clamped")
        let air = Passage(speed: 1.5, height: 0, angle: 0, limbs: [])
        var levels = MixLevels(), plain = MixLevels(), last = gains(levels), step: Float = 0
        func tick(_ around: Surroundings, flight: Float? = nil) {
            levels.advance(0.02, running: true, ducked: false, contactsOpen: true, air: air, flight: flight,
                           surroundings: around)
            plain.advance(0.02, running: true, ducked: false, contactsOpen: true, air: air, flight: flight)
            let now = gains(levels)
            step = max(step, zip(last, now).map { abs($0 - $1) }.max()!)
            last = now
        }
        for _ in 0 ..< 100 { tick(Surroundings()) }
        expect(gains(levels) == gains(plain) && newBeds(levels).allSatisfy { $0 == 0 }, "a clear day is changed")
        step = 0
        // Everything at once, as hard as a caller could change it.
        for around in [Surroundings(rain: 1, wet: 1), Surroundings(night: 1), Surroundings(rain: 1, wet: 1, night: 1),
                       Surroundings(wet: 1), Surroundings()] {
            for _ in 0 ..< 500 { tick(around) }
        }
        expect(step < 0.04, "the weather steps by \(step)")
        expect(gains(levels) == gains(plain) && levels.around == Surroundings(), "a clear day does not come back")

        let light = settled(Surroundings(rain: 0.25, wet: 1)), heavy = settled(Surroundings(rain: 1, wet: 1))
        expect(light.patter > 0.25 && heavy.patter < 1.1 * light.patter, "heavy rain only turns up the near drops")
        expect(light.downpour < 0.1 * heavy.downpour && light.wash < 0.1 * heavy.wash, "light rain is crowded")
        expect(heavy.drips == 0 && heavy.forest < 0.4 * plain.forest, "rain does not take over from the birds")
        let after = settled(Surroundings(wet: 1)), drying = settled(Surroundings(wet: 0.3))
        expect(after.drips > 0.2 && after.patter > 0 && drying.drips < 0.6 * after.drips && drying.patter < 0.5 * after.patter,
               "the drips do not thin as the wood dries")
        let dark = settled(Surroundings(night: 1))
        expect(dark.forest == 0 && dark.dusk > 0.2 && dark.nightBed > 0.2, "night keeps the birds or leaves a hole")

        // A run that opens at night opens without birdsong.
        var opening = MixLevels()
        opening.advance(0.02, running: true, ducked: false, contactsOpen: true, air: .still,
                        surroundings: Surroundings(night: 1))
        expect(opening.forest == 0, "birds are heard before night falls")

        levels = settled(Surroundings(rain: 1, wet: 1, night: 1))
        let below = rains(levels)
        for n in 0 ..< 70 { tick(Surroundings(rain: 1, wet: 1, night: 1), flight: Float(n) / 69) }
        expect(rest(levels).allSatisfy { $0 == 0 }, "the wood follows a leap into the air")
        // It rains there too, at half its level.
        expect(below.allSatisfy { $0 > 0.05 } && zip(rains(levels), below).allSatisfy { abs($0 / $1 - 0.5) < 0.01 },
               "the rain in mid air is \(rains(levels)) of \(below)")
        // Only the crowns of the wood far below are left, and they are faint.
        expect(levels.crowns > 0 && levels.crowns < 0.12, "the wood below is \(levels.crowns) in mid air")
    }

    /// Steps as they are really played: each its own, light, dry and short, with a clear attack.
    static func steps(_ name: String, _ bank: SoundBank) {
        var chooser = ContactCues(seed: 21), openings = [[Float]](), rattled = 0, plain = 0
        var crests = [Float](), attacks = [Float]()
        for n in 0 ..< 600 {
            let loose: Float = n % 2 == 0 ? 1 : 0, contact = [Contact.left, .right, .hind][n % 3]
            guard let cue = chooser.cue(contact, ContactSurface(loose: loose), at: Double(n) * 0.2, speed: 1, rush: 1, from: bank),
                  let source = cue.source else { expect(false, "\(name): a step is missing"); return }
            let x = samples(cue.buffer), take = samples(source), top = max(peak(x[0]), peak(x[1]))
            expect(x.allSatisfy { $0.allSatisfy(\.isFinite) && abs($0[0]) < 0.001 && abs($0[$0.count - 1]) < 0.001 },
                   "\(name): a step clicks")
            expect(top < 1.5 * max(peak(take[0]), peak(take[1])), "\(name): a step is louder than its take")
            expect(length(cue.buffer) < 0.5, "\(name): a step lasts \(length(cue.buffer)) s")
            // Only a crumb still falls after a fifth of a second.
            if cue.buffer.frameLength > 10_000 { if loose > 0 { rattled += 1 } else { plain += 1 } }
            if n < 90 { openings.append(zip(x[0], x[1]).map { $0 + $1 }) }
            let both = zip(x[0], x[1]).map { $0 + $1 }, tall = peak(both)
            crests.append(decibels(tall, over: rms(both.prefix(2_400))))
            attacks.append(Float(both.firstIndex { abs($0) > 0.9 * tall }! - both.firstIndex { abs($0) > 0.1 * tall }!) / 48)
        }
        expect(rattled > plain * 3 / 2 && plain > 0, "\(name): loose bark drops \(rattled) crumbs and firm bark \(plain)")
        var alike: Float = 0
        for i in openings.indices { for j in max(0, i - 24) ..< i { alike = max(alike, likeness(openings[i], openings[j])) } }
        expect(alike < 0.95, "\(name): two steps close together are \(alike) alike")
        // Loud for its peak, and still claws: a quick attack with an edge.
        func middling(_ x: [Float]) -> Float { x.sorted()[x.count / 2] }
        let crest = middling(crests), rise = middling(attacks)
        expect(crest < 13.5, "\(name): a step peaks \(crest) dB over its loudness")
        expect(rise < 6, "\(name): a step takes \(rise) ms to land")
        print("\(name): the middle step peaks", crest, "dB over its loudness after", rise, "ms")
        for take in 0 ..< SoundBank.footTakes {
            let foot = samples(bank.foot(take: take, growth: 0)), moss = samples(bank.foot(take: take, growth: 2))
            expect(peak(moss[0]) < 0.8 * peak(foot[0]) && brightness(moss[0]) < 0.85 * brightness(foot[0]),
                   "\(name): moss does not soften the feet")
        }
        func middle(_ x: [AVAudioPCMBuffer]) -> Float {
            let all = x.map { buffer in brightness(zip(samples(buffer)[0], samples(buffer)[1]).map { $0 + $1 }) }.sorted()
            return all[all.count / 2]
        }
        let hands = paws.flatMap { grips(bank, right: $0, growth: 0) }
        let hind = (0 ..< SoundBank.footTakes).map { bank.foot(take: $0, growth: 0) }
        expect(middle(hind) < 0.9 * middle(hands), "\(name): the feet are no duller than the hands")
        print("\(name): steps most alike \(alike), with crumbs \(rattled) loose and \(plain) firm,",
              "brightness of hands \(middle(hands)) and feet \(middle(hind))")
    }

    /// A gust is heard in the far crowns first, then in the leaves here. Turning puts one ear into
    /// the wind, and rain drums on the crown before it drips through.
    static func winds() {
        var levels = MixLevels(), far = [Float](), near = [Float]()
        for tick in 0 ..< 3_000 {
            levels.advance(0.02, running: true, ducked: false, contactsOpen: true, air: Passage(Climb(), forestTime: Float(tick) / 50))
            if tick > 100 { far.append(levels.crowns); near.append(levels.leaves) }
        }
        func rise(_ x: [Float]) -> Int { let half = (x.max()! + x.min()!) / 2; return x.firstIndex { $0 > half } ?? 0 }
        // Compare the first time both have been low and come up again.
        let quiet = near.indices.first { near[$0] < near.min()! * 1.2 + 0.002 } ?? 0
        let lead = Float(rise(Array(near[quiet...])) - rise(Array(far[quiet...]))) / 50
        expect(lead > 0.4 && lead < 4, "the crowns lead the leaves by \(lead) s")
        expect(near.max()! > 3 * near.min()! && far.max()! > 1.5 * far.min()!, "a gust cannot be heard")

        var rain = MixLevels(), first = (crown: -1, drop: -1)
        for tick in 0 ..< 600 {
            rain.advance(0.02, running: true, ducked: false, contactsOpen: true, air: .still,
                         surroundings: Surroundings(rain: tick < 100 ? 0 : min(1, Float(tick - 100) / 200)))
            if first.crown < 0 && rain.wash > 0.03 { first.crown = tick }
            if first.drop < 0 && rain.patter > 0.03 { first.drop = tick }
        }
        let wait = Float(first.drop - first.crown) / 50
        expect(first.crown > 0 && wait > 0.2 && wait < 3, "drops arrive \(wait) s after the crown")
        print("The crowns lead the leaves by", lead, "s, the crown leads the drops by", wait, "s")
    }

    static func clocks() {
        var clock = ContactClock()
        expect(clock.wait(10, now: 5) == 0, "the first contact waits")
        let second = clock.wait(12, now: 5.0001)
        expect(abs(second - 0.0161) < 0.0005, "two ticks of one frame are \(second) s apart")
        expect(clock.wait(40, now: 5.24) < 0.012 && clock.wait(3, now: 9) == 0, "a contact is held back")
        var worst = 0.0
        for n in 0 ..< 2_000 {
            // Frames of 60 a second that arrive up to 4 ms late.
            let tick = 50 + n * 7, frame = (Double(tick) / 120 * 60).rounded(.up) / 60 + Double(n % 5) / 1_000
            worst = max(worst, clock.wait(tick, now: 20 + frame))
        }
        expect(worst <= ContactClock.most, "a contact waits \(worst) s")
    }

    /// The edges of plates are read from the bark itself. Most of it must be firm.
    static func plates(_ bark: Bark) {
        var loose = [Float]()
        for n in 0 ..< 4_000 {
            let angle = Float(n % 63) * 0.1 - 3.1, height = 0.5 + Float(n) * 0.004
            var run = Climb()
            run.start()
            run.land(at: .init(height: height, angle: angle), speed: 1, ticks: 0)
            loose.append(ContactSurface(.right, in: run, growth: bark.growth, relief: bark.radius).loose)
        }
        let share = Float(loose.filter { $0 > 0.3 }.count) / Float(loose.count)
        expect(share > 0.04 && share < 0.5, "\(share) of the bark is loose")
        print("Loose plates under", share, "of the grips")
    }

    static func farCalls(_ name: String, _ bank: SoundBank) {
        // Real birds or none.
        expect(bank.calls.count == (name == "assets" ? 5 : 0), "\(name): \(bank.calls.count) far calls")
        func count(_ around: Surroundings, _ seconds: Int) -> (times: [Float], quiet: Bool) {
            var birds = FarCalls(seed: 3), levels = settled(around), times = [Float](), quiet = true, last: AVAudioPCMBuffer?
            for tick in 0 ..< seconds * 50 {
                levels.advance(0.02, running: true, ducked: false, contactsOpen: true, air: .still, surroundings: around)
                if let call = birds.cue(0.02, levels, from: bank) {
                    times.append(Float(tick) / 50)
                    quiet = quiet && call.volume <= 0.13 && call.buffer !== last
                    last = call.buffer
                }
            }
            return (times, quiet)
        }
        let day = count(Surroundings(), 600), night = count(Surroundings(night: 1), 600), rain = count(Surroundings(rain: 1, wet: 1), 600)
        expect(night.times.isEmpty && rain.times.isEmpty, "\(name): birds sing in the dark or the rain")
        if name == "assets" {
            let gaps = zip(day.times.dropFirst(), day.times).map { $0 - $1 }
            expect(day.quiet && day.times.count > 12 && gaps.min()! > 10, "\(name): far calls are \(gaps) s apart")
        }
        for call in bank.calls {
            for x in samples(call) { expect(abs(x[0]) < 0.001 && abs(x[x.count - 1]) < 0.001 && peak(x) <= 0.905, "\(name): a call clicks") }
        }
    }

    static func wetClaws(_ name: String, _ bank: SoundBank) {
        for right in paws {
            let ear = right ? 1 : 0
            for take in 0 ..< SoundBank.gripTakes {
                let dry = bank.grip(right: right, take: take, growth: 0)
                expect(bank.damped(dry, wet: 0, tick: 0, right: right) === dry, "\(name): dry bark is processed")
                let wet = bank.damped(dry, wet: 1, tick: take % SoundBank.wetTicks, right: right)
                let a = samples(dry)[ear], b = samples(wet)[ear]
                expect(wet.frameLength == dry.frameLength && brightness(b) < 0.95 * brightness(a) && peak(b) < 1.05 * peak(a),
                       "\(name): a wet step is not duller and softer, \(brightness(b) / brightness(a)) \(peak(b) / peak(a))")
                expect(abs(b[0]) < 0.001 && abs(b[b.count - 1]) < 0.001, "\(name): a wet step clicks")
                expect(zip(a, samples(bank.damped(dry, wet: 0.001, tick: 0, right: right))[ear]).allSatisfy { abs($0 - $1) < 0.002 },
                       "\(name): the first drop of water changes a step at once")
            }
        }
        for scrape in bank.scrapesCentre {
            let wet = samples(bank.damped(scrape, wet: 1))[0], dry = samples(scrape)[0]
            expect(brightness(wet) < 0.75 * brightness(dry) && rms(wet) < rms(dry), "\(name): a wet scrape is still dry")
        }
        var dry = ContactCues(seed: 11), soaked = ContactCues(seed: 11)
        let a = dry.cue(.left, ContactSurface(), at: 0, speed: 1, from: bank)!
        let b = soaked.cue(.left, ContactSurface(), at: 0, speed: 1, wet: 1, from: bank)!
        expect(a.buffer !== b.buffer && samples(a.buffer) != samples(b.buffer), "\(name): rain does not reach the steps")
    }

    static func weatherBeds(_ name: String, _ bank: SoundBank, _ weather: WeatherLoops) {
        for buffer in weather.beds {
            let x = samples(buffer), top = max(peak(x[0]), peak(x[1]))
            expect(buffer.format.sampleRate == 48_000 && x.count == 2 && x.allSatisfy { $0.allSatisfy(\.isFinite) }
                   && top <= 0.905 && top > 0.02, "\(name): a weather loop is unfit, peak \(top)")
        }
        expect(weather.dusk.frameLength == bank.forest.frameLength, "\(name): dusk is out of step with the forest")
        let lengths = (bank.beds + weather.beds).filter { $0 !== weather.dusk }.map(\.frameLength)
        expect(Set(lengths).count == lengths.count, "\(name): two loops keep time together")
        for loop in weather.beds {
            for x in samples(loop) {
                // The seam is no rougher than the loop is anywhere else.
                let steps = zip(x.dropFirst(), x).map { abs($0 - $1) }
                expect(abs(x[0] - x[x.count - 1]) <= peak(steps), "\(name): a weather loop jumps at its seam")
            }
        }
        for loop in [weather.dusk, weather.night, weather.downpour, weather.wash, weather.leaves, weather.crowns,
                     weather.needles, weather.birch, weather.dry, weather.dawn, weather.floor] {
            for x in samples(loop) {
                // Only the dense loops: a single drop may rightly fall beside a seam.
                let edge = rms(x.prefix(4_800) + x.suffix(4_800)), whole = rms(x)
                expect(edge > 0.3 * whole && edge < 2.5 * whole, "\(name): a weather loop changes at its seam")
                let level = windows(x, 2_400).sorted()
                expect(level[0] > 0.1 * level[level.count / 2], "\(name): a weather bed drops out")
            }
        }
        // Rain is drops, not hiss: single ones stand out, and little of it is up where hiss lives.
        for (loop, standing) in [(weather.patter, Float(4)), (weather.drips, 8)] {
            let x = samples(loop)[0], level = windows(x, 240).sorted()
            expect(level.last! > standing * level[level.count / 2], "\(name): no single drop stands out")
        }
        for loop in [weather.patter, weather.downpour, weather.wash] {
            let x = samples(loop)[0]
            expect(brightness(x) < 0.8, "\(name): rain is as bright as hiss, \(brightness(x))")
        }
        func birds(_ buffer: AVAudioPCMBuffer) -> Float {
            let x = samples(buffer)[0]
            var high = x
            for _ in 0 ..< 3 { high = zip(high, below(3_000, high)).map { $0 - $1 } }
            return rms(high) / rms(x)
        }
        expect(birds(weather.dusk) < 0.2 * birds(bank.forest),
               "\(name): the dusk bed still sings, \(birds(weather.dusk) / birds(bank.forest))")
    }

    /// The densest second again in each kind of weather, then every cue of the run in turn over
    /// wet steps and a wet scrape, with the loops caught at many different places.
    static func busiestWeather(_ name: String, _ bank: SoundBank, _ weather: WeatherLoops) throws {
        let weathers = [Surroundings(), Surroundings(rain: 1, wet: 1), Surroundings(rain: 1, wet: 1, night: 1),
                        Surroundings(rain: 0.6, wet: 1), Surroundings(wet: 1), Surroundings(wet: 1, night: 1),
                        Surroundings(rain: 1, wet: 1, pine: 1), Surroundings(birch: 1, spring: 1, dawn: 1),
                        Surroundings(autumn: 1), Surroundings(snow: 1, ice: 1, thaw: 1, winter: 1)]
        for around in weathers {
            if around != Surroundings() { try busiest(name, bank, around: around, weather: weather) }
            let air = Passage(speed: 1.875, height: 0, angle: 0, limbs: [])
            var levels = MixLevels()
            for _ in 0 ..< 600 {
                levels.advance(0.02, running: true, ducked: false, contactsOpen: true, air: air, boosted: true,
                               surroundings: around)
            }
            var worst: Float = 0
            for ch in 0 ... 1 {
                var beds = [[Float]]()
                for turn in 0 ..< 24 {
                    var mix = [Float](repeating: 0, count: 48_000)
                    for (loop, level) in levels.beds(bank, weather, channel: ch) where level > 0 {
                        let pcm = loop.floatChannelData![ch], length = Int(loop.frameLength), gain = level * levels.ambience
                        for i in mix.indices { mix[i] += pcm[(turn * 101_117 + i) % length] * gain }
                    }
                    beds.append(mix)
                }
                var claws = [Float](repeating: 0, count: 48_000), steps = claws
                func lay(_ buffer: AVAudioPCMBuffer, _ volume: Float, at: Double, into mix: inout [Float]) {
                    let first = Int(at * SoundBank.sampleRate), pcm = buffer.floatChannelData![ch]
                    for i in 0 ..< max(0, min(Int(buffer.frameLength), mix.count - first)) { mix[first + i] += pcm[i] * volume }
                }
                for n in 0 ..< 8 {
                    let right = n % 2 == 1
                    let grip = bank.grip(right: right, take: n, growth: 0, boosted: true)
                    // They give way to the scrape, and once more to a break, which cuts off those before it.
                    func held(from start: Double, to end: Double) -> Float { 0.112 * Double(n) >= start && 0.112 * Double(n) < end ? ContactCues.held : 1 }
                    lay(bank.damped(grip, wet: around.wet, tick: n % SoundBank.wetTicks, right: right),
                        ContactCues.loudestHand * held(from: 0.2, to: 0.2 + ContactCues.bracing), at: 0.112 * Double(n), into: &claws)
                    var one = [Float](repeating: 0, count: 48_000)
                    let at = 0.112 * Double(n), crack = 0.22
                    lay(bank.damped(grip, wet: around.wet, tick: n % SoundBank.wetTicks, right: right),
                        ContactCues.loudestHand * held(from: 0.2, to: crack + ContactCues.bracing), at: at, into: &one)
                    if at < crack { for i in Int(crack * SoundBank.sampleRate) ..< one.count { one[i] = 0 } }
                    for i in one.indices { steps[i] += one[i] }
                }
                lay(bank.damped(bank.scrapesCentre[0], wet: around.wet), 0.46 * 1.15, at: 0.2, into: &claws)
                for cue in RunCue.all {
                    for take in 0 ..< RunCue.takes {
                        // A break ends the scrape and holds the wood down, as in the graph.
                        let breaks = cue == .breakLimb
                        var mix = breaks ? steps : claws
                        lay(bank.run(cue, take: take), 1, at: 0.22, into: &mix)
                        let under: Float = breaks ? 0.45 : 1
                        for bed in beds {
                            worst = max(worst, zip(mix, bed).reduce(Float(0)) { max($0, abs($1.0 + under * $1.1)) })
                        }
                    }
                }
            }
            // A clear day is the measure: this pile of sounds is not one the weather may raise past full scale.
            expect(worst < 1, "\(name): a cue in the weather peaks at \(worst), \(around)")
            print("\(name): any one cue in \(around) peaks at \(worst)")
        }
    }

    /// The loudest second the endless run can bring: a boosted climb, a whole trail, a scrape
    /// and a breaking limb over the wood, each cue at its loudest take.
    /// In a fire the limb bursts as after many others, with crackle and a hiss on top.
    static func busiest(_ name: String, _ bank: SoundBank, around: Surroundings = Surroundings(),
                        weather: WeatherLoops? = nil, air gust: Passage? = nil, song near: NearSounds? = nil) throws {
        func loudest(_ cue: RunCue) -> AVAudioPCMBuffer {
            (0 ..< RunCue.takes).map { bank.run(cue, take: $0) }
                .max { max(peak(samples($0)[0]), peak(samples($0)[1])) < max(peak(samples($1)[0]), peak(samples($1)[1])) }!
        }
        // The loudest take of each is the same at every offset.
        let acorns = (0 ..< 5).map { loudest(.acorn(step: $0)) }, trail = loudest(.trail), limb = loudest(.breakLimb)
        var worst: Float = 0, place = ""
        for offset in stride(from: 0.0, to: 0.3, by: 0.0107) {
            var sounds = [(Double, AVAudioPCMBuffer, Float)]()
            // The steps give way to the scrape and the break, as in the game. The break cuts off those before it.
            let crack = offset + 0.1
            func held(_ at: Double) -> Float { at >= offset && at < crack + ContactCues.bracing ? ContactCues.held : 1 }
            for n in 0 ..< 7 {
                let paw = n % 2 == 1
                let grips = (0 ..< SoundBank.gripTakes).map { bank.grip(right: paw, take: $0, growth: 0, boosted: true) }
                let grip = around.wet > 0 ? bank.damped(grips[n], wet: around.wet, tick: n % SoundBank.wetTicks, right: paw)
                    : grips[n]
                sounds.append((0.112 * Double(n), grip, ContactCues.loudestHand * around.aside * held(0.112 * Double(n))))
                sounds.append((0.112 * Double(n) + 0.05, bank.foot(take: n, growth: 0), ContactCues.loudestFeet * around.aside * held(0.112 * Double(n) + 0.05)))
            }
            let steps = sounds.count
            for step in 0 ..< 5 { sounds.append((0.1 * Double(step), acorns[step], 1)) }
            sounds.append((0.5, trail, 1))
            let scrape = bank.damped(bank.scrapesCentre[0], wet: around.wet)
            sounds.append((offset, scrape, 0.46 * 1.15 * around.aside))
            sounds.append((offset + 0.1, limb, 1))
            var pops = [(at: Double, sound: [Float], level: Float)]()
            if around.heat > 0 {
                var random = Noise(seed: UInt64(offset * 10_000) + 3)
                sounds.append((crack, EmberSynth.burst(&random, strength: 1, wood: bank.wood).buffer(bank.format)!, 1))
                // As loud as `FireLife` ever plays them, three at a time and a fourth voice for the hiss.
                // They are on the bus of the wood, which a break holds down.
                for n in 0 ..< 24 {
                    let sound = n % 8 == 7 ? (EmberSynth.steam(&random, seconds: 0.7), Float(0.24)) : (EmberSynth.crackle(&random, wood: bank.wood), 0.42)
                    pops.append((0.08 * Double(n), sound.0, sound.1))
                }
            }
            var levels = MixLevels()
            let air = gust ?? Passage(speed: 1.875, height: 0, angle: 0, limbs: [])
            for _ in 0 ..< 300 {
                levels.advance(0.02, running: true, ducked: false, contactsOpen: true, air: air, boosted: true,
                               surroundings: around)
            }
            let count = 96_000
            for ch in 0 ... 1 {
                var mix = [Float](repeating: 0, count: count), bed = levels
                for start in stride(from: 0, to: count, by: 960) {
                    // The break holds the wood down, as a collision does.
                    let since = Double(start) / SoundBank.sampleRate - offset - 0.1
                    bed.advance(0.02, running: true, ducked: since >= 0 && since < MixLevels.duck,
                                contactsOpen: true, air: air, boosted: true, surroundings: around)
                    let dry = [(bank.forest, bed.forest), (bank.lowAir, bed.lowAir), (bank.highAir, bed.airLevel(ch))]
                    for (loop, gain) in weather.map({ bed.beds(bank, $0, channel: ch) }) ?? dry where gain > 0 {
                        let pcm = loop.floatChannelData![ch]
                        for i in start ..< start + 960 {
                            mix[i] += pcm[(i + Int(offset * 480_000)) % Int(loop.frameLength)] * gain * bed.ambience
                        }
                    }
                    for pop in pops {
                        let first = Int(pop.at * SoundBank.sampleRate)
                        for i in max(start, first) ..< max(max(start, first), min(start + 960, first + pop.sound.count)) { mix[i] += pop.sound[i - first] * pop.level * bed.ambience }
                    }
                    // A robin as near as it lets the squirrel come, held down by the break like the wood.
                    if let near, let song = near.song(RobinSong.phrase(Int(offset * 100)), distance: 3.4) {
                        for i in start ..< start + 960 { mix[i] += song[(i + 24_000) % song.count] * Nearby.songLevel * Nearby.windShare(bed.storm) * Nearby.songFall(3.4) * bed.ambience }
                    }
                }
                var chooser = RunCues(seed: 1)
                expect(chooser.cue(.breakLimb, side: 0, from: bank).endsScrape, "\(name): a break leaves the scrape")
                for (number, (at, buffer, volume)) in sounds.enumerated() {
                    let first = Int(at * SoundBank.sampleRate), pcm = buffer.floatChannelData![ch]
                    var length = min(Int(buffer.frameLength), count - first)
                    if buffer === scrape || (number < steps && at < crack) {
                        length = min(length, Int((offset + 0.1) * SoundBank.sampleRate) - first)
                    }
                    for i in 0 ..< length { mix[first + i] += pcm[i] * volume }
                }
                if peak(mix) > worst {
                    worst = peak(mix)
                    let at = Double(mix.firstIndex { abs($0) == worst }!) / SoundBank.sampleRate
                    place = "\(Int(at * 1_000)) ms, the break at \(Int(crack * 1_000)) ms"
                }
            }
        }
        let weather = (around == Surroundings() ? "" : " in \(around)") + (gust == nil ? "" : " in a gust")
        expect(worst < 1, "\(name): the densest second\(weather) peaks at \(worst)")
        print("\(name): densest second\(weather) peaks at \(worst), at \(place)")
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
                let later = sound.cues[(n + 1)...].filter { $0.cue.voice == .grips }.dropFirst(ContactCues.Voice.grips.players - 1).first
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
