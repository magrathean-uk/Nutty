import Foundation

/// Developer opt-in only. Record the input actually consumed by each physics
/// step. Times are relative to Start. No raw IMU, sensor IDs or wall clock.
final class RunRecord {
    enum Source: String {case tilt, drag, keys, remote, controller}
    enum Invalid: Error {case header, row(Int), incomplete}
    private struct Row {
        var segment: Int
        var source: Source
        var due: Double
        var sample, delivery: Double?
        var demand, height, angle, speed, turn: Float
        var passed: Int
        var events: [Contact]
        var phase: RunPhase
    }
    private static let header = "tick,segment,source,due_s,sample_s,delivery_s,demand,metres,radians,mps,radps,cleared,events,phase"
    private var segment = 1
    private let origin: Double
    private var rows: [Row] = []
    private let folder: URL

    static func configured(at now: Double, environment: [String:String] = ProcessInfo.processInfo.environment) -> RunRecord? {
        guard environment["NUTTY_RECORD"] == "1", environment["AUDIT_SECONDS"] == nil else {return nil}
        #if os(macOS)
        if let dir = environment["NUTTY_RECORD_DIR"], dir.hasPrefix("/") {
            return RunRecord(now,folder:URL(fileURLWithPath:dir,isDirectory:true))
        }
        #endif
        #if os(iOS)
        let directory: FileManager.SearchPathDirectory = .documentDirectory
        #else
        let directory: FileManager.SearchPathDirectory = .cachesDirectory
        #endif
        guard let dir = FileManager.default.urls(for:directory,in:.userDomainMask).first else {return nil}
        return RunRecord(now,folder:dir.appendingPathComponent("Nutty-Steering",isDirectory:true))
    }

    init(_ now: Double, folder: URL) {
        origin = now
        self.folder = folder
        rows.reserveCapacity(2000)
    }
    func resume() {
        if rows.last?.segment == segment {segment += 1}
    }
    func append(_ run: Climb, events: [Contact], due: Double, input: Float, source: Source,
                sample: Double? = nil, delivered: Double? = nil) {
        rows.append(Row(segment:segment,source:source,due:due-origin,sample:sample.map {$0-origin},
                        delivery:delivered.map {$0-origin},demand:input,height:run.height,angle:run.angle,speed:run.speed,
                        turn:run.angularVelocity,passed:run.passed,events:events,phase:run.phase))
    }
    private static func contacts(_ values: [Contact]) -> String {
        values.isEmpty ? "-" : values.map {String(describing:$0)}.joined(separator:"+")
    }
    func csv() -> String { Self.csv(rows) }
    private static func csv(_ rows: [Row]) -> String {
        var data = Self.header+"\n"
        func stamp(_ value: Double?) -> String {value.map {String($0)} ?? ""}
        for (i,x) in rows.enumerated() {
            data += "\(i+1),\(x.segment),\(x.source.rawValue),\(x.due),\(stamp(x.sample)),\(stamp(x.delivery)),"
            data += "\(x.demand),\(x.height),\(x.angle),\(x.speed),\(x.turn),\(x.passed),\(Self.contacts(x.events)),\(x.phase)\n"
        }
        return data
    }

    /// Replay every tick and reject even a parseable file if it no longer
    /// produces the recorded path, contacts and final outcome.
    static func replay(_ csv: String) throws -> [Float] {
        let lines = csv.split(whereSeparator: { $0.isNewline })
        guard lines.first == Substring(header), lines.count <= 2401 else {throw Invalid.header}
        var run = Climb()
        run.start()
        var input: [Float] = []
        var last = -1.0, segment = 1
        var measured = -Double.infinity, arrived = -Double.infinity
        for (i,line) in lines.dropFirst().enumerated() {
            let a = line.split(separator:",",omittingEmptySubsequences:false)
            guard a.count == 14, Int(a[0]) == i+1,
                  let part = Int(a[1]), (part==segment || (part==segment+1 && i>0)),
                  let source = Source(rawValue:String(a[2])),
                  let due = Double(a[3]), due.isFinite, due>=0, due>last,
                  let value = Float(a[6]), (-1...1).contains(value),
                  run.phase == .climbing else {throw Invalid.row(i+1)}
            if source == .tilt {
                guard let time = Double(a[4]), let delivery = Double(a[5]),
                      time.isFinite, delivery.isFinite, time >= measured, delivery >= arrived,
                      time <= due, delivery <= due, due-time <= 0.100001,
                      delivery-time >= -0.005001 else {throw Invalid.row(i+1)}
                measured = time
                arrived = delivery
            } else if !a[4].isEmpty || !a[5].isEmpty {throw Invalid.row(i+1)}
            input.append(value)
            let events = run.step(steer:value)
            let actual = [run.height,run.angle,run.speed,run.angularVelocity]
            for j in actual.indices {
                guard let n = Float(a[7+j]), abs(n-actual[j]) < 0.0001 else {throw Invalid.row(i+1)}
            }
            guard Int(a[11]) == run.passed, a[12] == contacts(events), a[13] == String(describing:run.phase)
            else {throw Invalid.row(i+1)}
            segment = part
            last = due
        }
        guard run.phase == .impact || run.phase == .summit else {throw Invalid.incomplete}
        return input
    }

    func save() throws -> URL {
        try Self.save(rows, in: folder)
    }

    private static func save(_ rows: [Row], in folder: URL) throws -> URL {
        let text = csv(rows)
        _ = try Self.replay(text)
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        let url = folder.appendingPathComponent("Climb-"+UUID().uuidString+".csv")
        try Data(text.utf8).write(to:url,options:.withoutOverwriting)
        return url
    }

    func finish() {
        // Detached by Session before writing. A failed diagnostic must
        // never prevent a retry or alter a best height.
        #if KEYBOARD_TEST
        do {let url = try save();print("Saved",url.lastPathComponent)}
        catch {fatalError("Keyboard recording failed: \(error)")}
        #else
        // The copy-on-write snapshot is independent of the next run.
        DispatchQueue.global(qos:.utility).async { [rows, folder] in
            do {let url = try Self.save(rows, in: folder);print("Saved steering",url.lastPathComponent)}
            catch {print("Steering could not be saved",error)}
        }
        #endif
    }
}
