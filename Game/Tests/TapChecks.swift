import MetalKit
import SwiftUI
#if os(macOS)
import AppKit
#endif

/// How long the main thread is away after each thing that a player can press. `Tools/taps.sh OUT [menu|run|loop]`
///
/// The real session runs in a window of its own with its real screens. Everything is pressed once in each round, with
/// a rest between, and the main thread is timed from the moment it wakes until it sleeps again. The work on a picture
/// is counted apart, so what is left belongs to the press: the session, SwiftUI and the layout. `loop` opens and
/// closes Options without an end, for a profiler to look at. `phone=menu` does the same in a simulated iPhone, whose
/// controls are not those of a Mac.
#if os(macOS)
@main @MainActor
final class TapWindow: NSObject, NSApplicationDelegate {
    private let taps = TapChecks(URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true),CommandLine.arguments[2])
    private var panel: NSPanel!

    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let runner = TapWindow()
        app.delegate = runner
        withExtendedLifetime(runner) {app.run()}
    }
    func applicationDidFinishLaunching(_ notification: Notification) {
        guard let at = (NSScreen.builtIn ?? .main)?.visibleFrame else {taps.fail("No display")}
        panel = NSPanel(contentRect:NSRect(x:at.minX+20,y:at.minY+14,width:440,height:min(at.height-28,956)),
                        styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        panel.hidesOnDeactivate = false
        panel.ignoresMouseEvents = true
        panel.contentView = NSHostingView(rootView:ForestView(session:taps.session,capturedSurface:nil))
        panel.orderFrontRegardless()
        Task {await taps.go()}
    }
}
#else
@main
struct TapWindow: App {
    @State private var taps = TapChecks(FileManager.default.urls(for:.documentDirectory,in:.userDomainMask)[0],ProcessInfo.processInfo.environment["MODE"] ?? "menu")
    var body: some Scene {
        WindowGroup {ForestView(session:taps.session,capturedSurface:nil).task {await taps.go()}}
    }
}
#endif

@MainActor
final class TapChecks {
    static let env = ProcessInfo.processInfo.environment
    let session: Session, output: URL, mode: String
    let rounds = Int(env["ROUNDS"] ?? "") ?? 3
    /// Milliseconds of one unbroken stretch of the main thread that a press may cost besides the pictures.
    let limit = Double(env["LIMIT"] ?? "") ?? 0
    private var said = ""

    init(_ output: URL, _ mode: String) {
        (self.output,self.mode) = (output,mode)
        precondition(Bundle.main.bundleIdentifier == "dev.nutty.panel-test")
        for key in ["bestMetres","bestEndlessMetres","records","pace","coat","highRate","telemetry","dragOnly","kind","behind","brightHighlights","firmBark"] {
            UserDefaults.standard.removeObject(forKey:key)
        }
        if let file = RecordStore.usual {try? FileManager.default.removeItem(at:file)}
        session = Session()
        session.kind = .endless
        session.testWithoutPads = true
        // Neither a Mac nor a simulator can tilt. The row for it is there all the same.
        session.enableTestGravity()
        session.dragOnly = true
        listen()
    }
    /// Said aloud and kept in a file, which is all that comes out of a simulator.
    private func say(_ line: String) {
        print(line)
        said += line+"\n"
        try? said.write(to:output.appendingPathComponent(mode+".said"),atomically:true,encoding:.utf8)
    }
    private func end(_ status: Int32) -> Never {
        try? "\(status)".write(to:output.appendingPathComponent(mode+".done"),atomically:true,encoding:.utf8)
        exit(status)
    }
    func fail(_ why: String) -> Never {
        say("FAIL \(why) \(session.phase) \(session.metres)")
        end(1)
    }
    func go() async {
        // UIKit sets this anew when its view comes.
        await load()
        session.enableTestGravity()
        switch mode {
        case "loop": await loop()
        case "run": await run()
        default: await menu()
        }
    }

    // MARK: The clock of the main thread

