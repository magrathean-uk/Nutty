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
        // Keep both layouts mounted across retries on Mac and TV. Glass can shine through at
        // zero opacity, so the hidden one also moves out of the window.
        let layout = self.opacity(visible ? 1 : 0).offset(y:visible ? 0 : 4000)
            .allowsHitTesting(visible).accessibilityHidden(!visible)
        #if os(macOS)
        // Tab must not stop at a button that cannot be seen.
        layout.disabled(!visible)
        #else
        layout
        #endif
        #endif
    }
    /// The system's own prominent button, in glass where the system has it.
    @ViewBuilder func mainStyle() -> some View {
        if #available(iOS 26, macOS 26, tvOS 26, *) {
            buttonStyle(.glassProminent)
        } else {
            buttonStyle(.borderedProminent)
        }
    }

    /// The plainer one, for everything else. Before glass it would be blue, so there it takes `tint`.
    @ViewBuilder func quietStyle(tint: Color) -> some View {
        if #available(iOS 26, macOS 26, tvOS 26, *) {
            buttonStyle(.glass)
        } else {
            #if os(tvOS)
            buttonStyle(.bordered)
            #else
            buttonStyle(.bordered).tint(tint)
            #endif
        }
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
    /// The height to beat, or 0 where no tick is wanted.
    let best: Float
    @ScaledMetric private var textScale: CGFloat = 1
    private func readable(_ points: CGFloat) -> CGFloat {size(points,textScale)}

    var body: some View {
        let metres = Float(counter.tenths)/10
        HStack(spacing:readable(7)) {
            Text("\(metres, specifier:"%.1f") m")
                .font(.system(size:readable(19),weight:.bold,design:.rounded)).monospacedDigit()
                .padding(.horizontal,readable(16)).frame(height:readable(42))
                .background(.black.opacity(0.57),in: Capsule())
                .accessibilityLabel("Height \(metres, specifier:"%.1f") metres")
            // It is worked out here so that only this label follows the counter.
            if best > 0 && metres < best && best-metres <= 5 {
                HStack(spacing:readable(5)) {
                    Rectangle().frame(width:readable(2),height:readable(16))
                    Text("\(best, specifier:"%.1f")")
                        .font(.system(size:readable(14),weight:.semibold,design:.rounded)).monospacedDigit()
                }
                .shadow(color:.black,radius:3)
                .accessibilityElement(children:.ignore)
                .accessibilityLabel("Best \(best, specifier:"%.1f") metres")
            }
        }
        // Beside the frame counter and Pause the figures must not be cut to dots.
        .fixedSize()
    }
}

/// The hearts left, and a mark for a held fireball and for the boost.
private struct RunMarks: View {
    let hearts: Int
    let charged, boosting: Bool
    @ScaledMetric private var textScale: CGFloat = 1
    private func readable(_ points: CGFloat) -> CGFloat {size(points,textScale)}

    var body: some View {
        HStack(spacing:readable(5)) {
            HStack(spacing:readable(3)) {
                ForEach(0..<Ascent.fullHearts,id:\.self) { index in
                    Image(systemName:index < hearts ? "heart.fill" : "heart")
                        .foregroundStyle(index < hearts ? Color(red:1,green:0.42,blue:0.36) : .white.opacity(0.55))
                }
            }
            .accessibilityElement(children:.ignore)
            .accessibilityLabel("Hearts")
            .accessibilityValue("\(hearts) of \(Ascent.fullHearts)")
            if charged {
                Image(systemName:"flame.fill").foregroundStyle(.orange).padding(.leading,readable(5))
                    .accessibilityLabel("Fireball held")
            }
            if boosting {
                Image(systemName:"wind").padding(.leading,readable(5))
                    .accessibilityLabel("Speed boost")
            }
        }
        .font(.system(size:readable(15),weight:.bold))
        .padding(.horizontal,readable(12)).frame(height:readable(30))
        .background(.black.opacity(0.57),in:Capsule())
    }
}

