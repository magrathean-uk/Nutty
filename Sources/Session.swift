import SwiftUI
import MetalKit
import GameController
#if os(iOS)
import CoreMotion
#endif
#if os(macOS)
import AppKit
#endif

final class Session: NSObject, ObservableObject, MTKViewDelegate {
    @Published private(set) var phase = RunPhase.ready
    @Published private(set) var metres: Float = 0
    @Published private(set) var best = Float(UserDefaults.standard.double(forKey: "bestMetres"))
    @Published private(set) var loaded = false
    @Published private(set) var failure: String?
    @Published private(set) var warning: String?
    @Published private(set) var fps = 0
    @Published var highRate = false { didSet { setCadence() } }
    @Published var telemetry = false
    @Published private(set) var fastDisplay = false
    @Published private(set) var tiltAvailable = false
    @Published var dragOnly = false {
        didSet {
            tilt = Tilt()
            warning = nil
            #if os(iOS)
            motionSteer = 0
            #endif
        }
    }
    private var run = Climb()
    private var render: Renderer?
    private let audio = WoodlandAudio()
    private weak var view: MTKView?
    private var lastTime = 0.0, debt = 0.0, frameCount = 0, fpsStart = 0.0
    private var isActive = true
    private var previous = Climb()
    private var rateEpoch = 0
    #if PRESENTATION_TEST
    var measurePresentation: ((Int, Double) -> Void)?
    var measureGPU: ((Int, Double) -> Void)?
    private(set) var serial = 0
    #else
    /// Nil unless the launch environment asks for a frame audit.
    private let capture = FrameCapture.fromEnvironment()
    #endif
    private var tilt = Tilt()
    private var held: Set<UInt16> = []
    private var drag: Float?
    private var remoteTurn: Float = 0
    private var remoteUntil: TimeInterval = 0
    private var oldButton = false
    #if os(iOS)
    private let motion = CMMotionManager()
    private var lastSample: TimeInterval = -1
    private var motionSteer: Float = 0
    #endif
    #if os(macOS)
    private var monitor: Any?
    #endif

    func attach(_ canvas: MTKView) {
        view = canvas
        #if !PRESENTATION_TEST
        if let capture {
            warning = capture.notice
            capture.onNotice = { [weak self] text in self?.warning = text }
            capture.onStop = { [weak self] in self?.pause() }
        }
        #endif
        guard let gpu = canvas.device else {failure = "Metal is unavailable on this device.";return}
        canvas.colorPixelFormat = Renderer.colourFormat
        canvas.depthStencilPixelFormat = .depth32Float
        canvas.clearColor = MTLClearColorMake(0.025,0.042,0.029,1)
        canvas.isPaused = true
        canvas.delegate = self
        canvas.framebufferOnly = true
        #if os(iOS)
        fastDisplay = (canvas.window?.screen ?? UIScreen.main).maximumFramesPerSecond >= 120
        if motion.isDeviceMotionAvailable {
            motion.deviceMotionUpdateInterval = 0.01
            motion.startDeviceMotionUpdates()
            tiltAvailable = true
        }
        #elseif os(macOS)
        fastDisplay = (NSScreen.main?.maximumFramesPerSecond ?? 60) >= 120
        monitor = NSEvent.addLocalMonitorForEvents(matching:[.keyDown,.keyUp]) { [weak self] event in
            guard let self = self, event.modifierFlags.intersection([.command,.control,.option]).isEmpty else {return event}
            let k = event.keyCode
            if [123,124,0,2].contains(k) {
                if event.type == .keyDown {self.held.insert(k)} else {self.held.remove(k)}
                return nil
            }
            if [36,49,53].contains(k) {
                if event.type == .keyDown && !event.isARepeat {
                    if k == 53 {self.pause()} else {self.action()}
                }
                return nil
            }
            return event
        }
        #endif
        setCadence()
        DispatchQueue.global(qos:.userInitiated).async { [weak self,weak canvas] in
            let result = Result { try Renderer(device:gpu) }
            DispatchQueue.main.async {
                guard let self = self, self.view === canvas else {return}
                switch result {
                case .success(let r):
                    self.render = r
                    self.loaded = true
                    #if os(macOS) && !PRESENTATION_TEST
                    if self.capture?.unfocusedTrial == true {
                        self.isActive = true
                        canvas?.window?.orderFrontRegardless()
                    }
                    #endif
                    canvas?.isPaused = !self.isActive
                case .failure(let e):
                    self.failure = "Could not prepare the oak. " + String(describing:e)
                    #if !PRESENTATION_TEST
                    self.capture?.fail(self.failure ?? "Load failure")
                    #endif
                }
            }
        }
    }