    private var woke = 0.0, drawn = 0.0, longest = 0.0, all = 0.0, longestDraw = 0.0, last = 0.0, gap = 0.0, pictures = 0
    private func listen() {
        // First to hear that it wakes, last to hear that it sleeps: SwiftUI and Core Animation work in between.
        for (activity,order) in [(CFRunLoopActivity.afterWaiting,CFIndex.min),(.beforeWaiting,.max)] {
            let one = CFRunLoopObserverCreateWithHandler(nil,activity.rawValue,true,order) {[weak self] _, what in
                MainActor.assumeIsolated {
                    guard let self else {return}
                    let now = CACurrentMediaTime()
                    if what == .afterWaiting {(self.woke,self.drawn) = (now,0)} else {self.rest(now)}
                }
            }
            CFRunLoopAddObserver(CFRunLoopGetMain(),one,.commonModes)
        }
        session.testDrew = {[weak self] from,to in
            guard let self else {return}
            drawn += to-from
            longestDraw = max(longestDraw,to-from)
            if last > 0 {gap = max(gap,from-last)}
            last = from
            pictures += 1
        }
    }
    private func rest(_ now: Double) {
        guard woke > 0 else {return}
        let other = now-woke-drawn
        longest = max(longest,other)
        all += other
        woke = 0
    }
    private func begin() {(longest,all,longestDraw,gap,pictures,last) = (0,0,0,0,0,0)}

    private struct Cost {var tap = 0.0, longest = 0.0, all = 0.0, draw = 0.0, gap = 0.0}
    private var costs: [String:[Cost]] = [:], names: [String] = []
    /// Presses, and watches for 0.4 s. `calm` is the same without any press.
    private func press(_ name: String, _ act: () -> Void) async {
        await pass(0.25)
        begin()
        let from = CACurrentMediaTime()
        act()
        let tap = CACurrentMediaTime()-from
        await pass(0.4)
        add(name,tap)
    }
    private func add(_ name: String, _ tap: Double) {
        if costs[name] == nil {names.append(name)}
        costs[name,default:[]].append(Cost(tap:tap*1000,longest:longest*1000,all:all*1000,draw:longestDraw*1000,gap:gap*1000))
    }
    /// Sleeps, and steers meanwhile.
    private func pass(_ seconds: Double, steer: Bool = true) async {
        let end = CACurrentMediaTime()+seconds
        while CACurrentMediaTime() < end {
            if let problem = session.failure {fail(problem)}
            if session.phase == .climbing {session.dragInput(steer ? AuditDriver.steer(session.testRun) : 0)}
            try? await Task.sleep(for:.milliseconds(8))
        }
    }
    private func until(_ what: String, _ seconds: Double = 60, steer: Bool = true, _ there: () -> Bool) async {
        let end = CACurrentMediaTime()+seconds
        while !there() {
            if CACurrentMediaTime() > end {fail("Never came: "+what)}
            await pass(0.01,steer:steer)
        }
    }
    private func load() async {
        begin()
        await until("the trees") {session.loaded && session.testPose != nil}
        await pass(0.5)
        say(String(format:"while loading: longest stretch %.1f ms",longest*1000))
        await pass(1.5)
    }

