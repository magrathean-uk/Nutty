import Foundation
import ImageIO
import MetalKit
import MetalFX
import os
import UniformTypeIdentifiers

/// Timed draws wait for each command to isolate GPU work. A separate untimed
/// burst checks resource reuse. Neither measures cadence or input latency.
@main @MainActor
struct GraphicsChecks {
    static func testPolicy() {
        var policy = ResolutionPolicy()
        func load(_ fraction: Double, scaled: Bool, rate: Int = 60) {
            policy.record(GPUResult(start: 1, end: 1 + fraction / Double(rate), error: nil, scaled: scaled), at: rate)
        }
        policy.setRate(60)
        for _ in 0..<11 { load(1, scaled: false) }
        precondition(!policy.scaled)
        load(0.4, scaled: false)
        for _ in 0..<12 { load(1, scaled: false) }
        precondition(policy.scaled)
        for _ in 0..<180 { load(0.4, scaled: false) }
        precondition(policy.scaled, "Late feedback from the old quality setting changed the policy")
        for _ in 0..<179 { load(0.4, scaled: true) }
        precondition(policy.scaled)
        load(0.4, scaled: true)
        precondition(!policy.scaled)
        policy.setRate(120)
        for _ in 0..<12 { load(1, scaled: false, rate: 120) }
        precondition(policy.scaled)
        policy.setRate(30)
        for _ in 0..<12 { load(1, scaled: false) }
        precondition(!policy.scaled)
        policy.setRate(60)
        for _ in 0..<12 {
            load(1, scaled: false, rate: 120)
            policy.record(GPUResult(start: 1, end: 2, error: "failed", scaled: false), at: 60)
            policy.record(GPUResult(start: 0, end: 2, error: nil, scaled: false), at: 60)
        }
        precondition(!policy.scaled, "Invalid timings must not trigger a resolution change")
    }

