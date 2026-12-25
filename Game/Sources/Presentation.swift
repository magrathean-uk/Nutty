import MetalKit
import os

/// Timestamps use the GPU clock for either kind of submission. Only values,
/// never a command buffer or drawable, cross back to the main actor.
struct GPUResult: Sendable {
    let start, end: Double
    let error: String?
    let scaled: Bool
    var milliseconds: Double { (end - start) * 1000 }
}

typealias GPUCompletion = @Sendable (GPUResult) -> Void

/// Count consecutive slow frames, not isolated spikes. Keep the native image
/// until the GPU repeatedly consumes its frame budget. Require ample headroom
/// for several seconds before restoring native resolution.
struct ResolutionPolicy {
    private(set) var scaled = false
    private(set) var rate = 0
    private var streak = 0

    mutating func setRate(_ hz: Int) {
        guard hz != rate else { return }
        rate = hz
        streak = 0
        scaled = false
    }

    mutating func record(_ result: GPUResult, at hz: Int) {
        guard hz == rate, hz >= 60, result.scaled == scaled, result.error == nil,
              result.start > 0, result.end > result.start else { return }
        let load = result.milliseconds * Double(hz) / 1000
        let change = scaled ? load < 0.50 : load > 0.94
        streak = change ? streak + 1 : 0
        if streak >= (scaled ? hz * 3 : 12) {
            scaled.toggle()
            streak = 0
        }
    }
}

/// How many samples a pixel gets. Four, until the frames of a phone come late for some seconds on end or
/// it gets hot. Then two, which leaves edges a little rougher and nothing else. Four come back only after
/// a long calm, and only at a moment that hides the change. Each time that proves too early, the next
/// calm has to be longer, so that it can never swing to and fro.
struct SamplePolicy {
    static let full = 4, fewer = 2
    /// Seconds of late frames before it steps down, and of calm before it may step up again.
    static let trouble = 3, calm = 30, longest = 1800
    private(set) var samples = full
    private(set) var patience = calm
    private var bad = 0, good = 0
    /// Seconds since it last stepped up. Nothing is learnt from the first ones after the start.
    private var age = 0, risen = false

    /// One second of play: how many frames were shown, how many of them came late, and the share of its
    /// time that the graphics chip was at work on a usual one.
    mutating func second(frames: Int, late: Int, load: Double, hot: Bool) {
        age += 1
        // Heat counts even while little is drawn.
        if hot {
            good = 0
            if samples == Self.full {stepDown()}
            return
        }
        guard frames >= 20 else {return}
        if samples == Self.full {
            bad = late*10 > frames ? bad+1 : 0
            if bad >= Self.trouble && (risen || age > 5) {stepDown()}
        } else {
            // Four samples cost up to half as much again.
            good = late*50 <= frames && load < 0.55 ? good+1 : 0
        }
    }
    private mutating func stepDown() {
        if risen && age < 120 {patience = min(Self.longest,patience*2)}
        samples = Self.fewer
        (bad,good) = (0,0)
    }
    /// Asked before each frame. `covered` when a leap or the start screen hides the change.
    mutating func rise(covered: Bool) {
        guard samples == Self.fewer, covered, good >= patience else {return}
        samples = Self.full
        (bad,good,age,risen) = (0,0,0,true)
    }
    /// Another rate has other late frames.
    mutating func startAgain() {(bad,good) = (0,0)}
}

/// How many rays are followed under the animal. They are the first thing that a late or hot phone saves on,
/// before the samples, because nobody sees it: one step at a time, and none changes a point by more than a
/// shade. They come back the same way after a calm that gets longer each time it proves too early.
struct RayPolicy {
    static let most = ContactTracer.most
    private(set) var step = most, goal = most
    private(set) var patience = 10
    private var bad = 0, good = 0, age = 0, risen = false

    mutating func second(frames: Int, late: Int, load: Double, hot: Bool) {
        age += 1
        if !hot && frames < 20 {return}
        let trouble = late*10 > frames
        bad = trouble ? bad+1 : 0
        good = !hot && late*50 <= frames && load < 0.70 ? good+1 : 0
        if goal > 0 && (hot || bad >= 2) {
            if risen && age < 120 {patience = min(1800,patience*2)}
            (goal,bad,good,age) = (0,0,0,0)
        } else if goal < Self.most && good >= patience {
            (goal,bad,good,age,risen) = (Self.most,0,0,0,true)
        }
    }
    /// Asked every quarter of a second.
    mutating func move() {step += (goal-step).signum()}
}