    /// The start screen and all of Options.
    private func menu() async {
        let s = session
        for _ in 0..<rounds {
            await press("calm, start screen") {}
            await press("Options") {s.press(.options)}
            for one in Tempo.allCases where one != s.tempo {await press("pace") {s.tempo = one}}
            await until("the tree of the pace") {!s.preparing}
            await press("view") {s.press(.view)}
            await press("weather grip") {s.press(.grip)}
            await press("HDR") {s.press(.bright)}
            await press("steering") {s.press(.steering)}
            await press("120 Hz") {s.press(.rate)}
            await press("frame counter") {s.press(.counter)}
            await press("ring, down") {s.point(1)}
            s.pointed = nil
            await press("coat page") {s.press(.coats)}
            await press("a coat") {s.coat = s.coat == .chestnut ? Coat.allCases[1] : .chestnut}
            await press("back from coats") {s.press(.back)}
            await press("records page") {s.press(.records)}
            await press("back from records") {s.press(.back)}
            await press("Done") {s.press(.back)}
        }
        report()
    }
    /// A climb with a pause, its end, the branch once more, and the next climb.
    private func run() async {
        let s = session
        for round in 0..<rounds {
            await press(round == 0 ? "Start" : "Climb again") {s.press(.start)}
            await until("the climb") {s.metres > 1}
            await press("calm, climb") {}
            await press("view in the climb") {s.behind.toggle()}
            await press("Pause") {s.pause()}
            await press("Options in a pause") {s.press(.options)}
            await press("Done in a pause") {s.press(.back)}
            await press("Resume") {s.press(.start)}
            // Let go. The end of a run comes by itself, so it is watched from the last heart on.
            await until("the last heart",90,steer:false) {s.phase == .impact || (s.countIn == 0 && s.hearts == 1)}
            begin()
            await until("the end",60,steer:false) {s.phase == .impact}
            let to = CACurrentMediaTime()+0.5
            while CACurrentMediaTime() < to {try? await Task.sleep(for:.milliseconds(8))}
            add("end of a run",0)
            await press("Options at the result") {s.press(.options)}
            await press("records page") {s.press(.records)}
            await press("reset records") {s.press(.erase)}
            await press("keep them") {s.press(.keep)}
            await press("back from records") {s.press(.back)}
            await press("Done at the result") {s.press(.back)}
            if s.canPractise {
                await press("Practise") {s.press(.practise)}
                await press("back to the result") {s.pause()}
            }
        }
        report()
    }
    private func report() {
        say("ms of the main thread. Longest: one stretch without a rest, without the picture. All: 0.4 s together. Pictures apart: from one to the next.")
        say("press".padding(toLength:24,withPad:" ",startingAt:0)+"| first: tap longest   all  draw apart | later, the worst: longest  draw apart | middle longest")
        var over: [String] = [], rows: [[String:Any]] = []
        for name in names {
            let list = costs[name]!, one = list[0], later = Array(list.dropFirst()).isEmpty ? list : Array(list.dropFirst())
            let middle = list.map(\.longest).sorted()[list.count/2]
            say(name.padding(toLength:24,withPad:" ",startingAt:0)+String(format:"| %10.1f %7.1f %5.1f %5.1f %5.1f | %25.1f %5.1f %5.1f | %.1f",one.tap,one.longest,one.all,one.draw,one.gap,
                         later.map(\.longest).max()!,later.map(\.draw).max()!,later.map(\.gap).max()!,middle))
            if limit > 0 && middle > limit {over.append(name)}
            rows.append(["name":name,"costs":list.map {["tap":$0.tap,"longest":$0.longest,"all":$0.all,"draw":$0.draw,"gap":$0.gap]}])
        }
        try? JSONSerialization.data(withJSONObject:rows,options:.prettyPrinted).write(to:output.appendingPathComponent(mode+".json"))
        if limit > 0 {say(over.isEmpty ? "Passed" : "FAIL over \(limit) ms: "+over.joined(separator:", "))}
        end(over.isEmpty ? 0 : 1)
    }
    private func loop() async {
        let s = session, what = Self.env["LOOP"] ?? "options"
        say("looping "+what)
        let last = CACurrentMediaTime()+(Double(Self.env["SECONDS"] ?? "") ?? 12)
        if what != "options" {s.open(.all)}
        while CACurrentMediaTime() < last {
            switch what {
            case "coats": s.open(s.page == .all ? .coats : .all)
            case "records": s.open(s.page == .all ? .records : .all)
            case "bright": s.press(.bright)
            case "counter": s.press(.counter)
            case "pace": s.press(.pace)
            default: s.open(s.page == nil ? .all : nil)
            }
            await pass(0.1)
        }
        end(0)
    }
}
