import SwiftUI
import MetalKit
import GameController
#if os(iOS)
import CoreMotion
#endif
#if os(macOS)
import AppKit
#endif

// Publish only a change the decimal readout can show. Its subscriber
// is the label itself, so moving one tenth never rebuilds the control tree.
@MainActor
final class HeightCounter: ObservableObject {
    @Published private(set) var tenths = 0
    func show(_ metres:Float) {
        let next = Int((metres*10).rounded())
        if next != tenths {tenths = next}
    }
}

#if os(macOS)
extension NSScreen {
    /// The Mac's own display, if it is in use. Measurements and tests open there.
    static var builtIn: NSScreen? {
        screens.first {
            let id = $0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
            return id.map {CGDisplayIsBuiltin($0.uint32Value) != 0} ?? false
        }
    }
}
#endif

@MainActor
final class Session: NSObject, ObservableObject, MTKViewDelegate, @MainActor CAMetalDisplayLinkDelegate {
    @Published private(set) var phase = RunPhase.ready {
        didSet {
            #if !os(macOS)
            // Tilt and a game controller never touch the screen, so the system
            // counts a climb as idle time. Menus may still dim and lock. An
            // audit holds the display itself while it runs. Play that goes on
            // after it has ended is ordinary play again.
            if capture?.running != true {
                UIApplication.shared.isIdleTimerDisabled = phase == .climbing
            }
            #endif
        }
    }
    let counter = HeightCounter()
    var metres: Float {run.height}
    @Published private(set) var best = Float(UserDefaults.standard.double(forKey: "bestMetres"))
    @Published private(set) var loaded = false
    @Published private(set) var failure: String?
    @Published private(set) var warning: String?
    @Published private(set) var fps = 0
    @Published var highRate = Choice.highRate.saved { didSet { setCadence(); keep(.highRate,highRate) } }
    @Published var telemetry = Choice.telemetry.saved { didSet { keep(.telemetry,telemetry) } }
    @Published private(set) var fastDisplay = false
    @Published private(set) var tiltAvailable = false
    @Published private(set) var controllerReady = false
    @Published var dragOnly = Choice.dragOnly.saved {
        didSet {
            keep(.dragOnly,dragOnly)
            startBy = nil
            warning = nil
            #if os(iOS)
            updateMotion()
            #endif
        }
    }
    /// The three choices on the start screen survive a relaunch. A frame audit
    /// sets its own and must neither read nor change what the player picked.
    private enum Choice: String {
        case highRate, telemetry, dragOnly
        @MainActor var saved: Bool {
            ProcessInfo.processInfo.environment["AUDIT_SECONDS"] == nil && UserDefaults.standard.bool(forKey:rawValue)
        }
    }
    private func keep(_ choice: Choice, _ value: Bool) {
        if !audited {UserDefaults.standard.set(value,forKey:choice.rawValue)}
    }
    /// Saved on a pause as well as at the end, so that closing the app from
    /// the pause screen keeps a height that was reached.
    private func keepBest() {
        guard metres > best && !audited else {return}
        best = metres
        UserDefaults.standard.set(Double(best),forKey:"bestMetres")
    }
    /// On a tilt run only the calibrated sensor steers. A finger brushing
    /// the glass must not replace two physics ticks with a full turn.
    var acceptsDrag: Bool { !controllerReady && (!tiltAvailable || dragOnly) }
    private var run = Climb()
    private var recording: RunRecord?
    private var render: Renderer?
    private var presentation: Presentation?
    #if PRESENTATION_TEST
    var graphicsDriver: String { presentation?.driver ?? "unavailable" }
    var scaledImage: Bool { presentation?.usedScaling == true }
    #endif
    #if PANEL_CHECK
    var testRenderer: Renderer? {render}
    private(set) var testPose: ViewPose?
    #endif
    private let audio = WoodlandAudio()
    private weak var view: MTKView?
    private var lastTime = 0.0, debt = 0.0, frameCount = 0, fpsStart = 0.0
    private var isActive = true
    var reduceMotion = false
    private var endingAt: TimeInterval?
    private var previous = Climb()
    private var poseTiming = PoseTiming()
    private var forest = ForestClock()
    private var rateEpoch = 0
    #if PRESENTATION_TEST
    var measurePresentation: ((Int, Double) -> Void)?
    var measureGPU: ((Int, Double) -> Void)?
    private(set) var serial = 0
    #else
    /// Nil unless the launch environment asks for a frame audit.
    private let capture = FrameCapture.fromEnvironment()
    #endif
    // Let the layer supply one drawable per display-link tick. Don't also ask
    // MetalKit for a drawable while a link owns this layer.
    private var displayLink: CAMetalDisplayLink?
    private(set) var requestedRate: Int?
    private var depthTarget: MTLTexture?

