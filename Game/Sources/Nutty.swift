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

extension View {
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
    /// The button that begins a climb. The remote of a television needs the system's own, which shows its focus.
    /// Elsewhere it is a plain shape: glass makes the system blur what lies behind it, and behind it the picture
    /// changes with every frame. It also turns light and dark by itself as leaves go by.
    @ViewBuilder func mainStyle(_ fill: Color) -> some View {
        #if os(tvOS)
        if #available(tvOS 26, *) {buttonStyle(.glassProminent).tint(fill)} else {buttonStyle(.borderedProminent).tint(fill)}
        #else
        buttonStyle(PlateButton(fill:fill,rim:.white.opacity(0.35),shade:0.10))
        #endif
    }

    /// The plainer one, for everything else. `round` is for a single sign.
    @ViewBuilder func quietStyle(tint: Color, round: Bool = false) -> some View {
        #if os(tvOS)
        if #available(tvOS 26, *) {buttonStyle(.glass)} else {buttonStyle(.bordered)}
        #else
        buttonStyle(PlateButton(fill:.black.opacity(0.50),rim:.white.opacity(0.20),shade:-0.14,round:round)).tint(tint)
        #endif
    }
}

#if !os(tvOS)
/// A flat button for use over the living wood. Nothing behind it is read, so it costs one blend.
struct PlateButton: ButtonStyle {
    let fill, rim: Color
    /// How much darker it gets under a finger. Below zero it gets lighter.
    let shade: Double
    var round = false
    @Environment(\.controlSize) private var size

    func makeBody(configuration: Configuration) -> some View {
        let wide: CGFloat = round ? 14 : size == .extraLarge ? 26 : size == .large ? 20 : 15
        let high: CGFloat = round ? 14 : size == .extraLarge ? 12 : size == .large ? 13 : 9
        configuration.label
            .foregroundStyle(.tint)
            .padding(.horizontal,wide).padding(.vertical,high)
            .background {
                Capsule().fill(fill)
                    .overlay {Capsule().fill(shade > 0 ? Color.black : .white).opacity(configuration.isPressed ? abs(shade) : 0)}
                    .overlay {Capsule().strokeBorder(rim,lineWidth:1)}
            }
            .contentShape(Capsule())
    }
}
#endif