/// How much of the camera's finery is there: the rays of the sun in the air, what is soft because it is near, and the
/// breath of movement at the rim. They go with the rays under the animal, before the samples, and nobody sees them
/// go, for it takes four seconds. Film, exposure and glow always stay.
struct LensPolicy {
    private(set) var plenty: Float = 1, goal: Float = 1
    private(set) var patience = 15
    private var bad = 0, good = 0, age = 0, risen = false

    mutating func second(frames: Int, late: Int, load: Double, hot: Bool) {
        age += 1
        if !hot && frames < 20 {return}
        bad = late*10 > frames ? bad+1 : 0
        good = !hot && late*50 <= frames && load < 0.65 ? good+1 : 0
        if goal > 0 && (hot || bad >= 2) {
            if risen && age < 120 {patience = min(1800,patience*2)}
            (goal,bad,good,age) = (0,0,0,0)
        } else if goal < 1 && good >= patience {
            (goal,bad,good,age,risen) = (1,0,0,0,true)
        }
    }
    /// Asked for each frame.
    mutating func move(_ seconds: Double) {
        let step = Float(min(0.1,max(0,seconds)))/4
        plenty = plenty < goal ? min(goal,plenty+step) : max(goal,plenty-step)
    }
}

/// How often a second a phone with a fast display shows a new picture. At 5 m/s a squirrel's length goes by
/// in three sixtieths, so more pictures are a real gain, but only when every one of them comes in time. An
/// uneven 120 looks worse than an even 60. So it begins at 60, goes to 80 or 120 once the graphics chip
/// has shown that it has the time, and comes down for good at the first lasting trouble.
struct RatePolicy {
    static let steps = [60,80,120]
    /// Seconds in a row that have to look easy before it goes up, and hard before it comes down.
    static let calm = 3, trouble = 2
    /// The start screen costs a fifth less than the climb. On top of that a quarter of the time stays free
    /// for whatever else the phone does.
    private static let dearer = 1.25, share = 0.75
    private(set) var rate = 60
    /// A rate that failed is not tried again before the next launch, so that it can never swing.
    private(set) var ceiling = 120
    private var bad = 0, wanted = 60, easy = 0

    /// One second at `rate`. `time` is what nine out of ten frames stayed under, in seconds.
    mutating func second(frames: Int, late: Int, time: Double, samples: Int, tired: Bool) {
        if tired {
            ceiling = 60
            fall()
            return
        }
        guard frames >= 20 else {return}
        bad = late*20 > frames || time*Double(rate) > 0.92 ? bad+1 : 0
        if bad >= Self.trouble {
            // Trouble at 60, as while the game still comes up, says nothing about a calm phone later on.
            if let lower = Self.steps.last(where:{$0 < rate}) {ceiling = lower}
            fall()
            return
        }
        // Four samples count for more than the higher rate.
        let goal = samples < SamplePolicy.full ? rate : Self.steps.last {
            $0 <= ceiling && time*Self.dearer <= Self.share/Double($0)
        } ?? 60
        easy = goal > rate ? easy+1 : 0
        wanted = goal
    }
    private mutating func fall() {
        rate = min(rate,ceiling)
        (bad,easy,wanted) = (0,0,rate)
    }
    /// Asked before each frame, as for the samples: up only where nobody sees the step.
    mutating func rise(covered: Bool) {
        guard covered, easy >= Self.calm, wanted > rate else {return}
        rate = wanted
        (bad,easy) = (0,0)
    }
}