    private func installLink(_ canvas: MTKView) {
        displayLink?.invalidate()
        displayLink = nil
        requestedRate = nil
        depthTarget = nil
        #if !targetEnvironment(simulator)
        let env = ProcessInfo.processInfo.environment
        // The Mac comparison lowered draw-to-display time with one frame
        // requested. Keep mobile MetalKit scheduling until device measurements.
        #if os(macOS)
        let latency = env["NUTTY_LINK_TRIAL"].flatMap(Float.init) ?? 1
        #else
        let latency = env["NUTTY_LINK_TRIAL"].flatMap(Float.init) ?? 0
        #endif
        guard let layer = canvas.layer as? CAMetalLayer else {return}
        guard latency == 1 || latency == 2 else {
            // Compare MetalKit's drawable queue without changing a link the
            // system manages. Only a developer launch can select two here.
            if let count = Int(env["NUTTY_DRAWABLES"] ?? ""), (2...3).contains(count) {
                layer.maximumDrawableCount = count
            }
            return
        }
        let link = CAMetalDisplayLink(metalLayer:layer)
        link.isPaused = true
        link.preferredFrameLatency = latency
        link.delegate = self
        link.add(to:.main, forMode:.common)
        displayLink = link
        #if !PRESENTATION_TEST
        capture?.driver = "CAMetalDisplayLink, requested latency \(latency)"
        #endif
        #endif
    }

    private func drawWhenReady() {
        let stopped = !loaded || !isActive || failure != nil
        view?.isPaused = displayLink != nil || stopped
        displayLink?.isPaused = stopped
    }

