import Foundation

/// What one run has brought so far, told by its events. Goals and records are both read from it.
struct RunTally: Equatable, Sendable {
    let tempo: Tempo
    var metres = 0.0, trees = 1, acorns = 0, hearts: Int
    /// Trails taken whole, as the trees they were on. A tree appears once for each.
    private(set) var trails: [Int] = []
    private(set) var hits = 0, found: [Find.Kind:Int] = [:], broken = 0
    /// The most limbs that one fire took.
    private(set) var burnt = 0
    /// The longest stretch without a square hit, metres, and trees climbed from end to end without one.
    private(set) var clean = 0.0, cleanTrees = 0
    /// The furthest tree that was reached with every heart.
    private(set) var whole = 1
    private var since = 0.0, treeClean = true
    /// What has already gone into the records, so that saving on the way counts nothing twice.
    fileprivate(set) var banked = (metres:0.0,acorns:0,broken:0,started:false)

    init(_ tempo: Tempo = .standard) {(self.tempo,hearts) = (tempo,tempo.hearts)}

    /// Straight after a tick, with whatever it brought.
    mutating func note(_ events: [RunEvent], in run: Ascent) {
        for event in events {
            switch event {
            case .took(let find): found[find.kind,default:0] += 1
            case .trail: trails.append(run.tree)
            case .broke:
                broken += 1
                burnt = max(burnt,run.burnt)
            case .hurt:
                hits += 1
                treeClean = false
                measure(run)
                since = metres
            case .leapt: if treeClean {cleanTrees += 1}
            case .landed:
                treeClean = true
                if run.hearts == run.full {whole = run.tree+1}
            default: break
            }
        }
        measure(run)
    }
    /// The figures that go on without events. Needed only when somebody is about to look at them.
    mutating func measure(_ run: Ascent) {
        (metres,trees,acorns,hearts) = (run.metres,run.tree+1,run.acorns,run.hearts)
        clean = max(clean,metres-since)
    }
    static func == (a: RunTally, b: RunTally) -> Bool {
        a.tempo == b.tempo && a.metres == b.metres && a.trees == b.trees && a.acorns == b.acorns && a.hearts == b.hearts
            && a.trails == b.trails && a.hits == b.hits && a.found == b.found && a.broken == b.broken && a.burnt == b.burnt && a.clean == b.clean
            && a.cleanTrees == b.cleanTrees && a.whole == b.whole && a.banked == b.banked
    }
}

/// Everything that is kept of the player on this device.
struct Records: Codable, Equatable, Sendable {
    /// Best climb in metres at each pace.
    private(set) var best: [String:Double] = [:]
    private(set) var mostTrees = 0, mostAcorns = 0, runs = 0, days = 0
    private(set) var metres = 0.0, clean = 0.0, acorns = 0
    /// Branches burnt through in all.
    private(set) var broken = 0
    /// Acorns that count towards coats. They are not lost with the records.
    private(set) var purse = 0
    /// The last day played, as year, month and day in one number.
    private(set) var lastDay = 0
    /// Goals reached, the one that is being tried, and in how many runs so far.
    var reached: [String] = [], goal: String?, tries = 0
    /// Counts the savings, so that the later of two copies is known.
    fileprivate(set) var saves = 0

    init() {}
    func best(_ tempo: Tempo) -> Double {best[tempo.rawValue] ?? 0}
    var isEmpty: Bool {runs == 0 && best.isEmpty && acorns == 0}

    /// Adds what is new in a run. It may be called as often as one likes on the way. True if the run
    /// has passed the best of its pace.
    @discardableResult
    mutating func take(_ tally: inout RunTally, day: Int) -> Bool {
        if !tally.banked.started {
            runs += 1
            if day != lastDay {
                days += 1
                lastDay = day
            }
        }
        metres += max(0,tally.metres-tally.banked.metres)
        let more = max(0,tally.acorns-tally.banked.acorns)
        acorns += more
        purse += more
        broken += max(0,tally.broken-tally.banked.broken)
        tally.banked = (max(tally.metres,tally.banked.metres),max(tally.acorns,tally.banked.acorns),tally.broken,true)
        clean = max(clean,tally.clean)
        mostTrees = max(mostTrees,tally.trees)
        mostAcorns = max(mostAcorns,tally.acorns)
        guard tally.metres > best(tally.tempo) else {return false}
        best[tally.tempo.rawValue] = tally.metres
        return true
    }
    /// Starts again from nothing. Coats that were earned stay.
    mutating func clear() {
        let (kept,count) = (purse,saves)
        self = Records()
        (purse,saves) = (kept,count)
    }

    static func day(_ date: Date, _ calendar: Calendar = .current) -> Int {
        let at = calendar.dateComponents([.year,.month,.day],from:date)
        return (at.year ?? 0)*10_000+(at.month ?? 0)*100+(at.day ?? 0)
    }

