import Combine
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
    private var shown = 0.0
    /// At full speed the tenths go by fifty times a second. Nobody can read that, and every change lays out
    /// the label again in the middle of a frame. Ten a second look the same.
    func show(_ metres:Float, speed:Float, at now:Double) {
        guard speed < 2 || now-shown >= 0.1 || now < shown else {return}
        shown = now
        show(metres)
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
    /// Which run the start button begins. Players always get the endless climb. The old 18 m oak
    /// stays for measurements and tests, which ask for it.
    var kind = Session.firstKind {
        didSet {
            guard kind != oldValue, phase != .climbing else {return}
            recording?.finish()
            recording = nil
            warning = nil
            run = Ascent(kind,seed:nextSeed,tempo:tempo)
            reset()
        }
    }
    private static var firstKind: Ascent.Kind {
        #if PRESENTATION_TEST
        return .practice
        #else
        let env = ProcessInfo.processInfo.environment
        if env["AUDIT_SECONDS"] != nil {return env["AUDIT_SCENARIO"] == "endless" ? .endless : .practice}
        return env["NUTTY_KIND"].flatMap(Ascent.Kind.init) ?? .endless
        #endif
    }
    /// What an endless run carries. Published only when they change.
    @Published private(set) var hearts = Ascent.fullHearts
    @Published private(set) var acorns = 0
    @Published private(set) var trees = 1
    /// The most hearts at the pace of this run.
    @Published private(set) var fullHearts = Ascent.fullHearts
    @Published private(set) var boosting = false
    /// 3, 2, 1 before a paused endless run goes on, so that the eyes and the hand can settle.
    @Published private(set) var countIn = 0
    private var goesOnAt: Double?
    private static let countStep = 0.45
    /// The best to beat when this run began, so that saving on the way does not hide a record.
    private var mark: Float = 0
    /// The run that just ended beat the best of its kind.
    @Published private(set) var record = false
    /// What is kept of the player. Measurements neither read nor change it.
    private let store = RecordStore()
    @Published private(set) var records = Session.fresh ? Records() : RecordStore().load()
    private var tally = RunTally()
    private static var fresh: Bool {ProcessInfo.processInfo.environment["AUDIT_SECONDS"] != nil}
    /// Metres of the run on the screen, and the best of the chosen kind.
    var bestAcorns: Int {records.mostAcorns}
    var bestEndless: Float {Float(records.best(tempo))}
    /// The pace of the next run. Its first tree is grown at once, away from the main thread. The start screen does
    /// not change with it: all first trees look the same from there, and the new one comes in with the press on Start.
    @Published var tempo = Session.fresh ? .standard : UserDefaults.standard.string(forKey:"pace").flatMap(Tempo.init) ?? .standard {
        didSet {
            guard tempo != oldValue else {return}
            if !audited {UserDefaults.standard.set(tempo.rawValue,forKey:"pace")}
            prepare()
        }
    }
    /// The first tree of the chosen pace is not there yet. A press on Start meanwhile is remembered.
    @Published private(set) var preparing = false
    private var wanted = false
    @Published var coat = Session.fresh ? .chestnut : UserDefaults.standard.string(forKey:"coat").flatMap(Coat.init) ?? .chestnut {
        didSet {if !audited {UserDefaults.standard.set(coat.rawValue,forKey:"coat")}}
    }
    /// The coat as it is drawn. It turns into another one within a moment.
    private lazy var paint = coat.paint
    private var turning: Float = 0
    /// The page of Options that is open, what keys or a controller point at, and whether the records are
    /// about to be removed.
    @Published var page: OptionsPage?
    @Published var pointed: Control?
    @Published var asking = false
    /// What the result screen shows, and the run it is about. Both outlast any practice.
    @Published private(set) var result: RunResult?
    private var ended: Ascent?
    private var track = Track()
    /// The branch that ended the run is being tried again. Nothing in it counts.
    @Published private(set) var rehearsing = false
    /// Counts the cuts of the picture, each of which the screen covers for a moment.
    @Published private(set) var cuts = 0
    var bestShown: Float {kind == .practice ? best : bestEndless}
    var metres: Float {Float(run.metres)}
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
            warning = nil
            #if os(iOS)
            updateMotion()
            #endif
        }
    }
    /// Light brighter than white, on a screen that can show it. See WideLight in Lens.swift.
    @Published var brightHighlights = Choice.brightHighlights.saved {
        didSet {
            keep(.brightHighlights,brightHighlights)
            dressView()
        }
    }
    @Published private(set) var brightDisplay = false
    /// How far the light above white is let out, from 0 to 1. It comes and goes within half a second, and the view only
    /// changes its kind of picture while there is none of it, when both kinds look the same.
    private var widened: Float?
    private var plainFrames = 0
    private func widen(_ view: MTKView, _ seconds: Float) -> Float {
        let goal: Float = brightHighlights ? 1 : 0, now = widened ?? goal, step = min(0.05,max(0,seconds))/0.5
        let next = now < goal ? min(goal,now+step) : max(goal,now-step)
        widened = next
        guard view.colorPixelFormat == WideLight.format else {return 1}
        // A few pictures without any go ahead, so that none of the others is still on its way to the screen.
        plainFrames = next == 0 ? plainFrames+1 : 0
        if plainFrames > 6 {dressView()}
        return 1+(WideLight.room(view)-1)*(next*next*(3-2*next))
    }
    /// Gives the view the pictures it can show. It holds from the next frame.
    private func dressView() {
        guard let view else {return}
        let possible = WideLight.possible(view), wide = possible && (brightHighlights || ((widened ?? 0) > 0 || plainFrames < 6) && view.colorPixelFormat == WideLight.format)
        if brightDisplay != possible {brightDisplay = possible}
        if (view.colorPixelFormat == WideLight.format) != wide {WideLight.dress(view,wide)}
    }
    /// See the climb from behind the squirrel instead of through its eyes.
    @Published var behind = Choice.behind.saved { didSet { keep(.behind,behind) } }
    /// Wet bark, ice and gusts change the climb. Without it they are only seen and heard.
    @Published var weatherGrip = !Choice.firmBark.saved {
        didSet {
            keep(.firmBark,!weatherGrip)
            guard weatherGrip != oldValue, phase == .climbing || phase == .paused, !audited else {return}
            run.heed(weatherGrip)
            // A recording knows one choice for the whole run.
            recording = nil
        }
    }
    /// Where the camera is on its way between the two, and where it is going.
    private var chase: Float = Choice.behind.saved ? 1 : 0
    private var chaseGoal: Float = Choice.behind.saved ? 1 : 0
    /// The other view was asked for and comes as soon as the way ahead is clear.
    @Published private(set) var viewWaits = false
    /// When the camera left the start screen for the climb, until it gets there.
    private var glideFrom: Double?
    /// The squirrel waits beside the trunk until a climb begins. Measurements never see it.
    private var hasMenu: Bool {
        #if PRESENTATION_TEST
        return false
        #else
        return !audited
        #endif
    }
    /// The choices on the start screen survive a relaunch. A frame audit
    /// sets its own and must neither read nor change what the player picked.
    private enum Choice: String {
        case highRate, telemetry, dragOnly, behind, brightHighlights, firmBark
        @MainActor var saved: Bool {
            guard ProcessInfo.processInfo.environment["AUDIT_SECONDS"] == nil else {return false}
            #if os(iOS)
            // As fast as the phone holds, until the player switches it off.
            if self == .highRate && UserDefaults.standard.object(forKey:rawValue) == nil {return true}
            #endif
            // A screen that can do more than white does it, until the player switches it off.
            if self == .brightHighlights && UserDefaults.standard.object(forKey:rawValue) == nil {return true}
            return UserDefaults.standard.bool(forKey:rawValue)
        }
    }
    private func keep(_ choice: Choice, _ value: Bool) {
        if !audited {UserDefaults.standard.set(value,forKey:choice.rawValue)}
    }
    /// Saved on a pause, on every new tree and when the app closes as well as at the end, so
    /// that a height that was reached is never lost.
    private func keepBest() {
        guard !audited else {return}
        if kind == .practice {
            guard metres > best else {return}
            record = mark > 0
            best = metres
            UserDefaults.standard.set(run.metres,forKey:"bestMetres")
            return
        }
        guard !rehearsing, phase != .ready else {return}
        tally.measure(run)
        var kept = records
        if kept.take(&tally,day:Records.day(Date())) {record = mark > 0}
        store.save(&kept)
        records = kept
    }
    /// The last word on a run, before its result is shown.
    private func settle() {
        guard kind == .endless else {return}
        let purse = records.purse-tally.banked.acorns, before = mark
        keepBest()
        var goal: Goal.News?
        if !audited {
            var kept = records
            goal = Goal.settle(tally,&kept)
            store.save(&kept)
            records = kept
        }
        let coat = Coat.allCases.last {$0.price > purse && $0.price <= records.purse}
        ended = run
        result = RunResult(metres:metres,best:max(before,metres),trees:run.tree+1,acorns:run.acorns,record:record,tempo:run.tempo,
                           mishap:Mishap(run,track:track),goal:goal,coat:audited ? nil : coat,practice:nil)
    }
    func eraseRecords() {
        var kept = records
        store.erase(&kept)
        records = kept
        // The practice oak has a best of its own.
        UserDefaults.standard.removeObject(forKey:"bestMetres")
        best = 0
    }
    /// On a tilt run only the calibrated sensor steers. A finger brushing
    /// the glass must not replace two physics ticks with a full turn. It may
    /// help out only while the sensor says nothing at all.
    var acceptsDrag: Bool { !controllerReady && (!tiltAvailable || dragOnly || sensorSilent) }
    @Published private(set) var sensorSilent = false
    /// The start screen already shows the season in which the run will begin.
    private lazy var run = Ascent(Session.firstKind,seed:Session.firstSeed,tempo:tempo)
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
    private(set) var testDrawn: Double?
    /// Given every picture once it is on its way.
    var testTaken: ((CAMetalDrawable) -> Void)?
    /// Given when the work on each picture began and ended.
    var testDrew: ((Double,Double) -> Void)?
    /// Leaves the picture without anything over it.
    @Published var testHidden = false
    var testRun: Ascent {run}
    #endif
    private let audio = WoodlandAudio()
    private var voices = Voices()
    private weak var view: MTKView?
    private var lastTime = 0.0, debt = 0.0, frameCount = 0, fpsStart = 0.0
    private var isActive = true
    var reduceMotion = false
    private var endingAt: TimeInterval?
    private var previous = Ascent()
    /// Trees are grown one ahead on this queue: the layout first, then everything the GPU needs.
    /// Without a class of its own: a queue that has one runs nothing below it, however the work asks.
    private let nursery = DispatchQueue(label:"dev.nutty.nursery")
    /// The tree that is on its way for this climb.
    private var growing: Int?
    private var grown: (seed: UInt32, number: Int, course: Course, model: OakModel)?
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
    #if !os(macOS)
    /// Says when each slot of the display opens, which MetalKit keeps to itself. The view still has its own
    /// queue of drawables.
    private var ticker: CADisplayLink?
    private var slots = FrameSlots()
    /// A link holds on to its target, and must not keep a session alive.
    private final class Beat: NSObject {
        weak var session: Session?
        init(_ session: Session) {self.session = session}
        @MainActor @objc func tick(_ link: CADisplayLink) {session?.view?.draw()}
    }
    #endif
    #if !PRESENTATION_TEST
    /// Always on, but not beside a measurement. See RunLog.swift.
    private lazy var log: RunLog? = {
        #if PANEL_CHECK
        return nil
        #else
        return audited ? nil : RunLog.usual.map(RunLog.init)
        #endif
    }()
    private var looked = 0.0
    /// The account of the run just played, once it is written.
    private func endLog(_ how: String, ends: Bool) {
        #if os(iOS)
        // Leaving the screen, the game may be put to sleep before the file is there.
        let app = UIApplication.shared
        nonisolated(unsafe) var task = UIBackgroundTaskIdentifier.invalid
        task = app.beginBackgroundTask {app.endBackgroundTask(task);task = .invalid}
        log?.save(how,ends:ends) {
            DispatchQueue.main.async {app.endBackgroundTask(task);task = .invalid}
        }
        #else
        log?.save(how,ends:ends)
        #endif
    }
    #endif
    private func remark(_ what: String) {
        recorder?.note(what)
        #if !PRESENTATION_TEST
        if rehearsing {return}
        log?.note(what,at:CACurrentMediaTime())
        #endif
    }
    private(set) var requestedRate: Int?
    /// Nil in every build for the store. See Recorder.swift.
    private let recorder = Recorder.live
    private var depthTarget: MTLTexture?

    private func installLink(_ canvas: MTKView) {
        displayLink?.invalidate()
        displayLink = nil
        #if !os(macOS)
        ticker?.invalidate()
        let beat = CADisplayLink(target:Beat(self),selector:#selector(Beat.tick(_:)))
        beat.isPaused = true
        beat.add(to:.main,forMode:.common)
        ticker = beat
        #endif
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
        #if !os(macOS)
        ticker?.invalidate()
        ticker = nil
        #endif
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

    /// What the ear has about it.
    private func around(_ pose: ViewPose) -> Surroundings {Surroundings(pose)}
    /// Since when the graphics chip has not taken a frame.
    private var busySince: Double?
    private func drawWhenReady() {
        let stopped = !loaded || !isActive || failure != nil
        #if os(macOS)
        view?.isPaused = displayLink != nil || stopped
        #else
        view?.isPaused = true
        ticker?.isPaused = stopped
        #endif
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
    private var oldPad = PadButtons()
    #if PANEL_CHECK
    func enableTestGravity() {tiltAvailable = true}
    /// A simulator passes on a controller of its own, and then no finger would steer.
    var testWithoutPads = false
    func testGravity(_ radians: Double, at stamp: Double) {
        steering.receive(x:sin(radians),y:-cos(radians),measured:stamp,received:CACurrentMediaTime())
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
              let next = run.climb.boughs.lazy.map(\.height).filter({$0 > self.run.climb.height}).min(),
              next-run.climb.height < max(1.2,run.climb.speed*0.8), primedFor != next else {return}
        primedFor = next
        impactFeedback?.prepare()
    }
    private var generation = 0
    private var listenedAt = 0.0
    private func updateMotion() {
        steering.stop()
        askSensor()
    }
    /// Asks the sensor for readings, or asks again. Steering goes on meanwhile.
    private func askSensor() {
        generation += 1
        let current = generation
        listenedAt = CACurrentMediaTime()
        motion.stopDeviceMotionUpdates()
        guard isActive, tiltAvailable, !dragOnly, !controllerReady else {return}
        motion.deviceMotionUpdateInterval = 0.01
        // The two displays of an iPhone Duo face opposite ways, and the inner one
        // can turn. Read gravity along the view, not along the hardware.
        if #available(iOS 27.0, *) {motion.deviceMotionBody = view}
        motion.startDeviceMotionUpdates(to:.main) { [weak self] sample, _ in
            let arrived = CACurrentMediaTime()
            guard let self, self.generation == current, let sample else {return}
            self.steering.receive(x:sample.gravity.x,y:sample.gravity.y,measured:sample.timestamp,received:arrived)
        }
    }
    #endif
    #if os(macOS) || os(tvOS)
    /// Where the focus is to go. See `seated` in Nutty.swift.
    let seats = PassthroughSubject<Seat,Never>()
    var buttonFocused = false
    #endif
    #if os(macOS)
    private var monitor: Any?
    private var spaceIsForButton = false, tabbed = false
    #endif

    #if os(macOS)
    /// The arrows, Return, Space and Escape on the screens outside a climb. Nil leaves the key to the rest.
    /// Space and Return only start a climb as long as nothing else has been pointed at.
    private func menuKey(_ event: NSEvent) -> Bool? {
        let k = event.keyCode, down = event.type == .keyDown
        switch k {
        case 125, 126:
            if down {point(k == 125 ? 1 : -1)}
            return true
        case 123, 124:
            guard page != nil, !buttonFocused else {return nil}
            if down {change(k == 124 ? 1 : -1)}
            return true
        case 36, 49:
            guard !(tabbed && buttonFocused) else {return nil}
            guard let pointed else {return page == nil ? nil : false}
            if down && !event.isARepeat {press(pointed)}
            return true
        case 53:
            guard page != nil else {return nil}
            if down && !event.isARepeat {back()}
            return true
        default: return nil
        }
    }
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
        dressView()
        #if !targetEnvironment(simulator)
        if gpu.supportsFamily(.apple7) {
            canvas.depthStencilStorageMode = .memoryless
        }
        #endif
        canvas.depthStencilPixelFormat = .depth32Float
        canvas.clearColor = MTLClearColorMake(0.025,0.042,0.029,1)
        canvas.isPaused = true
        canvas.delegate = self
        recorder?.watch(self,canvas)
        #if targetEnvironment(simulator)
        // A hosted simulator has no graphics chip and needs a second for one full picture. The tests that
        // press buttons ask for a small one.
        if let scale = Double(ProcessInfo.processInfo.environment["NUTTY_SCALE"] ?? ""), scale > 0 {
            canvas.contentScaleFactor = scale
        }
        #endif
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
        NotificationCenter.default.addObserver(self,selector:#selector(closing),name:NSApplication.willTerminateNotification,object:nil)
        monitor = NSEvent.addLocalMonitorForEvents(matching:[.keyDown,.keyUp]) { [weak self] event in
            guard let self else {return event}
            let k = event.keyCode
            // Release the held key even if a modifier went down in the meantime.
            if event.type == .keyUp, self.hand.key(k,down:false,at:CACurrentMediaTime()) {return nil}
            guard event.modifierFlags.intersection([.command,.control,.option]).isEmpty else {return event}
            if self.phase != .climbing, let taken = self.menuKey(event) {return taken ? nil : event}
            // Off a run, the arrows move within a choice that has the focus.
            if [123,124].contains(k) && self.buttonFocused && self.phase != .climbing {return event}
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
            if k == 9 && !self.audited {
                if event.type == .keyDown && !event.isARepeat {self.behind.toggle()}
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
        let tempo = tempo
        DispatchQueue.global(qos:.userInitiated).async { [weak self,weak canvas] in
            let result = Result {
                let r = try Renderer(device:gpu)
                // Both first trees stay, so that a retry never waits.
                let home = Forest.opening(tempo)
                r.keep([.practice,home],adding:try OakModel(gpu,bark:Bark(r.bark,course:home)))
                #if !targetEnvironment(simulator)
                try r.rehearse()
                #endif
                return r
            }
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
                    presentation.note = { [weak self] in self?.remark($0) }
                    #if !PRESENTATION_TEST
                    self.capture?.driver += ", \(presentation.driver), colour samples \(r.samples)"
                    if let canvas, let layer = canvas.layer as? CAMetalLayer {
                        self.capture?.driver += ", drawables \(layer.maximumDrawableCount)"
                        self.capture?.driver += canvas.depthStencilStorageMode == .memoryless
                            ? ", memoryless depth" : ", backed depth"
                    }
                    #endif
                    self.loaded = true
                    self.layOut(self.nextSeed,1)
                    self.readDisplay()
                    self.listen()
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
            || (phase == .ready && hasMenu && !reduceMotion)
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
        // Another screen may have no room above white.
        dressView()
        guard fastDisplay != (rate >= 120) else {return}
        fastDisplay.toggle()
        setCadence()
    }
    #if os(macOS)
    @objc private func screenChanged() {readDisplay()}
    #endif

    func setCadence() {
        // What the phone holds, not what its display could do. See RatePolicy.
        let rate = paced ? (highRate && fastDisplay ? presentation?.holds ?? 60 : 60) : 30
        // A transition can change the HUD without changing the requested
        // rate. Do not restart an unchanged display clock on every retry.
        guard let view, rate != requestedRate else {return}
        requestedRate = rate
        if let displayLink {
            let requested = Float(rate)
            displayLink.preferredFrameRateRange = CAFrameRateRange(minimum:requested,maximum:requested,preferred:requested)
        } else {
            #if os(macOS)
            view.preferredFramesPerSecond = rate
            #else
            let requested = Float(rate)
            ticker?.preferredFrameRateRange = CAFrameRateRange(minimum:requested,maximum:requested,preferred:requested)
            #endif
        }
    }

    /// How long after the press nothing climbs yet: from the start screen until the camera has come
    /// round behind the squirrel, and after a pause while the count-in runs.
    private var pauseBeforeClimb: Double {
        if phase == .paused {return kind == .endless && !audited ? 3*Self.countStep : 0}
        guard phase == .ready && hasMenu && !reduceMotion else {return 0}
        return Double(MenuView.glide)+(behind ? 0 : 0.2)
    }

    func action() {
        guard isActive && loaded && failure == nil else { return }
        if phase == .climbing {pause();return}
        if page != nil {open(nil)}
        if phase != .paused && preparing {
            wanted = true
            // Now somebody waits for it.
            LightTracer.hurry.withLock {$0 = true}
            nursery.async(qos:.userInitiated,flags:.enforceQoS) {}
            return
        }
        if tiltAvailable && !dragOnly && !controllerReady {
            steering.begin(at:CACurrentMediaTime(),settling:pauseBeforeClimb)
        }
        goesOnAt = nil
        #if !PRESENTATION_TEST
        log?.gap()
        #endif
        if phase == .paused {
            run.resume()
            recording?.resume()
            if pauseBeforeClimb > 0 {
                goesOnAt = CACurrentMediaTime()+pauseBeforeClimb
                countIn = 3
            }
        } else {
            var seed = nextSeed
            #if !PRESENTATION_TEST
            if let capture, capture.running {seed = capture.nextSeed}
            #endif
            glideFrom = nil
            if pauseBeforeClimb > 0 {
                glideFrom = CACurrentMediaTime()
                goesOnAt = glideFrom!+pauseBeforeClimb
            }
            run = Ascent(kind,seed:seed,tempo:tempo,weather:weatherGrip && !audited)
            run.start()
            forest.beginRun()
            record = false
            mark = bestShown
            tally = RunTally(run.tempo)
            track = Track()
            result = nil
            ended = nil
            #if !PRESENTATION_TEST
            log?.begin(at:CACurrentMediaTime(),driver:presentation?.driver ?? "",display:fastDisplay ? 120 : 60,
                       thermal:ProcessInfo.processInfo.thermalState.word)
            #endif
            recording = audited ? nil : RunRecord.configured(at:CACurrentMediaTime(),seed:kind == .endless ? seed : nil,
                                                                  tempo:run.tempo,weather:run.weather)
            grow()
        }
        enter()
    }
    /// The screens and clocks of a climb that begins, goes on or is practised.
    private func enter() {
        pointed = nil
        #if os(iOS)
        primedFor = nil     // it has gone back to sleep during a pause
        #elseif os(macOS)
        tabbed = false
        #endif
        previous = run
        endingAt = nil
        rateEpoch += 1
        phase = run.phase
        counter.show(metres)
        showState()
        warning = nil
        lastTime = 0
        debt = 0
        frameCount = 0
        fps = 0
        fpsStart = 0
        hand.begin()
        poseTiming = PoseTiming()
        setCadence()
        audio.flight(run.crossing?.progress)
        audio.boost(run.boostLeft > 0)
        audio.surroundings(around(ViewPose(from:run,to:run,blend:1)))
        audio.listen(Ear(run))
        audio.feel(!controllerReady && !reduceMotion,paws:dragOnly || !tiltAvailable)
        audio.start()
    }

    /// Whether the branch that ended the run can be tried again.
    var canPractise: Bool {phase == .impact && result?.mishap != nil}
    /// Back to the last clear bark below the branch that ended the run, at the speed one had there. The
    /// count-in leaves time to look. No hearts, no records, and no account of it.
    func practise() {
        guard isActive, loaded, failure == nil, phase == .impact, let ended, let start = result?.mishap?.start else {return}
        if page != nil {open(nil)}
        let wait = 3*Self.countStep, now = CACurrentMediaTime()
        if tiltAvailable && !dragOnly && !controllerReady {steering.begin(at:now,settling:wait)}
        rehearsing = true
        run = ended
        run.rehearse(from:start.place,speed:start.speed,warm:start.warm)
        glideFrom = nil
        goesOnAt = now+wait
        countIn = 3
        cuts += 1
        enter()
    }
    /// Back to the result of the run. `cleared` is nil if the player stopped it.
    private func endPractice(_ cleared: Bool?) {
        guard rehearsing else {return}
        let hit = run.phase == .impact
        rehearsing = false
        result?.practice = cleared
        goesOnAt = nil
        if countIn != 0 {countIn = 0}
        hand.stop(keepKeys:true)
        steering.stop()
        run.pause()
        rateEpoch += 1
        phase = .impact
        endingAt = hit ? CACurrentMediaTime() : nil
        setCadence()
        guard hit else {audio.stop();return}
        fadeOut()
    }
    /// The last sounds of a hit are heard out.
    private func fadeOut() {
        let lastEpoch = rateEpoch
        DispatchQueue.main.asyncAfter(deadline:.now()+0.72) { [weak self] in
            guard let self, self.rateEpoch == lastEpoch else {return}
            if self.phase == .impact || self.phase == .summit { self.audio.stop() }
        }
    }

    private func reset() {
        result = nil
        ended = nil
        rehearsing = false
        audio.stop()
        previous = run
        endingAt = nil
        rateEpoch += 1
        phase = run.phase
        record = false
        counter.show(0)
        showState()
        listen()
    }
    /// The wood is heard on the start screen, before anything climbs.
    private func listen() {
        if loaded && isActive && phase == .ready && hasMenu {audio.start()}
    }
    #if PANEL_CHECK
    /// Back to the squirrel on the start screen, as after a launch.
    func toStart() {
        guard phase == .impact || phase == .summit else {return}
        warning = nil
        run = Ascent(kind,seed:nextSeed,tempo:tempo)
        reset()
        setCadence()
        drawWhenReady()
    }
    #endif
    /// The parts of a run that the screens show. Set only when they change, so that the
    /// climb does not rebuild them.
    private func showState() {
        if hearts != run.hearts {hearts = run.hearts}
        if acorns != run.acorns {acorns = run.acorns}
        if trees != run.tree+1 {trees = run.tree+1}
        if fullHearts != run.full {fullHearts = run.full}
        if boosting != (run.boostLeft > 0) {boosting = run.boostLeft > 0}
    }

    /// The wood of the next run is chosen while the last one goes on, or on the start screen, and its second
    /// tree laid out, so that its place is known before anybody can look there.
    private var nextSeed = Session.firstSeed
    /// The first run of all begins in late summer, on dry bark. Later ones begin at any time of the year.
    private static let firstSeed: UInt32 = {
        let any = UInt32.random(in:1...UInt32.max)
        let played = UserDefaults.standard.double(forKey:"bestEndlessMetres") > 0
        return played ? any : Season.gentle(from:any)
    }()
    /// Trees that are laid out but not yet being climbed. Two kept for each wood are small.
    private var laidOut: [UInt32:[Int:Course]] = [:]
    private func layOut(_ seed: UInt32, _ number: Int) {
        guard laidOut[seed]?[number] == nil else {return}
        let tempo = tempo
        nursery.async { [weak self] in
            let course = Forest(seed:seed,tempo:tempo).tree(number)
            DispatchQueue.main.async {self?.know(course,seed:seed,number:number)}
        }
    }
    private func know(_ course: Course, seed: UInt32, number: Int) {
        guard seed == run.seed || seed == nextSeed, course.tempo == tempo else {return}
        laidOut[seed,default:[:]][number] = course
        if seed == run.seed && number > run.tree && course.tempo == run.tempo {run.expect(course,number:number)}
    }

    /// Grows the tree after the one being climbed. It is needed when its foot comes in sight, half a minute
    /// on, and takes about a second. The one after that is laid out, to be there on landing.
    private func grow() {
        guard kind == .endless, let render else {return}
        let tempo = run.tempo, seed = run.seed, number = run.tree+1, bark = render.bark, device = render.device
        // The metres at which its climb begins set the sun for it.
        let began = Float(run.metres)+run.climb.course.length-run.climb.height-Crossing.landingHeight
        if seed == nextSeed {nextSeed = UInt32.random(in:1...UInt32.max)}
        laidOut = laidOut.filter {$0.key == seed || $0.key == nextSeed}
        laidOut[seed] = laidOut[seed]?.filter {$0.key > run.tree}
        for (number,course) in laidOut[seed] ?? [:] {run.expect(course,number:number)}
        let known = laidOut[seed]?[number]
        // Nobody waits for it: there is a whole tree to climb first. See LightTracer for what that means for the chip.
        growing = number
        LightTracer.hurry.withLock {$0 = false}
        nursery.async(qos:.utility,flags:.enforceQoS) { [weak self] in
            let start = CACurrentMediaTime()
            let course = known ?? Forest(seed:seed,tempo:tempo).tree(number)
            if known == nil {DispatchQueue.main.async {self?.know(course,seed:seed,number:number)}}
            let laid = CACurrentMediaTime()
            let model = Result {try OakModel(device,bark:Bark(bark,course:course,began:began/3))}
            let end = CACurrentMediaTime()
            Recorder.grown(number,course,laid:laid-start,built:end-laid)
            DispatchQueue.main.async {
                // A tree that comes after the landing is late, but it has to be drawn.
                guard let self, self.run.seed == seed, [self.run.tree,self.run.tree+1].contains(number) else {return}
                switch model {
                case .success(let model):
                    self.take(model,number:number)
                    #if !PRESENTATION_TEST
                    self.capture?.noteTree(number:number,built:end-start,ready:CACurrentMediaTime())
                    #endif
                case .failure(let error): self.fail("The next tree could not be drawn. " + String(describing:error))
                }
            }
        }
        layOut(seed,number+1)
        layOut(nextSeed,1)
    }
    /// Asked now and then in a climb. A tree that is still on its way half way up gets all the power there is.
    private func hasten() {
        guard growing != nil, run.climb.height > run.climb.course.length*0.45 else {return}
        LightTracer.hurry.withLock {$0 = true}
    }
    private func take(_ model: OakModel, number: Int) {
        if growing == number {
            growing = nil
            LightTracer.hurry.withLock {$0 = false}
        }
        know(model.course,seed:run.seed,number:number)
        // The tree that was left is out of sight long before the next is ready. A hundred megabytes are let
        // go away from the main thread.
        let gone = render?.keep([.practice,Forest.opening(tempo),run.climb.course,model.course],adding:model) ?? []
        if !gone.isEmpty {nursery.asyncAfter(deadline:.now()+0.5) {withExtendedLifetime(gone) {}}}
    }
    /// Grows the first tree of a pace that has just been chosen, so that Start and every retry find it.
    /// The one on the screen stays until then, and so does the tree of a result, for practice. Until somebody presses
    /// Start there is no hurry, and the picture goes first.
    private func prepare() {
        laidOut = [:]
        guard kind == .endless, let render else {return}
        if !preparing {preparing = true}
        let tempo = tempo, bark = render.bark, device = render.device
        nursery.async(qos:.utility,flags:.enforceQoS) { [weak self] in
            let home = Forest.opening(tempo)
            DispatchQueue.main.async {
                guard let self, self.tempo == tempo else {return}
                if self.render?.model(home) != nil {self.prepared(nil);return}
                self.nursery.async(qos:self.wanted ? .userInitiated : .utility,flags:.enforceQoS) { [weak self] in
                    let model = Result {try OakModel(device,bark:Bark(bark,course:home))}
                    DispatchQueue.main.async {
                        guard let self, self.tempo == tempo else {return}
                        switch model {
                        case .success(let model): self.prepared(model)
                        case .failure(let error): self.fail("The first tree could not be drawn. "+String(describing:error))
                        }
                    }
                }
            }
        }
    }
    private func prepared(_ model: OakModel?) {
        preparing = false
        if let model {
            let kept = [.practice,model.course,run.climb.course]+(ended?.next.map {[$0]} ?? [])
            let gone = render?.keep(kept,adding:model) ?? []
            if !gone.isEmpty {nursery.asyncAfter(deadline:.now()+0.5) {withExtendedLifetime(gone) {}}}
        }
        layOut(nextSeed,1)
        LightTracer.hurry.withLock {$0 = false}
        if wanted {
            wanted = false
            action()
        }
    }
    private func fail(_ message: String) {
        pause()
        failure = message
        drawWhenReady()
    }

    /// Chooses the view for this frame: the start screen, the way into the climb, or one of the
    /// two views of it.
    private func look(_ pose: inout ViewPose, at now: Double, after frame: Float) {
        let goal: Float = behind ? 1 : 0
        if phase == .ready && hasMenu {
            (pose.menu,pose.perch,pose.chase) = (1,1,1)
            (chase,chaseGoal) = (reduceMotion ? goal : 1,goal)
            if viewWaits {viewWaits = false}
            return
        }
        if goal == chaseGoal {
            if viewWaits {viewWaits = false}
        } else if phase != .climbing || clearAhead {
            chaseGoal = goal
        } else if !viewWaits {
            viewWaits = true
        }
        var held = false
        if let from = glideFrom {
            let along = max(0,Float(now-from)/MenuView.glide)
            (pose.menu,pose.perch) = MenuView.moving(along)
            // Over the shoulder first. Then into its head, unless the player stays behind it.
            held = along < 0.62
            if along >= 1 {glideFrom = nil}
        }
        if reduceMotion {
            chase = chaseGoal
        } else if !held {
            chase = ChaseView.changing(chase,towards:chaseGoal,seconds:frame)
        }
        pose.chase = chase
    }
    /// The camera only moves on open bark: not beside a branch, not in the air, not on a slip.
    private var clearAhead: Bool {
        let height = run.climb.height
        return run.crossing == nil && run.slip == nil
            && !run.climb.boughs.contains {$0.height > height-0.5 && $0.height < height+max(1.3,run.climb.speed*0.9)}
    }

    #if os(macOS)
    @objc private func closing() {pause()}
    #endif

    func pause() {
        #if !PRESENTATION_TEST
        capture?.interrupted()
        #endif
        if rehearsing {endPractice(nil);return}
        goesOnAt = nil
        if countIn != 0 {countIn = 0}
        hand.stop(keepKeys:true)
        guard phase == .climbing else {return}
        steering.stop()
        run.pause()
        rateEpoch += 1
        phase = run.phase
        counter.show(metres)
        #if !PRESENTATION_TEST
        log?.note("paused",at:CACurrentMediaTime())
        log?.gap()
        #endif
        keepBest()
        audio.pause()
        setCadence()
    }

    func setActive(_ active: Bool) {
        recorder?.active(active)
        #if os(macOS) && !PRESENTATION_TEST
        if capture?.unfocusedTrial == true { return }
        #endif
        isActive = active
        if active {
            readDisplay()
            listen()
        } else {
            if phase == .ready {audio.pause()}
            #if !PRESENTATION_TEST
            let running = (phase == .climbing || phase == .paused) && !rehearsing
            #endif
            pause()
            #if !PRESENTATION_TEST
            if running {endLog("left the screen",ends:false)}
            #endif
            // The release of a held key goes to another app.
            hand.stop()
        }
        drawWhenReady()
        #if os(iOS)
        updateMotion()
        #endif
    }

    /// What only an endless run has. Contacts are played with the bark they touched.
    private func hear(_ news: [RunEvent]) {
        recorder?.note(news)
        for (cue,side) in run.cues(news) {audio.play(cue,side:side)}
        for event in news {
            switch event {
            case .boost(let on): audio.boost(on)
            case .hurt: remark("hit")
            case .fire(let on): remark(on ? "fire caught" : "fire out")
            case .leapt:
                remark("leap")
                wakeTap()
            case .landed:
                remark("landing")
                grow()
                keepBest()
                tap(0.45)
            case .broke:
                remark("branch broken")
                tap(0.9)
            default: break
            }
        }
    }

    /// One short tap of the phone for a hit, a landing or a breaking branch. Never for a graze:
    /// steering is off or has just begun at the others, so a tap cannot spoil a turn by tilt.
    private func tap(_ strength: CGFloat) {
        #if os(iOS)
        // Where the phone can follow the shape of a sound, the sound does this itself.
        if !controllerReady && !reduceMotion && !WoodlandAudio.canFeel {impactFeedback?.impactOccurred(intensity:strength)}
        #endif
    }
    private func wakeTap() {
        #if os(iOS)
        impactFeedback?.prepare()
        #endif
    }

    func dragInput(_ value: Float?) {
        guard acceptsDrag && phase == .climbing else {return}
        hand.drag(value,at:CACurrentMediaTime())
    }
    func pulse(_ direction: Float) { hand.pulse(direction,at:CACurrentMediaTime()) }

    /// What is held down on a controller. The stick counts as the cross on the screens.
    private struct PadButtons: OptionSet {
        let rawValue: Int
        static let a = PadButtons(rawValue:1), b = PadButtons(rawValue:2), menu = PadButtons(rawValue:4)
        static let up = PadButtons(rawValue:8), down = PadButtons(rawValue:16)
        static let left = PadButtons(rawValue:32), right = PadButtons(rawValue:64)
        init(rawValue: Int) {self.rawValue = rawValue}
        @MainActor init(_ pad: GCExtendedGamepad) {
            var held: PadButtons = []
            if pad.buttonA.isPressed {held.insert(.a)}
            if pad.buttonB.isPressed {held.insert(.b)}
            if pad.buttonMenu.isPressed {held.insert(.menu)}
            let x = pad.leftThumbstick.xAxis.value, y = pad.leftThumbstick.yAxis.value
            // A stick that is pushed at a slant means the way it is pushed most.
            if pad.dpad.up.isPressed || (y > 0.6 && y > abs(x)) {held.insert(.up)}
            if pad.dpad.down.isPressed || (y < -0.6 && -y > abs(x)) {held.insert(.down)}
            if pad.dpad.left.isPressed || (x < -0.6 && -x > abs(y)) {held.insert(.left)}
            if pad.dpad.right.isPressed || (x > 0.6 && x > abs(y)) {held.insert(.right)}
            self = held
        }
    }

    /// Touching the Siri Remote makes it the current controller, and it has no
    /// sticks. Stay with the gamepad in use, or take any other that is connected.
    private var gamepad: GCExtendedGamepad? {
        #if PANEL_CHECK
        if testWithoutPads {return nil}
        #endif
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
            hand.disconnect(at:now)
            controllerReady = pad != nil
            oldPad = pad.map(PadButtons.init) ?? PadButtons()
            #if os(iOS)
            updateMotion()
            #endif
            if phase == .climbing && !audited {
                let practising = rehearsing
                pause()
                if practising {return}
                warning = pad == nil ? "Controller disconnected. Resume when ready." : "Controller connected. Resume when ready."
                return
            }
        }
        let silent = steering.silent(at:now)
        if silent != sensorSilent {
            sensorSilent = silent
            // The surface for the finger is gone before the finger is, and would never report its end.
            if !silent {hand.drag(nil,at:now)}
        }
        #if os(iOS)
        if silent && now-listenedAt > MotionSteering.patience {askSensor()}
        #endif
        if let pad {
            // tvOS sends Select and Menu through the focus system. Polling A
            // here as well would start and pause on a single press.
            #if !os(tvOS)
            let now = PadButtons(pad), new = now.subtracting(oldPad)
            oldPad = now
            if phase == .climbing {
                if !new.isDisjoint(with:[.a,.menu]) {action()}
            } else {
                if new.contains(.up) {point(-1)}
                if new.contains(.down) {point(1)}
                if new.contains(.left) {change(-1)}
                if new.contains(.right) {change(1)}
                if new.contains(.b) || (new.contains(.menu) && page != nil) {back()}
                else if new.contains(.menu) {action()}
                // Until something is pointed at, A starts the climb as it always did.
                else if new.contains(.a) {
                    if let pointed {press(pointed)} else if page == nil {action()} else {point(1)}
                }
            }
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
            dragOnly = true     // the trace steers, not the phone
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
        // When this frame's work began, and the moment it is drawn for.
        let began = CACurrentMediaTime()
        #if os(macOS)
        let now = began
        #else
        let now = ticker.map {slots.moment(opened:$0.timestamp,closes:$0.targetTimestamp,now:began)} ?? began
        #endif
        #if PANEL_CHECK
        defer {testDrew?(began,CACurrentMediaTime())}
        #endif
        recorder?.begin(at:began,drawn:now)
        defer {recorder?.end()}
        #if !PRESENTATION_TEST
        if let capture {direct(capture,in:view,at:now)}
        #endif
        #if !PRESENTATION_TEST || KEYBOARD_TEST
        pollControls(at:now)
        #endif
        let forestTime = forest.sample(at:now,running:phase != .paused && !reduceMotion)
        var delta = lastTime == 0 ? 0 : min(0.1,max(0,now-lastTime))
        lastTime = now
        let frame = Float(delta)
        if let start = goesOnAt {
            let left = min(3,max(0,Int(((start-now)/Self.countStep).rounded(.up))))
            if left != countIn && glideFrom == nil {countIn = left}
            if left == 0 {
                // The ticks of this frame take their own readings, some from before now.
                goesOnAt = nil
            } else {
                // Nothing climbs yet, but the readings of the hand must not pile up.
                delta = 0
                _ = steering.reading(at:now)
                _ = hand.reading(at:now)
            }
        }
        if phase == .climbing {
            let bark = render.model(run.climb.course)?.bark ?? render.bark
            debt += delta
            while debt >= 1.0/120 && run.phase == .climbing {
                debt -= 1.0/120
                previous = run
                let deadline = now-debt
                let reading = steering.reading(at:deadline)
                let delivered = hand.reading(at:deadline)
                #if !PRESENTATION_TEST || KEYBOARD_TEST
                let control = reading?.demand ?? delivered.demand
                #endif
                #if PRESENTATION_TEST && !KEYBOARD_TEST
                let demand = traceSteer(run.ticks)
                #elseif PRESENTATION_TEST
                let demand = control
                #else
                let demand: Float
                if let capture, capture.running {
                    demand = capture.steer(run)
                } else {
                    demand = control
                }
                #endif
                recorder?.steer = demand
                let news = run.step(steer:demand)
                let events = news.compactMap {if case .contact(let contact) = $0 {contact} else {nil}}
                #if !PRESENTATION_TEST
                capture?.check(news,in:run)
                #endif
                if kind == .endless && !rehearsing {
                    track.note(run)
                    if run.ticks%60 == 0 {hasten()}
                    if !news.isEmpty {tally.note(news,in:run)}
                }
                let source = reading == nil ? delivered.source : .tilt
                if kind == .practice {
                    recording?.append(run.climb,events:events,due:deadline,input:demand,source:source,
                                      sample:reading?.measured,delivered:reading?.received)
                } else {
                    recording?.append(run,events:news,due:deadline,input:demand,source:source,
                                      sample:reading?.measured,delivered:reading?.received)
                }
                hear(news)
                for event in events {
                    audio.play(event, surface: ContactSurface(event, in:run, growth:bark.growth, relief:bark.radius), tick: run.ticks)
                    if event == .collision {tap(0.66)}
                }
            }
            counter.show(metres,speed:run.phase == .climbing ? run.climb.speed : 0,at:now)
            showState()
            #if os(iOS)
            primeImpact()
            #endif
            audio.move(run.climb,forestTime:forestTime)
            audio.flight(run.crossing?.progress)
            if rehearsing {
                if run.phase != .climbing {
                    endPractice(false)
                } else if let start = result?.mishap?.start, run.climb.height >= start.done {
                    endPractice(true)
                }
            } else if run.phase != phase {
                let completed = recording
                recording = nil
                completed?.finish()
                hand.stop(keepKeys:true)
                steering.stop()
                settle()
                phase = run.phase
                endingAt = now
                #if !PRESENTATION_TEST
                log?.note("run ended",at:began)
                endLog("ended",ends:true)
                #endif
                if kind == .practice {keepBest()}
                setCadence()
                fadeOut()
            }
        }
        #if !PRESENTATION_TEST
        let audit = capture?.running == true ? capture : nil
        let asked = audit == nil ? 0 : CACurrentMediaTime()
        #endif
        Watch.lap(.rules)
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
        Watch.lap(.drawable)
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
        look(&pose,at:now,after:frame)
        if paint != coat.paint {
            // A third of a second, evenly, on the screen where one looks at it.
            paint = phase == .ready && !reduceMotion && frame < 0.3 && turning < 1 ? paint.towards(coat.paint,frame/(0.35*(1-turning)+frame)) : coat.paint
            turning = paint == coat.paint ? 0 : min(1,turning+frame/0.35)
        }
        pose.coat = paint
        if phase == .ready {audio.move(run.climb,forestTime:forestTime)}
        audio.surroundings(around(pose))
        audio.listen(Ear(run))
        if phase == .climbing {voices.follow(render,audio,at:forestTime)}
        #if PANEL_CHECK
        testPose = pose
        testDrawn = now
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
            #if !PRESENTATION_TEST && !targetEnvironment(simulator)
            var ticket: RunLog.Ticket?
            if phase == .climbing, !rehearsing, let log {
                let main = CACurrentMediaTime()-began, size = drawable.texture
                ticket = log.submitted(at:began,main:main,rate:requestedRate ?? 60,samples:render.sampling,width:size.width,height:size.height)
                if let ticket {
                    drawable.addPresentedHandler {log.shown(ticket,at:$0.presentedTime)}
                    completion = {log.drawn(ticket,seconds:$0.end-$0.start)}
                }
                if began-looked >= 1 {
                    looked = began
                    log.condition(thermal:ProcessInfo.processInfo.thermalState.word,at:began)
                }
            }
            #endif
            // CAMetalDisplayLink supplies its own presentation target.
            // The room above white changes with the light in the room, so it is asked for each time.
            let room = widen(view,frame)
            render.lens?.room = drawable.texture.pixelFormat == WideLight.format ? room : 1
            recorder?.place(pose,run,render,drawable,rate:requestedRate ?? 60)
            let submitted = try presentation.submit(pose, into: pass, drawable: drawable,
                displayLink: update != nil, rate: requestedRate ?? 60,
                limitDuration: paced && fastDisplay && requestedRate != 120, completion: completion)
            busySince = nil
            recorder?.handed(at:submitted)
            #if PANEL_CHECK
            testTaken?(drawable)
            #endif
            // It may have found that another rate holds.
            setCadence()
            #if PRESENTATION_TEST
            _ = submitted
            #else
            if let audit, let number {
                let start = Double(previous.ticks), step = Double(run.ticks-previous.ticks)
                audit.record(number,clock:start+step*Double(blend),step:run.ticks,
                             unadjusted:start+step*Double(rawBlend),height:pose.height,
                             start:began,submitted:submitted,waited:waited,update:update)
            }
            #endif
        } catch Renderer.Failure.busy where now-(busySince ?? now) < 10 {
            // One frame is left out. A slow moment of the graphics chip must not end a run.
            if busySince == nil {busySince = now}
            drawWhenReady()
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
            let practising = rehearsing
            pause()
            if practising {return}
            warning = "The screen changed. Resume when ready."
        }
        #endif
    }

    isolated deinit {
        displayLink?.invalidate()
        #if !os(macOS)
        ticker?.invalidate()
        #endif
        #if os(macOS)
        if let monitor {NSEvent.removeMonitor(monitor)}
        #elseif os(iOS)
        motion.stopDeviceMotionUpdates()
        #endif
    }
}
