import AppKit
import SwiftUI
import Combine
import MetalKit
import ImageIO
import UniformTypeIdentifiers

/// Drives the real SwiftUI controls with events confined to this test
/// application's own queue. There is no system input or screen capture.
/// Images redraw the live pose and overlay once on a separate target.
@main
@MainActor
final class PanelChecks: NSObject, NSApplicationDelegate {
    let session = Session()
    let output = URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
    let w = 480, h = 830
    var panel: NSPanel!
    var stage = 0, eventNumber = 0, turns = 0
    var started = CACurrentMediaTime(), changed = CACurrentMediaTime()
    var stoppedHeight: Float = 0
    var sensor: Timer?
    var neutral = 3.0, turnAngle = 0.0, lastSensor = 0.0
    var sending = false
    var savedSteady:Double?
    var stumbled = false
    var sessionChanges = 0, counterChanges = 0, measurements = 0
    var observers = Set<AnyCancellable>()
    let inputs: [(Float,CGFloat)] = [(0.75,-56),(1.81,0),(4.11,56),(6.09,0),(12.37,-56),(14.34,0)]

    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        precondition(Bundle.main.bundleIdentifier == "dev.nutty.panel-test")
        for key in ["bestMetres","highRate","telemetry","dragOnly","kind"] {UserDefaults.standard.removeObject(forKey:key)}
        let runner = PanelChecks()
        app.delegate = runner
        withExtendedLifetime(runner) {app.run()}
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard let bounds = (NSScreen.builtIn ?? .main)?.visibleFrame else {fail("No Mac display")}
        let rect = NSRect(x:bounds.minX+20,y:bounds.minY+14,width:CGFloat(w),height:CGFloat(h))
        panel = NSPanel(contentRect:rect,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        session.kind = .practice
        session.objectWillChange.sink { [weak self] in self?.sessionChanges += 1 }.store(in:&observers)
        session.counter.objectWillChange.sink { [weak self] in self?.counterChanges += 1 }.store(in:&observers)
        panel.contentView = NSHostingView(rootView:ForestView(session:session,capturedSurface:nil))
        panel.orderFrontRegardless()
        check()
    }