/// The acorn tally comes up when it changes and fades two seconds later, to keep the view open.
private struct AcornTally: View {
    let count: Int
    @State private var shown = false
    @State private var seen = 0
    @ScaledMetric private var textScale: CGFloat = 1
    private func readable(_ points: CGFloat) -> CGFloat {size(points,textScale)}

    var body: some View {
        HStack(spacing:readable(6)) {
            AcornShape().frame(width:readable(12),height:readable(16))
            Text("\(count)")
                .font(.system(size:readable(16),weight:.bold,design:.rounded)).monospacedDigit()
        }
        .padding(.horizontal,readable(12)).frame(height:readable(30))
        .background(.black.opacity(0.57),in:Capsule())
        .opacity(shown ? 1 : 0)
        .animation(.easeOut(duration:0.35),value:shown)
        .accessibilityElement(children:.ignore)
        .accessibilityLabel("Acorns")
        .accessibilityValue("\(count)")
        .accessibilityHidden(!shown)
        .task(id:count) {
            if count != seen {
                shown = count > 0
                seen = count
            }
            guard shown, (try? await Task.sleep(for:.seconds(2))) != nil else {return}
            shown = false
        }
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
    /// Hides a cut of the picture for a moment: back to the start screen, or into the climb
    /// without the flight of the camera.
    @State private var veil = 0.0
    @ScaledMetric private var textScale: CGFloat = 1
    private func readable(_ points: CGFloat) -> CGFloat {size(points,textScale)}
    #if os(macOS) || os(tvOS)
    private enum Control {case menu, kind, back, start}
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
    private var endless: Bool { session.kind == .endless }
    private var endlessResult: Bool { endless && cover == .impact }
    private var heading: String {
        if cover == .ready || endlessResult {return endless ? "ONE OAK AFTER ANOTHER" : "THE OLD OAK     18 M"}
        let height = String(format:"%.1f M",coverHeight)
        return session.bestShown < 0.05 ? height : height+String(format:"     BEST %.1f M",session.bestShown)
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
    /// Tilt or drag is a choice only on a phone that can tilt and has no controller.
    private var steeringChoice: Bool {
        #if os(iOS) || PANEL_CHECK
        return session.tiltAvailable && !session.controllerReady
        #else
        return false
        #endif
    }
    #if !os(tvOS)
    /// The settings that are rarely changed, kept out of the way of the climb.
    private var options: some View {
        Menu {
            Picker("View",selection:$session.behind) {
                Label("Through its eyes",systemImage:"eye").tag(false)
                Label("From behind",systemImage:"pawprint").tag(true)
            }
            .pickerStyle(.inline)
            if session.fastDisplay {
                Toggle("120 Hz",isOn:$session.highRate)
            }
            #if os(iOS) || PANEL_CHECK
            if steeringChoice {
                Picker("Steering",selection:$session.dragOnly) {
                    Label("Tilt",systemImage:"gyroscope").tag(false)
                    Label("Drag",systemImage:"hand.draw").tag(true)
                }
                .pickerStyle(.inline)
            }
            #endif
            #if !targetEnvironment(simulator)
            Toggle("Frame counter",isOn:$session.telemetry)
            #endif
        } label: {
            Image(systemName:"ellipsis").font(.headline).frame(width:22,height:22)
        }
        .menuStyle(.button).menuIndicator(.hidden)
        .quietStyle(tint:ivory).buttonBorderShape(.circle).controlSize(.large)
        .fixedSize()
        #if os(macOS)
        .focused($focus,equals:.menu)
        #endif
        .accessibilityLabel("Options")
    }
    #endif
    private var kindChoice: some View {
        Picker("Climb",selection:$session.kind) {
            Text("Climb on").tag(Ascent.Kind.endless)
            Text("The old oak").tag(Ascent.Kind.practice)
        }
        .pickerStyle(.segmented).labelsHidden()
        .frame(maxWidth:readable(320))
        #if os(macOS) || os(tvOS)
        .focused($focus,equals:.kind)
        #endif
    }
    private var bestLine: String {
        let height = String(format:"Best climb  %.1f m",session.bestShown)
        guard endless && session.bestAcorns > 0 else {return height}
        return height+"  ·  \(session.bestAcorns) "+(session.bestAcorns == 1 ? "acorn" : "acorns")
    }
    @ViewBuilder private var counts: some View {
        Text("Trees reached  \(session.trees)")
        Text("Acorns  \(session.acorns)")
    }
    private var result: some View {
        VStack(spacing:readable(4)) {
            Text("\(coverHeight, specifier:"%.1f") m")
                .font(.system(size:readable(40),weight:.bold,design:.rounded)).monospacedDigit()
            Text(session.record ? "New best" : String(format:"Best  %.1f m",session.bestShown))
                .font(.system(size:readable(17),weight:.semibold,design:.rounded))
                .foregroundStyle(session.record ? accent : ivory)
            // Large text or a long run puts the two counts on their own lines.
            ViewThatFits(in:.horizontal) {
                HStack(spacing:readable(22)) {counts}
                VStack(spacing:readable(2)) {counts}
            }
            .font(.system(size:readable(16),weight:.medium,design:.rounded)).monospacedDigit()
            .lineLimit(1)
        }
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
            pine.opacity(veil).ignoresSafeArea().allowsHitTesting(false)
            ZStack {
                #if !os(tvOS)
                if session.acceptsDrag {
                    DragSurface { session.dragInput($0) }
                }
                #endif
                VStack {
                    HStack(alignment:.top,spacing:14) {
                        VStack(alignment:.leading,spacing:readable(7)) {
                            HeightLabel(counter:session.counter,best:endless ? session.bestShown : 0)
                            if endless {
                                RunMarks(hearts:session.hearts,charged:session.charged,boosting:session.boosting)
                                AcornTally(count:session.acorns)
                            }
                        }.foregroundStyle(ivory)
                        if session.telemetry && session.fps > 0 {
                            Text("\(session.fps) fps")
                                .font(.footnote.bold().monospacedDigit())
                                .padding(.horizontal,12).frame(height:34)
                                .background(.black.opacity(0.61),in:Capsule())
                                .foregroundStyle(ivory).fixedSize()
                                .accessibilityLabel("\(session.fps) frames per second")
                        }
                        Spacer()
                        VStack(spacing:14) {
                            Button { session.pause() } label: {
                                Image(systemName:"pause.fill").font(.headline).frame(width:22,height:22)
                            }
                            .quietStyle(tint:ivory).buttonBorderShape(.circle).controlSize(.large)
                            .accessibilityLabel("Pause")
                            #if !os(tvOS)
                            Button { session.behind.toggle() } label: {
                                Image(systemName:session.behind ? "eye" : "pawprint.fill").font(.headline).frame(width:22,height:22)
                                    .symbolEffect(.pulse,isActive:session.viewWaits)
                            }
                            .quietStyle(tint:ivory).buttonBorderShape(.circle).controlSize(.large)
                            .accessibilityLabel(session.behind ? "Through its eyes" : "From behind")
                            #endif
                        }
                    }
                    Spacer()
                }.padding(.horizontal,20).padding(.top,8)
                if session.countIn > 0 {
                    Text("\(session.countIn)")
                        .font(.system(size:readable(96),weight:.black,design:.serif)).italic()
                        .foregroundStyle(ivory).shadow(color:.black.opacity(0.6),radius:12)
                        .contentTransition(.numericText(countsDown:true)).allowsHitTesting(false)
                }
            }
            .climbOverlay(visible: playing)
            ZStack {
                LinearGradient(colors:[.clear,.black.opacity(0.05),pine.opacity(0.84),pine.opacity(0.98)],
                               startPoint:.top,endPoint:.bottom).ignoresSafeArea().allowsHitTesting(false)
                VStack(spacing:12) {
                    #if !os(tvOS)
                    HStack {
                        Spacer()
                        options
                    }
                    #endif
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
                            .foregroundStyle(ivory)
                        if let issue = session.failure {
                            Text(issue).font(.body).multilineTextAlignment(.center).foregroundStyle(ivory)
                        } else if session.loaded {
                            if cover == .ready {
                                kindChoice
                                if session.bestShown>0 {
                                    Text(bestLine).font(.headline).foregroundStyle(ivory)
                                        .lineLimit(1).minimumScaleFactor(0.6)
                                }
                            } else if endlessResult {
                                result.foregroundStyle(ivory)
                            }
                            Text(session.warning ?? instruction)
                                .font(.system(size:readable(16),weight:.medium,design:.rounded))
                                .multilineTextAlignment(.center).foregroundStyle(ivory)
                            Button {session.action()} label:{
                                HStack(spacing:10) {
                                    Text(actionName)
                                    Image(systemName:cover == .impact ? "arrow.clockwise" : "arrow.up")
                                }.font(.system(size:readable(19),weight:.bold,design:.rounded))
                                    .foregroundStyle(pine)
                                    .frame(maxWidth:readable(280),minHeight:readable(30))
                            }
                            .mainStyle().controlSize(.extraLarge).tint(accent).padding(.top,readable(13))
                            #if os(macOS) || os(tvOS)
                            .focused($focus,equals:.start)
                            #endif
                            .accessibilityLabel(actionName)
                            #if os(tvOS)
                            if cover == .ready || cover == .paused {
                                Button { session.behind.toggle() } label: {
                                    Label(session.behind ? "View from behind" : "View through its eyes",
                                          systemImage:session.behind ? "pawprint.fill" : "eye")
                                        .font(.system(size:readable(16),weight:.semibold,design:.rounded))
                                }
                                .quietStyle(tint:ivory).focused($focus,equals:.menu)
                            }
                            #endif
                            if cover == .impact || cover == .summit {
                                Button {
                                    session.toStart()
                                    #if os(macOS) || os(tvOS)
                                    focus = .start
                                    #endif
                                } label: {
                                    Text("Choose climb").font(.system(size:readable(16),weight:.semibold,design:.rounded))
                                }
                                .quietStyle(tint:ivory).controlSize(.large)
                                #if os(macOS) || os(tvOS)
                                .focused($focus,equals:.back)
                                #endif
                            }
                        } else {
                            ProgressView().tint(ivory).padding().accessibilityLabel("Preparing oak")
                        }
                    }
                    .frame(maxWidth:readable(470))
                }.padding(.horizontal,24).padding(.bottom,35).padding(.top,10)
            }
            .climbOverlay(visible: !playing)
        }
        .onChange(of: session.phase) { old, value in
            if (value == .ready && old != .ready) || (old == .ready && reduceMotion) {
                veil = 1
                // In the same update SwiftUI would only see the last value and fade nothing.
                DispatchQueue.main.async {withAnimation(.easeOut(duration:0.4)) {veil = 0}}
            }
            guard value != .climbing else {return}
            lastCover = value
            lastHeight = session.metres
        }
        .preferredColorScheme(.dark)
        .onChange(of: scene) { _, value in session.setActive(value == .active) }
        .onChange(of: reduceMotion, initial:true) { _, value in session.reduceMotion = value }
        #if os(macOS) || os(tvOS)
        // The choice of climb comes first on the screen, but the main button takes the press.
        .defaultFocus($focus,.start)
        .onChange(of: session.loaded) { _, loaded in if loaded {focus = .start} }
        #endif
        #if os(macOS)
        // Space belongs to whichever other control has the focus.
        .onChange(of: focus) { _, value in session.buttonFocused = value != nil && value != .start }
        #endif
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        #if os(iOS)
        .statusBarHidden().persistentSystemOverlays(.hidden)
        #elseif os(tvOS)
        .onPlayPauseCommand {session.action()}
        // Back pauses and resumes a run. The start and result screens are the
        // top level, so there the system takes the press and leaves the app.
        .onExitCommand(perform:inRun ? {session.action()} : nil)
        // Off a run the remote's moves belong to the focus, or the choice could not be reached.
        .onMoveCommand(perform:playing ? { d in
            if d == .left {session.pulse(-1)}
            if d == .right {session.pulse(1)}
        } : nil)
        #endif
    }
}
