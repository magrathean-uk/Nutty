import SwiftUI

/// Options, over the living wood: what can be set, the coats and the records, one panel for each. Each row is an
/// ordinary control for a finger, VoiceOver and the remote. Keys and a controller move a ring from row to row.
struct OptionsPanel: View, Equatable {
    /// Everything that the page shows. Nothing else in the session makes it think again.
    struct Figures: Equatable {
        var shown: Bool, pointed: Control?
        var tempo = Tempo.standard, coat = Coat.chestnut, records = Records()
        var behind = false, grip = false, bright = false, drag = false, fast = false, counter = false
        var paceChoice = false, gripChoice = false, brightChoice = false, steeringChoice = false, rateChoice = false, counterChoice = false
        var asking = false
        var rows: [Bool] {[gripChoice,brightChoice,steeringChoice,rateChoice,counterChoice]}

        @MainActor init(_ s: Session, _ shelf: Shelf, shown: Bool) {
            (self.shown,pointed,records) = (shown,s.pointed,s.records)
            if shelf != .records {coat = s.coat}
            if shelf == .records {asking = s.asking}
            guard shelf == .all || shelf == .allHeld else {return}
            (tempo,behind,grip,bright,drag,fast,counter) = (s.tempo,s.behind,s.weatherGrip,s.brightHighlights,s.dragOnly,s.highRate,s.telemetry)
            (paceChoice,gripChoice,brightChoice) = (shelf == .all && s.kind == .endless,s.gripChoice,s.brightDisplay)
            (steeringChoice,rateChoice,counterChoice) = (s.steeringChoice,s.fastDisplay,s.counterChoice)
        }
    }
    let page: OptionsPage, shelf: Shelf
    let figures: Figures
    let session: Session
    let ivory, accent: Color
    #if os(tvOS)
    @FocusState private var focus: Control?
    #endif
    @ScaledMetric private var textScale: CGFloat = 1
    private func readable(_ points: CGFloat) -> CGFloat {size(points,textScale)}
    private func font(_ points: CGFloat, _ weight: Font.Weight) -> Font {.system(size:readable(points),weight:weight,design:.rounded)}
    /// Away from the screen it stays as it was last seen, except that rows come and go at once. They depend on the
    /// display, which is known only when the page has long been built, and a new one costs more than all the rest.
    nonisolated static func == (a: Self, b: Self) -> Bool {a.figures == b.figures || !b.figures.shown && a.figures.rows == b.figures.rows}

    private var title: String {page == .coats ? "Coat" : page == .records ? "Records" : "Options"}
    var body: some View {
        VStack(spacing:12) {
            Spacer()
            sheet
        }
        .padding(.horizontal,24).padding(.bottom,35).padding(.top,10)
        #if os(tvOS)
        .seated(shelf,session,$focus)
        #endif
    }
    private var sheet: some View {
        VStack(spacing:readable(12)) {
            Text(title).font(.system(size:readable(34),weight:.black,design:.serif)).italic()
                .foregroundStyle(ivory).accessibilityAddTraits(.isHeader)
            #if os(tvOS)
            ViewThatFits(in:.vertical) {
                content
                ScrollView {content}.scrollIndicators(.visible)
            }
            #else
            // To try it with and without scrolling would make every control twice.
            Snug {ScrollView {content}.scrollIndicators(.visible).scrollBounceBehavior(.basedOnSize)}
            #endif
            // Outside what scrolls, so that no answer is ever out of sight.
            if page == .records {reset}
            Button {session.press(.back)} label: {
                Text(page == .all ? "Done" : "Back").font(font(17,.semibold)).frame(minWidth:readable(120))
            }
            .quietStyle(tint:ivory).controlSize(.large)
            .modifier(Ring(shown:figures.pointed == .back,accent:accent,round:28))
            #if os(tvOS)
            .focused($focus,equals:.back)
            #endif
        }
        .frame(maxWidth:readable(470))
    }
    @ViewBuilder private var content: some View {
        switch page {
        case .coats: coats
        case .records: records
        default: settings
        }
    }

    // MARK: - What can be set

