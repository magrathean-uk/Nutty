import SwiftUI

/// Walks the real session and the real screens past a camera, in a simulator. `Tools/tour.sh <folder>`
/// starts it. At each stop it leaves a note, waits until the picture is taken and goes on.
@main
struct ScreenTour: App {
    @StateObject private var guide = Guide()
    var body: some Scene {
        WindowGroup {
            ForestView(session:guide.session,capturedSurface:nil).task {await guide.walk()}
        }
    }
}

@MainActor
final class Guide: ObservableObject {
    let session: Session
    private let folder = FileManager.default.urls(for:.documentDirectory,in:.userDomainMask)[0]
    private let stops = ProcessInfo.processInfo.environment["STOPS"].map {Set($0.split(separator:",").map(String.init))}

    init() {
        // A player who has been here before.
        var records = Records(), tally = RunTally(), hard = RunTally(.hard)
        let store = RecordStore()
        (tally.metres,tally.acorns,tally.trees) = (412.6,166,3)
        (hard.metres,hard.acorns,hard.trees) = (96.2,9,1)
        records.take(&tally,day:20261220)
        records.take(&hard,day:20261224)
        if ProcessInfo.processInfo.environment["FRESH"] != nil {records = Records()}
        // The copy that was saved most often counts, so whatever an earlier tour left goes first.
        for key in ["records","bestEndlessMetres","bestAcorns"] {UserDefaults.standard.removeObject(forKey:key)}
        if let file = RecordStore.usual {try? FileManager.default.removeItem(at:file)}
        store.save(&records)
        store.wait()
        for key in ["pace","coat","behind"] {UserDefaults.standard.removeObject(forKey:key)}
        session = Session()
        session.testWithoutPads = true
    }
    private func pause(_ seconds: Double) async {try? await Task.sleep(for:.seconds(seconds))}
    private func stop(_ name: String, after seconds: Double = 1) async {
        guard stops?.contains(name) ?? true else {return}
        await pause(seconds)
        try? Data().write(to:folder.appendingPathComponent(name+".want"))
        while !FileManager.default.fileExists(atPath:folder.appendingPathComponent(name+".got").path) {await pause(0.05)}
    }
    private func until(_ what: String, _ limit: Double = 60, _ ready: () -> Bool) async {
        let end = Date().addingTimeInterval(limit)
        while !ready() {
            if Date() > end {
                try? Data((what+" \(session.phase) \(session.metres) \(session.failure ?? "")").utf8).write(to:folder.appendingPathComponent("failed"))
                await pause(3600)
            }
            await pause(0.02)
        }
    }
    /// A careful driver up to a height, and then one who weaves about without looking.
    private func climb(steering: Float) async {
        await until("the end of the run",180) {
            let run = session.testRun
            session.dragInput(run.metres < Double(steering) ? AuditDriver.steer(run,lapses:false) : 0.45*Float(sin(run.metres*0.9)))
            return session.phase == .impact
        }
    }

    func walk() async {
        await until("loading",240) {session.loaded && session.testPose != nil}
        session.enableTestGravity()
        session.dragOnly = true
        await stop("1-ready",after:2)
        session.press(.options)
        await stop("2-options")
        session.press(.coats)
        for coat in [Coat.winter,.ginger] {
            session.press(.coat(coat))
            await stop("3-coats-\(coat)",after:1.5)
        }
        session.back()
        session.press(.records)
        await stop("4-records")
        if !session.records.isEmpty {
            session.press(.erase)
            await stop("5-reset")
            session.press(.keep)
        }
        session.back()
        session.tempo = .hard
        await until("the first tree of another pace") {!session.preparing}
        await stop("6-hard",after:1)
        session.tempo = .standard
        await until("the usual first tree") {!session.preparing}
        session.back()
        session.behind = true
        session.press(.start)
        await until("a start") {session.phase == .climbing}
        await climb(steering:31)
        await stop("7-result",after:1.5)
        session.press(.practise)
        await stop("8-practice",after:0.7)
        await until("a try without steering") {session.phase == .impact}
        await stop("9-again",after:1.5)
        session.press(.practise)
        await until("a try with the driver") {
            session.dragInput(AuditDriver.steer(session.testRun,lapses:false))
            return session.phase == .impact
        }
        await until("the branch cleared in practice",1) {session.result?.practice == true}
        await stop("10-cleared",after:1)
        session.point(1);session.point(1);session.point(1)
        await stop("11-pointed",after:0.5)
        session.pointed = nil
        session.press(.start)
        await pause(1.5)
        session.pause()
        session.press(.options)
        await stop("12-paused-options")
        try? Data().write(to:folder.appendingPathComponent("done"))
    }
}
