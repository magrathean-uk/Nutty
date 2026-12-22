import AppKit
import MetalKit

/// Self-contained, non-key test window. No input injection, changes to system
/// audio, external capture permissions or access to the player's saved score.
@main
final class Window: NSObject, NSApplicationDelegate {
    private let session = Session()
    private var panel: NSPanel!
    private var canvas: MTKView!
    private var started = false
    private var finishing = false
    private let birth = CACurrentMediaTime()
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
        guard let screen = NSScreen.main else { fail("No display") }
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

    private func check() {
        if let failure = session.failure { fail(failure) }
        if CACurrentMediaTime() - birth > 35 { fail("Run timed out") }
        if !started && session.loaded {
            started = true
            session.action()
            print("Visible Metal view",canvas.device!.name,canvas.drawableSize,"request",canvas.preferredFramesPerSecond)
        }
        if session.phase == .impact { fail("Replay collided") }
        if session.phase == .summit {
            guard !finishing else { return }
            finishing = true
            DispatchQueue.main.asyncAfter(deadline:.now()+0.4) { self.report() }
            return
        }
        DispatchQueue.main.asyncAfter(deadline:.now()+0.04) { self.check() }
    }

    private func report() {
        let times = stamps.sorted { $0.key < $1.key }.map { $0.value }
        guard times.count > 2, let start = times.first, let end = times.last,
              end > start, !gpu.isEmpty else { fail("No presentation timing on this display") }
        let intervals = zip(times,times.dropFirst()).map { ($1-$0)*1000 }
        let positive = intervals.filter { $0 > 0 }
        let target = 1000.0 / (session.highRate ? 120 : 60)
        func stats(_ data:[Double]) -> String {
            let s = data.sorted()
            func at(_ p: Double) -> Double { s[min(s.count-1,Int(Double(s.count)*p))] }
            return String(format:"median %.2f p95 %.2f p99 %.2f max %.2f ms",at(0.5),at(0.95),at(0.99),s.last!)
        }
        print("Metres",session.metres,"submitted",session.serial,"positive stamps",times.count,
              "distinct timestamps",Set(times).count,"duplicate or reversed",intervals.count-positive.count)
        print("Presents",stats(positive),"gaps >1.2 intervals",positive.filter{$0>target*1.2}.count,
              String(format:"mean %.2f fps",Double(positive.count)/(end-start)))
        print("GPU",gpu.count,stats(Array(gpu.values)))
        if let file = ProcessInfo.processInfo.environment["FRAME_CSV"] {
            var csv = "submission,presented_seconds,gpu_ms\n"
            for id in 0..<session.serial {
                csv += "\(id),\(stamps[id].map { String($0) } ?? ""),\(gpu[id].map { String($0) } ?? "")\n"
            }
            do { try csv.write(toFile:file,atomically:true,encoding:.utf8) }
            catch { fail("CSV write failed") }
        }
        panel.orderOut(nil)
        NSApp.terminate(nil)
    }

    private func fail(_ reason: String) -> Never {
        FileHandle.standardError.write(Data((reason+"\n").utf8))
        exit(1)
    }
}
