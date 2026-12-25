import AppKit
import ImageIO
import MetalKit
import SwiftUI
import UniformTypeIdentifiers

/// Whether anything twitches when one taps. `Tools/toggle.sh OUT home|ready|climb|panel`
///
/// `home` compares the start screen and the way into the climb before the first tree of each pace. `ready` and `climb`
/// play the real session in a small window, change everything there is at random moments and look at every picture that
/// goes to the screen: none may differ from both neighbours by more than they do from each other, and none may be a
/// step in a picture that is otherwise calm. The tail swishes and the bark rushes by without any tap, so each of the two
/// plays first without them. On the start screen the places that moved then are left out afterwards, and the limit stays
/// what it was for all others. In the climb everything moves, and there taps may not flash more than none did. Nor may
/// they make more pictures late. `panel` says what the system's own drawing of the panels costs.
@main
@MainActor
final class ToggleChecks: NSObject, NSApplicationDelegate {
    static let env = ProcessInfo.processInfo.environment
    let output = URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true), mode = CommandLine.arguments[2]

    static func main() throws {
        if CommandLine.arguments[2] == "home" {try home(URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true));return}
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        precondition(Bundle.main.bundleIdentifier == "dev.nutty.panel-test")
        for key in ["bestMetres","bestEndlessMetres","records","pace","coat","highRate","telemetry","dragOnly","kind","behind","brightHighlights","firmBark"] {
            UserDefaults.standard.removeObject(forKey:key)
        }
        if let file = RecordStore.usual {try? FileManager.default.removeItem(at:file)}
        let runner = ToggleChecks()
        app.delegate = runner
        withExtendedLifetime(runner) {app.run()}
    }

    // MARK: The start screen before three trees

    static func write(_ bytes: [UInt8], _ width: Int, _ height: Int, _ url: URL) {
        let info = CGBitmapInfo.byteOrder32Little.union(CGBitmapInfo(rawValue:CGImageAlphaInfo.noneSkipFirst.rawValue))
        let image = CGImage(width:width,height:height,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:width*4,space:CGColorSpace(name:CGColorSpace.sRGB)!,
                            bitmapInfo:info,provider:CGDataProvider(data:Data(bytes) as CFData)!,decode:nil,shouldInterpolate:false,intent:.defaultIntent)!
        let file = CGImageDestinationCreateWithURL(url as CFURL,UTType.png.identifier as CFString,1,nil)!
        CGImageDestinationAddImage(file,image,nil)
        CGImageDestinationFinalize(file)
    }
    static func home(_ output: URL) throws {
        let width = 402, height = 874
        guard let gpu = MTLCreateSystemDefaultDevice() else {return}
        let renderer = try Renderer(device:gpu)
        let courses = Tempo.allCases.map(Forest.opening)
        for course in courses {renderer.keep(courses,adding:try OakModel(gpu,bark:Bark(renderer.bark,course:course)))}
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:Renderer.colourFormat,width:width,height:height,mipmapped:false)
        (d.storageMode,d.usage) = (.shared,.renderTarget)
        let target = gpu.makeTexture(descriptor:d)!
        (d.pixelFormat,d.storageMode) = (.depth32Float,.private)
        let pass = MTLRenderPassDescriptor()
        (pass.colorAttachments[0].texture,pass.colorAttachments[0].loadAction,pass.colorAttachments[0].storeAction) = (target,.clear,.store)
        (pass.depthAttachment.texture,pass.depthAttachment.loadAction,pass.depthAttachment.storeAction) = (gpu.makeTexture(descriptor:d),.clear,.dontCare)
        /// The start screen, the camera on its way in, and then the first metres.
        let steps: [(name: String, menu: Float?, height: Float)] = [("start",0,0)]+[0.1,0.2,0.3,0.45,0.6,0.8].map {("way \($0)",$0,0)}+[0,0.5,1,2,3].map {("climb \($0)",nil,$0)}
        func picture(_ course: Course, _ step: (name: String, menu: Float?, height: Float), behind: Bool) throws -> [UInt8] {
            var p = ViewPose(height:step.height,angle:0,stride:step.height/0.42,time:20)
            (p.course,p.boughs,p.finds,p.wood) = (course,course.boughs,course.finds,7)
            p.light = Daylight(hour:Daylight.hour(metres:0)).under(rain:p.shaded)
            if let along = step.menu {
                (p.menu,p.perch) = MenuView.moving(along)
                p.chase = 1
            } else {p.chase = behind ? 1 : 0}
            // The shade of the crown comes in layer by layer, so each stands still until all are there.
            for _ in 0..<10 {
                let command = try renderer.encode(p,into:pass,aspect:Float(width)/Float(height))
                command.commit()
                command.waitUntilCompleted()
            }
            var bytes = [UInt8](repeating:0,count:width*height*4)
            target.getBytes(&bytes,bytesPerRow:width*4,from:MTLRegionMake2D(0,0,width,height),mipmapLevel:0)
            return bytes
        }
        var bad = false
        for step in steps {
            let usual = try picture(courses[1],step,behind:true)
            write(usual,width,height,output.appendingPathComponent("home-\(step.name)-standard.png"))
            for (k,name) in [(1,"standard again"),(0,"easy"),(2,"hard")] {
                let other = try picture(courses[k],step,behind:true)
                var most = 0, many = 0, over = 0, lowest = -1
                for i in 0..<width*height {
                    let off = max(abs(Int(usual[i*4])-Int(other[i*4])),max(abs(Int(usual[i*4+1])-Int(other[i*4+1])),abs(Int(usual[i*4+2])-Int(other[i*4+2]))))
                    if off > 0 {many += 1}
                    if off > 3 {over += 1;lowest = i/width}
                    most = max(most,off)
                }
                print(String(format:"%@, %@: most %d of 255, %.2f %% differ, %.3f %% by more than 3, the lowest of them %d %% down",step.name,name,most,
                             100*Double(many)/Double(width*height),100*Double(over)/Double(width*height),lowest*100/height))
                if k != 1 {write(other,width,height,output.appendingPathComponent("home-\(step.name)-\(name).png"))}
                // The start screen itself never changes trees. This is for the moment of the press, when the camera sets
                // off: a hair here and there may lie over another one, and nothing else may differ.
                if step.name == "start" && Double(over)/Double(width*height) > 0.004 {bad = true}
            }
        }
        print(bad ? "FAIL the start screen changes with the pace" : "Passed: the start screen is the same at every pace")
        exit(bad ? 1 : 0)
    }

    // MARK: The real session

    let session = Session()
    var panel: NSPanel!, view: MTKView?
    var random = Forest.Random(seed:UInt32(env["SEED"] ?? "") ?? 5,number:1)
    var began = 0.0, nextTap = 0.0, calmFrom = 0.0, last = "", lastAt = 0.0
    lazy var seconds = Double(Self.env["SECONDS"] ?? "") ?? 45
    /// Nobody taps yet.
    var quiet = true, natural = [Float](repeating:0,count:across*down), moves = [Bool](repeating:false,count:across*down)
    lazy var still = Double(Self.env["QUIET"] ?? "") ?? 25
    func applicationDidFinishLaunching(_ notification: Notification) {
        guard let bounds = (NSScreen.builtIn ?? .main)?.visibleFrame else {fail("No Mac display")}
        let size = mode == "panel" ? NSSize(width:440,height:956) : NSSize(width:300,height:652)
        panel = NSPanel(contentRect:NSRect(x:bounds.minX+20,y:bounds.minY+14,width:size.width,height:min(bounds.height-28,size.height)),
                        styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        panel.hidesOnDeactivate = false
        panel.ignoresMouseEvents = true
        session.kind = .endless
        session.testWithoutPads = true
        panel.contentView = NSHostingView(rootView:ForestView(session:session,capturedSurface:nil))
        panel.orderFrontRegardless()
        began = CACurrentMediaTime()
        if mode == "panel" {Task {await weigh()}} else {wait()}
    }
    func fail(_ why: String) -> Never {
        print("FAIL",why,session.phase,session.metres)
        exit(1)
    }
    func surface(_ v: NSView) -> MTKView? {(v as? MTKView) ?? v.subviews.lazy.compactMap(surface).first}

    func wait() {
        if let problem = session.failure {fail(problem)}
        if CACurrentMediaTime()-began > 40 {fail("The trees did not load")}
        guard session.loaded, session.testPose != nil else {DispatchQueue.main.asyncAfter(deadline:.now()+0.05) {self.wait()};return}
        view = surface(panel.contentView!)
        view?.framebufferOnly = false
        do {try watch()} catch {fail(String(describing:error))}
        began = CACurrentMediaTime()
        (nextTap,calmFrom) = (began+2,began+1)
        tick()
    }
    var viewed = 0.0
    func note(_ what: String) {
        (last,lastAt) = (what,CACurrentMediaTime())
        if ["view","resume","pause","start"].contains(what) && session.phase != .ready {viewed = lastAt}
    }

    /// One thing that a player can do on this screen.
    func tap() {
        let number = random.below(100)
        if session.phase == .climbing {
            switch number {
            case 0..<35: session.behind.toggle();note("view")
            case 35..<50: session.telemetry.toggle();note("counter")
            case 50..<65: session.brightHighlights.toggle();note("HDR")
            case 65..<75: session.highRate.toggle();note("rate")
            default: session.pause();note("pause")
            }
            return
        }
        switch number {
        case 0..<18: session.tempo = Tempo.allCases[random.below(3)];note("pace \(session.tempo)")
        case 18..<30: session.behind.toggle();note("view")
        case 30..<37: session.weatherGrip.toggle();note("weather")
        case 37..<53: session.brightHighlights.toggle();note("HDR")
        case 53..<61: session.highRate.toggle();note("rate")
        case 61..<66: session.telemetry.toggle();note("counter")
        case 66..<71: session.dragOnly.toggle();note("steering")
        case 71..<83: session.coat = Coat.allCases[random.below(Coat.allCases.count)];note("coat")
        case 83..<95:
            let page: [OptionsPage?] = [nil,.all,.coats,.records]
            session.open(page[random.below(4)]);note("page")
        case 95..<97: session.point(1);note("ring")
        default:
            if session.phase == .paused {session.action();note("resume")} else {session.back();note("back")}
        }
    }
    func tick() {
        let now = CACurrentMediaTime()
        if let problem = session.failure {fail(problem)}
        if mode == "climb" {
            if session.phase == .ready && now > began+2 {session.action();note("start")}
            if session.phase == .climbing {session.dragInput(AuditDriver.steer(session.testRun))}
            if session.phase == .paused && now-lastAt > 1.5 {session.action();note("resume")}
            // A new run is a cut that everybody expects.
            if session.phase == .impact {
                session.action()
                note("start")
                calmFrom = now+3
            }
        }
        if quiet {
            // Both views have to show how much moves in them. What the change itself does is not looked at.
            if mode == "climb" && session.phase == .climbing && now-viewed > still/3 {
                session.behind.toggle()
                note("view")
                calmFrom = max(calmFrom,now+1.5)
            }
            if now-began > still {learn(now)}
        } else if now > nextTap && (mode == "ready" || session.metres > 1 || session.phase == .paused) {
            tap()
            // Mostly at the pace of a hand, now and then as quick as it goes.
            nextTap = now+Double(random.unit() < 0.3 ? random.within(0.02,0.12) : random.within(0.25,0.9))
        }
        if !quiet && now-began > seconds {finish();return}
        DispatchQueue.main.asyncAfter(deadline:.now()+0.004) {self.tick()}
    }

    // MARK: Every picture

    private var calmly: (flash: Float, late: Double, places: Double) = (0,0,0)
    /// The end of the time without taps: what moved by itself, with the places next to it, and how smooth it was.
    private func learn(_ now: Double) {
        for y in 0..<Self.down {for x in 0..<Self.across {
            moves[y*Self.across+x] = (max(0,y-1)...min(Self.down-1,y+1)).contains {j in
                (max(0,x-1)...min(Self.across-1,x+1)).contains {natural[j*Self.across+$0] > 0.01}
            }
        }}
        calmly = (flashes.map(\.0).max() ?? 0,Double(gaps.count)/(now-began),Double(moves.count {$0})/Double(moves.count))
        print(String(format:"Without taps, %.0f s: %d pictures, %d late, longest %.0f ms, most like a flash %.4f, %.1f %% of the places move",now-began,pictures,
                     gaps.count,(gaps.map(\.0).max() ?? 0)*1000,calmly.flash,calmly.places*100))
        quiet = false
        (flashes,steps,gaps,shots,pictures) = ([],[],[],[],0)
        (began,nextTap,calmFrom) = (now,now+0.5,now+0.2)
    }
    struct Shot {let small: [SIMD4<Float16>], after: String, since: Double, at: Double, wide: Bool, phase: RunPhase, gap: Double}
    static let across = 48, down = 104
    private var shots: [Shot] = [], before = 0.0
    private var flashes: [(Float,String)] = [], steps: [(Float,String)] = [], gaps: [(Double,String)] = [], pictures = 0
    func watch() throws {
        guard let gpu = session.testRenderer, let layer = view?.layer as? CAMetalLayer else {fail("No surface")}
        layer.framebufferOnly = false
        let library = try gpu.device.makeLibrary(source:"""
        #include <metal_stdlib>
        using namespace metal;
        kernel void small(texture2d<float> from [[texture(0)]],device half4* to [[buffer(0)]],constant uint2& size [[buffer(1)]],uint2 at [[thread_position_in_grid]]) {
            uint2 all=uint2(from.get_width(),from.get_height()), a=at*all/size, b=(at+1)*all/size;
            float3 sum=0;float n=0;
            for(uint y=a.y;y<b.y;y++)for(uint x=a.x;x<b.x;x++) {sum+=min(from.read(uint2(x,y)).rgb,1.f);n+=1;}
            to[at.y*size.x+at.x]=half4(half3(sqrt(sum/max(n,1.f))),1);
        }
        """,options:nil)
        let state = try gpu.device.makeComputePipelineState(function:library.makeFunction(name:"small")!), queue = gpu.queue
        session.testTaken = {[weak self] drawable in
            guard let self, let command = queue.makeCommandBuffer(), let e = command.makeComputeCommandEncoder(),
                  let into = gpu.device.makeBuffer(length:Self.across*Self.down*8,options:.storageModeShared) else {return}
            var size = SIMD2(UInt32(Self.across),UInt32(Self.down))
            e.setComputePipelineState(state)
            e.setTexture(drawable.texture,index:0)
            e.setBuffer(into,offset:0,index:0)
            e.setBytes(&size,length:8,index:1)
            e.dispatchThreads(MTLSize(width:Self.across,height:Self.down,depth:1),threadsPerThreadgroup:MTLSize(width:8,height:8,depth:1))
            e.endEncoding()
            let now = CACurrentMediaTime(), what = self.last, since = now-self.lastAt, wide = drawable.texture.pixelFormat == WideLight.format
            let phase = self.session.phase, gap = self.before == 0 ? 0 : now-self.before
            self.before = now
            command.addCompletedHandler {_ in
                let small = Array(UnsafeBufferPointer(start:into.contents().assumingMemoryBound(to:SIMD4<Float16>.self),count:Self.across*Self.down))
                DispatchQueue.main.async {self.take(Shot(small:small,after:what,since:since,at:now,wide:wide,phase:phase,gap:gap))}
            }
            command.commit()
        }
    }
    /// How far two pictures lie apart: the mean of all places and of the hundredth that differs most, in eye steps from 0 to 1.
    static func apart(_ a: Shot, _ b: Shot, without moves: [Bool]) -> (all: Float, worst: Float) {
        // At 5 m/s the furrows go by so fast that a fine grid sees them come back every other picture. What the eye would
        // take for a flash there is as large as a hand, so the climb is judged in blocks of eight by eight.
        if a.phase == .climbing && b.phase == .climbing {
            var list = [Float]()
            for y in 0..<down/8 {for x in 0..<across/8 {
                var sum = SIMD4<Float>.zero
                for j in 0..<8 {for i in 0..<8 {let k = (y*8+j)*across+x*8+i;sum += SIMD4<Float>(a.small[k])-SIMD4<Float>(b.small[k])}}
                sum = abs(sum/64)
                list.append(max(sum.x,max(sum.y,sum.z)))
            }}
            return (list.reduce(0,+)/Float(list.count),list.max()!)
        }
        var list = [Float](repeating:0,count:a.small.count)
        for i in list.indices where !moves[i] {
            let d = abs(SIMD4<Float>(a.small[i])-SIMD4<Float>(b.small[i]))
            list[i] = max(d.x,max(d.y,d.z))
        }
        let all = list.reduce(0,+)/Float(list.count)
        list.sort(by:>)
        let most = list.prefix(list.count/100)
        return (all,most.reduce(0,+)/Float(most.count))
    }
    func take(_ shot: Shot) {
        pictures += 1
        if shot.at < calmFrom {return}
        shots.append(shot)
        let place = String(format:"%.0f ms after %@, %@, at %.2f s",shot.since*1000,shot.after,"\(shot.phase)",shot.at-began)
        if shot.gap > (session.requestedRate ?? 60 >= 60 ? 0.034 : 0.05) {gaps.append((shot.gap,place))}
        if shots.count > 3 {shots.removeFirst()}
        guard shots.count == 3 else {return}
        let (a,b,c) = (shots[0],shots[1],shots[2]), out = mode == "ready" ? moves : nowhere
        let one = Self.apart(a,b,without:out), two = Self.apart(b,c,without:out), both = Self.apart(a,c,without:out)
        if quiet && mode == "ready" {watchMoves(a,b,c)}
        let there = String(format:"%.0f ms after %@, %@, at %.2f s, wide %d %d %d",b.since*1000,b.after,"\(b.phase)",b.at-began,a.wide ? 1 : 0,b.wide ? 1 : 0,c.wide ? 1 : 0)
        let flash = max(min(one.all,two.all)-both.all,(min(one.worst,two.worst)-both.worst)*0.3)
        flashes.append((flash,there))
        // A step stands out from the change before and after it.
        // After a late picture things have moved on, and in a pause the camera may be on its way to the other view.
        let calm = b.phase != .climbing && shots.allSatisfy({$0.gap < 0.026}) && b.at-viewed > 1.2
        if calm {steps.append((one.all-max(0,two.all),there))}
        if !quiet && flash > limit && saved < 6 {
            saved += 1
            for (k,s) in shots.enumerated() {save(s,"flash-\(saved)-\(k)")}
        } else if !quiet && calm && one.all-two.all > 0.010 && saved < 10 {
            saved += 1
            for (k,s) in shots.enumerated() {save(s,"step-\(saved)-\(k)")}
        }
    }
    private let nowhere = [Bool](repeating:false,count:across*down)
    /// How much each place flashes by itself.
    private func watchMoves(_ a: Shot, _ b: Shot, _ c: Shot) {
        func far(_ a: SIMD4<Float16>, _ b: SIMD4<Float16>) -> Float {let d = abs(SIMD4<Float>(a)-SIMD4<Float>(b));return max(d.x,max(d.y,d.z))}
        for i in natural.indices {
            natural[i] = max(natural[i],min(far(a.small[i],b.small[i]),far(b.small[i],c.small[i]))-far(a.small[i],c.small[i]))
        }
    }
    private var saved = 0
    func save(_ s: Shot, _ name: String) {
        // The square root is near enough to what a screen is given.
        func byte(_ v: Float16) -> UInt8 {UInt8(max(0,min(255,Float(v)*255)))}
        let bytes: [UInt8] = s.small.flatMap {(p: SIMD4<Float16>) -> [UInt8] in [byte(p.z),byte(p.y),byte(p.x),255]}
        Self.write(bytes,Self.across,Self.down,output.appendingPathComponent(name+".png"))
    }
    /// What counts as a flash. In the climb a fifth more than without taps, for the greatest of many numbers is a matter of luck.
    private var limit: Float {mode == "climb" ? max(0.006,calmly.flash*1.2) : 0.006}
    func finish() -> Never {
        session.testTaken = nil
        print(mode,pictures,"pictures in",Int(CACurrentMediaTime()-began),"s")
        func list(_ name: String, _ all: [(Float,String)]) {
            print(name)
            for one in all.sorted(by:{$0.0 > $1.0}).prefix(6) {print(String(format:"   %.4f  ",one.0),one.1)}
        }
        list("Differ from both neighbours, more than those from each other",flashes)
        list("Steps in a calm picture",steps)
        print("Late pictures",gaps.count)
        for one in gaps.sorted(by:{$0.0 > $1.0}).prefix(6) {print(String(format:"   %.0f ms ",one.0*1000),one.1)}
        let late = Double(gaps.count)/(CACurrentMediaTime()-began), slow = (late-calmly.late)*60 > 4
        print(String(format:"Limit for a flash %.4f. Late pictures a minute: %.1f, without taps %.1f",limit,late*60,calmly.late*60))
        if slow {print("FAIL taps make pictures late")}
        let bad = slow || calmly.places > 0.4 || flashes.contains {$0.0 > limit} || (mode == "ready" && steps.contains {$0.0 > 0.010})
        print(bad ? "FAIL something twitches" : pictures < 200 ? "FAIL too few pictures to tell" : "Passed")
        exit(bad || pictures < 200 ? 1 : 0)
    }

    // MARK: What the system draws

    /// Nanoseconds of the graphics chip that the window server has used since it came up.
    nonisolated static func served() -> Double {
        let task = Process(), pipe = Pipe()
        (task.executableURL,task.arguments,task.standardOutput) = (URL(fileURLWithPath:"/usr/sbin/ioreg"),["-r","-c","AGXDeviceUserClient","-w0"],pipe)
        try? task.run()
        let text = String(decoding:pipe.fileHandleForReading.readDataToEndOfFile(),as:UTF8.self)
        var sum = 0.0, usage: Substring?
        for line in text.split(separator:"\n") {
            if line.contains("\"AppUsage\"") {usage = line}
            if line.contains("IOUserClientCreator") {
                if line.contains("WindowServer"), let usage {
                    for part in usage.components(separatedBy:"\"accumulatedGPUTime\"=").dropFirst() {sum += Double(part.prefix {$0.isNumber}) ?? 0}
                }
                usage = nil
            }
        }
        return sum
    }
    func weigh() async {
        while !(session.loaded && session.testPose != nil) {
            if session.failure != nil || CACurrentMediaTime()-began > 40 {fail("Not loaded")}
            try? await Task.sleep(for:.milliseconds(50))
        }
        session.highRate = false
        // The same picture runs under all of them. Only what lies over it changes.
        let hosting = panel.contentView!
        let glass = NSHostingView(rootView:GlassOnly())
        glass.frame = hosting.bounds
        let bare = ["bare","start","options","glass"]
        var spent = [String:[Double]]()
        for _ in 0..<4 {
            for name in bare {
                session.open(name == "options" ? .all : nil)
                session.testHidden = name == "bare" || name == "glass"
                if name == "glass" {hosting.addSubview(glass)} else {glass.removeFromSuperview()}
                try? await Task.sleep(for:.milliseconds(400))
                let from = await Task.detached {Self.served()}.value, start = CACurrentMediaTime()
                try? await Task.sleep(for:.milliseconds(2200))
                let to = await Task.detached {Self.served()}.value
                spent[name,default:[]].append((to-from)/1e6/(CACurrentMediaTime()-start)/60)
            }
        }
        for name in bare {
            let all = spent[name]!.sorted()
            print(String(format:"%@: the window server takes %.3f ms of the graphics chip for each sixtieth of a second (%.3f to %.3f)",name,(all[1]+all[2])/2,all[0],all[3]))
        }
        exit(0)
    }
    /// The two buttons of the start screen as they were, in glass.
    struct GlassOnly: View {
        var body: some View {
            VStack(spacing:20) {
                Spacer()
                if #available(macOS 26, *) {
                    Button {} label: {Text("Start climb").font(.title3.bold()).frame(maxWidth:280,minHeight:30)}.buttonStyle(.glassProminent).controlSize(.extraLarge).tint(.green)
                    Button("Options") {}.buttonStyle(.glass).controlSize(.large)
                }
            }.padding(.bottom,90).frame(maxWidth:.infinity,maxHeight:.infinity)
        }
    }
}
