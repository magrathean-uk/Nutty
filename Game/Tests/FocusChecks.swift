import AppKit
import SwiftUI

/// Presses the real SwiftUI buttons from the keyboard, as a Mac does with Keyboard navigation
/// switched on. SwiftUI reads that setting from the system, so switch it on in System Settings or
/// run this on a hosted Mac. Every event stays in the test's own window. `Tools/panel.sh <folder> --keys`
@main
@MainActor
final class FocusChecks: NSObject, NSApplicationDelegate {
    final class KeyPanel: NSPanel {
        override var canBecomeKey: Bool {true}
    }
    let session = Session()
    var panel: NSPanel!
    var steps: [(String, () -> Void, () -> Bool)] = []
    var deadline = 0.0

    static func main() {
        precondition(Bundle.main.bundleIdentifier == "dev.nutty.panel-test")
        for key in ["bestMetres","highRate","telemetry","dragOnly","kind","behind"] {UserDefaults.standard.removeObject(forKey:key)}
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let runner = FocusChecks()
        app.delegate = runner
        withExtendedLifetime(runner) {app.run()}
    }

    func fail(_ reason: String) -> Never {
        print("FAIL",reason,session.phase,session.buttonFocused,session.telemetry,session.highRate)
        exit(1)
    }

    func press(_ code: UInt16, _ text: String) {
        for type in [NSEvent.EventType.keyDown,.keyUp] {
            guard let event = NSEvent.keyEvent(with:type,location:.zero,modifierFlags:[],timestamp:ProcessInfo.processInfo.systemUptime,
                windowNumber:panel.windowNumber,context:nil,characters:text,charactersIgnoringModifiers:text,
                isARepeat:false,keyCode:code) else {fail("event")}
            NSApp.postEvent(event,atStart:false)
        }
    }
    func space() {press(49," ")}
    func tab() {press(48,"\t")}

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard NSApp.isFullKeyboardAccessEnabled else {fail("Keyboard navigation is off")}
        guard let bounds = (NSScreen.builtIn ?? .main)?.visibleFrame else {fail("No Mac display")}
        panel = KeyPanel(contentRect:NSRect(x:bounds.minX+20,y:bounds.minY+14,width:480,height:830),
                         styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        panel.hidesOnDeactivate = false
        panel.contentView = NSHostingView(rootView:ForestView(session:session,capturedSurface:nil))
        panel.makeKeyAndOrderFront(nil)
        let session = session
        session.kind = .practice
        steps = [
            ("load",{},{session.loaded}),
            ("Space starts with nothing tabbed to",space,{session.phase == .climbing}),
            ("Space pauses",space,{session.phase == .paused}),
            // The main button may have the focus first, and more than one can follow it.
            ("Tab",tab,{true}),
            ("Tab reaches Options",{[weak self] in if !session.buttonFocused {self?.tab()}},{session.buttonFocused}),
            ("Space opens it",space,{session.page == .all}),
            ("Escape closes it",{[weak self] in self?.press(53,"\u{1b}")},{session.page == nil}),
            ("the climb did not resume",{},{session.phase == .paused}),
            ("Return resumes",{[weak self] in self?.press(36,"\r")},{session.phase == .climbing}),
            ("Space pauses while a hidden button had the focus",space,{session.phase == .paused}),
            ("Space resumes without another Tab",space,{session.phase == .climbing}),
            ("Space pauses again",space,{session.phase == .paused}),
            // Without Tab, the arrows alone reach everything.
            ("Down points at Resume",{[weak self] in self?.press(125,"")},{session.pointed == .start}),
            ("Down points at Options",{[weak self] in self?.press(125,"")},{session.pointed == .options}),
            ("Return opens them",{[weak self] in self?.press(36,"\r")},{session.page == .all && session.pointed == .view}),
            ("Right changes the view",{[weak self] in self?.press(124,"")},{session.behind}),
            ("Left changes it back",{[weak self] in self?.press(123,"")},{!session.behind}),
            ("Escape goes back to the button",{[weak self] in self?.press(53,"\u{1b}")},{session.page == nil && session.pointed == .options}),
            ("Up and Return resume",{[weak self] in self?.press(126,"");self?.press(36,"\r")},{session.phase == .climbing}),
        ]
        next()
    }

    func next() {
        guard !steps.isEmpty else {
            print("Passed the keyboard with Keyboard navigation on")
            exit(0)
        }
        steps[0].1()
        deadline = CACurrentMediaTime()+(steps[0].0 == "load" ? 20 : 2)
        wait()
    }
    func wait() {
        if let issue = session.failure {fail(issue)}
        if steps[0].2() {
            print("OK",steps.removeFirst().0)
            // Let the focus and the panel settle before the next key.
            DispatchQueue.main.asyncAfter(deadline:.now()+0.4) {self.next()}
        } else if CACurrentMediaTime() > deadline {
            fail(steps[0].0)
        } else {
            DispatchQueue.main.asyncAfter(deadline:.now()+0.02) {self.wait()}
        }
    }
}
