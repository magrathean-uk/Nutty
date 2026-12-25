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
    /// Puts a part of the screen on its place, or away. It stays built all the time: to make the controls of a page
    /// anew takes the main thread a tenth of a second, and the wood stands still that long. One that is away lies
    /// outside the window, where nothing of it is drawn, and no finger, key, remote or voice finds it.
    @ViewBuilder func shelved(_ shown: Bool, keepsFocus: Bool = false) -> some View {
        let layout = offset(y:shown ? 0 : 4000).allowsHitTesting(shown).accessibilityHidden(!shown)
        #if os(iOS)
        layout
        #else
        // Tab and the remote must not stop at a button that cannot be seen.
        layout.disabled(!shown && !keepsFocus)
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

/// The hearts left, and a mark for the boost.
private struct RunMarks: View {
    let hearts, full: Int
    let boosting: Bool
    @ScaledMetric private var textScale: CGFloat = 1
    private func readable(_ points: CGFloat) -> CGFloat {size(points,textScale)}

    var body: some View {
        HStack(spacing:readable(5)) {
            HStack(spacing:readable(3)) {
                ForEach(0..<full,id:\.self) { index in
                    Image(systemName:index < hearts ? "heart.fill" : "heart")
                        .foregroundStyle(index < hearts ? Color(red:1,green:0.42,blue:0.36) : .white.opacity(0.55))
                }
            }
            .accessibilityElement(children:.ignore)
            .accessibilityLabel("Hearts")
            .accessibilityValue("\(hearts) of \(full)")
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

#if !os(tvOS)
/// Too faint for any eye, and for a finger. With none at all the system would leave out pictures that are drawn later.
private let unseen = 0.009
/// A part of the screen in a view of the system's own, with a tree of its own. When a figure changes in one tree,
/// SwiftUI goes through all the controls in it, so a page that is only put aside would still be paid for with every
/// metre of the climb. A hidden view costs nothing, and no finger, key or voice finds it. It is built while the oak
/// grows, and does not change until it is shown.
private struct Pane<Content: View & Equatable>: Equatable {
    let shown: Bool
    let content: Content
    nonisolated static func == (a: Self, b: Self) -> Bool {a.shown == b.shown && a.content == b.content}
}
/// What the system is given: the same text sizes and the same dark dress as the rest of the game.
private struct Dressed<Content: View & Equatable>: View {
    let content: Content
    var body: some View {content.equatable().dynamicTypeSize(...DynamicTypeSize.accessibility1).environment(\.colorScheme,.dark)}
}
#if os(macOS)
/// Nobody can press what cannot be seen yet.
private final class Unseen<Content: View>: NSHostingView<Content> {
    override func hitTest(_ point: NSPoint) -> NSView? {alphaValue < 0.01 ? nil : super.hitTest(point)}
}
extension Pane: NSViewRepresentable {
    func makeNSView(context: Context) -> NSHostingView<Dressed<Content>> {
        let view = Unseen(rootView:Dressed(content:content))
        view.sizingOptions = []
        view.setAccessibilityHidden(!shown)
        view.appearance = NSAppearance(named:.darkAqua)
        // Words and controls are drawn once before anybody asks for them, unseen, and then it is put away.
        if !shown {
            view.alphaValue = unseen
            context.coordinator.rest(view)
        }
        return view
    }
    func updateNSView(_ view: NSHostingView<Dressed<Content>>, context: Context) {
        let waiting = context.coordinator
        view.rootView = Dressed(content:content)
        view.setAccessibilityHidden(!shown)
        if shown {
            (waiting.over,waiting.resting) = (true,false)
            if view.alphaValue != 1 {view.alphaValue = 1}
        }
        if shown {
            if view.isHidden {view.isHidden = false}
        } else if waiting.over {
            if view.isHidden {
                // Rows came or went while it was away. A hidden view leaves the work until it is shown, so it is
                // drawn unseen once more.
                view.alphaValue = unseen
                view.isHidden = false
                waiting.rest(view)
            } else {view.isHidden = true}
        }
    }
    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSHostingView<Dressed<Content>>, context: Context) -> CGSize? {proposal.replacingUnspecifiedDimensions()}
    @MainActor final class Waiting {
        var over = false, resting = false
        func rest(_ view: NSView) {
            (resting,over) = (true,false)
            DispatchQueue.main.asyncAfter(deadline:.now()+0.3) {[weak self,weak view] in
                guard let self, let view, resting else {return}
                (resting,over) = (false,true)
                view.isHidden = true
            }
        }
    }
    func makeCoordinator() -> Waiting {Waiting()}
}
#else
/// Holds the page, and takes it out of the window while it is away. Hiding it is not enough on an iPhone: with every
/// flag set, the accessibility of SwiftUI still tells of its buttons.
private final class Holder<Content: View>: UIViewController {
    let page: UIHostingController<Content>
    private var resting = false
    init(_ content: Content) {
        page = UIHostingController(rootView:content)
        super.init(nibName:nil,bundle:nil)
        page.view.backgroundColor = .clear
        page.overrideUserInterfaceStyle = .dark
        addChild(page)
        page.didMove(toParent:self)
    }
    required init?(coder: NSCoder) {nil}
    /// Words and controls are drawn once before anybody asks for them, unseen, and then the page is put away.
    func rest() {
        resting = true
        page.view.alpha = unseen
        put(true)
        DispatchQueue.main.asyncAfter(deadline:.now()+0.3) {[weak self] in
            guard let self, resting else {return}
            resting = false
            put(false)
        }
    }
    func show(_ shown: Bool) {
        if shown {
            resting = false
            if page.view.alpha != 1 {page.view.alpha = 1}
        }
        if !resting {put(shown)}
        // Rows that came or went meanwhile are laid out now and not when somebody taps.
        if !shown {page.view.layoutIfNeeded()}
    }
    private func put(_ there: Bool) {
        guard there != (page.view.superview != nil) else {return}
        guard there else {page.view.removeFromSuperview();return}
        page.view.frame = view.bounds
        page.view.autoresizingMask = [.flexibleWidth,.flexibleHeight]
        view.addSubview(page.view)
    }
}
extension Pane: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Holder<Dressed<Content>> {
        let holder = Holder(Dressed(content:content))
        if !shown {holder.rest()}
        return holder
    }
    func updateUIViewController(_ holder: Holder<Dressed<Content>>, context: Context) {
        holder.page.rootView = Dressed(content:content)
        holder.show(shown)
    }
    func sizeThatFits(_ proposal: ProposedViewSize, uiViewController: Holder<Dressed<Content>>, context: Context) -> CGSize? {proposal.replacingUnspecifiedDimensions()}
}
#endif
#endif

/// The parts of the screen that take turns over the wood. None is shown during a climb.
enum Shelf: Int, CaseIterable {
    /// In the order in which they are built. The first one is what a player sees first.
    /// The settings are there twice: in a pause the pace cannot be set, and to take its row out while the picture waits
    /// costs as much as three taps.
    case start, all, coats, records, held, allHeld, ending
}
/// A button on one of them, for the focus of keys and of the remote. Back and Start stand on several.
struct Seat: Hashable {
    let shelf: Shelf, control: Control
}

extension Session {
    /// What lies over the wood now.
    var shelf: Shelf? {
        guard phase != .climbing else {return nil}
        switch page {
        case .all: return paceChoice ? .all : .allHeld
        case .coats: return .coats
        case .records: return .records
        case nil: return phase == .ready ? .start : kind == .endless && phase == .impact ? .ending : .held
        }
    }
}

#if os(macOS) || os(tvOS)
#if os(tvOS)
private let television = true
#else
private let television = false
#endif
extension Session {
    /// Puts the focus on a button of a shelf that has just come out. In the next turn, when it is there.
    func sit(_ shelf: Shelf, _ control: Control?) {
        guard let control else {return}
        DispatchQueue.main.async {self.seats.send(Seat(shelf:shelf,control:control))}
    }
}
extension View {
    /// Each shelf keeps its own focus and takes one that is sent to it. Space on a Mac belongs to whichever other
    /// control than Start has it.
    func seated(_ shelf: Shelf, _ session: Session, _ focus: FocusState<Control?>.Binding) -> some View {
        onReceive(session.seats) {if $0.shelf == shelf {focus.wrappedValue = $0.control}}
            .onChange(of:focus.wrappedValue) {_,now in
                // One that goes away loses its focus after the next has got it.
                if session.shelf == shelf {session.buttonFocused = now != nil && now != .start}
            }
    }
}
#endif

/// What is on the screen during a climb. Compared by its figures, so that nothing else in the session reaches it.
private struct ClimbView: View, Equatable {
    struct Figures: Equatable {
        let shown, rehearsing, endless, boosting, behind, viewWaits, drag: Bool
        let best: Float
        let hearts, full, acorns, countIn: Int
        /// Nil without the frame counter.
        let fps: Int?
    }
    let figures: Figures
    let session: Session
    let ivory: Color
    @ScaledMetric private var textScale: CGFloat = 1
    private func readable(_ points: CGFloat) -> CGFloat {size(points,textScale)}
    /// Away from the screen it stays as it is.
    nonisolated static func == (a: Self, b: Self) -> Bool {a.figures == b.figures || !a.figures.shown && !b.figures.shown}

    var body: some View {
        ZStack {
            #if !os(tvOS)
            if figures.drag {
                DragSurface { session.dragInput($0) }
            }
            #endif
            VStack {
                HStack(alignment:.top,spacing:14) {
                    VStack(alignment:.leading,spacing:readable(7)) {
                        if figures.rehearsing {
                            Text("Practice").font(.system(size:readable(17),weight:.bold,design:.rounded))
                                .padding(.horizontal,readable(16)).frame(height:readable(42))
                                .background(.black.opacity(0.57),in:Capsule())
                        } else {
                            HeightLabel(counter:session.counter,best:figures.best)
                        }
                        if figures.endless && !figures.rehearsing {
                            RunMarks(hearts:figures.hearts,full:figures.full,boosting:figures.boosting)
                            AcornTally(count:figures.acorns)
                        }
                    }.foregroundStyle(ivory)
                    if let fps = figures.fps {
                        Text("\(fps) fps")
                            .font(.footnote.bold().monospacedDigit())
                            .padding(.horizontal,12).frame(height:34)
                            .background(.black.opacity(0.61),in:Capsule())
                            .foregroundStyle(ivory).fixedSize()
                            .accessibilityLabel("\(fps) frames per second")
                    }
                    Spacer()
                    VStack(spacing:14) {
                        Button { session.pause() } label: {
                            Image(systemName:figures.rehearsing ? "xmark" : "pause.fill").font(.headline).frame(width:22,height:22)
                        }
                        .quietStyle(tint:ivory,round:true).buttonBorderShape(.circle).controlSize(.large)
                        .accessibilityLabel(figures.rehearsing ? "Back to the result" : "Pause")
                        #if !os(tvOS)
                        Button { session.behind.toggle() } label: {
                            Image(systemName:figures.behind ? "eye" : "pawprint.fill").font(.headline).frame(width:22,height:22)
                                .symbolEffect(.pulse,isActive:figures.viewWaits)
                        }
                        .quietStyle(tint:ivory,round:true).buttonBorderShape(.circle).controlSize(.large)
                        .accessibilityLabel(figures.behind ? "Through its eyes" : "From behind")
                        #endif
                    }
                }
                Spacer()
            }.padding(.horizontal,20).padding(.top,8)
            // It is always there, or its large figures would be drawn for the first time right after a press.
            Text("\(figures.countIn > 0 ? figures.countIn : 3)")
                .font(.system(size:readable(96),weight:.black,design:.serif)).italic()
                .foregroundStyle(ivory).shadow(color:.black.opacity(0.6),radius:12)
                .contentTransition(.numericText(countsDown:true)).allowsHitTesting(false)
                .opacity(figures.countIn > 0 ? 1 : 0).accessibilityHidden(figures.countIn == 0)
        }
    }
}

/// Title, words and buttons outside the climb: before it, in a pause, and after it.
private struct HomePanel: View, Equatable {
    struct Figures: Equatable {
        let shown, endless, loaded, preparing, practise: Bool
        let phase: RunPhase
        let metres, best: Float
        let acorns: Int
        let result: RunResult?
        let failure: String?, line: String
        let pointed: Control?
    }
    let shelf: Shelf
    let figures: Figures
    let session: Session
    let ivory, accent, pine: Color
    #if os(macOS) || os(tvOS)
    @FocusState private var focus: Control?
    #endif
    @ScaledMetric private var textScale: CGFloat = 1
    private func readable(_ points: CGFloat) -> CGFloat {size(points,textScale)}
    /// Away from the screen it stays as it was last seen.
    nonisolated static func == (a: Self, b: Self) -> Bool {a.figures == b.figures || !b.figures.shown}

    private var title: String {
        switch figures.phase {
        case .ready: return "Nutty"
        case .paused: return "Paused"
        case .impact: return "Lost grip"
        case .summit: return "Crown reached"
        case .climbing: return ""
        }
    }
    private var heading: String {
        if figures.phase == .ready || shelf == .ending {return figures.endless ? "ONE OAK AFTER ANOTHER" : "THE OLD OAK     18 M"}
        let height = String(format:"%.1f M",figures.metres)
        return figures.best < 0.05 ? height : height+String(format:"     BEST %.1f M",figures.best)
    }
    private var actionName: String {
        switch figures.phase {
        case .paused: return "Resume"
        case .ready: return "Start climb"
        default: return "Climb again"
        }
    }
    /// Everything that can be set, behind one button.
    private var options: some View {
        Button {session.press(.options)} label: {
            Text("Options").font(.system(size:readable(16),weight:.semibold,design:.rounded))
        }
        .quietStyle(tint:ivory).controlSize(.large)
        .modifier(Ring(shown:figures.pointed == .options,accent:accent,round:24))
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
        .modifier(Ring(shown:figures.pointed == .practise,accent:accent,round:24))
        .accessibilityHint("Starts below the branch that ended the climb. Nothing counts.")
        #if os(macOS) || os(tvOS)
        .focused($focus,equals:.practise)
        #endif
    }
    private var bestLine: String {
        let height = String(format:"Best climb  %.1f m",figures.best)
        guard figures.endless && figures.acorns > 0 else {return height}
        return height+"  ·  \(figures.acorns) "+(figures.acorns == 1 ? "acorn" : "acorns")
    }
    /// `full` has room for the picture of a miss.
    private func panel(full: Bool) -> some View {
        VStack(spacing:readable(10)) {
            HStack(spacing:readable(7)) {
                Image(systemName:"leaf.fill")
                Text(heading)
                    .font(.system(size:readable(13),weight:.bold,design:.rounded)).tracking(readable(1.9))
                    .lineLimit(1).minimumScaleFactor(0.6)
            }.foregroundStyle(accent)
            Text(title).font(.system(size:readable(figures.phase == .ready ? 84 : 52),weight:.black,design:.serif))
                .italic().tracking(-2.5).lineLimit(1).minimumScaleFactor(0.52)
                .foregroundStyle(ivory)
            if let issue = figures.failure {
                Text(issue).font(.body).multilineTextAlignment(.center).foregroundStyle(ivory)
            } else if figures.loaded {
                if figures.phase == .ready {
                    if figures.best>0 {
                        Text(bestLine).font(.headline).foregroundStyle(ivory)
                            .lineLimit(1).minimumScaleFactor(0.6)
                    }
                } else if let result = figures.result {
                    ResultView(result:result,full:full,ivory:ivory,accent:accent)
                }
                if !figures.line.isEmpty {
                    Text(figures.line)
                        .font(.system(size:readable(16),weight:.medium,design:.rounded))
                        .multilineTextAlignment(.center).foregroundStyle(ivory)
                }
                Button {session.action()} label:{
                    HStack(spacing:10) {
                        Text(actionName)
                        if figures.preparing && figures.phase != .paused {
                            ProgressView().controlSize(.small).tint(pine)
                        } else {
                            Image(systemName:figures.phase == .impact ? "arrow.clockwise" : "arrow.up")
                        }
                    }.font(.system(size:readable(19),weight:.bold,design:.rounded))
                        .foregroundStyle(pine)
                        .frame(maxWidth:readable(280),minHeight:readable(30))
                }
                .mainStyle(accent).controlSize(.extraLarge).padding(.top,readable(13))
                #if os(macOS) || os(tvOS)
                .focused($focus,equals:.start)
                #endif
                .modifier(Ring(shown:figures.pointed == .start,accent:ivory,round:30))
                .accessibilityLabel(actionName)
                if figures.practise {practise}
                options
            } else {
                ProgressView().tint(ivory).padding().accessibilityLabel("Preparing oak")
            }
        }
        .frame(maxWidth:readable(470))
    }
    var body: some View {
        VStack(spacing:12) {
            Spacer()
            sheet
        }
        .padding(.horizontal,24).padding(.bottom,35).padding(.top,10)
        .background {if shelf == .ending {signs}}
        #if os(macOS) || os(tvOS)
        .defaultFocus($focus,shelf == .start ? .start : nil)
        .seated(shelf,session,$focus)
        #endif
    }
    /// What appears for the first time in the middle of a climb is drawn once out of sight, on the shelf that is built
    /// last and never changes until a run has ended.
    private var signs: some View {
        VStack {
            ForEach(["eye","pawprint.fill","xmark","pause.fill"],id:\.self) {Image(systemName:$0).font(.headline)}
            ForEach(["flame.fill","wind","heart","heart.fill"],id:\.self) {Image(systemName:$0).font(.system(size:readable(15),weight:.bold))}
            Text("Practice 0123456789").font(.system(size:readable(17),weight:.bold,design:.rounded))
        }
        .fixedSize().offset(y:4000).allowsHitTesting(false).accessibilityHidden(true)
    }
    @ViewBuilder private var sheet: some View {
        if shelf == .ending {
            // The smallest phones and the largest text do without the picture, or scroll.
            ViewThatFits(in:.vertical) {
                panel(full:true)
                panel(full:false)
                ScrollView {panel(full:false)}.scrollIndicators(.visible)
            }
        } else {
            panel(full:true)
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
    /// Hides a cut of the picture for a moment: back to the start screen, or into the climb
    /// without the flight of the camera.
    @State private var veil = 0.0
    /// How many of the shelves are built. The rest follow while the oak grows, one at a time.
    @State private var built = 0
    private var playing: Bool { session.phase == .climbing }
    private var hidden: Bool {
        #if PANEL_CHECK
        return session.testHidden
        #else
        return false
        #endif
    }
    private var inRun: Bool { session.failure == nil && (playing || session.phase == .paused) }
    private let ivory = Color(red:1,green:0.98,blue:0.89)
    private let accent = Color(red:0.84,green:0.97,blue:0.52)
    private let pine = Color(red:0.055,green:0.12,blue:0.074)
    private var endless: Bool { session.kind == .endless }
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
    private var climb: ClimbView {
        ClimbView(figures:.init(shown:playing,rehearsing:session.rehearsing,endless:endless,boosting:session.boosting,
                                behind:session.behind,viewWaits:session.viewWaits,drag:session.acceptsDrag,best:endless ? session.bestShown : 0,
                                hearts:session.hearts,full:session.fullHearts,acorns:session.acorns,countIn:session.countIn,
                                fps:session.telemetry && session.fps > 0 ? session.fps : nil),
                  session:session,ivory:ivory)
    }
    private func home(_ one: Shelf, _ shown: Bool) -> HomePanel {
        // One that waits for its turn is built with whatever it will most likely say.
        let phase: RunPhase = shown ? session.phase : one == .start ? .ready : one == .held ? .paused : .impact
        let result = one == .ending ? shown ? session.result : .example : nil
        let figures = HomePanel.Figures(shown:shown,endless:endless,loaded:session.loaded || !shown,preparing:session.preparing,
                                        practise:one == .ending && (shown ? session.canPractise : true),phase:phase,
                                        metres:one == .held ? session.metres : 0,best:session.bestShown,acorns:session.bestAcorns,
                                        result:result,failure:session.failure,line:session.warning ?? instruction,pointed:session.pointed)
        return HomePanel(shelf:one,figures:figures,session:session,ivory:ivory,accent:accent,pine:pine)
    }
    private func options(_ page: OptionsPage, _ shelf: Shelf, _ shown: Bool) -> OptionsPanel {
        OptionsPanel(page:page,shelf:shelf,figures:.init(session,shelf,shown:shown),session:session,ivory:ivory,accent:accent)
    }
    /// A picture of the screens that a test takes has no views of the system in it.
    private var flat: Bool {
        #if os(tvOS)
        return true
        #elseif PANEL_CHECK
        return capturedSurface != nil
        #else
        return false
        #endif
    }
    @ViewBuilder private func pane<Content: View & Equatable>(_ content: Content, _ shown: Bool, keepsFocus: Bool = false) -> some View {
        #if os(tvOS)
        // The remote finds its way only within one tree.
        content.equatable().shelved(shown,keepsFocus:keepsFocus)
        #else
        if flat {
            content.equatable().shelved(shown,keepsFocus:keepsFocus)
        } else {
            Pane(shown:shown,content:content).equatable().ignoresSafeArea().accessibilityHidden(!shown).allowsHitTesting(shown)
        }
        #endif
    }
    @ViewBuilder private func content(_ one: Shelf, _ shown: Bool) -> some View {
        switch one {
        case .start, .held, .ending: pane(home(one,shown),shown)
        case .all, .allHeld: pane(options(.all,one,shown),shown)
        case .coats: pane(options(.coats,one,shown),shown)
        case .records: pane(options(.records,one,shown),shown)
        }
    }
    /// Darkens the wood behind the words. Two stand ready, for a change of colours would draw the whole screen again.
    private func shade(_ colours: [Color], _ shown: Bool) -> some View {
        LinearGradient(colors:colours,startPoint:.top,endPoint:.bottom).ignoresSafeArea().allowsHitTesting(false)
            .shelved(shown)
    }
    var body: some View {
        let shelf = hidden ? nil : session.shelf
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
            if playing || built > 0 {
                pane(climb,playing,keepsFocus:true)
            }
            // The result and the records are taller, so their shade begins higher up.
            let tall = shelf == .records || shelf == .ending || endless && session.phase == .impact
            shade([.clear,.black.opacity(0.05),pine.opacity(0.84),pine.opacity(0.98)],shelf != nil && !tall)
            shade([.clear,pine.opacity(0.50),pine.opacity(0.88),pine.opacity(0.98)],shelf != nil && tall)
            ForEach(Shelf.allCases,id:\.self) {one in
                if one == shelf || one.rawValue < built {
                    content(one,one == shelf)
                }
            }
        }
        .task {
            while built < Shelf.allCases.count {
                // The last one is the result, and it needs a run that has ended.
                if built == Shelf.ending.rawValue {_ = await Task.detached(priority:.utility) {RunResult.example}.value}
                built += 1
                try? await Task.sleep(for:.milliseconds(40))
            }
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
        }
        .preferredColorScheme(.dark)
        .onChange(of: scene) { _, value in session.setActive(value == .active) }
        .onChange(of: reduceMotion, initial:true) { _, value in session.reduceMotion = value }
        #if os(macOS) || os(tvOS)
        .onChange(of: session.loaded) { _, loaded in if loaded {session.seats.send(Seat(shelf:.start,control:.start))} }
        .onChange(of: session.shelf) { old, now in
            session.buttonFocused = false
            guard let now else {return}
            if session.page != nil {
                if television {session.sit(now,session.controls.first)}
                return
            }
            // Whoever comes back finds the button that was left. The remote needs one to move from in any case.
            if [.all,.allHeld,.coats,.records].contains(old) {session.sit(now,.options)} else if television {session.sit(now,.start)}
        }
        #endif
        #if os(tvOS)
        .onChange(of: session.asking) { _, _ in
            if session.page == .records {session.sit(.records,session.controls.first)}
        }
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