    func fail(_ reason:String) -> Never {
        print("FAIL",stage,reason,session.phase,session.metres,session.warning ?? "")
        fflush(stdout)
        exit(1)
    }
    func mouse(_ type:NSEvent.EventType,_ x:CGFloat,_ y:CGFloat) {
        eventNumber += 1
        guard let e = NSEvent.mouseEvent(with:type,location:NSPoint(x:x,y:y),modifierFlags:[],
              timestamp:ProcessInfo.processInfo.systemUptime,windowNumber:panel.windowNumber,context:nil,
              eventNumber:eventNumber,clickCount:1,pressure:type == .leftMouseUp ? 0 : 1) else {fail("event")}
        NSApp.postEvent(e,atStart:false)
    }
    func press(_ x:CGFloat=240,_ y:CGFloat=101) {
        mouse(.leftMouseDown,x,y)
        mouse(.leftMouseUp,x,y)
    }
    func turn(_ distance:CGFloat) {
        if distance != 0 {
            mouse(.leftMouseDown,240,390)
            mouse(.leftMouseDragged,240+distance,390)
        } else {
            mouse(.leftMouseUp,240+inputs[turns-1].1,390)
        }
        print("Drag",distance,"at",session.metres)
        turns += 1
    }
    func advance() {
        print("Stage",stage,session.phase,"at",session.metres)
        fflush(stdout)
        stage += 1
        changed = CACurrentMediaTime()
    }
    // Test the real callback boundary on the main queue. Simulate the
    // sample, never the input consumed by the 120 Hz movement loop.
    func startMotion() {
        session.enableTestGravity()
        let timer = Timer(timeInterval:0.010,repeats:true) { [weak self] _ in
            MainActor.assumeIsolated {self?.sample()}
        }
        RunLoop.main.add(timer,forMode:.common)
        sensor = timer
    }
    func sample() {
        let now = CACurrentMediaTime()
        let dt = min(0.03,max(0,now-lastSensor))
        lastSensor = now
        guard sending else {return}
        var target = 0.0
        if session.phase == .climbing {
            for (height,distance) in inputs where session.metres >= height {
                target = distance == 0 ? 0 : (distance < 0 ? -11.75 : 11.75)
            }
        }
        turnAngle += min(145*dt,max(-145*dt,target-turnAngle))
        let tremor = 0.2*sin(34*now)
        session.testGravity((neutral+turnAngle+tremor)*Double.pi/180,at:now-0.004)
    }
    func check() {
        let error = abs(Float(session.counter.tenths)/10 - session.metres)
        guard error<=0.05001 else {fail("Height display fell behind the climb")}
        measurements += 1
        let now = CACurrentMediaTime(), dt = now-changed
        if now-started > 72 {fail("Panel check timed out")}
        if let problem = session.failure {fail(problem)}
        if stage != 0 && stage != 5 && stage != 8 && stage != 15 && dt>4 {fail("Control did not respond")}
        switch stage {
        case 0:
            if session.loaded && session.testPose != nil && dt>1.4 {
                snapshot("Ready")
                // The menu that holds these would track the mouse and stop the check.
                session.telemetry = true
                session.highRate = session.fastDisplay
                advance()
            }
        case 1:
            press()
            advance()
        case 2:
            if session.phase == .climbing && session.metres>0.15 {
                if session.requestedRate != (session.fastDisplay ? 120 : 60) {fail("Wrong rate")}
                press(443,805)
                advance()
            }
        case 3:
            if session.phase == .paused {
                if session.requestedRate != 30 {fail("Menu speed")}
                stoppedHeight=session.metres
                snapshot("Paused")
                advance()
            }
        case 4:
            guard session.phase == .paused && session.metres == stoppedHeight else {fail("Pause leaked movement")}
            if dt>0.36 {press();advance()}
        case 5:
            if session.phase == .climbing && session.metres>2.4 {
                // A hosted Mac has no real screen and never says when a picture was shown.
                if session.fps == 0 && ProcessInfo.processInfo.environment["PANEL_RATE"] != "skip" {fail("No live presentation rate")}
                snapshot("Climbing")
                advance()
            }
        case 6:
            if session.phase == .impact {
                guard abs(session.metres-3.355287)<0.001 else {fail("Wrong impact height")}
                advance()
            }
        case 7:
            if dt>0.82 {
                snapshot("Impact")
                press()
                advance()
            }
        case 8:
            if session.phase == .climbing {
                if turns < inputs.count && session.metres >= inputs[turns].0 {turn(inputs[turns].1)}
            } else if session.phase == .summit {
                guard turns==inputs.count, session.metres==18 else {fail("Incomplete climb")}
                advance()
            } else if dt>1 {fail("Retry failed")}
        case 9:
            if dt>0.89 {
                snapshot("Crown")
                startMotion()
                // From the start screen, so that the readings also outlast the way into the climb.
                session.toStart()
                guard session.phase == .ready else {fail("No way back to the start screen")}
                session.action()
                advance()
            }
        case 10:
            // The sensor is still asleep at the tap, and its first word is an error. Neither holds up a start.
            if session.phase != .climbing {fail("The start waited for the sensor")}
            if dt>0.15 && !stumbled {
                stumbled = true
                session.testGravity(.nan,at:now)
            }
            if dt>0.3 {
                sending = true
                advance()
            }
        case 11:
            advance()
        case 12:
            if session.phase == .climbing && session.metres>0.08 {
                if session.acceptsDrag {fail("Drag overrode tilt")}
                session.dragInput(1)
                sending = false
                advance()
            }
        case 13:
            // A gap in the readings, as when the phone is busy, must not stop the climb.
            if session.phase != .climbing || session.warning != nil {fail("A gap in the readings paused the climb")}
            if dt>0.3 {
                session.pause()
                stoppedHeight = session.metres
                neutral = -6.2
                sending = true
                advance()
            }
        case 14:
            guard session.phase == .paused && session.metres == stoppedHeight else {fail("Moved while paused")}
            if session.warning != nil {fail("A notice about tilt")}
            if dt>0.65 {
                if let savedSteady {
                    if now-savedSteady>1.05 {
                        press()
                        advance()
                    }
                } else {
                    // Synchronous image encoding can interrupt callbacks.
                    // Give the new grip a second of rest after writing the proof.
                    snapshot("Steady")
                    savedSteady = CACurrentMediaTime()
                    print("Steady panel export ms",(savedSteady!-now)*1000)
                }
            }
        case 15:
            if session.phase == .summit {
                sending = false
                sensor?.invalidate()
                advance()
            } else if dt>0.5 && session.phase != .climbing {fail("Tilt route failed")}
        case 16:
            if dt>0.8 {
                verify()
                panel.orderOut(nil)
                NSApp.terminate(nil)
                return
            }
        default:fail("Unknown stage")
        }
        DispatchQueue.main.asyncAfter(deadline:.now()+0.011) {self.check()}
    }