    private func targets(_ drawable: CAMetalDrawable, on view: MTKView) -> MTLRenderPassDescriptor? {
        let colour = drawable.texture
        if depthTarget?.width != colour.width || depthTarget?.height != colour.height {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.depth32Float,width:colour.width,
                                                          height:colour.height,mipmapped:false)
            // Depth is cleared, used within this pass and discarded.
            // The separate sampled shadow map keeps private storage.
            d.storageMode = view.depthStencilStorageMode
            d.usage = [.renderTarget]
            depthTarget = colour.device.makeTexture(descriptor:d)
            depthTarget?.label = "Climb depth"
        }
        guard let depthTarget else {return nil}
        let pass = MTLRenderPassDescriptor()
        let attachment = pass.colorAttachments[0]!
        attachment.texture = colour
        attachment.loadAction = .clear
        attachment.clearColor = view.clearColor
        attachment.storeAction = .store
        pass.depthAttachment.texture = depthTarget
        pass.depthAttachment.loadAction = .clear
        pass.depthAttachment.clearDepth = 1
        pass.depthAttachment.storeAction = .dontCare
        return pass
    }

    func metalDisplayLink(_ link: CAMetalDisplayLink, needsUpdate update: CAMetalDisplayLink.Update) {
        guard let view, link === displayLink, !link.isPaused else {return}
        autoreleasepool { drawFrame(in:view, update:update) }
    }

    private var steering = MotionSteering()
    private var controller: ObjectIdentifier?
    private var hand = HandSteering()
    private var oldButton = false
    /// A tilt start waits this long for the phone to settle after the tap.
    private static let patience = 3.0
    private var startBy: Double?
    #if os(iOS) || PANEL_CHECK
    @Published private(set) var tiltGuide = MotionSteering.Preparation.steady
    private func receiveGravity(x: Double, y: Double, measured: Double, arrived: Double) {
        steering.receive(x:x,y:y,measured:measured,received:arrived)
        if warning != nil && steering.preparation(at:arrived) == .ready && !audited {
            warning = nil
        }
    }
    #endif
    #if PANEL_CHECK
    func enableTestGravity() {tiltAvailable = true}
    func testGravity(_ radians: Double, at stamp: Double) {
        receiveGravity(x:sin(radians),y:-cos(radians),measured:stamp,arrived:CACurrentMediaTime())
    }
    #endif
    #if os(iOS)
    private let motion = CMMotionManager()
    private var impactFeedback: UIImpactFeedbackGenerator?
    private var primedFor: Float?
    /// MetalKit does not promise that the view still has its old size in the callback.
    private var drawnSize = CGSize.zero
    /// An unprepared generator can answer late. Wake it under a second before
    /// each row of branches. Preparing does not move the phone.
    private func primeImpact() {
        guard !controllerReady, !reduceMotion,
              let next = run.boughs.lazy.map(\.height).filter({$0 > self.run.height}).min(),
              next-run.height < 1.2, primedFor != next else {return}
        primedFor = next
        impactFeedback?.prepare()
    }
    private var generation = 0
    private func updateMotion() {
        generation += 1
        let current = generation
        motion.stopDeviceMotionUpdates()
        steering.stop()
        guard isActive, tiltAvailable, !dragOnly, !controllerReady else {return}
        motion.deviceMotionUpdateInterval = 0.01
        // The two displays of an iPhone Duo face opposite ways, and the inner one
        // can turn. Read gravity along the view, not along the hardware.
        if #available(iOS 27.0, *) {motion.deviceMotionBody = view}
        motion.startDeviceMotionUpdates(to:.main) { [weak self] sample, error in
            let arrived = CACurrentMediaTime()
            guard let self, self.generation == current else {return}
            guard let sample, error == nil else {self.steering.interrupt();return}
            self.receiveGravity(x:sample.gravity.x,y:sample.gravity.y,measured:sample.timestamp,arrived:arrived)
        }
    }
    #endif
    #if os(macOS)
    private var monitor: Any?
    var buttonFocused = false
    private var spaceIsForButton = false, tabbed = false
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
        #if !targetEnvironment(simulator)
        if gpu.supportsFamily(.apple7) {
            canvas.depthStencilStorageMode = .memoryless
        }
        #endif
        canvas.depthStencilPixelFormat = .depth32Float
        canvas.clearColor = MTLClearColorMake(0.025,0.042,0.029,1)
        canvas.isPaused = true
        canvas.delegate = self
        canvas.framebufferOnly = true
        #if os(iOS)
        if !audited {
            if #available(iOS 17.5, *) {
                impactFeedback = UIImpactFeedbackGenerator(style:.rigid,view:canvas)
            } else {
                impactFeedback = UIImpactFeedbackGenerator(style:.rigid)
            }
        }
        drawnSize = canvas.drawableSize
        tiltAvailable = motion.isDeviceMotionAvailable
        updateMotion()
        #elseif os(macOS)
        for change in [NSWindow.didChangeScreenNotification,NSApplication.didChangeScreenParametersNotification] {
            NotificationCenter.default.addObserver(self,selector:#selector(screenChanged),name:change,object:nil)
        }
        monitor = NSEvent.addLocalMonitorForEvents(matching:[.keyDown,.keyUp]) { [weak self] event in
            guard let self else {return event}
            let k = event.keyCode
            // Release the held key even if a modifier went down in the meantime.
            if event.type == .keyUp, self.hand.key(k,down:false,at:CACurrentMediaTime()) {return nil}
            guard event.modifierFlags.intersection([.command,.control,.option]).isEmpty else {return event}
            if [123,124,0,2].contains(k) {
                if event.type == .keyDown {self.hand.key(k,down:true,at:CACurrentMediaTime())}
                return nil
            }
            // With keyboard navigation on, Space presses the button that Tab has
            // reached. macOS gives one the focus by itself when a panel appears, and
            // then Space still starts the climb. During a climb it always pauses.
            if k == 48 && event.type == .keyDown && self.phase != .climbing {self.tabbed = true}
            if k == 49 {
                if event.type == .keyDown {self.spaceIsForButton = self.tabbed && self.buttonFocused && self.phase != .climbing}
                if self.spaceIsForButton {return event}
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
        #if os(macOS) && !PRESENTATION_TEST
        // A measurement opens on the Mac's own display, not on the desk monitor.
        if capture?.unfocusedTrial == true, let window = canvas.window, let screen = NSScreen.builtIn {
            window.setFrameOrigin(NSPoint(x:screen.visibleFrame.minX+20,y:screen.visibleFrame.minY+20))
        }
        if capture?.settings.phonePixels == true {
            canvas.autoResizeDrawable = false
            canvas.drawableSize = CGSize(width:1206,height:2622)
        }
        #endif
        installLink(canvas)
        readDisplay()
        setCadence()
        DispatchQueue.global(qos:.userInitiated).async { [weak self,weak canvas] in
            let result = Result { try Renderer(device:gpu) }
            DispatchQueue.main.async {
                guard let self = self, self.view === canvas else {return}
                switch result {
                case .success(let r):
                    let presentation: Presentation
                    do { presentation = try Presentation(r) }
                    catch {
                        self.failure = "Could not prepare Metal. " + String(describing: error)
                        #if !PRESENTATION_TEST
                        self.capture?.fail(self.failure ?? "Graphics load failed")
                        #endif
                        return
                    }
                    self.render = r
                    self.presentation = presentation
                    #if !PRESENTATION_TEST
                    self.capture?.driver += ", \(presentation.driver), colour samples \(r.samples)"
                    if let canvas, let layer = canvas.layer as? CAMetalLayer {
                        self.capture?.driver += ", drawables \(layer.maximumDrawableCount)"
                        self.capture?.driver += canvas.depthStencilStorageMode == .memoryless
                            ? ", memoryless depth" : ", backed depth"
                    }
                    #endif
                    self.loaded = true
                    self.readDisplay()
                    #if os(macOS) && !PRESENTATION_TEST
                    if self.capture?.unfocusedTrial == true {
                        self.isActive = true
                        canvas?.window?.orderFrontRegardless()
                    }
                    #endif
                    self.drawWhenReady()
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
        return phase == .climbing || (phase == .impact && endingAt != nil && !reduceMotion)
    }
    private var audited: Bool {
        #if PRESENTATION_TEST
        return false
        #else
        return capture != nil
        #endif
    }

    /// The view may have no window yet at launch, and can move to a screen with
    /// another refresh rate later.
    private func readDisplay() {
        #if os(iOS)
        let rate = (view?.window?.screen ?? UIScreen.main).maximumFramesPerSecond
        #elseif os(macOS)
        let rate = (view?.window?.screen ?? NSScreen.main)?.maximumFramesPerSecond ?? 60
        #else
        let rate = 60
        #endif
        guard fastDisplay != (rate >= 120) else {return}
        fastDisplay.toggle()
        setCadence()
    }
    #if os(macOS)
    @objc private func screenChanged() {readDisplay()}
    #endif

    func setCadence() {
        let rate = paced ? (highRate && fastDisplay ? 120 : 60) : 30
        // A transition can change the HUD without changing the requested
        // rate. Do not restart an unchanged display clock on every retry.
        guard let view, rate != requestedRate else {return}
        requestedRate = rate
        if let displayLink {
            let requested = Float(rate)
            displayLink.preferredFrameRateRange = CAFrameRateRange(minimum:requested,maximum:requested,preferred:requested)
        } else {
            view.preferredFramesPerSecond = rate
        }
    }

    func action() {
        guard isActive && loaded && failure == nil else { return }
        if phase == .climbing {pause();return}
        #if os(iOS) || PANEL_CHECK
        if tiltAvailable && !dragOnly && !controllerReady && !steering.begin(at:CACurrentMediaTime()) {
            // A quick retry comes while the phone is still on its way back to the
            // middle. Keep the tap and start as soon as there is a neutral.
            tiltGuide = steering.preparation(at:CACurrentMediaTime())
            startBy = tiltGuide == .steady ? CACurrentMediaTime()+Self.patience : nil
            warning = tiltGuide == .steady ? "Hold steady" : tiltGuide.instruction
            return
        }
        startBy = nil
        #endif
        if phase == .paused {
            run.resume()
            recording?.resume()
        } else {
            run.start()
            forest.beginRun()
            recording = audited ? nil : RunRecord.configured(at:CACurrentMediaTime())
        }
        #if os(iOS)
        primedFor = nil     // it has gone back to sleep during a pause
        #elseif os(macOS)
        tabbed = false
        #endif
        previous = run
        endingAt = nil
        rateEpoch += 1
        phase = run.phase
        counter.show(run.height)
        warning = nil
        lastTime = 0
        debt = 0
        frameCount = 0
        fps = 0
        fpsStart = 0
        hand.begin()
        poseTiming = PoseTiming()
        setCadence()
        audio.start()
    }
    func pause() {
        #if !PRESENTATION_TEST
        capture?.interrupted()
        #endif
        startBy = nil
        hand.stop()
        guard phase == .climbing else {return}
        steering.stop()
        run.pause()
        rateEpoch += 1
        phase = run.phase
        keepBest()
        audio.pause()
        setCadence()
    }

    func setActive(_ active: Bool) {
        #if os(macOS) && !PRESENTATION_TEST
        if capture?.unfocusedTrial == true { return }
        #endif
        isActive = active
        if active {readDisplay()} else {pause()}
        drawWhenReady()
        #if os(iOS)
        updateMotion()
        #endif
    }

    func dragInput(_ value: Float?) {
        guard acceptsDrag && phase == .climbing else {return}
        hand.drag(value,at:CACurrentMediaTime())
    }
    func pulse(_ direction: Float) { hand.pulse(direction,at:CACurrentMediaTime()) }

    /// Touching the Siri Remote makes it the current controller, and it has no
    /// sticks. Stay with the gamepad in use, or take any other that is connected.
    private var gamepad: GCExtendedGamepad? {
        guard let current = GCController.current else {return nil}
        if let pad = current.extendedGamepad {return pad}
        let connected = GCController.controllers().compactMap(\.extendedGamepad)
        return connected.first {ObjectIdentifier($0) == controller} ?? connected.first
    }

    private func pollControls(at now: Double) {
        let pad = gamepad
        let identity = pad.map { ObjectIdentifier($0) }
        if identity != controller {
            controller = identity
            startBy = nil
            hand.disconnect(at:now)
            controllerReady = pad != nil
            oldButton = pad.map { $0.buttonA.isPressed || $0.buttonMenu.isPressed } ?? false
            #if os(iOS)
            updateMotion()
            #endif
            if phase == .climbing && !audited {
                pause()
                warning = pad == nil ? "Controller disconnected. Resume when ready." : "Controller connected. Resume when ready."
                return
            }
        }
        #if os(iOS) || PANEL_CHECK
        if phase != .climbing && tiltAvailable && !dragOnly && !controllerReady {
            let next = steering.preparation(at:now)
            if next != tiltGuide {tiltGuide = next}
            if let startBy {
                if next == .ready {
                    action()
                    return
                }
                if next == .upright || now > startBy {
                    self.startBy = nil
                    warning = next == .steady ? "Hold steady, then try again or tap Tilt for drag." : next.instruction
                }
            }
        }
        #endif
        if let issue = steering.problem(at:now) {
            pause()
            warning = issue.message
            return
        }
        if let pad {
            // tvOS sends Select and Menu through the focus system. Polling A
            // here as well would start and pause on a single press.
            #if !os(tvOS)
            let pressed=pad.buttonA.isPressed || pad.buttonMenu.isPressed
            if pressed && !oldButton {action()}
            oldButton = pressed
            #endif
            let x = pad.leftThumbstick.xAxis.value, d = pad.dpad.xAxis.value
            hand.pad(stick:x,dpad:d,at:CACurrentMediaTime())
        }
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
        action()
        if phase == .climbing {capture.started()} else {capture.fail("A climb could not start")}
    }
    #endif

    func draw(in view: MTKView) {
        if displayLink == nil {drawFrame(in:view,update:nil)}
    }

    private func drawFrame(in view: MTKView, update: CAMetalDisplayLink.Update?) {
        guard let render, let presentation, view.drawableSize.height > 0 else {return}
        let now = CACurrentMediaTime()
        #if !PRESENTATION_TEST
        if let capture {direct(capture,in:view,at:now)}
        #endif
        #if !PRESENTATION_TEST || KEYBOARD_TEST
        pollControls(at:now)
        #endif
        let forestTime = forest.sample(at:now,running:phase != .paused && !reduceMotion)
        let delta = lastTime == 0 ? 0 : min(0.1,max(0,now-lastTime))
        lastTime = now
        if phase == .climbing {
            debt += delta
            while debt >= 1.0/120 && run.phase == .climbing {
                debt -= 1.0/120
                previous = run
                let deadline = now-debt
                let reading = steering.reading(at:deadline)
                if steering.active && reading == nil {
                    pause()
                    warning = MotionSteering.Fault.interrupted.message
                    break
                }
                let delivered = hand.reading(at:deadline)
                #if !PRESENTATION_TEST || KEYBOARD_TEST
                let control = reading?.demand ?? delivered.demand
                #endif
                #if PRESENTATION_TEST && !KEYBOARD_TEST
                let demand = traceSteer(Int((run.elapsed * Climb.Tuning.ticksPerSecond).rounded()))
                #elseif PRESENTATION_TEST
                let demand = control
                #else
                let demand: Float
                if let capture, capture.running {
                    demand = capture.path.steer(Int((run.elapsed * Climb.Tuning.ticksPerSecond).rounded()))
                } else {
                    demand = control
                }
                #endif
                let events = run.step(steer:demand)
                #if !PRESENTATION_TEST
                capture?.check(events,in:run)
                #endif
                recording?.append(run,events:events,due:deadline,input:demand,
                                  source:reading == nil ? delivered.source : .tilt,
                                  sample:reading?.measured,delivered:reading?.received)
                for event in events {
                    audio.play(event, surface: ContactSurface(event, in:run, growth:render.bark.growth))
                    #if os(iOS)
                    // A single pulse only after play stops. Vibration mid-turn
                    // could itself affect the next gravity sample.
                    if event == .collision && !controllerReady && !reduceMotion {
                        impactFeedback?.impactOccurred(intensity:0.66)
                    }
                    #endif
                }
            }
            counter.show(run.height)
            #if os(iOS)
            primeImpact()
            #endif
            audio.move(run,forestTime:forestTime)
            if run.phase != phase {
                let completed = recording
                recording = nil
                completed?.finish()
                hand.stop(keepKeys:true)
                steering.stop()
                phase = run.phase
                endingAt = now
                keepBest()
                setCadence()
                let lastEpoch = rateEpoch
                DispatchQueue.main.asyncAfter(deadline:.now()+0.72) { [weak self] in
                    guard let self, self.rateEpoch == lastEpoch else {return}
                    if self.phase == .impact || self.phase == .summit { self.audio.stop() }
                }
            }
        }
        #if !PRESENTATION_TEST
        let audit = capture?.running == true ? capture : nil
        let asked = audit == nil ? 0 : CACurrentMediaTime()
        #endif
        let pass: MTLRenderPassDescriptor, drawable: CAMetalDrawable
        if let offered = update?.drawable {
            guard let layerPass = targets(offered,on:view) else {
                failure = "No depth target"
                pause()
                drawWhenReady()
                return
            }
            pass = layerPass
            drawable = offered
        } else {
            guard let screen = view.currentRenderPassDescriptor, let image = view.currentDrawable else {return}
            pass = screen
            drawable = image
        }
        #if !PRESENTATION_TEST
        let waited = audit == nil ? 0 : CACurrentMediaTime()-asked
        #endif
        let rawBlend = phase == .climbing ? Float(min(debt*120,1)) : 1
        let blend: Float
        if let update, phase == .climbing {
            blend = poseTiming.blend(step:run.ticks,raw:rawBlend,drawn:now,
                                     target:update.targetPresentationTimestamp)
        } else {
            blend = rawBlend
        }
        let tail: Float
        if phase == .impact || phase == .summit {
            tail = min(0.7,endingAt.map { Float(now-$0) } ?? 0.7)
            if tail >= 0.7 && endingAt != nil {
                endingAt = nil
                setCadence()
            }
        } else {
            tail = 0
        }
        var pose = ViewPose(from:previous,to:run,blend:blend,tail:tail,reduced:reduceMotion)
        // Recoil and paws were evaluated on the run clock. Wind and sky
        // keep their own time through ready, result and retry transitions.
        pose.time = forestTime
        #if PANEL_CHECK
        testPose = pose
        #endif
        do {
            var completion: GPUCompletion?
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
                completion = { [weak self] result in
                    DispatchQueue.main.async { self?.measureGPU?(number, result.milliseconds) }
                }
            }
            #else
            let number = audit?.observe(drawable, at: now)
            if let audit, let number {
                completion = { result in
                    DispatchQueue.main.async {
                        audit.completed(number, result.error == nil, start: result.start,
                                        end: result.end, scaled: result.scaled)
                    }
                }
            }
            #endif
            // CAMetalDisplayLink supplies its own presentation target.
            let submitted = try presentation.submit(pose, into: pass, drawable: drawable,
                displayLink: update != nil, rate: requestedRate ?? 60,
                limitDuration: paced && fastDisplay && !highRate, completion: completion)
            #if PRESENTATION_TEST
            _ = submitted
            #else
            if let audit, let number {
                let start = Double(previous.ticks), step = Double(run.ticks-previous.ticks)
                audit.record(number,clock:start+step*Double(blend),step:run.ticks,
                             unadjusted:start+step*Double(rawBlend),height:pose.height,
                             start:now,submitted:submitted,waited:waited,update:update)
            }
            #endif
        } catch {
            #if !PRESENTATION_TEST
            capture?.fail("Drawing stopped. " + String(describing:error))
            #endif
            pause()
            failure = "Drawing stopped. " + String(describing:error)
            drawWhenReady()
        }
    }
    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
        #if os(iOS)
        // Opening or closing an iPhone Duo resizes a running game while both
        // hands are busy with the hinge.
        guard size != drawnSize else {return}
        drawnSize = size
        readDisplay()
        if phase == .climbing {
            pause()
            warning = "The screen changed. Resume when ready."
        }
        #endif
    }

    isolated deinit {
        displayLink?.invalidate()
        #if os(macOS)
        if let monitor {NSEvent.removeMonitor(monitor)}
        #elseif os(iOS)
        motion.stopDeviceMotionUpdates()
        #endif
    }
}
