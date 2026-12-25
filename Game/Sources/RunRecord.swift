import Foundation

/// Developer opt-in only. Record the input actually consumed by each physics
/// step. Times are relative to Start. No raw IMU, sensor IDs or wall clock.
///
/// A practice climb keeps the whole path. An endless run keeps only what drove it, since the
/// seed and the steering give everything else, with a checksum of the state once a second.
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
    /// Half an hour is 216,000 of these, so each is kept small. NaN marks no sensor time.
    private struct Tick {
        var due, sample, delivery: Double
        var demand: Float
        var segment: UInt16
        var source: Source
    }
    /// The oldest reading that can still steer, as `hold` and `fade` in Tilt.swift have it.
    private static let stale = 0.500001
    private static let header = "tick,segment,source,due_s,sample_s,delivery_s,demand,metres,radians,mps,radps,cleared,events,phase"
    private static let endlessMark = "nutty-run,endless,"
    /// Follows the seed when wet bark, ice and gusts changed the climb. Older recordings do not have it.
    private static let weatherMark = ",weather"
    private static let endlessHeader = "tick,segment,source,due_s,sample_s,delivery_s,demand,events,check"
    private static let checkEvery = 120
    private static let halfHour = 216_000
    private var segment = 1
    private let origin: Double
    private var rows: [Row] = []
    private let folder: URL
    /// Set for an endless run, which fills the next four instead of `rows`.
    private let seed: UInt32?
    /// Written behind the seed when it is not the usual pace.
    private let tempo: Tempo
    private let weather: Bool
    private var tape: [Tick] = []
    private var news: [(tick: Int, events: [RunEvent])] = []
    private var checks: [UInt64] = []
    /// The checksum after the latest tick, and whether that tick ended the run.
    private var last: (check: UInt64, ended: Bool) = (0,false)

    /// A seed asks for the record of an endless run.
    static func configured(at now: Double, seed: UInt32? = nil, tempo: Tempo = .standard, weather: Bool = false, environment: [String:String] = ProcessInfo.processInfo.environment) -> RunRecord? {
        guard environment["NUTTY_RECORD"] == "1", environment["AUDIT_SECONDS"] == nil else {return nil}
        #if os(macOS)
        if let dir = environment["NUTTY_RECORD_DIR"], dir.hasPrefix("/") {
            return RunRecord(now,folder:URL(fileURLWithPath:dir,isDirectory:true),seed:seed,tempo:tempo,weather:weather)
        }
        #endif
        #if os(iOS)
        let directory: FileManager.SearchPathDirectory = .documentDirectory
        #else
        let directory: FileManager.SearchPathDirectory = .cachesDirectory
        #endif
        guard let dir = FileManager.default.urls(for:directory,in:.userDomainMask).first else {return nil}
        return RunRecord(now,folder:dir.appendingPathComponent("Nutty-Steering",isDirectory:true),seed:seed,tempo:tempo,weather:weather)
    }

    init(_ now: Double, folder: URL, seed: UInt32? = nil, tempo: Tempo = .standard, weather: Bool = false) {
        origin = now
        self.folder = folder
        self.seed = seed
        self.tempo = tempo
        self.weather = weather
        if seed == nil {rows.reserveCapacity(2000)} else {tape.reserveCapacity(Self.halfHour)}
    }
    func resume() {
        if rows.last?.segment == segment || tape.last.map({Int($0.segment)}) == segment {segment += 1}
    }
    func append(_ run: Climb, events: [Contact], due: Double, input: Float, source: Source,
                sample: Double? = nil, delivered: Double? = nil) {
        rows.append(Row(segment:segment,source:source,due:due-origin,sample:sample.map {$0-origin},
                        delivery:delivered.map {$0-origin},demand:input,height:run.height,angle:run.angle,speed:run.speed,
                        turn:run.angularVelocity,passed:run.passed,events:events,phase:run.phase))
    }
    /// One tick of an endless run, straight after `run.step`.
    func append(_ run: Ascent, events: [RunEvent], due: Double, input: Float, source: Source,
                sample: Double? = nil, delivered: Double? = nil) {
        tape.append(Tick(due:due-origin,sample:sample.map {$0-origin} ?? .nan,
                         delivery:delivered.map {$0-origin} ?? .nan,demand:input,
                         segment:UInt16(clamping:segment),source:source))
        if !events.isEmpty {news.append((tape.count,events))}
        last = (Self.digest(run),run.phase != .climbing)
        if tape.count.isMultiple(of:Self.checkEvery) {checks.append(last.check)}
    }
    private static func contacts(_ values: [Contact]) -> String {
        values.isEmpty ? "-" : values.map {String(describing:$0)}.joined(separator:"+")
    }
    func csv() -> String {
        guard let seed else {return Self.csv(rows)}
        var data = Data()
        Self.write(seed,tempo,weather,tape,news,checks,last) {data.append(contentsOf:$0.utf8)}
        return String(decoding:data,as:UTF8.self)
    }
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
        if csv.hasPrefix(endlessMark) {return try replayEndless(Data(csv.utf8))}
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
                      time <= due, delivery <= due, due-max(time,delivery) <= stale,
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

    /// The seed an endless recording was made with, nil for a practice one.
    static func seed(of csv: String) -> UInt32? {
        guard csv.hasPrefix(endlessMark) else {return nil}
        return UInt32(csv.dropFirst(endlessMark.count).prefix {$0.isNumber})
    }

    // MARK: - Endless runs

    /// The state to a millimetre and a milliradian, so that only a real difference changes it.
    private static func digest(_ run: Ascent) -> UInt64 {
        var hash: UInt64 = 0xcbf29ce484222325
        func mix(_ value: Int) {hash = (hash ^ UInt64(truncatingIfNeeded:value)) &* 0x100000001b3}
        func fine(_ value: Float) {mix(Int((value*1000).rounded()))}
        let climb = run.climb
        for value in [Int(run.seed),run.ticks,run.tree,run.hearts,run.acorns,run.burning,run.burnt,run.boostLeft,
                      run.crossing?.tick ?? -1,run.slip?.tick ?? -1,climb.passed,climb.broken.count,
                      run.taken.count,run.taken.reduce(0) {$0 &+ ($1 &+ 1) &* ($1 &+ 1)}] {mix(value)}
        for value in [Float(run.metres),climb.height,climb.angle,climb.speed,climb.angularVelocity,climb.stride,climb.warm] {fine(value)}
        return hash
    }

    private static func words(_ events: [RunEvent]) -> String {
        events.isEmpty ? "-" : events.map { event -> String in
            switch event {
            case .contact(let contact): String(describing:contact)
            case .took(let find): "took:\(find.id)"
            case .trail(let trail): "trail:\(trail)"
            case .hurt(let left): "hurt:\(left)"
            case .recovered: "recovered"
            case .broke(let limb): "broke:\(limb)"
            case .boost(let on): on ? "boost:on" : "boost:off"
            case .fire(let on): on ? "fire:on" : "fire:off"
            case .leapt: "leapt"
            case .landed: "landed"
            case .ended: "ended"
            }
        }.joined(separator:"+")
    }

    private static func first(_ seed: UInt32, _ tempo: Tempo, _ weather: Bool) -> String {
        endlessMark+String(seed)+(tempo == .standard ? "" : ","+tempo.rawValue)+(weather ? weatherMark : "")
    }

    /// Hands the file over a line at a time, so that saving never holds it all as text.
    private static func write(_ seed: UInt32, _ tempo: Tempo, _ weather: Bool, _ tape: [Tick], _ news: [(tick: Int, events: [RunEvent])],
                              _ checks: [UInt64], _ last: (check: UInt64, ended: Bool),
                              line: (String) throws -> Void) rethrows {
        try line("\(first(seed,tempo,weather))\n\(endlessHeader)\n")
        func stamp(_ value: Double) -> String {value.isNaN ? "" : String(value)}
        var event = 0
        for (i,x) in tape.enumerated() {
            let tick = i+1
            var events: [RunEvent] = []
            if event < news.count && news[event].tick == tick {
                events = news[event].events
                event += 1
            }
            let check = tick.isMultiple(of:checkEvery) ? String(checks[tick/checkEvery-1],radix:16) : ""
            try line("\(tick),\(x.segment),\(x.source.rawValue),\(x.due),\(stamp(x.sample)),\(stamp(x.delivery)),"
                     + "\(x.demand),\(words(events)),\(check)\n")
        }
        try line("end,\(tape.count),\(last.ended ? "ended" : "open"),\(String(last.check,radix:16))\n")
    }

    /// The same checks as for practice on every row, then the events and the checksums of the
    /// same `Ascent`. A run saved before it ended is marked open.
    private static func replayEndless(_ data: Data) throws -> [Float] {
        var rest = data[...]
        func line() -> String? {
            guard let end = rest.firstIndex(of:10) else {return nil}
            defer {rest = rest[rest.index(after:end)...]}
            return String(decoding:rest[..<end],as:UTF8.self)
        }
        guard let first = line(), let seed = seed(of:first),
              let (tempo,weather) = Tempo.allCases.flatMap({[($0,false),($0,true)]}).first(where:{Self.first(seed,$0.0,$0.1) == first}),
              line() == endlessHeader else {throw Invalid.header}
        var run = Ascent(.endless,seed:seed,tempo:tempo,weather:weather)
        run.start()
        var input: [Float] = []
        var previous = -1.0, segment = 1
        var measured = -Double.infinity, arrived = -Double.infinity
        while let text = line() {
            let a = text.split(separator:",",omittingEmptySubsequences:false)
            let tick = input.count+1
            if a.first == "end" {
                guard a.count == 4, tick > 1, Int(a[1]) == tick-1, rest.isEmpty,
                      a[2] == (run.phase == .climbing ? "open" : "ended"),
                      UInt64(a[3],radix:16) == digest(run) else {throw Invalid.incomplete}
                return input
            }
            guard a.count == 9, Int(a[0]) == tick,
                  let part = Int(a[1]), (part==segment || (part==segment+1 && tick>1)),
                  let source = Source(rawValue:String(a[2])),
                  let due = Double(a[3]), due.isFinite, due>=0, due>previous,
                  let value = Float(a[6]), (-1...1).contains(value),
                  run.phase == .climbing else {throw Invalid.row(tick)}
            if source == .tilt {
                guard let time = Double(a[4]), let delivery = Double(a[5]),
                      time.isFinite, delivery.isFinite, time >= measured, delivery >= arrived,
                      time <= due, delivery <= due, due-max(time,delivery) <= stale,
                      delivery-time >= -0.005001 else {throw Invalid.row(tick)}
                measured = time
                arrived = delivery
            } else if !a[4].isEmpty || !a[5].isEmpty {throw Invalid.row(tick)}
            input.append(value)
            let events = run.step(steer:value)
            guard a[7] == words(events),
                  tick.isMultiple(of:checkEvery) ? UInt64(a[8],radix:16) == digest(run) : a[8].isEmpty
            else {throw Invalid.row(tick)}
            segment = part
            previous = due
        }
        throw Invalid.incomplete
    }

    func save() throws -> URL {
        guard let seed else {return try Self.save(rows, in: folder)}
        return try Self.save(seed,tempo,weather,tape,news,checks,last,in:folder)
    }

    /// Written in pieces beside its final name, then read back without loading it and replayed.
    private static func save(_ seed: UInt32, _ tempo: Tempo, _ weather: Bool, _ tape: [Tick], _ news: [(tick: Int, events: [RunEvent])],
                             _ checks: [UInt64], _ last: (check: UInt64, ended: Bool), in folder: URL) throws -> URL {
        let files = FileManager.default
        try files.createDirectory(at:folder,withIntermediateDirectories:true)
        let url = folder.appendingPathComponent("Run-"+UUID().uuidString+".csv")
        let part = url.appendingPathExtension("part")
        defer {try? files.removeItem(at:part)}
        try Data().write(to:part,options:.withoutOverwriting)
        let handle = try FileHandle(forWritingTo:part)
        var buffer = Data()
        try write(seed,tempo,weather,tape,news,checks,last) { text in
            buffer.append(contentsOf:text.utf8)
            if buffer.count >= 1 << 16 {
                try handle.write(contentsOf:buffer)
                buffer.removeAll(keepingCapacity:true)
            }
        }
        try handle.write(contentsOf:buffer)
        try handle.close()
        _ = try replayEndless(try Data(contentsOf:part,options:.alwaysMapped))
        try files.moveItem(at:part,to:url)
        return url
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
        guard !rows.isEmpty || !tape.isEmpty else {return}
        #if KEYBOARD_TEST
        do {let url = try save();print("Saved",url.lastPathComponent)}
        catch {fatalError("Keyboard recording failed: \(error)")}
        #else
        // The copy-on-write snapshot is independent of the next run.
        DispatchQueue.global(qos:.utility).async { [rows, folder, seed, tempo, weather, tape, news, checks, last] in
            do {
                let url = if let seed {try Self.save(seed,tempo,weather,tape,news,checks,last,in:folder)}
                    else {try Self.save(rows, in: folder)}
                print("Saved steering",url.lastPathComponent)
            }
            catch {print("Steering could not be saved",error)}
        }
        #endif
    }
}