    /// Rows of one kind stand on one plate, as in the settings of the system.
    private func plate<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(spacing:0) {content()}
            .background(.black.opacity(0.42),in:RoundedRectangle(cornerRadius:readable(16),style:.continuous))
    }
    private func row<Content: View>(_ control: Control, @ViewBuilder _ content: () -> Content) -> some View {
        content().font(font(16,.medium)).foregroundStyle(ivory)
            .padding(.horizontal,readable(14)).padding(.vertical,readable(7))
            .frame(maxWidth:.infinity,minHeight:readable(46))
            .modifier(Ring(shown:figures.pointed == control,accent:accent,round:readable(14)))
            #if os(tvOS)
            .focused($focus,equals:control)
            #endif
    }
    private func choice<Value: Hashable & Sendable>(_ control: Control, _ name: String, _ now: Value, _ path: ReferenceWritableKeyPath<Session,Value>, _ all: [(String,Value)]) -> some View {
        let picker = Choice(name:name,now:now,path:path,all:all,session:session).equatable()
        return row(control) {
            // With large text the choice goes below its name.
            // Told by the size of the text: to try both would make every choice twice while the picture waits.
            Group {
                if textScale < 1.2 {
                    HStack(spacing:readable(14)) {
                        Text(name).lineLimit(1).fixedSize()
                        Spacer(minLength:0)
                        picker.frame(minWidth:readable(200),maxWidth:readable(250))
                    }
                } else {
                    VStack(alignment:.leading,spacing:readable(6)) {Text(name);picker}
                }
            }
            .accessibilityElement(children:.contain).accessibilityLabel(name)
        }
    }
    private func toggle(_ control: Control, _ name: String, _ on: Bool, _ path: ReferenceWritableKeyPath<Session,Bool>) -> some View {
        row(control) {Switch(name:name,on:on,path:path,session:session,accent:accent).equatable()}
    }
    private func link(_ control: Control, _ name: String, _ value: String) -> some View {
        row(control) {
            Button {session.press(control)} label: {
                HStack(spacing:readable(8)) {
                    Text(name)
                    Spacer(minLength:readable(8))
                    Text(value).foregroundStyle(ivory.opacity(0.7)).lineLimit(1).minimumScaleFactor(0.7)
                    Image(systemName:"chevron.right").font(font(13,.bold)).foregroundStyle(ivory.opacity(0.5))
                }
                .contentShape(Rectangle())
            }
            .plainRow()
            .accessibilityLabel(name).accessibilityValue(value)
        }
    }
    private var line: some View {Rectangle().fill(.white.opacity(0.12)).frame(height:1).padding(.leading,readable(14))}

    private var settings: some View {
        VStack(spacing:readable(10)) {
            plate {
                if figures.paceChoice {
                    choice(.pace,"Pace",figures.tempo,\.tempo,Tempo.allCases.map {($0.name,$0)})
                    line
                }
                choice(.view,"View",figures.behind,\.behind,[("Its eyes",false),("Behind",true)])
                if figures.gripChoice {
                    line
                    toggle(.grip,"Weather changes grip",figures.grip,\.weatherGrip)
                }
                if figures.brightChoice {
                    line
                    toggle(.bright,"HDR",figures.bright,\.brightHighlights)
                }
                if figures.steeringChoice {
                    line
                    choice(.steering,"Steering",figures.drag,\.dragOnly,[("Tilt",false),("Drag",true)])
                }
            }
            plate {
                link(.coats,"Coat",figures.coat.name)
                line
                link(.records,"Records",figures.records.isEmpty ? "None yet" : String(format:"%.1f m",figures.records.best(figures.tempo)))
            }
            if figures.rateChoice || figures.counterChoice {
                plate {
                    if figures.rateChoice {toggle(.rate,"120 Hz",figures.fast,\.highRate)}
                    if figures.rateChoice && figures.counterChoice {line}
                    if figures.counterChoice {toggle(.counter,"Frame counter",figures.counter,\.telemetry)}
                }
            }
        }
        #if os(macOS)
        .toggleStyle(.switch)
        #endif
    }

    // MARK: - Coats

    private var coats: some View {
        VStack(spacing:readable(8)) {
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:readable(8)),count:4),spacing:readable(8)) {
                ForEach(Coat.allCases,id:\.self) {coat in swatch(coat)}
            }
            Text("\(figures.records.purse) \(figures.records.purse == 1 ? "acorn" : "acorns") gathered in all. They earn coats and are not spent.")
                .font(font(13,.medium)).foregroundStyle(ivory.opacity(0.8)).multilineTextAlignment(.center)
        }
    }
    private func swatch(_ coat: Coat) -> some View {
        let earned = coat.price <= figures.records.purse, worn = coat == figures.coat, colours = coat.swatch
        return Button {session.press(.coat(coat))} label: {
            VStack(spacing:readable(4)) {
                ZStack {
                    // Back, flank and belly of a squirrel, with its brush round them.
                    Circle().trim(from:0.08,to:0.62).stroke(colours.tail,style:StrokeStyle(lineWidth:readable(9),lineCap:.round))
                        .rotationEffect(.degrees(90))
                    Circle().fill(LinearGradient(stops:[.init(color:colours.back,location:0.35),.init(color:colours.flank,location:0.6),
                                                        .init(color:Color(red:0.86,green:0.80,blue:0.70),location:0.88)],
                                                 startPoint:.leading,endPoint:.trailing)).padding(readable(9))
                    if !earned {Image(systemName:"lock.fill").font(font(14,.bold)).foregroundStyle(.white).shadow(color:.black,radius:3)}
                    if worn {Image(systemName:"checkmark").font(font(15,.black)).foregroundStyle(.white).shadow(color:.black,radius:3)}
                }
                .frame(width:readable(44),height:readable(44)).opacity(earned ? 1 : 0.5)
                Text(coat.name).font(font(11,.semibold)).lineLimit(2,reservesSpace:true).minimumScaleFactor(0.75).multilineTextAlignment(.center)
                if !earned {
                    HStack(spacing:3) {
                        AcornShape().frame(width:readable(7),height:readable(9))
                        Text("\(coat.price)").monospacedDigit()
                    }.font(font(11,.medium)).foregroundStyle(ivory.opacity(0.75))
                } else {
                    Text(worn ? "Worn" : "Earned").font(font(11,.medium)).foregroundStyle(worn ? accent : ivory.opacity(0.75))
                }
            }
            .foregroundStyle(ivory)
            .padding(.vertical,readable(8)).frame(maxWidth:.infinity)
            .background(.black.opacity(worn ? 0.6 : 0.42),in:RoundedRectangle(cornerRadius:readable(14),style:.continuous))
            .contentShape(Rectangle())
        }
        .plainRow()
        #if os(tvOS)
        .focused($focus,equals:.coat(coat))
        #endif
        // One that is still to be earned is not disabled, which would dim its price too. A press does nothing.
        .modifier(Ring(shown:figures.pointed == .coat(coat),accent:accent,round:readable(14)))
        .accessibilityElement(children:.ignore)
        .accessibilityLabel(coat.name)
        .accessibilityValue(worn ? "Worn" : earned ? "Earned" : "\(coat.price) acorns needed, \(figures.records.purse) gathered")
        .accessibilityAddTraits(worn ? [.isButton,.isSelected] : .isButton)
    }

    // MARK: - Records

    private func figure(_ name: String, _ value: String) -> some View {
        HStack {
            Text(name)
            Spacer(minLength:readable(8))
            Text(value).monospacedDigit().foregroundStyle(ivory.opacity(0.85))
        }
        .font(font(15,.medium)).foregroundStyle(ivory)
        .padding(.horizontal,readable(14)).frame(minHeight:readable(33))
        .accessibilityElement(children:.combine)
    }
    private static func metres(_ value: Double) -> String {
        value >= 1000 ? Int(value).formatted()+" m" : String(format:"%.1f m",value)
    }
    @ViewBuilder private var records: some View {
        let all = figures.records
        VStack(spacing:readable(10)) {
            plate {
                ForEach(Tempo.allCases,id:\.self) {tempo in
                    figure("Best climb, \(tempo.name)",all.best(tempo) > 0 ? Self.metres(all.best(tempo)) : "–")
                }
            }
            plate {
                figure("Most trees in a run",all.mostTrees.formatted())
                figure("Most acorns in a run",all.mostAcorns.formatted())
                figure("Longest without a hit",all.clean > 0 ? Self.metres(all.clean) : "–")
            }
            plate {
                figure("Metres in all",Self.metres(all.metres))
                figure("Acorns in all",all.acorns.formatted())
                figure("Goals reached","\(all.reached.count) of \(Goal.all.count)")
                figure("Days played",all.days.formatted())
            }
        }
    }
    @ViewBuilder private var reset: some View {
        if figures.asking {
            VStack(spacing:readable(8)) {
                Text("Remove every record and start the goals again? Coats you have earned stay.")
                    .font(font(15,.semibold)).foregroundStyle(ivory).multilineTextAlignment(.center)
                    .fixedSize(horizontal:false,vertical:true)
                HStack(spacing:readable(12)) {
                    answer(.keep,"Keep them",nil)
                    answer(.eraseNow,"Remove",.destructive)
                }
            }
        } else if !figures.records.isEmpty {
            answer(.erase,"Reset records",nil)
        }
    }
    private func answer(_ control: Control, _ words: String, _ role: ButtonRole?) -> some View {
        Button(role:role) {session.press(control)} label: {
            Text(words).font(font(15,.semibold)).foregroundStyle(role == .destructive ? Color(red:1,green:0.55,blue:0.48) : ivory)
        }
        .quietStyle(tint:ivory).controlSize(.regular)
        .modifier(Ring(shown:figures.pointed == control,accent:accent,round:20))
        #if os(tvOS)
        .focused($focus,equals:control)
        #endif
    }
}

