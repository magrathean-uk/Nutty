import AppKit
import MetalKit
import SwiftUI

/// The black box at work in the whole game, in a window of its own: a while on the start screen, a change in Options,
/// a climb with a hitch, a flash and a mark by hand, all at times that are written down. Then it is killed, and the
/// next start has to find the last seconds. Tools/recorder-check.py looks whether the reader finds every one of them.
///
/// RECORDER_CHECK=story is all that, next is the start after it, and still only stands on the start screen for
/// RECORDER_SECONDS, which is for measuring what the recorder costs.
@main @MainActor
final class RecorderChecks: NSObject, NSApplicationDelegate {
    private let session = Session()
    private let kind = ProcessInfo.processInfo.environment["RECORDER_CHECK"] ?? "story"
    private let length = Double(ProcessInfo.processInfo.environment["RECORDER_SECONDS"] ?? "") ?? 6
    private let output = URL(fileURLWithPath:CommandLine.arguments[1])
    private var panel: NSPanel!
    private var birth = CACurrentMediaTime(), start: Double?, step = 0, truth: [String:Double] = [:]
    private var odd: Double?
    /// The longest that nothing else could happen on the main thread after each step, by a clock of its own.
    private var beaten: Double?, stalls: [String:Double] = [:], phase = "load"

    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let runner = RecorderChecks()
        app.delegate = runner
        withExtendedLifetime(runner) {app.run()}
    }
    func applicationDidFinishLaunching(_ notification: Notification) {
        guard let screen = NSScreen.builtIn ?? .main else {fail("No display")}
        for key in ["pace","behind","coat","highRate"] {UserDefaults.standard.removeObject(forKey:key)}
        let at = screen.visibleFrame
        panel = NSPanel(contentRect:NSRect(x:at.minX+20,y:at.minY+14,width:440,height:956),styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        panel.hidesOnDeactivate = false
        panel.contentView = NSHostingView(rootView:ForestView(session:session,capturedSurface:nil))
        panel.orderFrontRegardless()
        beat()
    }
    private func canvas(_ view: NSView) -> MTKView? {view as? MTKView ?? view.subviews.lazy.compactMap {self.canvas($0)}.first}
    private func fail(_ reason: String) -> Never {
        print("FAIL",reason)
        fflush(stdout)
        exit(1)
    }
    /// What happens when, in seconds after the oak is there.
    private lazy var story: [(Double,String,() -> Void)] = [
        (2,"options",{[self] in session.press(.options)}),
        (3.5,"behind",{[self] in session.press(.view)}),
        (6.5,"pace",{[self] in session.press(.pace)}),
        (10,"start",{[self] in session.open(nil);session.action()}),
        (15,"hitch",{usleep(150_000)}),
        (18,"flash",{[self] in
            // For one picture the camera looks straight up into the light.
            session.testRenderer?.closeUp = MenuView(eye:SIMD3(0.4,60,3),forward:SIMD3(0,1,0.01),up:SIMD3(0,0,-1),right:SIMD3(1,0,0),fov:1)
            odd = session.testDrawn
        }),
        (21,"mark",{[self] in
            guard let key = NSEvent.keyEvent(with:.keyDown,location:.zero,modifierFlags:[],timestamp:CACurrentMediaTime(),windowNumber:panel.windowNumber,
                                             context:nil,characters:"m",charactersIgnoringModifiers:"m",isARepeat:false,keyCode:46) else {fail("no key")}
            NSApp.sendEvent(key)
        }),
        (25,"killed",{[self] in
            write()
            kill(getpid(),SIGKILL)
        })]
    private func now() -> Int {Int(CACurrentMediaTime()-(start ?? 0))}
    private func write() {
        print("Longest stalls, ms:",story.compactMap {step in stalls[step.1].map {"\(step.1) \(Int($0))"}}.joined(separator:", "))
        if let live = Recorder.live {print("The recorder's own calls took",live.spent*1000,"ms of the main thread in",now(),"s")}
        fflush(stdout)
        do {try JSONEncoder().encode(truth).write(to:output.appendingPathComponent("truth-\(kind).json"))} catch {fail("\(error)")}
    }
    private func beat() {
        let now = CACurrentMediaTime()
        if let beaten {stalls[phase] = max(stalls[phase] ?? 0,(now-beaten)*1000)}
        beaten = now
        if let failure = session.failure {fail(failure)}
        if now-birth > 60 {fail("Out of time")}
        // Exactly one picture is odd.
        if let odd, session.testDrawn != odd {
            session.testRenderer?.closeUp = nil
            self.odd = nil
        }
        if session.loaded {
            if start == nil {
                (start,truth["loaded"]) = (now,now)
                if kind == "still", let view = canvas(panel.contentView!) {
                    // As many pixels as the owner's phone has.
                    view.autoResizeDrawable = false
                    view.drawableSize = CGSize(width:1320,height:2868)
                }
            }
            if kind == "story" {
                if session.phase == .climbing {session.dragInput(AuditDriver.steer(session.testRun))}
                if step < story.count, now-start! >= story[step].0 {
                    let (_,name,act) = story[step]
                    step += 1
                    truth[name] = now
                    print(name,now)
                    fflush(stdout)
                    phase = name
                    act()
                }
            } else if now-start! > length {
                write()
                panel.orderOut(nil)
                NSApp.terminate(nil)
                return
            }
        }
        DispatchQueue.main.asyncAfter(deadline:.now()+0.004) {self.beat()}
    }
}
