import AppKit

// Start one private, muted copy of the supplied Mac release. Leave existing
// sessions, system sound, keyboard focus and saved scores alone.
guard CommandLine.arguments.count==5, let seconds=Int(CommandLine.arguments[3]), (1...1200).contains(seconds),
      let hz=Int(CommandLine.arguments[4]), [60,120].contains(hz) else {
    print("swift Tools/MeasureMac.swift <Nutty.app> <new output directory> <seconds> <60 or 120>")
    exit(2)
}
let url = URL(fileURLWithPath:CommandLine.arguments[1]).standardizedFileURL
guard let id=Bundle(url:url)?.bundleIdentifier, id=="dev.nutty.oak" else { print("Supply a Nutty app bundle");exit(2) }
let folder = URL(fileURLWithPath:CommandLine.arguments[2]).standardizedFileURL
let files = FileManager.default
try files.createDirectory(at:folder,withIntermediateDirectories:false)
let config = NSWorkspace.OpenConfiguration()
config.activates = false
config.createsNewApplicationInstance = true
config.addsToRecentItems = false
config.environment = ["AUDIT_SECONDS":String(seconds),"AUDIT_HZ":String(hz),
                      "AUDIT_DIR":folder.path,"NUTTY_AUDIT_MUTE":"1","NUTTY_AUDIT_WINDOW":"1"]
if let choice = ProcessInfo.processInfo.environment["NUTTY_LINK_TRIAL"], ["0","1","2"].contains(choice) {
    config.environment["NUTTY_LINK_TRIAL"] = choice
}
if let samples = ProcessInfo.processInfo.environment["NUTTY_SAMPLES"], ["1","2","4"].contains(samples) {
    config.environment["NUTTY_SAMPLES"] = samples
}
for (key,choices) in ["AUDIT_SCENARIO":["clean","mixed","endless"],"AUDIT_PIXELS":["1206x2622"],
                      "NUTTY_METAL":["legacy","4"],"NUTTY_METALFX":["0","1","adaptive"],
                      "NUTTY_DRAWABLES":["2","3"]] {
    if let value = ProcessInfo.processInfo.environment[key] {
        guard choices.contains(value) else {print("Invalid",key,"expected one of",choices);exit(2)}
        config.environment[key] = value
    }
}
if let seed = ProcessInfo.processInfo.environment["AUDIT_SEED"] {
    guard let value = UInt32(seed), value > 0 else {print("Invalid AUDIT_SEED expected 1 to 4294967295");exit(2)}
    config.environment["AUDIT_SEED"] = String(value)
}
let old = Set(NSRunningApplication.runningApplications(withBundleIdentifier:id).map(\.processIdentifier))
var trial: NSRunningApplication?
var done = false
@MainActor func finish(_ code: Int32) {
    if done {return}
    done = true
    guard let app=trial,!app.isTerminated else { exit(code) }
    _ = app.terminate()
    DispatchQueue.main.asyncAfter(deadline:.now()+1.8) {
        if !app.isTerminated { print("Test copy remained open"); exit(3) }
        exit(code)
    }
}
let launched: @MainActor @Sendable (NSRunningApplication?, Error?) -> Void = { app, error in
    guard let app, app.bundleURL?.standardizedFileURL == url, !old.contains(app.processIdentifier) else {
        print("Launch failed or reused an existing process",error?.localizedDescription ?? "")
        exit(1)
    }
    trial = app
    let start = ProcessInfo.processInfo.systemUptime
    @MainActor func check() {
        guard !done else {return}
        let elapsed = ProcessInfo.processInfo.systemUptime-start
        if app.isTerminated { print("Trial exited during measurement");finish(1);return }
        let parts = (try? files.contentsOfDirectory(at:folder,includingPropertiesForKeys:nil)) ?? []
        if let child = parts.first(where: { $0.lastPathComponent.hasPrefix("Nutty-audit-") }) {
            if let text = try? String(contentsOf:child.appendingPathComponent("summary.txt"),encoding:.utf8),
               !text.hasPrefix("INCOMPLETE") {
                print(child.path)
                print(text)
                finish(text.hasPrefix("COMPLETE") ? 0 : 1)
                return
            }
        } else if elapsed>30 {
            print("No evidence directory after 30 s");finish(1);return
        }
        DispatchQueue.main.asyncAfter(deadline:.now()+1) { check() }
    }
    check()
}
NSWorkspace.shared.openApplication(at:url,configuration:config) { app,error in
    DispatchQueue.main.async { launched(app, error) }
}
DispatchQueue.main.asyncAfter(deadline:.now()+Double(seconds+115)) {
    print("Trial timeout");finish(1)
}
RunLoop.main.run()