/// A control of the system answers each time its page is worked out, whether it has changed or not, and takes a
/// millisecond for it. So each compares for itself, and a tap reaches only the one that was tapped.
private struct Switch: View, Equatable {
    let name: String, on: Bool
    let path: ReferenceWritableKeyPath<Session,Bool>
    let session: Session
    let accent: Color
    nonisolated static func == (a: Self, b: Self) -> Bool {a.on == b.on && a.name == b.name}
    var body: some View {
        Toggle(name,isOn:Binding(get:{on},set:{[session,path] in session[keyPath:path] = $0})).tint(accent)
    }
}
private struct Choice<Value: Hashable & Sendable>: View, Equatable {
    let name: String, now: Value
    let path: ReferenceWritableKeyPath<Session,Value>
    let all: [(String,Value)]
    let session: Session
    nonisolated static func == (a: Self, b: Self) -> Bool {a.now == b.now && a.name == b.name}
    var body: some View {
        Picker(name,selection:Binding(get:{now},set:{[session,path] in session[keyPath:path] = $0})) {
            ForEach(all,id:\.1) {Text($0.0).tag($0.1)}
        }.pickerStyle(.segmented).labelsHidden()
    }
}

/// As high as what it holds, and never higher than there is room for. A scroll view alone takes all there is.
private struct Snug: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let whole = subviews[0].sizeThatFits(ProposedViewSize(width:proposal.width,height:nil))
        return CGSize(width:whole.width,height:min(whole.height,proposal.height ?? whole.height))
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews[0].place(at:bounds.origin,proposal:ProposedViewSize(bounds.size))
    }
}

/// Shows what keys or a controller point at.
struct Ring: ViewModifier {
    let shown: Bool
    let accent: Color
    let round: CGFloat
    func body(content: Content) -> some View {
        content.overlay {
            if shown {RoundedRectangle(cornerRadius:round,style:.continuous).strokeBorder(accent,lineWidth:3).allowsHitTesting(false)}
        }
    }
}

private extension View {
    /// A row that is a button and looks like a row. Apple TV has to show where the focus is.
    @ViewBuilder func plainRow() -> some View {
        #if os(tvOS)
        buttonStyle(.card)
        #else
        buttonStyle(.plain)
        #endif
    }
}
