import SwiftUI
import MetalKit

#if os(macOS)
/// One window is the whole game, so closing it quits. A frame audit stays until
/// it has written its reason for stopping.
final class Lifetime: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        ProcessInfo.processInfo.environment["AUDIT_SECONDS"] == nil
    }
}
#endif

#if !PANEL_CHECK
@main
struct Nutty: App {
    #if os(macOS)
    @NSApplicationDelegateAdaptor private var lifetime: Lifetime
    #endif
    var body: some Scene {
        WindowGroup {
            #if os(macOS)
            if ProcessInfo.processInfo.environment["AUDIT_SECONDS"] != nil &&
                ProcessInfo.processInfo.environment["AUDIT_PIXELS"] == "1206x2622" {
                ForestView()
                    .aspectRatio(1206.0 / 2622.0, contentMode:.fit)
                    .frame(minWidth:400,maxWidth:.infinity,minHeight:600,maxHeight:.infinity)
                    .background(.black)
            } else {
                ForestView().frame(minWidth:400,minHeight:600)
            }
            #else
            ForestView()
            #endif
        }
        #if os(macOS)
        .defaultSize(width: 480, height: 830)
        .windowResizability(.contentMinSize)
        .commands { CommandGroup(replacing:.newItem) {} }
        #endif
    }
}

#endif

#if os(macOS)
struct Surface: NSViewRepresentable {
    let session: Session
    func makeNSView(context: Context) -> MTKView {
        let v = MTKView(frame:.zero,device:MTLCreateSystemDefaultDevice())
        DispatchQueue.main.async { session.attach(v) }
        return v
    }
    func updateNSView(_ nsView: MTKView, context: Context) {}
}
#else
struct Surface: UIViewRepresentable {
    let session: Session
    func makeUIView(context: Context) -> MTKView {
        let v = MTKView(frame:.zero,device:MTLCreateSystemDefaultDevice())
        DispatchQueue.main.async { session.attach(v) }
        return v
    }
    func updateUIView(_ uiView: MTKView, context: Context) {}
}
#endif

private extension View {
    @ViewBuilder func climbOverlay(visible: Bool) -> some View {
        #if os(iOS)
        // On iOS a transparent stack can still expose its buttons to UI
        // automation. Only the active controls belong in the view hierarchy.
        if visible { self }
        #else
        // Keep both layouts mounted across retries on Mac and TV.
        let layout = self.opacity(visible ? 1 : 0).allowsHitTesting(visible).accessibilityHidden(!visible)
        #if os(macOS)
        // Tab must not stop at a button that cannot be seen.
        layout.disabled(!visible)
        #else
        layout
        #endif
        #endif
    }
}

/// Apple TV lays out in 1,920 x 1,080 points and is read from across the room.
/// Apple's smallest size there is 23 points, which is where this puts 13.
/// `scale` follows the player's own text size, and is 1 at the usual setting.
/// Beyond half as large again the panel would cover the tree it starts from.
private func size(_ points: CGFloat, _ scale: CGFloat) -> CGFloat {
    #if os(tvOS)
    return points*1.8
    #else
    return points*min(scale,1.5)
    #endif
}

#if !os(tvOS)
/// Sideways drags on the bark. SwiftUI does not call `onEnded` for a touch the
/// system takes away, but always resets the gesture state, so that is what
/// releases the turn.
private struct DragSurface: View {
    let steer: (Float?) -> Void
    @GestureState private var touching = false

    var body: some View {
        Color.clear.contentShape(Rectangle()).ignoresSafeArea()
            .gesture(DragGesture(minimumDistance:4)
                .updating($touching) { _, state, _ in state = true }
                .onChanged { event in steer(Float(event.translation.width)/75) }
                .onEnded { _ in steer(nil) })
            .onChange(of: touching) { _, held in if !held {steer(nil)} }
    }
}
#endif

private struct HeightLabel: View {
    @ObservedObject var counter: HeightCounter
    @ScaledMetric private var textScale: CGFloat = 1
    private func readable(_ points: CGFloat) -> CGFloat {size(points,textScale)}

    var body: some View {
        let metres = Float(counter.tenths)/10
        Text("\(metres, specifier:"%.1f") m")
            .font(.system(size:readable(19),weight:.bold,design:.rounded)).monospacedDigit()
            .padding(.horizontal,readable(16)).frame(height:readable(42))
            .background(.black.opacity(0.57),in: Capsule())
            .accessibilityLabel("Height \(metres, specifier:"%.1f") metres")
    }
}

