import MetalKit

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

@MainActor
protocol ModernDrawing: AnyObject {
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
    }

    func submit(_ pose: ViewPose, into pass: MTLRenderPassDescriptor,
                drawable: CAMetalDrawable?, displayLink: Bool, rate: Int, limitDuration: Bool,
                completion: GPUCompletion?) throws -> Double {
        guard let output = pass.colorAttachments[0].texture else { throw Renderer.Failure.encoding }
        guard failure == nil else { throw Renderer.Failure.encoding }
        let minimum: Double? = !displayLink && limitDuration ? 0.016 : nil
        if let modern {
            if scaling == .adaptive { resolution.setRate(rate) }
            let useFX = scaling == .on || resolution.scaled
            let observeScale = scaling != .off
            do {
                return try modern.submit(pose, into: pass, drawable: drawable, scaled: useFX,
                                  minimumDuration: minimum) { [weak self] result in
                    completion?(result)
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
            } catch {
                if requireModern { throw error }
                fallback(String(describing: error))
            }
        }
        let aspect = Float(output.width) / Float(output.height)
        let gate = underWay
        guard gate.wait(timeout: .now() + .seconds(1)) == .success else { throw Renderer.Failure.encoding }
        let command: MTLCommandBuffer
        do { command = try scene.encode(pose, into: pass, aspect: aspect) } catch { gate.signal();throw error }
        command.addCompletedHandler { _ in gate.signal() }
        if let completion {
            command.addCompletedHandler { result in
                let error = result.status == .completed ? nil : (result.error?.localizedDescription ?? "GPU command failed")
                completion(GPUResult(start: result.gpuStartTime, end: result.gpuEndTime, error: error, scaled: false))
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
        return submitted
    }

    private func fallback(_ message: String) {
        print("Metal 4 submission failed", message)
        if requireModern { failure = message }
        modern = nil
        usedScaling = false
    }
}
