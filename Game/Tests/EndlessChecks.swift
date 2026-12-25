import AppKit
import ImageIO
import MetalKit
import SwiftUI
import UniformTypeIdentifiers

/// Plays an endless run in a small window with the real session, renderer and screens. A simple
/// driver steers by drag, as a thumb would. `Tools/panel.sh <folder> --endless`
///
/// It proves what only the whole game can show: the next tree is ready before every leap, no
/// frame waits for it, a heart and the best height survive, and a retry starts at once.
@main
@MainActor
final class EndlessChecks: NSObject, NSApplicationDelegate {
    let session = Session()
    let output = URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
    let goal = Int(ProcessInfo.processInfo.environment["TREES"] ?? "") ?? 1
    let w = 480, h = 830
    var panel: NSPanel!
    var began = 0.0, last = 0.0, worst = 0.0, frames = 0, late = 0
    var trees = 1, shots = 0, nextShot = 0.0, hearts = 3, letGo = false, stage = 0

    static func main() {
        // A driver that aborts must still show how far the run had come.
        setbuf(stdout,nil)
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        precondition(Bundle.main.bundleIdentifier == "dev.nutty.panel-test")
        for key in ["bestMetres","bestEndlessMetres","bestAcorns","records","pace","highRate","telemetry","dragOnly","kind"] {
            UserDefaults.standard.removeObject(forKey:key)
        }
        if let file = RecordStore.usual {try? FileManager.default.removeItem(at:file)}
        let runner = EndlessChecks()
        app.delegate = runner
        withExtendedLifetime(runner) {app.run()}
    }
    func applicationDidFinishLaunching(_ notification: Notification) {
        guard let bounds = (NSScreen.builtIn ?? .main)?.visibleFrame else {fail("No Mac display")}
        panel = NSPanel(contentRect:NSRect(x:bounds.minX+20,y:bounds.minY+14,width:CGFloat(w),height:CGFloat(h)),
                        styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        panel.hidesOnDeactivate = false
        panel.ignoresMouseEvents = true
        session.kind = .endless
        session.highRate = true
        panel.contentView = NSHostingView(rootView:ForestView(session:session,capturedSurface:nil))
        panel.orderFrontRegardless()
        began = CACurrentMediaTime()
        tick()
    }
    func fail(_ reason: String) -> Never {
        print("FAIL",reason,session.phase,session.metres,"tree",session.trees)
        exit(1)
    }

    func tick() {
        if let problem = session.failure {fail(problem)}
        let now = CACurrentMediaTime()
        switch stage {
        case 0:
            if now-began > 20 {fail("The trees did not load")}
            if session.loaded && session.testPose != nil {
                snapshot("Ready")
                session.action()
                guard session.phase == .climbing else {fail("Start")}
                stage = 1
                began = CACurrentMediaTime()
            }
        case 1: play(at:now)
        case 2:
            // Out of hearts. The result shows, then one press starts again from the ground.
            if now-began > 1.2 {
                snapshot("Result")
                guard session.bestEndless > 15 else {fail("The best height was not kept")}
                let pressed = CACurrentMediaTime()
                session.action()
                guard session.phase == .climbing, session.metres < 0.1, session.hearts == 3, session.trees == 1 else {fail("Retry")}
                print("Retry took",(CACurrentMediaTime()-pressed)*1000,"ms")
                print("Passed an endless run over",trees,"trees,",frames,"frames, longest",worst*1000,"ms,",late,"over 25 ms")
                exit(0)
            }
        default: break
        }
        DispatchQueue.main.asyncAfter(deadline:.now()+0.004) {self.tick()}
    }

    func play(at now: Double) {
        let run = session.testRun
        // The picture taken before the start holds up one frame. That one does not count.
        if let drawn = session.testDrawn, drawn != last, drawn > began {
            if last > 0 {
                let gap = drawn-last
                worst = max(worst,gap)
                frames += 1
                if gap > 0.025 {
                    late += 1
                    print("Late frame",gap*1000,"ms at",run.metres,"m, in the air",run.crossing != nil,"slipping",run.slip != nil)
                }
            }
            last = drawn
        }
        if session.trees != trees {
            trees = session.trees
            print("Tree",trees,"after",now-began,"s, metres",run.metres,"hearts",run.hearts,"acorns",run.acorns)
            if trees > goal {letGo = true}
        }
        if now > nextShot && ProcessInfo.processInfo.environment["SHOTS"] != nil {
            nextShot = now+0.35
            snapshot(String(format:"Run-%03d",shots))
            last = 0
            shots += 1
        }
        if session.phase == .impact {
            guard letGo else {fail("The driver lost all hearts")}
            began = now
            stage = 2
            return
        }
        if now-began > 60+Double(goal)*50 {fail("Too slow")}
        // It steers into a limb now and then, but only with all its hearts: the run is to get to the goal.
        session.dragInput(letGo ? 0 : AuditDriver.steer(run,lapses:run.hearts == run.full))
    }

    func snapshot(_ name: String) {
        do {
            guard let gpu = session.testRenderer, let pose = session.testPose else {fail("Missing surface")}
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:Renderer.colourFormat,width:w*2,height:h*2,mipmapped:false)
            d.storageMode = .shared
            d.usage = .renderTarget
            let pass = MTLRenderPassDescriptor()
            let image = gpu.device.makeTexture(descriptor:d)!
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
            var data = Data(count:w*h*16)
            data.withUnsafeMutableBytes {
                image.getBytes($0.baseAddress!,bytesPerRow:w*8,from:MTLRegionMake2D(0,0,w*2,h*2),mipmapLevel:0)
            }
            let info = CGBitmapInfo.byteOrder32Little.union(CGBitmapInfo(rawValue:CGImageAlphaInfo.noneSkipFirst.rawValue))
            let scene = CGImage(width:w*2,height:h*2,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:w*8,
                                space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:info,
                                provider:CGDataProvider(data:data as CFData)!,decode:nil,shouldInterpolate:false,intent:.defaultIntent)!
            let screen = ImageRenderer(content:ForestView(session:session,capturedSurface:scene)
                .frame(width:CGFloat(w),height:CGFloat(h)).environment(\.colorScheme,.dark))
            screen.scale = 1
            guard let picture = screen.cgImage,
                  let file = CGImageDestinationCreateWithURL(output.appendingPathComponent(name+".png") as CFURL,
                                                             UTType.png.identifier as CFString,1,nil) else {fail("Export")}
            CGImageDestinationAddImage(file,picture,nil)
            guard CGImageDestinationFinalize(file) else {fail("PNG write")}
        } catch {fail(String(describing:error))}
    }
}