struct ForestView: View {
    #if PANEL_CHECK
    @ObservedObject var session: Session
    var capturedSurface: CGImage?
    #else
    @StateObject private var session = Session()
    #endif
    @Environment(\.scenePhase) private var scene
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    // Only use the last visible cover state while hidden, so the distance
    // changing at speed cannot relayout the result panel behind the scene.
    @State private var lastCover = RunPhase.ready
    @State private var lastHeight: Float = 0
    @ScaledMetric private var textScale: CGFloat = 1
    private func readable(_ points: CGFloat) -> CGFloat {size(points,textScale)}
    #if os(macOS)
    private enum Control {case rate, gauge, start}
    @FocusState private var focus: Control?
    #endif
    private var playing: Bool { session.phase == .climbing }
    private var inRun: Bool { session.failure == nil && (playing || session.phase == .paused) }
    private var cover: RunPhase { playing ? lastCover : session.phase }
    private var coverHeight: Float { playing ? lastHeight : session.metres }
    private let ivory = Color(red:1,green:0.98,blue:0.89)
    private let accent = Color(red:0.84,green:0.97,blue:0.52)
    private let pine = Color(red:0.055,green:0.12,blue:0.074)
    private var title: String {
        switch cover {
        case .ready: return "Nutty"
        case .paused: return "Paused"
        case .impact: return "Lost grip"
        case .summit: return "Crown reached"
        case .climbing: return ""
        }
    }
    private var heading: String {
        if cover == .ready {return "THE OLD OAK     18 M"}
        let height = String(format:"%.1f M",coverHeight)
        return session.best < 0.05 ? height : height+String(format:"     BEST %.1f M",session.best)
    }
    private var actionName: String {
        switch cover {
        case .paused: return "Resume"
        case .ready: return "Start climb"
        default: return "Climb again"
        }
    }
    private var instruction: String {
        if session.controllerReady {return "Use the left stick or D-pad to steer"}
        #if os(iOS) || PANEL_CHECK
        if session.tiltAvailable && !session.dragOnly {return session.tiltGuide.instruction}
        #endif
        #if os(macOS)
        return "Use ← and → to dodge branches"
        #elseif os(tvOS)
        return "Steer with the remote or left stick"
        #else
        return "Drag left or right to steer"
        #endif
    }
    var body: some View {
        ZStack {
            pine.ignoresSafeArea()
            #if PANEL_CHECK
            if let capturedSurface {
                Image(decorative:capturedSurface,scale:2).resizable()
            } else {
                Surface(session:session).ignoresSafeArea()
            }
            #else
            Surface(session:session).ignoresSafeArea()
            #endif
            ZStack {
                #if !os(tvOS)
                if session.acceptsDrag {
                    DragSurface { session.dragInput($0) }
                }
                #endif
                VStack {
                    HStack(spacing:14) {
                        HeightLabel(counter:session.counter)
                        if session.telemetry && session.fps > 0 {
                            Text("\(session.fps) fps")
                                .font(.footnote.bold().monospacedDigit())
                                .padding(.horizontal,12).frame(height:34)
                                .background(.black.opacity(0.61),in:Capsule())
                                .accessibilityLabel("\(session.fps) frames per second")
                        }
                        Spacer()
                        Button { session.pause() } label: {
                            Image(systemName:"pause.fill").frame(width:44,height:44)
                                .background(.black.opacity(0.57),in:Circle())
                                .contentShape(Rectangle())
                        }.accessibilityLabel("Pause")
                        .buttonStyle(.plain)
                    }
                    Spacer()
                }.padding(.horizontal,20).padding(.top,8)
            }
            .climbOverlay(visible: playing)
            ZStack {
                LinearGradient(colors:[.clear,.black.opacity(0.05),pine.opacity(0.84),pine.opacity(0.98)],
                               startPoint:.top,endPoint:.bottom).ignoresSafeArea().allowsHitTesting(false)
                VStack(spacing:12) {
                    HStack(spacing:12) {
                        if session.fastDisplay {
                            Button {session.highRate.toggle()} label: {
                                Text(session.highRate ? "120 Hz" : "60 Hz")
                                    .font(.subheadline.bold().monospacedDigit())
                                    .padding(.horizontal,14).frame(minWidth:76,minHeight:44)
                                    .background(.black.opacity(0.61),in:Capsule())
                            }
                            #if os(macOS)
                            .focused($focus,equals:.rate)
                            #endif
                            .accessibilityLabel("Change requested refresh rate")
                            .accessibilityValue(session.highRate ? "120 hertz" : "60 hertz")
                        }
                        #if os(iOS) || PANEL_CHECK
                        if session.tiltAvailable && !session.controllerReady {
                            Button { session.dragOnly.toggle() } label: {
                                let ready = !session.dragOnly && session.tiltGuide == .ready
                                Label(session.dragOnly ? "Drag" : "Tilt",
                                      systemImage:session.dragOnly ? "hand.draw" : (ready ? "checkmark" : "gyroscope"))
                                    .foregroundStyle(ready ? accent : ivory)
                                    .font(.subheadline.bold()).padding(.horizontal,14).frame(minWidth:94,minHeight:44)
                                    .background(.black.opacity(0.58),in:Capsule())
                            }
                            .accessibilityValue(session.dragOnly ? "Drag" : (session.tiltGuide == .ready ? "Ready" : session.tiltGuide.instruction))
                            .accessibilityHint(session.dragOnly ? "Switch to tilt steering" : "Switch to drag steering")
                        }
                        #endif
                        Spacer()
                        #if !targetEnvironment(simulator)
                        Button {session.telemetry.toggle()} label: {
                            Image(systemName:"gauge.with.needle").symbolVariant(session.telemetry ? .fill : .none)
                                .foregroundStyle(session.telemetry ? accent : ivory).frame(width:44,height:44)
                                .background(.black.opacity(0.58),in:Circle())
                        }
                        #if os(macOS)
                        .focused($focus,equals:.gauge)
                        #endif
                        .accessibilityLabel("Toggle frame counter")
                        .accessibilityValue(session.telemetry ? "On" : "Off")
                        #endif
                    }.buttonStyle(.plain).font(.headline).shadow(color:.black,radius:5)
                    Spacer()
                    VStack(spacing:readable(10)) {
                        HStack(spacing:readable(7)) {
                            Image(systemName:"leaf.fill")
                            Text(heading)
                                .font(.system(size:readable(13),weight:.bold,design:.rounded)).tracking(readable(1.9))
                                .lineLimit(1).minimumScaleFactor(0.6)
                        }.foregroundStyle(accent)
                        Text(title).font(.system(size:readable(cover == .ready ? 84 : 52),weight:.black,design:.serif))
                            .italic().tracking(-2.5).lineLimit(1).minimumScaleFactor(0.52)
                        if cover == .ready && session.best>0 {
                            Text("Best climb  \(session.best, specifier:"%.1f") m").font(.headline)
                        }
                        if let issue = session.failure {
                            Text(issue).font(.body).multilineTextAlignment(.center)
                        } else if session.loaded {
                            Text(session.warning ?? instruction)
                                .font(.system(size:readable(16),weight:.medium,design:.rounded))
                                .multilineTextAlignment(.center)
                            Button {session.action()} label:{
                                HStack(spacing:10) {
                                    Text(actionName)
                                    Image(systemName:cover == .impact ? "arrow.clockwise" : "arrow.up")
                                }.font(.system(size:readable(19),weight:.bold,design:.rounded))
                                    .foregroundStyle(pine).frame(maxWidth:readable(320),minHeight:readable(58))
                                    .background(accent,in:Capsule())
                            }.buttonStyle(.plain).padding(.top,readable(13))
                            #if os(macOS)
                            .focused($focus,equals:.start)
                            #endif
                        } else {
                            ProgressView().tint(ivory).padding().accessibilityLabel("Preparing oak")
                        }
                    }
                    .frame(maxWidth:readable(470))
                }.padding(.horizontal,24).padding(.bottom,35).padding(.top,10)
            }
            .climbOverlay(visible: !playing)
        }
        .onChange(of: session.phase) { _, value in
            guard value != .climbing else {return}
            lastCover = value
            lastHeight = session.metres
        }
        .foregroundStyle(ivory).preferredColorScheme(.dark)
        .onChange(of: scene) { _, value in session.setActive(value == .active) }
        .onChange(of: reduceMotion, initial:true) { _, value in session.reduceMotion = value }
        #if os(macOS)
        .defaultFocus($focus,.start)
        .onChange(of: focus) { _, value in session.buttonFocused = value == .rate || value == .gauge }
        #endif
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        #if os(iOS)
        .statusBarHidden().persistentSystemOverlays(.hidden)
        #elseif os(tvOS)
        .onPlayPauseCommand {session.action()}
        // Back pauses and resumes a run. The start and result screens are the
        // top level, so there the system takes the press and leaves the app.
        .onExitCommand(perform:inRun ? {session.action()} : nil)
        .onMoveCommand { d in
            if d == .left {session.pulse(-1)}
            if d == .right {session.pulse(1)}
        }
        #endif
    }
}