    /// An audit also holds its rate through the one summit frame before each retry.
    private var paced: Bool {
        #if !PRESENTATION_TEST
        if let capture, capture.running {return true}
        #endif
        return phase == .climbing
    }
    private var audited: Bool {
        #if PRESENTATION_TEST
        return false
        #else
        return capture != nil
        #endif
    }

    func setCadence() {
        view?.preferredFramesPerSecond = paced ? (highRate && fastDisplay ? 120 : 60) : 30
    }

    func action() {
        guard isActive && loaded else { return }
        if phase == .climbing {pause();return}
        #if os(iOS)
        if tiltAvailable && !dragOnly && GCController.current?.extendedGamepad == nil
            && (!tilt.fresh(at:CACurrentMediaTime()) || !tilt.calibrate()) {
            warning = "Hold steady for a moment, then try again."
            return
        }
        motionSteer = 0
        #endif
        if phase == .paused {run.resume()} else {run.start()}
        previous = run
        rateEpoch += 1
        phase = run.phase
        metres = run.height
        warning = nil
        lastTime = 0
        debt = 0
        frameCount = 0
        fps = 0
        fpsStart = 0
        drag = nil
        setCadence()
        audio.start()
    }
    func pause() {
        #if !PRESENTATION_TEST
        capture?.interrupted()
        #endif
        held.removeAll()
        drag = nil
        remoteUntil = 0
        guard phase == .climbing else {return}
        run.pause()
        rateEpoch += 1
        phase = run.phase
        audio.pause()
        setCadence()
    }

    func setActive(_ active: Bool) {
        #if os(macOS) && !PRESENTATION_TEST
        if capture?.unfocusedTrial == true { return }
        #endif
        isActive = active
        if !active {pause(); tilt = Tilt()}
        view?.isPaused = !active || !loaded
        #if os(iOS)
        if !active {
            motion.stopDeviceMotionUpdates()
            lastSample = -1
            motionSteer = 0
        }
        else if tiltAvailable && !motion.isDeviceMotionActive {motion.startDeviceMotionUpdates()}
        #endif
    }

    func dragInput(_ value: Float?) { drag = value.map { max(-1,min(1,$0)) } }
    func pulse(_ direction: Float) { remoteTurn = direction; remoteUntil = CACurrentMediaTime()+0.26 }

    private func steer(at now: Double) -> Float {
        var value: Float = 0
        #if os(iOS)
        if let sample = motion.deviceMotion, sample.timestamp != lastSample {
            lastSample = sample.timestamp
            motionSteer = tilt.read(x:sample.gravity.x,y:sample.gravity.y,at:sample.timestamp,idle:phase != .climbing)
            if tilt.ready && warning != nil && !audited { warning = nil }
        }
        if tiltAvailable && !dragOnly && GCController.current?.extendedGamepad == nil {
            if phase == .climbing && (!tilt.isUpright || !tilt.fresh(at:now)) {
                pause()
                warning = tilt.isUpright ? "Motion stopped. Hold still or switch to drag." : "Hold the phone upright to resume."
                motionSteer = 0
                tilt = Tilt()
            }
            value = motionSteer
        }
        #endif
        if let pad = GCController.current?.extendedGamepad {
            // tvOS sends Select and Menu through the focus system. Polling A
            // here as well would start and pause on a single press.
            #if !os(tvOS)
            let pressed=pad.buttonA.isPressed || pad.buttonMenu.isPressed
            if pressed && !oldButton {action()}
            oldButton = pressed
            #endif
            let x = pad.leftThumbstick.xAxis.value, d = pad.dpad.xAxis.value
            if abs(d) > 0.1 {return d}
            if abs(x) > 0.1 {return x}
        }
        if let x = drag {return x}
        if now < remoteUntil {return remoteTurn}
        if !held.isEmpty {
            let left = held.contains(0) || held.contains(123)
            let right = held.contains(2) || held.contains(124)
            return Float((right ? 1 : 0) - (left ? 1 : 0))
        }
        return value
    }

    #if !PRESENTATION_TEST
    /// Starts each audited climb on the first draw after the last one ended, as part of that draw's cost.
    private func direct(_ capture: FrameCapture, in view: MTKView, at now: Double) {
        if capture.waiting {
            guard capture.begin(view,fast:fastDisplay) else {return}
            #if os(iOS)
            dragOnly = true     // a phone lying still must not pause the trace
            #endif
            highRate = capture.rate == .oneTwenty
        }
        capture.beat(at:now)
        guard capture.running && phase != .climbing else {return}
        if phase == .impact {capture.fail("The fixed trace hit a branch at \(run.height) m");return}
        action()
        if phase == .climbing {capture.run += 1} else {capture.fail("A climb could not start")}
    }
    #endif