extension Renderer {
    /// Draws one small picture of every kind that a run has, on the loading thread. The driver finishes
    /// pipelines and fetches textures at their first use, and that must not fall into the climb. The
    /// start screen, for one, never draws the wood round about.
    func rehearse() throws {
        let size = (width:120,height:260)
        func surface(_ format: MTLPixelFormat) throws -> MTLTexture {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:format,width:size.width,height:size.height,mipmapped:false)
            d.usage = .renderTarget
            d.storageMode = .private
            guard let made = device.makeTexture(descriptor:d) else {throw Failure.noBuffer}
            return made
        }
        let pass = MTLRenderPassDescriptor()
        // The screen may take either of the two, and both have an end of the camera's own.
        let screens = try (lens == nil ? [Self.colourFormat] : [WideLight.plain,WideLight.format]).map(surface)
        pass.colorAttachments[0].texture = screens[0]
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        pass.depthAttachment.texture = try surface(.depth32Float)
        pass.depthAttachment.loadAction = .clear
        pass.depthAttachment.storeAction = .dontCare
        pass.depthAttachment.clearDepth = 1
        let course = trees.last!.course
        /// The first metres of this wood in which it pours.
        let wet = (40...400).first {Weather.at(metres:Float($0),seed:7).rain > 0.4} ?? 60
        for (height,chase,climbed,menu) in [(Float(0),Float(1),0,Float(1)),(4,1,4,0),(12,0,12,0),(20,1,wet,0)] {
            var p = ViewPose(height:height,angle:0.4,stride:height/0.42,time:3)
            (p.course,p.boughs,p.finds,p.chase) = (course,course.boughs,course.finds,chase)
            (p.wood,p.climbed,p.menu,p.perch,p.rush) = (7,Float(climbed),menu,menu,1-menu)
            p.broken = course.boughs.isEmpty ? [] : [(0,0.2)]
            p.light = Daylight(hour:Daylight.hour(metres:p.climbed)).under(rain:p.shaded)
            pass.colorAttachments[0].texture = screens[height == 4 ? screens.count-1 : 0]
            let command = try encode(p,into:pass,aspect:Float(size.width)/Float(size.height))
            command.commit()
            command.waitUntilCompleted()
            if let error = command.error {throw error}
        }
    }
}

/// What the frames of the running second were like, gathered wherever the graphics chip reports them.
private struct Tally: Sendable {
    var frames = 0, late = 0, busy = 0.0, last = 0.0
    /// Frames by the time they took, in quarters of a millisecond.
    var times = [Int](repeating:0,count:161)
    /// The time that nine out of ten stayed under.
    var usual: Double {
        var left = frames/10
        for i in times.indices.reversed() {
            left -= times[i]
            if left < 0 {return Double(i+1)/4000}
        }
        return 0
    }
    mutating func add(_ result: GPUResult, period: Double) {
        guard result.error == nil, result.end > result.start, result.start > 0 else {return}
        let long = result.end-result.start, gap = result.end-last
        // A gap that the chip had no part in would not close with fewer samples.
        if long > 0.92*period || (gap > 1.5*period && gap < 0.25 && long > 0.5*period) {late += 1}
        frames += 1
        times[min(160,Int(long*4000))] += 1
        busy += long/period
        last = result.end
    }
}

@MainActor
protocol ModernDrawing: AnyObject {
    func take(_ twins: PipelineTwins)
    func submit(_ pose: ViewPose, into pass: MTLRenderPassDescriptor, drawable: CAMetalDrawable?,
                scaled: Bool, minimumDuration: Double?, completion: @escaping GPUCompletion) throws -> Double
}

/// The app uses Metal 4 when the OS, GPU and chosen sample count allow it.
/// The original Metal path remains available for older devices and MSAA studies.
@MainActor
final class Presentation {
    private let scene: Renderer
    private var modern: (any ModernDrawing)?
    private var resolution = ResolutionPolicy()
    /// No more than three frames under way on the original path, as on the other. The scene keeps a
    /// few copies of what it writes anew for each frame, and must not run round to one still in use.
    private let underWay = DispatchSemaphore(value:3)
    private enum Scaling: String {
        case off = "0", on = "1", adaptive
        var description: String {
            switch self { case .off: "off"; case .on: "on"; case .adaptive: "adaptive" }
        }
    }
    private let scaling: Scaling
    private let requireModern: Bool
    /// Only a phone or a Mac at play steps down. Whoever names a number of samples gets that number.
    private let mayStep: Bool
    private var thrift = Thrift(), thriftMoved = 0.0
    /// Only where the display follows the game and nobody has asked for one rate.
    private let mayHurry: Bool
    private var pace = RatePolicy()
    /// The most pictures a second that hold for now.
    var holds: Int {mayHurry ? pace.rate : 120}
    /// Told what happens here that may cost a frame.
    var note: ((String) -> Void)?
    /// Trees on their way out. A hundred megabytes take too long to give back in the middle of a frame.
    private var shelf: [(model: OakModel, unusedFor: Int)] = []
    private let cellar = DispatchQueue(label:"dev.nutty.cellar",qos:.utility)
    private let tally = OSAllocatedUnfairLock(initialState:Tally())
    private var secondBegan = 0.0, stepRate = 0
    private var building = false
    private var waiting: [@MainActor () -> Void] = []
    private(set) var failure: String?
    private(set) var usedScaling = false

