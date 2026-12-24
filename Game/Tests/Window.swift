import AppKit
import MetalKit

/// Self-contained, non-key test window. No input injection, changes to system
/// audio, external capture permissions or access to the player's saved score.
@main @MainActor
final class Window: NSObject, NSApplicationDelegate {
    private let session = Session()
    private var panel: NSPanel!
    private var canvas: MTKView!
    private var started = false
    private var finishing = false
    private var birth = CACurrentMediaTime()
    private var lap = 1, firstID = 0
    private let rounds = Int(ProcessInfo.processInfo.environment["CLIMBS"] ?? "") ?? 1
    private var heat = ProcessInfo.ThermalState.nominal
    private var heatObserver: NSObjectProtocol?
    private var stamps = [Int: Double]()
    private var gpu = [Int: Double]()

    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let runner = Window()
        app.delegate = runner
        withExtendedLifetime(runner) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard let screen = NSScreen.builtIn ?? .main else { fail("No display") }
        guard (1...256).contains(rounds) else {fail("CLIMBS must be between 1 and 256")}
        heat = ProcessInfo.processInfo.thermalState
        heatObserver = NotificationCenter.default.addObserver(forName:ProcessInfo.thermalStateDidChangeNotification,
                                                                object:nil,queue:.main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else {return}
                let state = ProcessInfo.processInfo.thermalState
                if state.rawValue > self.heat.rawValue { self.heat = state }
            }
        }
        let visible = screen.visibleFrame
        let env = ProcessInfo.processInfo.environment
        let size = CGSize(width:Int(env["FRAME_WIDTH"] ?? "") ?? 900,
                          height:Int(env["FRAME_HEIGHT"] ?? "") ?? 1600)
        guard size.width > 0, size.height > 0 else {fail("Unsupported drawable size")}
        let rect = NSRect(x:visible.minX+12, y:visible.minY+12, width:480*size.width/size.height, height:480)
        panel = NSPanel(contentRect:rect,styleMask:[.nonactivatingPanel,.borderless],
                        backing:.buffered,defer:false)
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.level = .normal
        canvas = MTKView(frame:NSRect(origin:.zero,size:rect.size),device:MTLCreateSystemDefaultDevice())
        canvas.autoResizeDrawable = false
        panel.contentView = canvas
        panel.orderFrontRegardless()
        canvas.drawableSize = size
        session.attach(canvas)
        session.measurePresentation = { [weak self] id, t in self?.stamps[id] = t }
        session.measureGPU = { [weak self] id, t in self?.gpu[id] = t }
        session.highRate = env["REQUEST_HZ"] == "120"
        if session.highRate && !session.fastDisplay { fail("The current screen does not offer 120 Hz") }
        check()
    }

    #if KEYBOARD_TEST
    // Only this test process receives the NSEvents. The game polls its regular
    // local monitor and input states, with no replay demand in this build.
    private var keyStep = 0
    private var pausedAt: Double?
    private func key(_ code: UInt16, _ down: Bool) {
        guard let e = NSEvent.keyEvent(with:down ? .keyDown : .keyUp,location:.zero,
            modifierFlags:[],timestamp:CACurrentMediaTime(),windowNumber:panel.windowNumber,
            context:nil,characters:"",charactersIgnoringModifiers:"",isARepeat:false,keyCode:code)
            else {fail("Could not create local event")}
        NSApp.sendEvent(e)
    }
    private func tap(_ code: UInt16) { key(code,true); key(code,false) }
    private func playKeys() {
        if let pausedAt {
            guard session.phase == .paused else {fail("Escape did not hold pause")}
            if CACurrentMediaTime()-pausedAt >= 0.35 {
                tap(36)
                self.pausedAt = nil
                guard session.phase == .climbing else {fail("Return did not resume")}
            }
            return
        }
        let route: [(Float,UInt16,Bool)] = [
            (0.75,123,true), (1.61,123,false), (2.1,53,true),
            (4.35,124,true), (5.88,124,false),
            (12.4,0,true), (13.94,0,false)
        ]
        guard keyStep < route.count else {return}
        let (height,code,down) = route[keyStep]
        if session.metres >= height {
            print("Local control",keyStep,session.metres,code,down)
            keyStep += 1
            if code == 53 {
                tap(53)
                pausedAt = CACurrentMediaTime()
            } else { key(code,down) }
        }
    }
    #endif

    private func check() {
        if heat == .serious || heat == .critical { fail("Thermal limit reached") }
        if let failure = session.failure { fail(failure) }
        if CACurrentMediaTime() - birth > 35 { fail("Run timed out") }
        if !started && session.loaded {
            started = true
            #if KEYBOARD_TEST
            tap(49)
            guard session.phase == .climbing else {fail("Space did not start")}
            #else
            session.action()
            #endif
            print("Graphics", session.graphicsDriver)
            print("Visible Metal view",canvas.device!.name,canvas.drawableSize,"request",session.requestedRate ?? canvas.preferredFramesPerSecond)
        }
        #if KEYBOARD_TEST
        playKeys()
        #endif
        if session.phase == .impact { fail("Replay collided at \(session.metres) m") }
        if session.phase == .summit {
            guard !finishing else { return }
            finishing = true
            #if KEYBOARD_TEST
            guard keyStep == 7 else {fail("Incomplete keyboard trace")}
            print("Keyboard reached summit",session.metres)
            panel.orderOut(nil)
            NSApp.terminate(nil)
            #else
            DispatchQueue.main.asyncAfter(deadline:.now()+0.4) { self.report() }
            return
            #endif
        }
        DispatchQueue.main.asyncAfter(deadline:.now()+0.016) { self.check() }
    }

    private func report() {
        print("MetalFX active at finish", session.scaledImage)
        let ids = firstID..<session.serial
        let times = ids.compactMap { stamps[$0] }
        let commands = ids.compactMap { gpu[$0] }
        guard times.count > 2, let start = times.first, let end = times.last,
              end > start, !commands.isEmpty else { fail("No presentation timing on this display") }
        let intervals = zip(times,times.dropFirst()).map { ($1-$0)*1000 }
        let positive = intervals.filter { $0 > 0 }
        let target = 1000.0 / (session.highRate ? 120 : 60)
        func stats(_ data:[Double]) -> String {
            let s = data.sorted()
            // Nearest rank, as in FrameAudit.swift and timing.py.
            func at(_ percent: Int) -> Double { s[(s.count*percent+99)/100-1] }
            return String(format:"median %.2f p95 %.2f p99 %.2f max %.2f ms",at(50),at(95),at(99),s.last!)
        }
        var info = mach_task_basic_info()
        var length = mach_msg_type_number_t(MemoryLayout.size(ofValue:info)/4)
        let status = withUnsafeMutablePointer(to:&info) { ptr in
            ptr.withMemoryRebound(to:integer_t.self,capacity:Int(length)) {
                task_info(mach_task_self_,task_flavor_t(MACH_TASK_BASIC_INFO),$0,&length)
            }
        }
        let rss = status == KERN_SUCCESS ? Int(info.resident_size) : -1
        print("Lap",lap,"thermal",heat.rawValue,"RSS",rss,"Metal",canvas.device!.currentAllocatedSize)
        print("Metres",session.metres,"submitted",ids.count,"positive stamps",times.count,
              "distinct timestamps",Set(times).count,"duplicate or reversed",intervals.count-positive.count)
        print("Presents",stats(positive),"gaps >1.2 intervals",positive.filter{$0>target*1.2}.count,
              String(format:"mean %.2f fps",Double(positive.count)/(end-start)))
        print("GPU",commands.count,stats(commands))
        fflush(stdout)
        if let file = ProcessInfo.processInfo.environment["FRAME_CSV"] {
            var csv = "submission,presented_seconds,gpu_ms\n"
            for id in ids {
                csv += "\(id),\(stamps[id].map { String($0) } ?? ""),\(gpu[id].map { String($0) } ?? "")\n"
            }
            let name = rounds == 1 ? file : file + String(format:".%03d.csv",lap)
            do { try csv.write(toFile:name,atomically:true,encoding:.utf8) }
            catch { fail("CSV write failed") }
        }
        if lap < rounds {
            lap += 1
            firstID = session.serial
            stamps.removeAll(keepingCapacity:true)
            gpu.removeAll(keepingCapacity:true)
            finishing = false
            heat = ProcessInfo.processInfo.thermalState
            birth = CACurrentMediaTime()
            session.action()
            guard session.phase == .climbing else {fail("Retry did not start")}
            check()
            return
        }
        if let heatObserver {NotificationCenter.default.removeObserver(heatObserver)}
        panel.orderOut(nil)
        NSApp.terminate(nil)
    }

    private func fail(_ reason: String) -> Never {
        FileHandle.standardError.write(Data((reason+"\n").utf8))
        exit(1)
    }
}
