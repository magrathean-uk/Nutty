import Foundation
import os
import QuartzCore

/// A small account of how smoothly each run was shown, kept in the game's own container because nobody
/// watches the phone through a tool. It holds times of frames and what the game did just then. There is
/// nothing in it about the person, how they steer or how far they got, and it never leaves the device by itself.
///
/// The latest 20 runs lie in Library/Application Support/Runs as run-000001.json and so on.
///
/// Frames report from Metal's own threads, so everything goes through one short lock.
final class RunLog: Sendable {
    static let kept = 20
    /// The first late frames of a run in full. After that they are only counted.
    private static let most = 400
    /// What happened this long before a late frame may have caused it.
    private static let near = 0.25

    struct Change<Value: Codable & Sendable>: Codable, Sendable {let second: Double, value: Value}
    struct Late: Codable, Sendable {
        /// Of the run, when it was shown at last, and how long the picture before it had stood.
        let second, interval_ms: Double
        /// What the frame itself took on both chips. Zero when it was not told.
        let main_ms, gpu_ms: Double
        let rate, samples: Int
        /// Events just before, latest last.
        let after: [String]
    }
    struct Account: Codable, Sendable {
        var device = "", system = "", driver = "", display_hz = 0, width = 0, height = 0
        /// Where it ended: "ended", "left the screen" or "going on".
        var state = "going on"
        var seconds = 0.0, frames = 0, late_frames = 0, longest_ms = 0.0
        /// Frames that were handed over and never shown.
        var dropped = 0
        var rate: [Change<Int>] = [], samples: [Change<Int>] = [], thermal: [Change<String>] = []
        var memory_peak_mb = 0.0
        /// Number of frames by the milliseconds they lasted, "16" for 16 up to 17, and by the time of the
        /// graphics chip and of the main thread in half milliseconds.
        var interval_ms: [String:Int] = [:], gpu_ms: [String:Int] = [:], main_ms: [String:Int] = [:]
        var late: [Late] = [], events: [Change<String>] = []
    }
    /// One frame on its way to the screen.
    struct Ticket: Sendable {let number: Int, epoch: Int, rate: Int, samples: Int, main: Double}
    private struct State: Sendable {
        var account: Account?
        var number = 0, began = 0.0, epoch = 0, serial = 0
        var lastShown = 0.0, lastNumber = -1
        /// The times of the graphics chip by frame, as they come before the frame is shown or just after.
        var gpu: [Int:Double] = [:]
        var events: [(time: Double, what: String)] = []
        var intervals = [Int](repeating:0,count:101), chip = [Int](repeating:0,count:101), main = [Int](repeating:0,count:101)
    }
    private let state = OSAllocatedUnfairLock(initialState:State())
    private let folder: URL
    private static let writer = DispatchQueue(label:"dev.nutty.runlog",qos:.utility)