    var driver: String {
        let api = modern == nil ? "Metal" : "Metal 4"
        let mode = scaling.description
        return "\(api), \(scene.libraryName).metallib, MetalFX \(modern == nil ? "off" : mode)"
    }

    init(_ scene: Renderer, environment: [String: String] = ProcessInfo.processInfo.environment) throws {
        self.scene = scene
        requireModern = environment["NUTTY_METAL"] == "4"
        // The upscaler can cost more than drawing this scene at native size.
        // Keep both scaled modes opt-in until a given device shows a gain.
        scaling = Scaling(rawValue: environment["NUTTY_METALFX"] ?? "") ?? .off
        mayStep = scene.samples == SamplePolicy.full && environment["NUTTY_SAMPLES"] == nil
        #if os(iOS)
        mayHurry = mayStep && environment["AUDIT_SECONDS"] == nil
        // An iPhone 17 Pro Max has 3.8 million points and took 22.5 ms to fill them, where 60 pictures a second leave
        // 16.7. Half as many leave room for a warm phone.
        if mayStep && environment["NUTTY_LENS_SET"] == nil {scene.lens?.most = 1_900_000}
        #else
        mayHurry = false
        #endif
        #if !targetEnvironment(simulator)
        if #available(macOS 26, iOS 26, tvOS 27.2, *), scene.device.supportsFamily(.metal4),
           environment["NUTTY_METAL"] != "legacy" {
            do { modern = try Metal4Drawing(scene, allowScaling: scaling != .off) }
            catch {
                if requireModern { throw error }
                print("Metal 4 unavailable, using Metal", error)
            }
        }
        #endif
        if requireModern && modern == nil { throw Renderer.Failure.noDevice }
        // A hot phone must not wait for them when it needs them.
        if mayStep {prepare(samples:SamplePolicy.fewer)}
    }

    /// Keeps a hand on every tree until no frame can use it any more, so that the last one to let go is
    /// never the main thread.
    private func mind(_ models: [OakModel]) {
        for model in models where !shelf.contains(where:{$0.model === model}) {
            shelf.append((model,0))
            note?("tree taken in")
        }
        for i in shelf.indices {shelf[i].unusedFor = models.contains {$0 === shelf[i].model} ? 0 : shelf[i].unusedFor+1}
        guard shelf.contains(where:{$0.unusedFor > 8}) else {return}
        let gone = shelf.filter {$0.unusedFor > 8}.map(\.model)
        shelf.removeAll {$0.unusedFor > 8}
        note?("tree let go")
        cellar.async {withExtendedLifetime(gone) {}}
    }

    /// Makes the pipelines for another number of samples in the background and takes them in when they are ready.
    func prepare(samples: Int, then: (@MainActor () -> Void)? = nil) {
        // Whoever asks while they are being made is told with the first.
        if let then {waiting.append(then)}
        guard !building else {return}
        building = true
        let book = scene.book
        DispatchQueue.global(qos:.utility).async { [weak self] in
            let made = Result {try book.twins(samples:samples)}
            DispatchQueue.main.async { [weak self] in
                guard let self else {return}
                switch made {
                case .success(let twins):
                    self.building = false
                    self.scene.keep(twins)
                    self.note?("pipelines for \(samples) samples taken in")
                    self.modern?.take(twins)
                // Then it stays with what it has, and does not ask again.
                case .failure(let problem): print("No second set of pipelines",problem)
                }
                let told = self.waiting
                self.waiting = []
                for then in told {then()}
            }
        }
    }

    /// How long a frame may wait for its turn. On a screen it is left out after that, so that touches and
    /// steering are still heard. A test wants every frame it asks for.
    static func patience(_ drawable: CAMetalDrawable?) -> DispatchTimeInterval {
        drawable == nil ? .seconds(5) : .milliseconds(8)
    }

