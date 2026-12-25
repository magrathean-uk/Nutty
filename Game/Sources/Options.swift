import Foundation

/// Whatever can be pressed or changed outside the climb. One list serves the keys of a Mac and a game
/// controller, which have no pointer. A finger, VoiceOver and the Apple TV remote reach the same views.
enum Control: Hashable {
    case start, practise, options
    case pace, view, grip, bright, steering, rate, counter, coats, records, back
    case coat(Coat)
    case erase, keep, eraseNow
}

/// What Options shows. Nil on the session means that it is closed.
enum OptionsPage {case all, coats, records}

/// The result screen. It is made when a run ends and stays through any practice.
struct RunResult: Equatable {
    let metres: Float, best: Float
    let trees, acorns: Int
    let record: Bool
    let tempo: Tempo
    let mishap: Mishap?
    let goal: Goal.News?
    /// A coat that the acorns of this run have earned.
    let coat: Coat?
    /// How the latest try at the branch went.
    var practice: Bool?

    /// The result screen is built with this one while the game loads, so that everything in it has been drawn once: the
    /// first picture of the bark alone holds an iPhone up for a third of a second. Whoever does not steer soon runs out of
    /// hearts. It takes a moment, so ask for it away from the main thread.
    static let example: RunResult = {
        var run = Ascent(.endless,seed:1), track = Track()
        run.start()
        for _ in 0..<20_000 where run.phase == .climbing {
            _ = run.step(steer:0)
            track.note(run)
        }
        return RunResult(metres:123.4,best:567.8,trees:2,acorns:90,record:false,tempo:.standard,mishap:Mishap(run,track:track),
                         goal:Goal.News(words:"Climb",done:false,have:1,of:2,next:nil),coat:nil,practice:nil)
    }()
}

extension Tempo {
    var name: String {
        switch self {
        case .easy: "Easy"
        case .standard: "Standard"
        case .hard: "Hard"
        }
    }
}

extension Session {
    /// Tilt or drag is a choice only on a phone that can tilt and has no controller.
    var steeringChoice: Bool {
        #if os(iOS) || PANEL_CHECK
        return tiltAvailable && !controllerReady
        #else
        return false
        #endif
    }
    var counterChoice: Bool {
        #if targetEnvironment(simulator)
        return false
        #else
        return true
        #endif
    }
    /// The practice oak is dry for ever.
    var gripChoice: Bool {kind == .endless}
    /// The pace belongs to a whole run, so it is not offered in the middle of one.
    var paceChoice: Bool {kind == .endless && phase != .paused}

    /// In the order in which they stand on the screen.
    var controls: [Control] {
        guard phase != .climbing, loaded, failure == nil else {return []}
        switch page {
        case nil: return [.start]+(canPractise ? [.practise] : [])+[.options]
        case .all:
            return (paceChoice ? [.pace] : [])+[.view]+(gripChoice ? [.grip] : [])+(brightDisplay ? [.bright] : [])+(steeringChoice ? [.steering] : [])+(fastDisplay ? [.rate] : [])
                + (counterChoice ? [.counter] : [])+[.coats,.records,.back]
        case .coats: return Coat.allCases.map(Control.coat)+[.back]
        case .records: return (asking ? [.keep,.eraseNow] : records.isEmpty ? [] : [.erase])+[.back]
        }
    }
    func open(_ page: OptionsPage?) {
        asking = false
        self.page = page
        if pointed != nil {pointed = controls.first}
    }
    /// One step back: out of a page, and then out of Options.
    func back() {
        if asking {
            asking = false
            if pointed != nil {pointed = .erase}
        } else if page == .coats || page == .records {
            let from = page
            open(.all)
            if pointed != nil {pointed = from == .coats ? .coats : .records}
        } else if page == .all {
            open(nil)
            if pointed != nil {pointed = .options}
        }
    }
    /// Up is -1 and down is 1. The first step only shows where one is.
    func point(_ way: Int) {
        let all = controls
        guard !all.isEmpty else {return}
        guard let at = pointed.flatMap(all.firstIndex) else {pointed = all.first;return}
        pointed = all[min(all.count-1,max(0,at+way))]
    }
    /// Left is -1 and right is 1, on whatever has more than one setting.
    func change(_ way: Int) {
        switch pointed {
        case .pace:
            let all = Tempo.allCases
            tempo = all[min(all.count-1,max(0,all.firstIndex(of:tempo)!+way))]
        case .view: behind = way > 0
        case .grip: weatherGrip = way > 0
        case .bright: brightHighlights = way > 0
        case .steering: dragOnly = way > 0
        case .rate: highRate = way > 0
        case .counter: telemetry = way > 0
        case .coat: point(way)
        default: break
        }
    }
    func press(_ control: Control) {
        switch control {
        case .start: action()
        case .practise: practise()
        case .options: open(.all)
        case .pace:
            let all = Tempo.allCases
            tempo = all[(all.firstIndex(of:tempo)!+1)%all.count]
        case .view: behind.toggle()
        case .grip: weatherGrip.toggle()
        case .bright: brightHighlights.toggle()
        case .steering: dragOnly.toggle()
        case .rate: highRate.toggle()
        case .counter: telemetry.toggle()
        case .coats: open(.coats)
        case .records: open(.records)
        case .back: back()
        case .coat(let one): if one.price <= records.purse {coat = one}
        case .erase:
            asking = true
            if pointed != nil {pointed = .keep}
        case .keep: back()
        case .eraseNow:
            eraseRecords()
            asking = false
            if pointed != nil {pointed = .back}
        }
    }
}
