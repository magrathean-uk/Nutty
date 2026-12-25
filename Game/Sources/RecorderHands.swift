import Foundation
import MetalKit
#if canImport(MetricKit) && !os(tvOS)
import MetricKit
#endif
#if os(iOS)
import UIKit

/// Sees every touch and takes none. It never recognises anything, so no button and no turn ever waits for it.
private final class Onlooker: UIGestureRecognizer, UIGestureRecognizerDelegate {
    var mark: (() -> Void)?, touch: ((Double,Double,Int) -> Void)?
    private var held: [ObjectIdentifier:CGPoint] = [:], turn = 0

    init() {
        super.init(target:nil,action:nil)
        cancelsTouchesInView = false
        delaysTouchesBegan = false
        delaysTouchesEnded = false
        requiresExclusiveTouchType = false
        delegate = self
    }
    override func canPrevent(_ other: UIGestureRecognizer) -> Bool {false}
    override func canBePrevented(by other: UIGestureRecognizer) -> Bool {false}
    func gestureRecognizer(_ one: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {true}
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let view else {return}
        for one in touches {
            let at = one.location(in:view)
            held[ObjectIdentifier(one)] = at
            touch?(Double(at.x/max(1,view.bounds.width)),Double(at.y/max(1,view.bounds.height)),held.count)
        }
        turn += 1
        guard held.count == 3 else {return}
        let now = turn
        DispatchQueue.main.asyncAfter(deadline:.now()+0.5) {[weak self] in
            // The same three are still there, and none has gone far.
            guard let self, self.turn == now, self.held.count == 3 else {return}
            self.mark?()
        }
    }
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        for one in touches {
            guard let from = held[ObjectIdentifier(one)] else {continue}
            let at = one.location(in:view)
            if hypot(at.x-from.x,at.y-from.y) > 40 {turn += 1}
        }
    }
    private func gone(_ touches: Set<UITouch>, _ event: UIEvent) {
        for one in touches {held[ObjectIdentifier(one)] = nil}
        turn += 1
        // A finger that the system takes away must not count for ever.
        if (event.allTouches ?? []).allSatisfy({$0.phase == .ended || $0.phase == .cancelled}) {
            held = [:]
            state = .failed
        }
    }
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {gone(touches,event)}
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {gone(touches,event)}
    override func reset() {held = [:]}
}
#endif

/// The touches for the journal, and the mark that the player sets by hand.
@MainActor
final class RecorderHands {
    private var mark: () -> Void = {}, touch: (Double,Double,Int) -> Void = {_,_,_ in}
    #if os(iOS)
    private let onlooker = Onlooker(), knock = UIImpactFeedbackGenerator(style:.heavy)
    #elseif os(macOS)
    private var keys: Any?
    #endif

    func watch(_ view: MTKView, mark: @escaping () -> Void, touch: @escaping (Double,Double,Int) -> Void) {
        (self.mark,self.touch) = (mark,touch)
        #if os(iOS)
        onlooker.mark = {[weak self] in self?.mark()}
        onlooker.touch = {[weak self] x,y,count in self?.touch(x,y,count)}
        #elseif os(macOS)
        keys = NSEvent.addLocalMonitorForEvents(matching:.keyDown) {[weak self] event in
            guard event.keyCode == 46, !event.isARepeat, event.modifierFlags.isDisjoint(with:[.command,.control,.option]) else {return event}
            self?.mark()
            return nil
        }
        #endif
        look(for:view)
    }
    /// The view may have come before its window. Asked again every second.
    func look(for view: MTKView) {
        #if os(iOS)
        if let window = view.window, onlooker.view !== window {window.addGestureRecognizer(onlooker)}
        #endif
    }
    func buzz() {
        #if os(iOS)
        knock.impactOccurred()
        #endif
    }
}

#if canImport(MetricKit) && !os(tvOS)
/// Hangs, crashes and too much writing, as the system saw them. It hands them over at a later start.
final class RecorderReports: NSObject, MXMetricManagerSubscriber {
    private let journal: Journal
    init(_ journal: Journal) {
        self.journal = journal
        super.init()
        MXMetricManager.shared.add(self)
    }
    private func keep(_ data: Data, _ kind: String, _ end: Date) {
        let name = "\(kind)-\(Int(end.timeIntervalSince1970))-\(abs(data.hashValue)%1000).json"
        journal.write(data,to:name)
        journal.write("report",at:CACurrentMediaTime(),["kind":kind,"file":name])
    }
    #if os(iOS)
    func didReceive(_ payloads: [MXMetricPayload]) {for one in payloads {keep(one.jsonRepresentation(),"metrics",one.timeStampEnd)}}
    #endif
    func didReceive(_ payloads: [MXDiagnosticPayload]) {for one in payloads {keep(one.jsonRepresentation(),"diagnostics",one.timeStampEnd)}}
}
#endif