    static var usual: URL? {
        FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask).first?.appendingPathComponent("Runs",isDirectory:true)
    }
    init(_ folder: URL) {self.folder = folder}

    // MARK: The run

    func begin(at now: Double, driver: String, display: Int, thermal: String) {
        state.withLock { s in
            let (epoch,serial) = (s.epoch+1,s.serial)
            s = State()
            (s.epoch,s.serial,s.began) = (epoch,serial,now)
            s.account = Account(device:Self.device,system:ProcessInfo.processInfo.operatingSystemVersionString,driver:driver,display_hz:display)
            s.account!.thermal = [Change(second:0,value:thermal)]
        }
    }
    /// A pause and whatever stands still is no late frame. The next one starts afresh.
    func gap() {state.withLock {$0.epoch += 1;$0.lastShown = 0;$0.gpu.removeAll(keepingCapacity:true)}}
    func note(_ what: String, at now: Double) {
        state.withLock { s in
            guard s.account != nil else {return}
            s.events.append((now,what))
            if s.events.count > 32 {s.events.removeFirst(16)}
            if s.account!.events.count < 1000 {s.account!.events.append(Change(second:Self.round(now-s.began),value:what))}
        }
    }
    /// Once a second.
    func condition(thermal: String, at now: Double) {
        let memory = Self.footprint()
        state.withLock { s in
            guard s.account != nil else {return}
            s.account!.memory_peak_mb = max(s.account!.memory_peak_mb,(memory*10).rounded()/10)
            if s.account!.thermal.last?.value != thermal {s.account!.thermal.append(Change(second:Self.round(now-s.began),value:thermal))}
        }
    }

    // MARK: Frames

    /// Straight after a frame was handed over. `main` is what it took of the main thread, in seconds.
    func submitted(at now: Double, main: Double, rate: Int, samples: Int, width: Int, height: Int) -> Ticket? {
        state.withLock { s in
            guard s.account != nil else {return nil}
            s.serial += 1
            (s.account!.width,s.account!.height) = (width,height)
            func follow(_ list: inout [Change<Int>], _ value: Int) {
                guard list.last?.value != value else {return}
                if !list.isEmpty {s.events.append((now,"changed to \(value)"))}
                list.append(Change(second:Self.round(now-s.began),value:value))
            }
            follow(&s.account!.rate,rate)
            follow(&s.account!.samples,samples)
            s.main[min(100,Int(main*2000))] += 1
            return Ticket(number:s.serial,epoch:s.epoch,rate:rate,samples:samples,main:main*1000)
        }
    }
    func drawn(_ ticket: Ticket, seconds: Double) {
        state.withLock { s in
            guard s.account != nil, ticket.epoch == s.epoch, seconds > 0, seconds < 2 else {return}
            s.chip[min(100,Int(seconds*2000))] += 1
            s.gpu[ticket.number] = seconds*1000
        }
    }
    /// `time` is when the display took the picture, or 0 when it never did.
    func shown(_ ticket: Ticket, at time: Double) {
        state.withLock { s in
            guard s.account != nil, ticket.epoch == s.epoch else {return}
            let chip = s.gpu.removeValue(forKey:ticket.number) ?? 0
            guard time > 0 else {s.account!.dropped += 1;return}
            guard ticket.number > s.lastNumber else {return}
            defer {(s.lastShown,s.lastNumber) = (time,ticket.number)}
            guard s.lastShown > 0, time > s.lastShown else {return}
            let gap = time-s.lastShown
            s.account!.frames += 1
            s.account!.seconds += gap
            s.intervals[min(100,Int(gap*1000))] += 1
            s.account!.longest_ms = max(s.account!.longest_ms,Self.round(gap*1000))
            guard gap*Double(ticket.rate) > 1.4 else {return}
            s.account!.late_frames += 1
            guard s.account!.late.count < Self.most else {return}
            let last = s.lastShown
            s.account!.late.append(Late(second:Self.round(time-s.began),interval_ms:Self.round(gap*1000),main_ms:Self.round(ticket.main),gpu_ms:Self.round(chip),
                                        rate:ticket.rate,samples:ticket.samples,
                                        after:s.events.filter {$0.time > last-Self.near && $0.time <= time}.map(\.what)))
        }
    }

    // MARK: The file

    /// Writes what there is, away from the caller. The same run is written over its own file until it ends.
    func save(_ how: String, ends: Bool, then: (@Sendable () -> Void)? = nil) {
        let folder = folder
        // The last frames of a run are still on their way to the screen.
        Self.writer.asyncAfter(deadline:.now()+(ends ? 0.15 : 0)) { [self] in
            defer {then?()}
            write(how,in:folder)
        }
    }
    private func write(_ how: String, in folder: URL) {
        let now = state.withLock {$0}
        guard var account = now.account, account.frames > 0 else {return}
        func bins(_ list: [Int], _ width: Double) -> [String:Int] {
            Dictionary(uniqueKeysWithValues:list.enumerated().filter {$0.element > 0}.map { i, count in
                (width == 1 ? "\(i)" : String(format:"%.1f",Double(i)*width),count)
            })
        }
        (account.interval_ms,account.gpu_ms,account.main_ms) = (bins(now.intervals,1),bins(now.chip,0.5),bins(now.main,0.5))
        account.state = how
        account.seconds = Self.round(account.seconds)
        do {
            let files = FileManager.default
            try files.createDirectory(at:folder,withIntermediateDirectories:true)
            var place = folder, values = URLResourceValues()
            values.isExcludedFromBackup = true
            try? place.setResourceValues(values)
            func numbers() throws -> [Int] {
                try files.contentsOfDirectory(atPath:folder.path).compactMap { name in
                    name.hasPrefix("run-") && name.hasSuffix(".json") ? Int(name.dropFirst(4).dropLast(5)) : nil
                }.sorted()
            }
            func file(_ number: Int) -> URL {folder.appendingPathComponent(String(format:"run-%06d.json",number))}
            let there = try numbers(), number = now.number > 0 ? now.number : (there.last ?? 0)+1
            let coder = JSONEncoder()
            coder.outputFormatting = [.prettyPrinted,.sortedKeys]
            try coder.encode(account).write(to:file(number),options:.atomic)
            // Only our own files, and only the oldest of them.
            for old in try numbers().dropLast(Self.kept) {try? files.removeItem(at:file(old))}
            let began = now.began
            state.withLock {if $0.began == began {$0.number = number}}
        } catch {print("The account of the run could not be saved",error)}
    }

    private static func round(_ x: Double) -> Double {(x*1000).rounded()/1000}
    private static let device: String = {
        var info = utsname()
        uname(&info)
        return withUnsafeBytes(of:&info.machine) {String(decoding:$0.prefix {$0 != 0},as:UTF8.self)}
    }()
    /// What the system counts against the game, in MB.
    private static func footprint() -> Double {
        var info = task_vm_info_data_t()
        var length = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size/MemoryLayout<natural_t>.size)
        let status = withUnsafeMutablePointer(to:&info) { pointer in
            pointer.withMemoryRebound(to:integer_t.self,capacity:Int(length)) {task_info(mach_task_self_,task_flavor_t(TASK_VM_INFO),$0,&length)}
        }
        return status == KERN_SUCCESS ? Double(info.phys_footprint)/1e6 : 0
    }
}

extension ProcessInfo.ThermalState {
    /// In words, for the account of a run.
    var word: String {
        switch self {
        case .nominal: "nominal"
        case .fair: "fair"
        case .serious: "serious"
        case .critical: "critical"
        @unknown default: "unknown"
        }
    }
}
