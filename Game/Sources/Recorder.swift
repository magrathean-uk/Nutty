import AVFoundation
import Combine
import Foundation
import MetalKit
import os
import QuartzCore

/// The black box. In a build that asks for it, it notes everything that can say later why a picture came late or
/// looked wrong, from the start of the app to its end, so that nobody has to be asked to play the same thing again.
/// Tools/phone-read.sh fetches it and makes a page of it.
///
/// It is on when `NuttyDiagnostics` in the Info.plist says YES, or "numbers" for all but the pictures. No build for
/// the store has that. Then `live` is nil, nothing here ever runs, and the small account of RunLog.swift is all
/// there is.
@MainActor
final class Recorder {
    static let live: Recorder? = {
        let env = ProcessInfo.processInfo.environment, asked = Bundle.main.object(forInfoDictionaryKey:"NuttyDiagnostics")
        // A measurement wants the game alone.
        guard env["AUDIT_SECONDS"] == nil else {return nil}
        let word = (asked as? String)?.lowercased() ?? ((asked as? Bool) == true ? "yes" : "")
        guard ["yes","1","true","numbers"].contains(word) else {return nil}
        // Tests write to a folder of their own.
        let root = env["NUTTY_DIAGNOSTICS_DIR"].map {URL(fileURLWithPath:$0,isDirectory:true)}
            ?? FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask).first?.appendingPathComponent("Recorder",isDirectory:true)
        guard let root, let journal = Journal(root), let book = FrameBook(journal) else {return nil}
        let without = Set((env["NUTTY_DIAGNOSTICS_WITHOUT"] ?? "").split(separator:",").map(String.init))
        return Recorder(journal,book,pictures:word != "numbers" && !without.contains("pictures"),marks:!without.contains("marks"))
    }()

    private let journal: Journal, book: FrameBook, pictures: Bool
    private var camera: RecorderCamera?
    private weak var session: Session?
    private weak var view: MTKView?
    private var watching = Set<AnyCancellable>(), others: [NSObjectProtocol] = []
    /// What the player asks of the squirrel just now, from -1 to 1.
    var steer: Float = 0
    private var second = 0.0, minute = 0.0
    private var weather = (rain:0,wet:0,year:0)
    private var active = true
    private let hands = RecorderHands()
    #if canImport(MetricKit) && !os(tvOS)
    private var reports: RecorderReports?
    #endif
    /// What the display has told, on whichever thread it does.
    private struct Seen: Sendable {var last = 0.0, number = 0, count = 0, epoch = 0}
    private let seen = OSAllocatedUnfairLock(initialState:Seen())

    private init(_ journal: Journal, _ book: FrameBook, pictures: Bool, marks: Bool) {
        (self.journal,self.book,self.pictures) = (journal,book,pictures)
        (Watch.marks,Watch.marked) = (marks,true)
        journal.tidy()
        // What an earlier start left without an end.
        let old = Journal.starts(journal.root).filter {$0.lastPathComponent != journal.folder.lastPathComponent}
        journal.perform {
            for folder in old where FileManager.default.fileExists(atPath:folder.appendingPathComponent("ring.bin").path) {
                RecorderCamera.rescue(folder) {what,more in Self.append(what,more,in:folder)}
                try? FileManager.default.removeItem(at:folder.appendingPathComponent("ring.bin"))
            }
        }
    }
    private nonisolated static func append(_ what: String, _ more: [String:any Sendable], in folder: URL) {
        var line: [String:Any] = more
        (line["what"],line["t"]) = (what,more["to"] ?? 0.0)
        guard let data = try? JSONSerialization.data(withJSONObject:line,options:.sortedKeys),
              let file = try? FileHandle(forWritingTo:folder.appendingPathComponent("events.jsonl")) else {return}
        _ = try? file.seekToEnd()
        // A line that a crash cut off must not spoil this one.
        try? file.write(contentsOf:Data([10])+data+Data([10]))
        try? file.close()
    }

    // MARK: What happened

    /// One line in the journal, from any thread. `film` keeps the picture from so long before to so long after.
    nonisolated func note(_ what: String, _ more: [String:any Sendable] = [:]) {journal.write(what,at:CACurrentMediaTime(),more)}
    private func note(_ what: String, _ more: [String:any Sendable], film before: Double, _ after: Double) {
        let now = CACurrentMediaTime()
        journal.write(what,at:now,more)
        camera?.keep(what,from:now-before,to:now+after)
    }
    /// A tree was grown, on a thread of its own.
    nonisolated static func grown(_ number: Int, _ course: Course, laid: Double, built: Double) {
        guard Watch.marked else {return}
        let thread = Thread.isMainThread ? "main" : "nursery"
        DispatchQueue.main.async {
            live?.note("tree grown",["number":number,"kind":"\(course.kind)","length":course.length,"layout_ms":laid*1000,"model_ms":built*1000,"thread":thread])
        }
    }
    /// What the rules tell, except for single steps.
    func note(_ news: [RunEvent]) {
        for event in news {
            switch event {
            case .contact(let contact): if contact == .collision {note("collision")}
            case .took(let find): note("took",["find":"\(find.kind)","height":find.height,"angle":find.angle])
            case .trail(let number): note("trail",["number":number])
            case .hurt(let left): note("hit",["hearts":left])
            case .recovered: note("recovered")
            case .broke(let limb): note("branch broken",["limb":limb])
            case .boost(let on): note("boost",["on":on])
            case .fire(let on): note("fire",["on":on])
            case .leapt: note("leap")
            case .landed: note("landing")
            case .ended: note("run ended")
            }
        }
    }
    /// Three fingers on the screen for half a second, or M on a Mac: the player saw something.
    private func mark() {
        note("mark",[:],film:3,2)
        hands.buzz()
    }

    // MARK: The session

    /// Everything that is shown of a session tells by itself when it changes, so the session needs no line for it.
    func watch(_ session: Session, _ view: MTKView) {
        guard self.session !== session else {return}
        (self.session,self.view) = (session,view)
        about(view)
        if pictures, let device = view.device {
            // The copy reads the finished picture, which a screen's own picture does not allow otherwise.
            view.framebufferOnly = false
            camera = RecorderCamera(device,journal.folder) {[journal] what,more in journal.write(what,at:CACurrentMediaTime(),more)}
            Watch.camera = camera
            camera?.ready(Int(view.drawableSize.width),Int(view.drawableSize.height))
        }
        hands.watch(view) {[weak self] in self?.mark()} touch: {[weak self] x,y,count in
            self?.note("touch",["x":x,"y":y,"fingers":count])
        }
        /// `old` and `new` in words, and a film from a second before to two seconds after.
        func option<T: Equatable>(_ name: String, _ publisher: Published<T>.Publisher, film: Bool = true) {
            var before: T?
            publisher.sink {[weak self] now in
                defer {before = now}
                guard let old = before, old != now else {return}
                let words = ["option":name,"old":"\(old)","new":"\(now)"]
                if film {self?.note("option",words,film:1,2)} else {self?.note("option",words)}
            }.store(in:&watching)
        }
        func state<T: Equatable>(_ name: String, _ publisher: Published<T>.Publisher) {
            var before: T?
            publisher.sink {[weak self] now in
                defer {before = now}
                if before != now {self?.note("state",["name":name,"old":before.map {Self.word($0)} ?? "","new":Self.word(now)])}
            }.store(in:&watching)
        }
        option("pace",session.$tempo)
        option("coat",session.$coat)
        option("from behind",session.$behind)
        option("weather grip",session.$weatherGrip)
        option("bright highlights",session.$brightHighlights)
        option("drag only",session.$dragOnly)
        option("high rate",session.$highRate)
        option("frame counter",session.$telemetry)
        session.$page.sink {[weak self] page in
            guard let self, self.page != page else {return}
            func word(_ page: OptionsPage?) -> String {page.map {"\($0)"} ?? "closed"}
            note("page",["old":word(self.page),"new":word(page)],film:0.5,1)
            self.page = page
        }.store(in:&watching)
        state("phase",session.$phase)
        state("loaded",session.$loaded)
        state("preparing",session.$preparing)
        state("cuts",session.$cuts)
        state("practice",session.$rehearsing)
        state("waiting for the other view",session.$viewWaits)
        state("count-in",session.$countIn)
        state("controller",session.$controllerReady)
        state("tilt",session.$tiltAvailable)
        state("sensor silent",session.$sensorSilent)
        state("fast display",session.$fastDisplay)
        state("bright display",session.$brightDisplay)
        state("failure",session.$failure)
        state("warning",session.$warning)
        listen()
        #if canImport(MetricKit) && !os(tvOS)
        reports = RecorderReports(journal)
        #endif
    }
    private var page: OptionsPage?
    private static func word(_ value: Any) -> String {
        let text = String(describing:value)
        return text.hasPrefix("Optional(") ? String(text.dropFirst(9).dropLast()) : text
    }
    private func listen() {
        func on(_ name: Notification.Name, _ what: String) {
            others.append(NotificationCenter.default.addObserver(forName:name,object:nil,queue:.main) {[weak self] _ in
                MainActor.assumeIsolated {self?.note(what)}
            })
        }
        on(ProcessInfo.thermalStateDidChangeNotification,"heat changed")
        on(.AVAudioEngineConfigurationChange,"sound set up anew")
        #if os(iOS)
        on(AVAudioSession.interruptionNotification,"sound interrupted")
        on(AVAudioSession.mediaServicesWereResetNotification,"sound services reset")
        on(UIApplication.didReceiveMemoryWarningNotification,"memory warning")
        on(.NSProcessInfoPowerStateDidChange,"low power mode changed")
        #endif
        #if os(macOS)
        others.append(NotificationCenter.default.addObserver(forName:NSApplication.willTerminateNotification,object:nil,queue:.main) {[weak self] _ in
            MainActor.assumeIsolated {
                self?.active(false)
                self?.camera?.ends()
                self?.journal.flush()
            }
        })
        #endif
        // How long the main thread works between two pictures: the panels of SwiftUI, a tree that is taken in, whatever.
        let loop = CFRunLoopObserverCreateWithHandler(nil,CFRunLoopActivity([.afterWaiting,.beforeWaiting]).rawValue,true,0) {[weak self] _, activity in
            MainActor.assumeIsolated {
                guard let self else {return}
                let now = CACurrentMediaTime()
                if activity == .afterWaiting {self.woke = now} else if self.woke > 0 {
                    self.busy += now-self.woke
                    self.woke = 0
                }
            }
        }
        CFRunLoopAddObserver(CFRunLoopGetMain(),loop,.commonModes)
    }
    private var woke = 0.0, busy = 0.0, drew = 0.0
    private func about(_ view: MTKView) {
        var info = utsname()
        uname(&info)
        let machine = withUnsafeBytes(of:&info.machine) {String(decoding:$0.prefix {$0 != 0},as:UTF8.self)}
        let chip = view.device?.name ?? "", bundle = Bundle.main.infoDictionary ?? [:], process = ProcessInfo.processInfo
        #if os(iOS)
        let hertz = (view.window?.screen ?? UIScreen.main).maximumFramesPerSecond
        #elseif os(macOS)
        let hertz = (view.window?.screen ?? NSScreen.main)?.maximumFramesPerSecond ?? 60
        #else
        let hertz = 60
        #endif
        journal.write(["format":1,"frame_bytes":FrameSlot.size,"machine":machine,"chip":chip,"system":process.operatingSystemVersionString,
                       "version":bundle["CFBundleShortVersionString"] as? String ?? "","build":bundle["CFBundleVersion"] as? String ?? "",
                       "display_hz":hertz,"memory_mb":Double(process.physicalMemory)/1e6,"pictures":pictures,
                       "began":ISO8601DateFormatter().string(from:Date()),"began_media":CACurrentMediaTime(),"began_wall":Date().timeIntervalSince1970,
                       "steps":Watch.names,"kinds":TreeKind.allCases.map {"\($0)"},"paces":Tempo.allCases.map(\.rawValue)],to:"about.json")
    }
    /// The app comes to the front, or goes.
    func active(_ on: Bool) {
        guard on != active else {return}
        active = on
        note(on ? "back on the screen" : "off the screen",["wall":Date().timeIntervalSince1970])
        seen.withLock {$0.epoch += 1;$0.last = 0}
        #if os(iOS)
        let app = UIApplication.shared
        nonisolated(unsafe) var task = UIBackgroundTaskIdentifier.invalid
        if !on {task = app.beginBackgroundTask {app.endBackgroundTask(task);task = .invalid}}
        let done: @Sendable () -> Void = {[journal] in journal.perform {DispatchQueue.main.async {app.endBackgroundTask(task);task = .invalid}}}
        if let camera {camera.playing(on,then:on ? nil : done)} else if !on {done()}
        #else
        camera?.playing(on)
        #endif
    }

    // MARK: Pictures

    #if PANEL_CHECK
    /// Seconds of the main thread that the recorder itself took, for Tests/RecorderChecks.swift.
    private(set) var spent = 0.0
    #endif

    /// The first line of each picture. `drawn` is the moment it is drawn for.
    func begin(at now: Double, drawn: Double) {
        #if PANEL_CHECK
        let from = CACurrentMediaTime()
        defer {spent += CACurrentMediaTime()-from}
        #endif
        Watch.frame = nil
        guard let slot = book.slot() else {return}
        slot.put(now,.began)
        slot.put(drawn,.drawn)
        // All that the main thread did since the last picture was handed over, without what it slept.
        let other = busy+(woke > 0 ? now-woke : 0)-drew
        slot.put(Float(max(0,other)*1000),.other)
        (busy,drew) = (0,0)
        if woke > 0 {woke = now}
        Watch.start(slot,at:now)
        if now-second >= 1 {
            second = now
            each(now,slot)
        }
    }
    /// Right before it is put together: where the squirrel is, and how it is drawn.
    func place(_ pose: ViewPose, _ run: Ascent, _ scene: Renderer, _ drawable: CAMetalDrawable, rate: Int) {
        guard let f = Watch.frame, let session else {return}
        #if PANEL_CHECK
        let from = CACurrentMediaTime()
        defer {spent += CACurrentMediaTime()-from}
        #endif
        f.put(pose.height,.height)
        f.put(pose.angle,.angle)
        f.put(pose.climbed,.climbed)
        f.put(Float(run.metres),.metres)
        f.put(run.phase == .climbing ? run.climb.speed : 0,.speed)
        f.put(session.phase == .climbing ? steer : 0,.steer)
        f.put(pose.turning,.turning)
        f.put(pose.chase,.chase)
        f.put(pose.menu,.menu)
        f.put(pose.time,.time)
        f.put(pose.crossing?.progress ?? -1,.crossing)
        f.put(Daylight.hour(metres:pose.climbed),.hour)
        f.put(Int(pose.wood),.seed)
        f.put(pose.tree,.tree)
        f.put(Int(pose.course.kind.rawValue),.kind)
        f.put(Tempo.allCases.firstIndex(of:pose.course.tempo) ?? 1,.tempo)
        f.put(Self.phases.firstIndex(of:session.phase) ?? 0,.phase)
        f.put(session.page.map {1+([OptionsPage.all,.coats,.records].firstIndex(of:$0) ?? 0)} ?? 0,.page)
        f.put(weather.rain,.rain)
        f.put(weather.wet,.wet)
        f.put(weather.year,.year)
        f.put(run.hearts,.hearts)
        f.put(scene.sampling,.samples)
        f.put(scene.rays,.rays)
        f.share(scene.lens?.plenty ?? 0,.plenty)
        f.put(rate,.rate)
        f.put(ProcessInfo.processInfo.thermalState.rawValue,.heat)
        f.share(pose.blaze.heat,.blaze)
        // Sixteenths of a second since it caught, for BLAZE of Tests/Inspect.swift.
        f.put(Int(pose.blaze.age*16),.burning)
        f.put(Int((scene.lens?.room ?? 1)*32),.room)
        let picture = drawable.texture
        f.put(picture.width,.wide)
        f.put(picture.height,.high)
        f.put(picture.pixelFormat == WideLight.format ? 1 : 0,.light)
        if minute == 0 || f.time(.began)-minute > 1 {
            minute = f.time(.began)
            let sky = pose.sky
            weather = (Int(sky.x*255),Int(sky.y*255),Int(pose.season.year*63))
        }
        #if !targetEnvironment(simulator)
        let (epoch,journal,seen,camera) = (seen.withLock {$0.epoch},journal,seen,camera)
        drawable.addPresentedHandler {drawable in Self.shown(f,at:drawable.presentedTime,epoch,seen,journal,camera)}
        #endif
    }
    static let phases = [RunPhase.ready,.climbing,.paused,.impact,.summit]
    /// It was handed over. Without this line a picture counts as left out.
    func handed(at time: Double) {
        guard let f = Watch.frame else {return}
        f.put(time,.handed)
    }
    /// Whatever became of the picture, the main thread goes on to other things.
    func end() {
        guard let f = Watch.frame else {return}
        Watch.lap(.rest)
        drew = CACurrentMediaTime()-f.time(.began)
        Watch.frame = nil
    }
    private nonisolated static func shown(_ f: FrameSlot, at time: Double, _ epoch: Int, _ seen: OSAllocatedUnfairLock<Seen>, _ journal: Journal, _ camera: RecorderCamera?) {
        // Below zero it was never shown.
        f.put(time > 0 ? time : -1,.shown)
        guard time > 0 else {return}
        let number = f.count(.number)
        let gap = seen.withLock { s -> Double in
            guard s.epoch == epoch, number > s.number else {return 0}
            defer {(s.last,s.number,s.count) = (time,number,s.count+1)}
            return s.last > 0 ? time-s.last : 0
        }
        guard gap > 0.08 else {return}
        journal.write("gap",at:time,["ms":gap*1000,"frame_of":number])
        camera?.keep("gap",from:time-gap-1,to:time+0.5)
    }

    // MARK: Seconds

    private func each(_ now: Double, _ slot: FrameSlot) {
        guard let view else {return}
        var line: [String:any Sendable] = ["frame_of":slot.count(.number)]
        let process = ProcessInfo.processInfo
        line["heat"] = process.thermalState.word
        line["low_power"] = process.isLowPowerModeEnabled
        line["asked"] = session?.requestedRate ?? 0
        line["missed_pictures"] = camera?.missed ?? 0
        #if os(iOS)
        let device = UIDevice.current, screen = view.window?.screen ?? UIScreen.main
        if !device.isBatteryMonitoringEnabled {device.isBatteryMonitoringEnabled = true}
        line["battery"] = device.batteryLevel
        line["charging"] = device.batteryState == .charging || device.batteryState == .full
        line["brightness"] = Double(screen.brightness)
        line["room"] = Double(screen.currentEDRHeadroom)
        line["room_most"] = Double(screen.potentialEDRHeadroom)
        #elseif os(macOS)
        if let screen = view.window?.screen {line["room"] = Double(screen.maximumExtendedDynamicRangeColorComponentValue)}
        #endif
        hands.look(for:view)
        let chip = view.device
        journal.perform {[seen,journal,line] in
            var line = line
            line["shown"] = seen.withLock {let n = $0.count;$0.count = 0;return n}
            line["memory_mb"] = Self.footprint()
            line["metal_mb"] = Double(chip?.currentAllocatedSize ?? 0)/1e6
            journal.write("second",at:now,line)
        }
        if Int(now)%60 == 0 {journal.tidy()}
    }
    /// What the system counts against the game, in MB.
    private nonisolated static func footprint() -> Double {
        var info = task_vm_info_data_t()
        var length = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size/MemoryLayout<natural_t>.size)
        let status = withUnsafeMutablePointer(to:&info) { pointer in
            pointer.withMemoryRebound(to:integer_t.self,capacity:Int(length)) {task_info(mach_task_self_,task_flavor_t(TASK_VM_INFO),$0,&length)}
        }
        return status == KERN_SUCCESS ? Double(info.phys_footprint)/1e6 : 0
    }
}
