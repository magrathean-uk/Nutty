import Foundation

/// Where the recorder writes: one folder for each start of the game, in Library/Application Support/Recorder of its
/// own container. `about.json` says what it runs on, `events.jsonl` has one line for whatever happened and one for
/// each second, `frames-000.bin` and so on hold every picture's numbers, and films and stills lie beside them.
///
/// Nothing in it is about the person, and it never leaves the device by itself. Older starts go when all of it
/// together is more than 300 MB.
final class Journal: Sendable {
    static let most = 300_000_000
    let folder: URL, root: URL
    private let queue = DispatchQueue(label:"dev.nutty.recorder",qos:.utility)
    private let file: FileHandle

    init?(_ root: URL) {
        let files = FileManager.default
        do {
            try files.createDirectory(at:root,withIntermediateDirectories:true)
            var place = root, values = URLResourceValues()
            values.isExcludedFromBackup = true
            try? place.setResourceValues(values)
            let last = Self.starts(root).last.flatMap {Int($0.lastPathComponent.dropFirst(6))} ?? 0
            folder = root.appendingPathComponent(String(format:"start-%05d",last+1),isDirectory:true)
            try files.createDirectory(at:folder,withIntermediateDirectories:true)
            let events = folder.appendingPathComponent("events.jsonl")
            files.createFile(atPath:events.path,contents:nil)
            file = try FileHandle(forWritingTo:events)
        } catch {return nil}
        self.root = root
    }
    static func starts(_ root: URL) -> [URL] {
        ((try? FileManager.default.contentsOfDirectory(at:root,includingPropertiesForKeys:nil)) ?? [])
            .filter {$0.lastPathComponent.hasPrefix("start-") && Int($0.lastPathComponent.dropFirst(6)) != nil}.sorted {$0.lastPathComponent < $1.lastPathComponent}
    }
    /// One line. It is with the system at once, so that a crash of the game does not take it along.
    func write(_ what: String, at time: Double, _ more: [String:any Sendable]) {
        queue.async {[file] in
            var line = more.mapValues {Self.plain($0)}
            (line["what"],line["t"]) = (what,(time*10_000).rounded()/10_000)
            guard let data = try? JSONSerialization.data(withJSONObject:line,options:.sortedKeys) else {return}
            try? file.write(contentsOf:data+Data([10]))
        }
    }
    /// A file of its own, such as `about.json`.
    func write(_ more: [String:any Sendable], to name: String) {
        queue.async {[folder] in
            guard let data = try? JSONSerialization.data(withJSONObject:more.mapValues {Self.plain($0)},options:[.sortedKeys,.prettyPrinted]) else {return}
            try? data.write(to:folder.appendingPathComponent(name),options:.atomic)
        }
    }
    func write(_ data: Data, to name: String) {queue.async {[folder] in try? data.write(to:folder.appendingPathComponent(name),options:.atomic)}}
    /// Waits until all of it is written. Only for the end of the app.
    func flush() {queue.sync {}}
    func perform(_ work: @escaping @Sendable () -> Void) {queue.async(execute:work)}

    private static func plain(_ value: any Sendable) -> Any {
        switch value {
        case let x as Double: x.isFinite ? (x*10_000).rounded()/10_000 : 0
        case let x as Float: x.isFinite ? (Double(x)*10_000).rounded()/10_000 : 0
        case is Int, is Bool, is String, is [String], is [Double], is [Int]: value
        default: String(describing:value)
        }
    }
    /// What takes part in the limit is what lies on the disk, not how long a file with holes says it is.
    private static func size(_ folder: URL) -> Int {
        let keys: Set<URLResourceKey> = [.totalFileAllocatedSizeKey]
        guard let all = FileManager.default.enumerator(at:folder,includingPropertiesForKeys:Array(keys)) else {return 0}
        return all.compactMap {($0 as? URL).flatMap {try? $0.resourceValues(forKeys:keys).totalFileAllocatedSize}}.reduce(0,+)
    }
    /// The oldest starts go first, then the oldest films of this one.
    func tidy() {
        queue.async {[root,folder] in
            let files = FileManager.default
            var starts = Self.starts(root).filter {$0.lastPathComponent != folder.lastPathComponent}.map {($0,Self.size($0))}
            var all = starts.reduce(Self.size(folder)) {$0+$1.1}
            while all > Self.most, let first = starts.first {
                try? files.removeItem(at:first.0)
                all -= first.1
                starts.removeFirst()
            }
            // A start of several hours loses its first pictures, never the last two files.
            let own = ((try? files.contentsOfDirectory(at:folder,includingPropertiesForKeys:nil)) ?? [])
            for old in own.filter({$0.lastPathComponent.hasPrefix("frames-")}).sorted(by:{$0.lastPathComponent < $1.lastPathComponent}).dropLast(3)
                where all > Self.most {
                all -= (try? old.resourceValues(forKeys:[.totalFileAllocatedSizeKey]).totalFileAllocatedSize) ?? 0
                try? files.removeItem(at:old)
            }
            guard all > Self.most else {return}
            for old in ((try? files.contentsOfDirectory(at:folder,includingPropertiesForKeys:nil)) ?? []).filter({$0.lastPathComponent.hasPrefix("film-")})
                .sorted(by:{$0.lastPathComponent < $1.lastPathComponent}) where all > Self.most {
                all -= (try? old.resourceValues(forKeys:[.totalFileAllocatedSizeKey]).totalFileAllocatedSize) ?? 0
                try? files.removeItem(at:old)
            }
        }
    }
}

/// The numbers of every picture, straight in files that are mapped into memory. A new file is made ready well before
/// it is needed, away from the main thread.
@MainActor
final class FrameBook {
    nonisolated static let each = 16_384
    private let journal: Journal
    private var page: Page, next: Page?, used = 0, number = 0
    private struct Page: @unchecked Sendable {
        let base: UnsafeMutableRawPointer
        // It stays mapped until the game ends: the display may still tell of its last pictures.
        init?(_ folder: URL, _ number: Int) {
            let length = FrameBook.each*FrameSlot.size
            let handle = Darwin.open(folder.appendingPathComponent(String(format:"frames-%03d.bin",number)).path,O_RDWR|O_CREAT|O_EXCL,0o644)
            guard handle >= 0 else {return nil}
            defer {close(handle)}
            guard ftruncate(handle,off_t(length)) == 0, let base = mmap(nil,length,PROT_READ|PROT_WRITE,MAP_SHARED,handle,0),
                  base != MAP_FAILED else {return nil}
            self.base = base
        }
    }
    init?(_ journal: Journal) {
        guard let first = Page(journal.folder,0) else {return nil}
        (self.journal,page) = (journal,first)
        prepare()
    }
    private var pages = 1
    private func prepare() {
        let (folder,number) = (journal.folder,pages)
        pages += 1
        journal.perform {[weak self] in
            let made = Page(folder,number)
            DispatchQueue.main.async {self?.next = made}
        }
    }
    /// The place for the next picture. Nothing when the disk is full.
    func slot() -> FrameSlot? {
        if used == Self.each {
            guard let ready = next else {return nil}
            (page,next,used) = (ready,nil,0)
            prepare()
        }
        let slot = FrameSlot(at:page.base+used*FrameSlot.size)
        used += 1
        number += 1
        slot.put(number,.number)
        return slot
    }
}