    struct Target {
        let pass = MTLRenderPassDescriptor()
        let texture: MTLTexture
        init(_ gpu: MTLDevice, _ w: Int, _ h: Int, backedDepth: Bool = false) throws {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: Renderer.colourFormat,
                                                             width: w, height: h, mipmapped: false)
            d.usage = .renderTarget
            d.storageMode = .shared
            guard let colour = gpu.makeTexture(descriptor: d) else { throw Renderer.Failure.noBuffer }
            texture = colour
            d.pixelFormat = .depth32Float
            d.storageMode = backedDepth ? .private : .memoryless
            guard let depth = gpu.makeTexture(descriptor: d) else { throw Renderer.Failure.noBuffer }
            pass.colorAttachments[0].texture = colour
            pass.colorAttachments[0].loadAction = .clear
            pass.colorAttachments[0].storeAction = .store
            pass.depthAttachment.texture = depth
            pass.depthAttachment.loadAction = .clear
            pass.depthAttachment.storeAction = .dontCare
        }
        func read() -> [UInt8] {
            let w = texture.width, h = texture.height
            var bytes = [UInt8](repeating: 0, count: w*h*4)
            bytes.withUnsafeMutableBytes {
                texture.getBytes($0.baseAddress!, bytesPerRow: w*4, from: MTLRegionMake2D(0,0,w,h), mipmapLevel: 0)
            }
            return bytes
        }
        func save(_ bytes: [UInt8], to url: URL) {
            let info = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue).union(.byteOrder32Little)
            let bitmap = CGImage(width: texture.width, height: texture.height, bitsPerComponent: 8,
                bitsPerPixel: 32, bytesPerRow: texture.width*4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: info, provider: CGDataProvider(data: Data(bytes) as CFData)!, decode: nil,
                shouldInterpolate: false, intent: .defaultIntent)!
            let dst = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
            CGImageDestinationAddImage(dst, bitmap, nil)
            precondition(CGImageDestinationFinalize(dst))
        }
    }

    static func measure(_ presenter: Presentation, _ pose: ViewPose, _ target: Target) throws -> (GPUResult, Double) {
        let signal = DispatchSemaphore(value: 0)
        let box = OSAllocatedUnfairLock<GPUResult?>(initialState: nil)
        let start = CACurrentMediaTime()
        _ = try presenter.submit(pose, into: target.pass, drawable: nil, displayLink: false,
                                 rate: 60, limitDuration: false) { result in
            box.withLock { $0 = result }
            signal.signal()
        }
        let cpu = (CACurrentMediaTime() - start) * 1000
        guard signal.wait(timeout: .now() + .seconds(10)) == .success,
              let result = box.withLock({ $0 }) else { throw Renderer.Failure.encoding }
        precondition(result.error == nil, result.error ?? "")
        precondition(result.milliseconds > 0)
        return (result, cpu)
    }

    /// The picture of a pose with nothing in it of the poses before. The shade of the crown lies in four layers, and each
    /// picture paints only one of them anew. The others stay from the pictures before while they are near enough, so
    /// the same pose drawn after other poses has a slightly other shade. Once each has had its turn all four are its own.
    static func settled(_ presenter: Presentation, _ pose: ViewPose, _ target: Target) throws -> [UInt8] {
        for _ in 0..<4 { _ = try measure(presenter, pose, target) }
        let first = target.read()
        _ = try measure(presenter, pose, target)
        let again = target.read()
        precondition(same(first, again, "A settled picture drawn once more"), "A pose never comes to rest")
        return again
    }

    static func compare(_ reference: [UInt8], _ test: [UInt8]) -> (changed: Int, mae: Double, bias: Double) {
        precondition(reference.count == test.count && !reference.isEmpty)
        var changed = 0, absolute = 0, shift = 0
        for i in stride(from: 0, to: reference.count, by: 4) {
            let before = absolute
            for c in 0..<3 {
                let difference = Int(test[i+c]) - Int(reference[i+c])
                absolute += abs(difference)
                shift += difference
            }
            if absolute > before { changed += 1 }
        }
        let channels = Double(reference.count / 4 * 3)
        return (changed, Double(absolute) / channels, Double(shift) / channels)
    }

    /// The same picture but for what nobody can see. Rays and blurs in half precision differ by a step now and then. On
    /// Metal 4 about one picture in a hundred that overlaps others has single points of far leaves, where several lie one
    /// over the other, a few steps off: some thousand by one to three of 255, some thirty by more, never wood or animal.
    /// The older path never shows it. A stale or torn picture has thousands of points that are far off, so those count.
    static func same(_ reference: [UInt8], _ test: [UInt8], _ what: String) -> Bool {
        if reference == test {return true}
        let far = compare(reference,test)
        var loud = 0
        for i in stride(from:0,to:reference.count,by:4) where (0..<3).contains(where:{abs(Int(test[i+$0])-Int(reference[i+$0])) > 8}) {loud += 1}
        print(what,"differs from the same one drawn alone:",far,"by more than 8 of 255 in",loud)
        return far.mae < 0.02 && loud < 100
    }

    // Submit more frames than allocator slots without waiting between draws.
    // Distinct destinations let us inspect every result after a mid-burst resize.
    static func testOverlap(_ gpu: MTLDevice, _ presenter: Presentation, _ poses: [ViewPose],
                            scaled: Bool) throws {
        let ticks = [0, 268, 510, 880, 1160, 1420, 380, 990]
        let targets = try ticks.indices.map { i in
            try (3...5).contains(i) ? Target(gpu, 401, 733, backedDepth: true) : Target(gpu, 317, 643)
        }
        var serial = [[UInt8]]()
        for (i, tick) in ticks.enumerated() {
            let (result, _) = try measure(presenter, poses[tick], targets[i])
            precondition(result.scaled == scaled)
            serial.append(targets[i].read())
        }
        let done = DispatchGroup()
        let passed = OSAllocatedUnfairLock(initialState: true)
        // Rotate poses within each size group so stale output fails.
        let order = [1, 2, 0, 4, 5, 3, 7, 6]
        for (i, source) in order.enumerated() {
            done.enter()
            _ = try presenter.submit(poses[ticks[source]], into: targets[i].pass, drawable: nil,
                                     displayLink: false, rate: 60, limitDuration: false) { result in
                if result.error != nil || result.scaled != scaled { passed.withLock { $0 = false } }
                done.leave()
            }
        }
        precondition(done.wait(timeout: .now() + .seconds(10)) == .success && passed.withLock { $0 })
        for (i, source) in order.enumerated() {
            precondition(serial[i] != serial[source] && same(serial[source],targets[i].read(),"Overlapping frame \(i) of pose \(source)"),
                         "Resized or overlapping frames differed from the serial reference")
        }
    }

    /// The rule that steps down to two samples: it reacts to trouble that lasts and never swings.
    static func testSamples() {
        func run(_ policy: inout SamplePolicy, _ seconds: Int, late: Int = 0, load: Double = 0.4, hot: Bool = false, covered: Bool = true) -> Int {
            var changes = 0
            for _ in 0..<seconds {
                let before = policy.samples
                policy.second(frames:60,late:late,load:load,hot:hot)
                policy.rise(covered:covered)
                if policy.samples != before {changes += 1}
            }
            return changes
        }
        var p = SamplePolicy()
        precondition(run(&p,600) == 0 && p.samples == 4,"It steps down for nothing")
        // Single bad seconds are not trouble.
        for _ in 0..<50 {precondition(run(&p,2,late:30) == 0 && run(&p,1) == 0)}
        precondition(run(&p,3,late:30) == 1 && p.samples == 2,"Late frames do not count")
        // It waits for the calm, then for a moment that hides the change.
        precondition(run(&p,29) == 0 && run(&p,300,covered:false) == 0 && run(&p,1) == 1 && p.samples == 4)
        // Heat at once, and no way back while it lasts.
        precondition(run(&p,1,hot:true) == 1 && p.samples == 2 && run(&p,900,hot:true) == 0)
        // No way back either while two samples only just do.
        p = SamplePolicy()
        _ = run(&p,10,late:30)
        precondition(p.samples == 2 && run(&p,900,load:0.7) == 0)
        // A phone that can do with two samples and not with four: the worst case for swinging.
        p = SamplePolicy()
        var changes = [Int]()
        for second in 0..<3600 {
            let before = p.samples
            p.second(frames:60,late:before == 4 ? 40 : 0,load:0.4,hot:false)
            p.rise(covered:second%12 == 0)
            if p.samples != before {changes.append(second)}
        }
        let down = zip(changes,changes.dropFirst()).map {$1-$0}
        print("Samples changed at seconds",changes)
        precondition(changes.count <= 14 && changes.filter {$0 > 1800}.count <= 2,"It swings")
        precondition(down.allSatisfy {$0 >= SamplePolicy.trouble})
        // Little is drawn in a pause. It proves nothing.
        p = SamplePolicy()
        for _ in 0..<100 {p.second(frames:3,late:3,load:2,hot:false)}
        precondition(p.samples == 4)
        print("The rule for samples passed")
    }

    /// The rule for 60, 80 and 120 Hz: up only on proof and out of sight, down at lasting trouble and never back.
    static func testRate() {
        func run(_ p: inout RatePolicy, _ seconds: Int, ms: Double, late: Int = 0, samples: Int = 4, tired: Bool = false, covered: Bool = true) {
            for _ in 0..<seconds {
                p.second(frames:p.rate,late:late,time:ms/1000,samples:samples,tired:tired)
                p.rise(covered:covered)
            }
        }
        var p = RatePolicy()
        run(&p,2,ms:4)
        precondition(p.rate == 60)
        run(&p,60,ms:4,covered:false)
        precondition(p.rate == 60,"It changes in the open")
        run(&p,1,ms:4)
        precondition(p.rate == 120)
        // One bad second is nothing, two are.
        run(&p,1,ms:4,late:20);run(&p,1,ms:4)
        precondition(p.rate == 120)
        run(&p,2,ms:8.2,covered:false)
        precondition(p.rate == 80 && p.ceiling == 80)
        run(&p,900,ms:4)
        precondition(p.rate == 80,"It tries again what failed")
        run(&p,1,ms:4,tired:true)
        precondition(p.rate == 60)
        run(&p,900,ms:4)
        precondition(p.rate == 60)
        p = RatePolicy()
        run(&p,60,ms:7)
        precondition(p.rate == 80)
        p = RatePolicy()
        run(&p,60,ms:9)
        precondition(p.rate == 60)
        // A rough start at 60 does not spoil the rest.
        p = RatePolicy()
        run(&p,5,ms:4,late:20)
        run(&p,4,ms:4)
        precondition(p.rate == 120)
        // Smooth edges first.
        p = RatePolicy()
        run(&p,60,ms:3,samples:2)
        precondition(p.rate == 60)
        print("The rule for the rate passed")
    }

    static func main() throws {
        // A check that traps must still show what it had measured.
        setbuf(stdout,nil)
        testPolicy()
        testSamples()
        testRate()
        let env = ProcessInfo.processInfo.environment
        let width = Int(env["FRAME_WIDTH"] ?? "") ?? 1206
        let height = Int(env["FRAME_HEIGHT"] ?? "") ?? 2622
        let count = Int(env["GRAPHICS_FRAMES"] ?? "") ?? 120
        precondition((64...8192).contains(width) && (64...8192).contains(height) && (6...1500).contains(count))
        let folder = URL(fileURLWithPath: CommandLine.arguments[1])
        guard #available(macOS 27, *), let gpu = MTLCreateSystemDefaultDevice(), gpu.supportsFamily(.metal4),
              MTLFXSpatialScalerDescriptor.supportsMetal4FX(gpu) else { throw Renderer.Failure.noDevice }
        let legacy = try Renderer(device: gpu, preferModernShaders: false)
        let current = try Renderer(device: gpu)
        let shadowMap = try current.makeShadow()
        precondition(current.sceneTextures(shadowMap: shadowMap).allSatisfy { $0.slot < Renderer.textureSlots }, "A texture lies beyond what Metal 4 is told to expect")
        precondition(current.libraryName == "Forest41" && legacy.libraryName == "default")
        let names = ["classic", "metal4", "metalfx"]
        let presenters = try [
            Presentation(legacy, environment: ["NUTTY_METAL":"legacy"]),
            Presentation(current, environment: ["NUTTY_METAL":"4"]),
            Presentation(current, environment: ["NUTTY_METAL":"4", "NUTTY_METALFX":"1"])
        ]
        let screen = try Target(gpu, width, height)
        let resized = try Target(gpu, 317, 643)
        var run = Climb()
        run.start()
        var poses: [ViewPose] = []
        for tick in 0..<1500 {
            poses.append(ViewPose(run: run))
            _ = run.step(steer: traceSteer(tick))
        }
        precondition(run.phase == .summit)
        // A tiny surface skips scaling. The same presenter must resume
        // scaling on the first suitable target in the overlap test.
        let small = try Target(gpu, 55, 97)
        let (smallResult, _) = try measure(presenters[2], poses[0], small)
        precondition(!smallResult.scaled)
        print(gpu.name, width, height, count, "matched frames, one command in flight")
        for (i, p) in presenters.enumerated() {
            print(names[i], p.driver)
            // One burst can miss a fault of timing, so there are five.
            for _ in 0..<5 { try testOverlap(gpu, p, poses, scaled: i == 2) }
            for n in 0..<12 {
                let target = n < 3 ? resized : screen
                let (result, _) = try measure(p, poses[250+n], target)
                precondition(result.scaled == (i == 2), "Required graphics path was unavailable")
            }
        }
        // The squirrel's hairs are fitted to the pixels of the picture, on either path.
        var behind = poses[250]
        behind.chase = 1
        _ = try measure(presenters[0], behind, resized)
        let early = resized.read(), coat = try settled(presenters[0], behind, resized)
        print("The squirrel right after other poses against the same one at rest:", compare(coat, early))
        let hair = compare(coat, try settled(presenters[1], behind, resized))
        print("Squirrel from behind in a small window, Metal 4 against classic: RGB error", hair.mae)
        resized.save(coat,to:folder.appendingPathComponent("behind-classic.png"))
        resized.save(resized.read(),to:folder.appendingPathComponent("behind-metal4.png"))
        print("Places in one picture, at most:", PlaceList.most, "of", PlaceList.limit)
        precondition(PlaceList.most < PlaceList.limit/2, "Metal 4 is running out of room for the places of things")
        precondition(hair.mae < 0.25, "The paths draw the squirrel's hair differently")
        // Two samples and back again, on both paths. The way back must give the very same picture.
        for (scene, pair) in [(legacy,[presenters[0]]),(current,[presenters[1],presenters[2]])] {
            for presenter in pair {
                var ready = false
                presenter.prepare(samples:2) {ready = true}
                while !ready {RunLoop.main.run(until:Date().addingTimeInterval(0.01))}
            }
            precondition(scene.sample(2))
        }
        var two: [[UInt8]] = []
        for presenter in presenters.prefix(2) {
            two.append(try settled(presenter, behind, resized))
        }
        let across = compare(two[0], two[1]), against = compare(coat, two[0])
        print("Two samples, Metal 4 against classic: RGB error", across.mae, "and against four", against.mae)
        precondition(across.mae < 0.25 && against.mae > 0 && against.mae < 6 && abs(against.bias) < 0.5)
        precondition(legacy.sample(4) && current.sample(4))
        let back = try settled(presenters[0], behind, resized)
        precondition(same(coat,back,"The squirrel with four samples again"), "Four samples do not come back as they were")
        var timings = "index,tick,order,path,cpu_submit_ms,gpu_ms\n"
        var stats = "tick,path,changed_pixels,rgb_mae,signed_rgb_bias\n"
        let orders = [[0,1,2],[2,1,0],[1,2,0],[0,2,1],[2,0,1],[1,0,2]]
        for j in 0..<count {
            let tick = j * poses.count / count
            try autoreleasepool {
                for (order, index) in orders[j % orders.count].enumerated() {
                    let (result, cpu) = try measure(presenters[index], poses[tick], screen)
                    precondition(result.scaled == (index == 2))
                    timings += "\(j),\(tick),\(order),\(names[index]),\(cpu),\(result.milliseconds)\n"
                }
            }
        }
        for tick in [0, 268, 510, 880, 1160, 1420] {
            try autoreleasepool {
                var reference: [UInt8] = []
                for (index, presenter) in presenters.enumerated() {
                    _ = try measure(presenter, poses[tick], screen)
                    let image = screen.read()
                    if tick == 268 {
                        screen.save(image, to: folder.appendingPathComponent(names[index] + ".png"))
                    }
                    if index == 0 {
                        reference = image
                        // Ignore alpha. An opaque black frame must fail.
                        var low = 255, high = 0
                        for i in stride(from: 1, to: image.count, by: 4) {
                            low = min(low, Int(image[i]))
                            high = max(high, Int(image[i]))
                        }
                        precondition(high - low > 32)
                    } else {
                        let delta = compare(reference, image)
                        stats += "\(tick),\(names[index]),\(delta.changed),\(delta.mae),\(delta.bias)\n"
                        print("tick", tick, names[index], delta)
                        precondition(abs(delta.bias) < 4 && delta.mae < (index == 1 ? 0.5 : 20))
                    }
                }
            }
        }
        try timings.write(to: folder.appendingPathComponent("timings.csv"), atomically: true, encoding: .utf8)
        try stats.write(to: folder.appendingPathComponent("differences.csv"), atomically: true, encoding: .utf8)
        print("Validated native rendering, scale decisions, overlapping frames, resize and MetalFX output")
    }
}