    /// Before each frame of a display link.
    private func chooseSamples(_ pose: ViewPose, rate: Int) {
        if rate != stepRate {
            stepRate = rate
            thrift.startAgain()
            secondBegan = 0
        }
        let now = CACurrentMediaTime(), past = now-secondBegan
        if past >= 1 {
            let seen = tally.withLock { sum in
                let seen = sum
                sum = Tally(last:sum.last)
                return seen
            }
            // The first look, and one after a pause, only set the clock.
            if past < 1.5 {
                let heat = ProcessInfo.processInfo.thermalState.rawValue, hot = heat >= ProcessInfo.ThermalState.serious.rawValue
                thrift.second(frames:seen.frames,late:seen.late,load:seen.busy/Double(max(1,seen.frames)),heat:heat)
                if mayHurry && rate >= 60 {
                    pace.second(frames:seen.frames,late:seen.late,time:seen.usual,samples:scene.sampling,
                                tired:hot || ProcessInfo.processInfo.isLowPowerModeEnabled)
                }
            }
            secondBegan = now
        }
        let covered = pose.crossing.map {$0.progress > 0.2 && $0.progress < 0.7} ?? (pose.menu >= 1)
        thrift.move(now-thriftMoved,covered:covered)
        thriftMoved = now
        scene.lens?.plenty = thrift.finery.plenty
        scene.rays = thrift.rays.step
        scene.relief = thrift.relief.plenty
        pace.rise(covered:covered)
        if thrift.sampling.samples != scene.sampling && !scene.sample(thrift.sampling.samples) {prepare(samples:thrift.sampling.samples)}
    }

    func submit(_ pose: ViewPose, into pass: MTLRenderPassDescriptor,
                drawable: CAMetalDrawable?, displayLink: Bool, rate: Int, limitDuration: Bool,
                completion: GPUCompletion?) throws -> Double {
        guard let output = pass.colorAttachments[0].texture else { throw Renderer.Failure.encoding }
        guard failure == nil else { throw Renderer.Failure.encoding }
        mind(scene.trees)
        let told: GPUCompletion?
        // Tests draw without a drawable, and keep the samples they ask for.
        if mayStep && drawable != nil {
            chooseSamples(pose,rate:rate)
            let tally = tally, period = 1/Double(max(1,rate))
            told = { result in
                tally.withLock {$0.add(result,period:period)}
                completion?(result)
            }
        } else {told = completion}
        // A panel that can do more must not show a quick frame early.
        let minimum: Double? = !displayLink && limitDuration ? 0.96/Double(max(1,rate)) : nil
        if let modern {
            if scaling == .adaptive { resolution.setRate(rate) }
            let useFX = scaling == .on || resolution.scaled
            let observeScale = scaling != .off
            do {
                return try modern.submit(pose, into: pass, drawable: drawable, scaled: useFX,
                                  minimumDuration: minimum) { [weak self] result in
                    told?(result)
                    guard observeScale || result.error != nil else { return }
                    DispatchQueue.main.async { [weak self] in
                        guard let self else { return }
                        if let problem = result.error {
                            self.fallback(problem)
                        } else {
                            self.usedScaling = result.scaled
                            if self.scaling == .adaptive { self.resolution.record(result, at: rate) }
                        }
                    }
                }
            } catch Renderer.Failure.busy {
                throw Renderer.Failure.busy
            } catch {
                if requireModern { throw error }
                fallback(String(describing: error))
            }
        }
        Watch.lap(.pose)
        let aspect = Float(output.width) / Float(output.height)
        let gate = underWay
        guard gate.wait(timeout: .now() + Self.patience(drawable)) == .success else { throw Renderer.Failure.busy }
        Watch.lap(.semaphore)
        let command: MTLCommandBuffer
        do { command = try scene.encode(pose, into: pass, aspect: aspect) } catch { gate.signal();throw error }
        let seen = Watch.frame, shot = drawable == nil ? nil : seen.flatMap { Watch.camera?.shoot(command, output, $0) }
        command.addCompletedHandler { done in seen?.put(done.gpuStartTime, .chipStart); seen?.put(done.gpuEndTime, .chipEnd); shot?(); gate.signal() }
        if let told {
            command.addCompletedHandler { result in
                let error = result.status == .completed ? nil : (result.error?.localizedDescription ?? "GPU command failed")
                told(GPUResult(start: result.gpuStartTime, end: result.gpuEndTime, error: error, scaled: false))
            }
        }
        // Ask the command buffer to present, so Metal has scheduled the frame
        // first. Presenting the drawable directly after commit can overtake
        // it. A display link allows this form and forbids the timed one, which
        // is why `minimum` is nil there.
        if let drawable {
            #if !targetEnvironment(simulator)
            if let minimum { command.present(drawable, afterMinimumDuration: minimum) }
            else { command.present(drawable) }
            #else
            command.present(drawable)
            #endif
        }
        let submitted = CACurrentMediaTime()
        command.commit()
        Watch.lap(.build)
        return submitted
    }

    private func fallback(_ message: String) {
        print("Metal 4 submission failed", message)
        if requireModern { failure = message }
        modern = nil
        usedScaling = false
    }
}