    func draw(in view: MTKView) {
        guard let render = render, view.drawableSize.height > 0 else {return}
        let now = CACurrentMediaTime()
        #if !PRESENTATION_TEST
        if let capture {direct(capture,in:view,at:now)}
        #endif
        #if !PRESENTATION_TEST || KEYBOARD_TEST
        let input = steer(at:now)
        #endif
        let delta = lastTime == 0 ? 0 : min(0.1,max(0,now-lastTime))
        lastTime = now
        if phase == .climbing {
            debt += delta
            while debt >= 1.0/120 && run.phase == .climbing {
                debt -= 1.0/120
                previous = run
                #if PRESENTATION_TEST && !KEYBOARD_TEST
                let demand = traceSteer(Int((run.elapsed * Climb.Tuning.ticksPerSecond).rounded()))
                #elseif PRESENTATION_TEST
                let demand = input
                #else
                let demand = capture?.running == true
                    ? traceSteer(Int((run.elapsed * Climb.Tuning.ticksPerSecond).rounded())) : input
                #endif
                for event in run.step(steer:demand) {
                    audio.play(event, surface: ContactSurface(event, in:run, growth:render.bark.growth))
                }
            }
            if abs(run.height-metres) > 0.045 {metres = run.height}
            audio.setSpeed(run.speed)
            if run.phase != phase {
                phase = run.phase
                metres = run.height
                if metres > best && !audited {
                    best = metres
                    UserDefaults.standard.set(Double(best),forKey:"bestMetres")
                }
                setCadence()
                DispatchQueue.main.asyncAfter(deadline:.now()+0.72) { [weak self] in
                    if self?.phase == .impact || self?.phase == .summit { self?.audio.stop() }
                }
            }
        }
        #if !PRESENTATION_TEST
        let audit = capture?.running == true ? capture : nil
        let asked = audit == nil ? 0 : CACurrentMediaTime()
        #endif
        guard let pass=view.currentRenderPassDescriptor,let drawable=view.currentDrawable else {return}
        #if !PRESENTATION_TEST
        let waited = audit == nil ? 0 : CACurrentMediaTime()-asked
        #endif
        let blend = phase == .climbing ? Float(min(debt*120,1)) : 1
        let pose=ViewPose(from:previous,to:run,blend:blend)
        do {
            let cmd = try render.encode(pose,into:pass,aspect:Float(view.drawableSize.width/view.drawableSize.height))
            #if !targetEnvironment(simulator)
            if telemetry && phase == .climbing {
                let epoch = rateEpoch
                drawable.addPresentedHandler { [weak self] frame in
                    let stamp = frame.presentedTime
                    guard stamp > 0 else { return }
                    DispatchQueue.main.async {
                        guard let s = self, s.rateEpoch == epoch, s.phase == .climbing else { return }
                        if s.fpsStart == 0 { s.fpsStart = stamp; return }
                        s.frameCount += 1
                        let elapsed = stamp-s.fpsStart
                        if elapsed >= 1 {
                            s.fps = Int((Double(s.frameCount)/elapsed).rounded())
                            s.fpsStart = stamp
                            s.frameCount = 0
                        }
                    }
                }
            }
            #endif
            #if PRESENTATION_TEST
            if phase == .climbing {
                let number = serial
                serial += 1
                drawable.addPresentedHandler { [weak self] frame in
                    let time = frame.presentedTime
                    guard time > 0 else { return }
                    DispatchQueue.main.async { self?.measurePresentation?(number,time) }
                }
                cmd.addCompletedHandler { [weak self] result in
                    let ms = (result.gpuEndTime-result.gpuStartTime)*1000
                    DispatchQueue.main.async { self?.measureGPU?(number,ms) }
                }
            }
            #else
            let number = audit?.observe(drawable,cmd,at:now)
            #endif
            #if targetEnvironment(simulator)
            cmd.present(drawable)
            #else
            // A fast panel can present a 60 Hz frame a refresh too early,
            // producing alternating short and long gaps. Leave a small clock tolerance.
            if paced && fastDisplay && !highRate {
                cmd.present(drawable,afterMinimumDuration:0.016)
            } else {
                cmd.present(drawable)
            }
            #endif
            cmd.commit()
            #if !PRESENTATION_TEST
            if let audit, let number {
                func ticks(_ climb: Climb) -> Double { Double((climb.elapsed*Climb.Tuning.ticksPerSecond).rounded()) }
                let start = ticks(previous)
                audit.record(number,clock:start+(ticks(run)-start)*Double(blend),height:pose.height,submitted:now,waited:waited)
            }
            #endif
        } catch {
            #if !PRESENTATION_TEST
            capture?.fail("Drawing stopped. " + String(describing:error))
            #endif
            pause()
            failure = "Drawing stopped. " + String(describing:error)
            view.isPaused = true
        }
    }
    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    deinit {
        #if os(macOS)
        if let monitor {NSEvent.removeMonitor(monitor)}
        #elseif os(iOS)
        motion.stopDeviceMotionUpdates()
        #endif
    }
}