/// Apple TV lays out in 1,920 x 1,080 points and is read from across the room.
/// Apple's smallest size there is 23 points, which is where this puts 13.
/// `scale` follows the player's own text size, and is 1 at the usual setting.
/// Beyond half as large again the panel would cover the tree it starts from.
func size(_ points: CGFloat, _ scale: CGFloat) -> CGFloat {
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
    @FocusState private var focus: Control?
    #endif
    private var playing: Bool { session.phase == .climbing }
    private var hidden: Bool {
        #if PANEL_CHECK
        return session.testHidden
        #else
        return false
        #endif
    }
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
        // A phone that tilts explains itself.
        if session.tiltAvailable && !session.dragOnly {return ""}
        #if os(macOS)
        return "Use ← and → to dodge branches"
        #elseif os(tvOS)
        return "Steer with the remote or left stick"
        #else
        return "Drag left or right to steer"
        #endif
    }
    /// Everything that can be set, behind one button.
    private var options: some View {
        Button {session.press(.options)} label: {
            Text("Options").font(.system(size:readable(16),weight:.semibold,design:.rounded))
        }
        .quietStyle(tint:ivory).controlSize(.large)
        .modifier(Ring(shown:session.pointed == .options,accent:accent,round:24))
        #if os(macOS) || os(tvOS)
        .focused($focus,equals:.options)
        #endif
    }
    /// Only after a branch has ended the run.
    private var practise: some View {
        Button {session.press(.practise)} label: {
            Text("Practise that branch").font(.system(size:readable(16),weight:.semibold,design:.rounded))
        }
        .quietStyle(tint:ivory).controlSize(.large)
        .modifier(Ring(shown:session.pointed == .practise,accent:accent,round:24))
        .accessibilityHint("Starts below the branch that ended the climb. Nothing counts.")
        #if os(macOS) || os(tvOS)
        .focused($focus,equals:.practise)
        #endif
    }
    private var bestLine: String {
        let height = String(format:"Best climb  %.1f m",session.bestShown)
        guard endless && session.bestAcorns > 0 else {return height}
        return height+"  ·  \(session.bestAcorns) "+(session.bestAcorns == 1 ? "acorn" : "acorns")
    }
    /// Title, words and buttons outside the climb. `full` has room for the picture of a miss.
    private func panel(full: Bool) -> some View {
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
                    if session.bestShown>0 {
                        Text(bestLine).font(.headline).foregroundStyle(ivory)
                            .lineLimit(1).minimumScaleFactor(0.6)
                    }
                } else if endlessResult {
                    if let result = session.result {ResultView(result:result,full:full,ivory:ivory,accent:accent)}
                }
                let line = session.warning ?? instruction
                if !line.isEmpty {
                    Text(line)
                        .font(.system(size:readable(16),weight:.medium,design:.rounded))
                        .multilineTextAlignment(.center).foregroundStyle(ivory)
                }
                Button {session.action()} label:{
                    HStack(spacing:10) {
                        Text(actionName)
                        if session.preparing && cover != .paused {
                            ProgressView().controlSize(.small).tint(pine)
                        } else {
                            Image(systemName:cover == .impact ? "arrow.clockwise" : "arrow.up")
                        }
                    }.font(.system(size:readable(19),weight:.bold,design:.rounded))
                        .foregroundStyle(pine)
                        .frame(maxWidth:readable(280),minHeight:readable(30))
                }
                .mainStyle(accent).controlSize(.extraLarge).padding(.top,readable(13))
                #if os(macOS) || os(tvOS)
                .focused($focus,equals:.start)
                #endif
                .modifier(Ring(shown:session.pointed == .start,accent:ivory,round:30))
                .accessibilityLabel(actionName)
                if endlessResult && session.canPractise {practise}
                options
            } else {
                ProgressView().tint(ivory).padding().accessibilityLabel("Preparing oak")
            }
        }
        .frame(maxWidth:readable(470))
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
                            if session.rehearsing {
                                Text("Practice").font(.system(size:readable(17),weight:.bold,design:.rounded))
                                    .padding(.horizontal,readable(16)).frame(height:readable(42))
                                    .background(.black.opacity(0.57),in:Capsule())
                            } else {
                                HeightLabel(counter:session.counter,best:endless ? session.bestShown : 0)
                            }
                            if endless && !session.rehearsing {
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
                                Image(systemName:session.rehearsing ? "xmark" : "pause.fill").font(.headline).frame(width:22,height:22)
                            }
                            .quietStyle(tint:ivory,round:true).buttonBorderShape(.circle).controlSize(.large)
                            .accessibilityLabel(session.rehearsing ? "Back to the result" : "Pause")
                            #if !os(tvOS)
                            Button { session.behind.toggle() } label: {
                                Image(systemName:session.behind ? "eye" : "pawprint.fill").font(.headline).frame(width:22,height:22)
                                    .symbolEffect(.pulse,isActive:session.viewWaits)
                            }
                            .quietStyle(tint:ivory,round:true).buttonBorderShape(.circle).controlSize(.large)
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
                // The result and the records are taller, so their shade begins higher up.
                LinearGradient(colors:session.page == .records || endlessResult
                                   ? [.clear,pine.opacity(0.50),pine.opacity(0.88),pine.opacity(0.98)]
                                   : [.clear,.black.opacity(0.05),pine.opacity(0.84),pine.opacity(0.98)],
                               startPoint:.top,endPoint:.bottom).ignoresSafeArea().allowsHitTesting(false)
                VStack(spacing:12) {
                    Spacer()
                    if session.page != nil {
                        OptionsPanel(session:session,ivory:ivory,accent:accent,pine:pine)
                    } else if endlessResult {
                        // The smallest phones and the largest text do without the picture, or scroll.
                        ViewThatFits(in:.vertical) {
                            panel(full:true)
                            panel(full:false)
                            ScrollView {panel(full:false)}.scrollIndicators(.visible)
                        }
                    } else {
                        panel(full:true)
                    }
                }.padding(.horizontal,24).padding(.bottom,35).padding(.top,10)
            }
            .climbOverlay(visible: !playing && !hidden)
        }
        .onChange(of: session.cuts) { _, _ in
            veil = 1
            DispatchQueue.main.async {withAnimation(.easeOut(duration:0.4)) {veil = 0}}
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
        .defaultFocus($focus,.start)
        .onChange(of: session.loaded) { _, loaded in if loaded {focus = .start} }
        .onChange(of: session.page) { old, page in
            // The remote comes back to the button it left.
            if old != nil && page == nil {focus = .options}
        }
        #endif
        #if os(macOS)
        // Space belongs to whichever other control has the focus.
        .onChange(of: focus) { _, value in session.buttonFocused = value != nil && value != .start }
        #endif
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        #if os(iOS)
        .statusBarHidden().persistentSystemOverlays(.hidden)
        // A thumb on the edge of the glass must not pull down a panel, which pauses the climb.
        .defersSystemGestures(on:.all)
        #elseif os(tvOS)
        .onPlayPauseCommand {session.action()}
        // Back pauses and resumes a run. The start and result screens are the
        // top level, so there the system takes the press and leaves the app.
        .onExitCommand(perform:session.page != nil ? {session.back()} : inRun ? {session.action()} : nil)
        // Off a run the remote's moves belong to the focus, or the second button could not be reached.
        .onMoveCommand(perform:playing ? { d in
            if d == .left {session.pulse(-1)}
            if d == .right {session.pulse(1)}
        } : nil)
        #endif
    }
}