    // MARK: - On disk

    private enum CodingKeys: String, CodingKey {
        case best, mostTrees, mostAcorns, runs, days, metres, clean, acorns, broken, purse, lastDay, reached, goal, tries, saves
    }
    /// Whatever an older version did not write yet is as it would be at the start.
    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy:CodingKeys.self)
        func value<T: Decodable>(_ key: CodingKeys, _ none: T) throws -> T {try box.decodeIfPresent(T.self,forKey:key) ?? none}
        best = try value(.best,[:])
        (mostTrees,mostAcorns) = (try value(.mostTrees,0),try value(.mostAcorns,0))
        (runs,days,lastDay) = (try value(.runs,0),try value(.days,0),try value(.lastDay,0))
        (metres,clean) = (try value(.metres,0),try value(.clean,0))
        (acorns,purse,broken) = (try value(.acorns,0),try value(.purse,0),try value(.broken,0))
        reached = try value(.reached,[])
        goal = try box.decodeIfPresent(String.self,forKey:.goal)
        (tries,saves) = (try value(.tries,0),try value(.saves,0))
        let counts = [mostTrees,mostAcorns,runs,days,lastDay,acorns,broken,purse,tries,saves], lengths = [metres,clean]+best.values
        guard counts.allSatisfy({(0...2_000_000_000).contains($0)}), lengths.allSatisfy({$0.isFinite && $0 >= 0 && $0 < 1e10})
        else {throw DecodingError.dataCorrupted(.init(codingPath:[],debugDescription:"Records out of bounds"))}
    }

    /// A line with a checksum and then the records as JSON.
    func data() throws -> Data {
        let writer = JSONEncoder()
        writer.outputFormatting = .sortedKeys
        let body = try writer.encode(self)
        return Data((Self.check(body)+"\n").utf8)+body
    }
    /// Nil for anything that is not whole.
    init?(_ data: Data?) {
        guard let data, let end = data.firstIndex(of:10) else {return nil}
        let body = Data(data[data.index(after:end)...])
        guard String(decoding:data[..<end],as:UTF8.self) == Self.check(body),
              let made = try? JSONDecoder().decode(Records.self,from:body) else {return nil}
        self = made
    }
    private static func check(_ data: Data) -> String {
        String(data.reduce(0xcbf29ce484222325 as UInt64) {($0 ^ UInt64($1)) &* 0x100000001b3},radix:16)
    }
    /// What the first versions of the game kept.
    fileprivate init(before defaults: UserDefaults) {
        let height = defaults.double(forKey:Self.oldBest), nuts = defaults.integer(forKey:Self.oldAcorns)
        if height.isFinite && height > 0 {
            best[Tempo.standard.rawValue] = height
            metres = height
            runs = 1
        }
        if nuts > 0 {(mostAcorns,acorns,purse) = (nuts,nuts,nuts)}
    }
    fileprivate static let oldBest = "bestEndlessMetres", oldAcorns = "bestAcorns"
}

/// Keeps the records twice: in the settings of the app and in a file of their own. Either may be lost or
/// broken. Apple TV lets an app keep only the settings, so there the file may be missing for good.
final class RecordStore: @unchecked Sendable {
    private static let key = "records"
    private let defaults: UserDefaults
    private let file: URL?
    private let queue = DispatchQueue(label:"dev.nutty.records",qos:.utility)

    init(_ defaults: UserDefaults = .standard, file: URL? = RecordStore.usual) {
        (self.defaults,self.file) = (defaults,file)
    }
    static var usual: URL? {
        #if os(tvOS)
        return nil
        #else
        return FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask).first?
            .appendingPathComponent(Bundle.main.bundleIdentifier ?? "Nutty",isDirectory:true).appendingPathComponent("Records.txt")
        #endif
    }

    /// The later of the two that can still be read, or what an older version of the game had kept.
    func load() -> Records {
        let copies = [Records(defaults.data(forKey:Self.key)),Records(file.flatMap {try? Data(contentsOf:$0)})].compactMap {$0}
        return copies.max {$0.saves < $1.saves} ?? Records(before:defaults)
    }
    /// The settings at once and the file a moment later, so that no frame waits for the disk.
    func save(_ records: inout Records) {
        records.saves += 1
        guard let data = try? records.data() else {return}
        defaults.set(data,forKey:Self.key)
        guard let file else {return}
        queue.async {
            try? FileManager.default.createDirectory(at:file.deletingLastPathComponent(),withIntermediateDirectories:true)
            try? data.write(to:file,options:.atomic)
        }
    }
    /// After the player has asked for it twice. What older versions kept goes as well.
    func erase(_ records: inout Records) {
        records.clear()
        defaults.removeObject(forKey:Records.oldBest)
        defaults.removeObject(forKey:Records.oldAcorns)
        save(&records)
    }
    /// For the checks: until the file is written.
    func wait() {queue.sync {}}
}