    func verify() {
        do {
            let files = try FileManager.default.contentsOfDirectory(at:output,includingPropertiesForKeys:nil)
            let csv = files.filter{$0.pathExtension=="csv"}
            guard csv.count == 3 else {fail("Expected three recordings")}
            var outcomes = Set<String>()
            for f in csv {
                let s = try String(contentsOf:f,encoding:.utf8)
                let path = try RunRecord.replay(s)
                let paused = s.split(separator:"\n").last?.split(separator:",")[1] == "2"
                let tilt = s.contains(",tilt,")
                let outcome = s.hasSuffix(",impact\n") ? "impact" : (tilt ? "tilt" : "drag")
                if outcome == "impact" {
                    guard paused, path.allSatisfy({$0==0}) else {fail("Bad pause or neutral path")}
                } else if tilt {
                    let rows = s.split(separator:"\n").dropFirst()
                    // A hosted Mac stands still for half a second now and then. The game goes straight on
                    // without a reading then, so a few steps may lack one there.
                    let other = rows.count {!$0.contains(",tilt,")}
                    let hosted = ProcessInfo.processInfo.environment["PANEL_RATE"] == "skip"
                    let early = path.firstIndex {$0 != 0} ?? path.count
                    guard paused, path.count == 1500, path.min()! < -0.7, path.max()! > 0.7, early >= 85,
                          other <= (hosted ? rows.count/10 : 0), !s.contains("scrape") else {
                        fail("Bad calibration or tilt delivery: paused \(paused), \(path.count) steps from \(path.min()!) to \(path.max()!), first turn at step \(early), \(other) of \(rows.count) rows without tilt, scrape \(s.contains("scrape"))")
                    }
                } else {
                    guard !paused, s.contains(",drag,"),path.min()! < -0.7, path.max()! > 0.7 else {fail("Missing drags")}
                }
                outcomes.insert(outcome)
                print("Verified",outcome,path.count,"steps",f.lastPathComponent)
            }
            guard outcomes.count==3 else {fail("Missing outcome")}
            print("Counter checks",measurements,"changes",counterChanges,"session publications",sessionChanges)
            guard (360...405).contains(counterChanges), sessionChanges<100 else {
                fail("Height changes leaked into the whole scene or skipped the readout")
            }
            print("Passed SwiftUI buttons, counter, pause, retry, drag, a gap in the tilt, recalibration and three replays")
            fflush(stdout)
        } catch {fail(String(describing:error))}
    }

    func snapshot(_ name:String) {
        do {
            guard let gpu = session.testRenderer, let pose = session.testPose else {fail("Missing surface")}
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:Renderer.colourFormat,
                                                            width:w*2,height:h*2,mipmapped:false)
            d.storageMode = .shared
            d.usage = .renderTarget
            let pass = MTLRenderPassDescriptor()
            guard let image = gpu.device.makeTexture(descriptor:d) else {fail("Missing texture")}
            pass.colorAttachments[0].texture = image
            pass.colorAttachments[0].loadAction = .clear
            pass.colorAttachments[0].storeAction = .store
            d.pixelFormat = .depth32Float
            d.storageMode = .private
            pass.depthAttachment.texture = gpu.device.makeTexture(descriptor:d)
            pass.depthAttachment.loadAction = .clear
            pass.depthAttachment.storeAction = .dontCare
            let cmd = try gpu.encode(pose,into:pass,aspect:Float(w)/Float(h))
            cmd.commit()
            cmd.waitUntilCompleted()
            if let error=cmd.error {throw error}
            var data=Data(count:w*h*16)
            data.withUnsafeMutableBytes { p in
                image.getBytes(p.baseAddress!,bytesPerRow:w*8,from:MTLRegionMake2D(0,0,w*2,h*2),mipmapLevel:0)
            }
            let info = CGBitmapInfo.byteOrder32Little.union(CGBitmapInfo(rawValue:CGImageAlphaInfo.noneSkipFirst.rawValue))
            let scene = CGImage(width:w*2,height:h*2,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:w*8,
                        space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:info,
                        provider:CGDataProvider(data:data as CFData)!,decode:nil,shouldInterpolate:false,intent:.defaultIntent)!
            let view = ForestView(session:session,capturedSurface:scene)
                .frame(width:CGFloat(w),height:CGFloat(h))
                .environment(\.colorScheme,.dark)
            let screen = ImageRenderer(content:view)
            screen.scale = 2
            let url = output.appendingPathComponent(name+".png")
            guard let snap = screen.cgImage, snap.width == w*2, snap.height == h*2,
                  let dst = CGImageDestinationCreateWithURL(url as CFURL,UTType.png.identifier as CFString,1,nil)
            else {fail("Frame export")}
            CGImageDestinationAddImage(dst,snap,nil)
            guard CGImageDestinationFinalize(dst) else {fail("PNG write")}
        } catch {fail(String(describing:error))}
    }
}
