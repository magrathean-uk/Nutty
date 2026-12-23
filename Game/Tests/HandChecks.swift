import Foundation

/// Replay identical app-receipt times against different draw cadences.
/// The old policy used the last control for every tick in a draw. Count
/// how often that shortcut changes the result at marginal turns.
@main
struct HandChecks {
    typealias Source = RunRecord.Source
    typealias Reading = HandSteering.Reading

    static func edges() {
        var h = HandSteering()
        func expect(_ time:Double,_ value:Float,_ source:Source) {
            precondition(h.reading(at:time) == Reading(demand:value,source:source))
        }
        precondition(!h.key(13,down:true,at:0))
        h.key(123,down:true,at:0)
        h.pulse(1,at:0)
        h.begin()
        h.key(0,down:true,at:0.01)
        h.key(123,down:false,at:0.02)
        h.key(124,down:true,at:0.03)
        h.key(0,down:false,at:0.04)
        h.key(124,down:false,at:0.05)
        expect(0,-1,.keys)
        expect(0.02,-1,.keys)
        expect(0.029,-1,.keys)
        expect(0.03,0,.keys)
        expect(0.04,1,.keys)
        expect(0.05,0,.keys)
        h.key(2,down:true,at:0.051)
        h.drag(-3,at:0.052)
        h.drag(0,at:0.053)
        h.drag(nil,at:0.054)
        expect(0.051,1,.keys)
        expect(0.052,-1,.drag)
        expect(0.053,0,.drag)
        expect(0.054,1,.keys)
        h.stop()
        h.begin()
        expect(0.08,0,.keys)
        h.drag(1,at:0.10)
        h.drag(-1,at:0.10)
        h.drag(.nan,at:0.11)
        expect(0.099,0,.keys)
        expect(0.10,-1,.drag)
        expect(0.11,0,.keys)
        h.pulse(-1,at:1)
        h.pulse(1,at:1.22)
        expect(0.999,0,.keys)
        expect(1,-1,.remote)
        expect(1.219,-1,.remote)
        expect(1.22,1,.remote)
        expect(1.47,1,.remote)
        expect(1.22+0.26,0,.keys)
        h.pad(stick:0.8,dpad:-1,at:2.01)
        h.pad(stick:0.8,dpad:0.09,at:2.02)
        h.pad(stick:0.1,dpad:0,at:2.03)
        h.disconnect(at:2.04)
        expect(2,0,.keys)
        expect(2.01,-1,.controller)
        expect(2.02,0.8,.controller)
        expect(2.03,0,.controller)
        expect(2.04,0,.keys)
        // One push can arrive as a move command and as a stick value. Neither
        // order may turn a brief light push into a quarter second at full lock.
        h.pad(stick:0,dpad:0,at:2.10)
        h.pulse(1,at:2.11)
        h.pad(stick:0.3,dpad:0,at:2.12)
        h.pulse(1,at:2.13)
        h.pad(stick:0,dpad:0,at:2.17)
        expect(2.10,0,.controller)
        expect(2.11,1,.remote)
        expect(2.12,0.3,.controller)
        expect(2.169,0.3,.controller)
        expect(2.17,0,.controller)
        // The remote still steers while a connected controller rests.
        h.pulse(-1,at:2.2)
        expect(2.2,-1,.remote)
        expect(2.459,-1,.remote)
        expect(2.2+0.26,0,.controller)
        h.disconnect(at:2.5)
        expect(2.5,0,.keys)
        h.key(0,down:true,at:3)
        h.drag(1,at:3.01)
        h.stop(keepKeys:true)
        h.begin()
        expect(3.02,-1,.keys)
        h.stop()
        h.begin()
        expect(4,0,.keys)
        print("Press, release, short tap, opposing inputs, stick, pulse expiry, stick over pulse, pause and retry passed")
    }

    struct Change {
        let at: Double
        let amount: Float
        let key: UInt16
        func deliver(_ h: inout HandSteering, _ source: Source) {
            switch source {
            case .keys: h.key(key,down:amount != 0,at:at)
            case .controller: h.pad(stick:amount,dpad:0,at:at)
            case .drag: h.drag(amount == 0 ? nil : amount,at:at)
            case .remote: h.pulse(amount,at:at)
            case .tilt: preconditionFailure()
            }
        }
    }

    struct Attempt: Equatable {
        var climb = Climb()
        var input = [Reading]()
        var events = [Int:[Contact]]()
        var result: Int {
            if climb.phase == .impact {return climb.passed}
            return events.values.contains(where:{$0.contains(.scrape)}) ? 4 : 5
        }
    }

    static func play(_ changes:[Change],_ source:Source,_ schedule:[Int],late:Bool = false) -> Attempt {
        var h = HandSteering(), attempt = Attempt()
        attempt.climb.start()
        h.begin()
        var tick = 0, frame = 0, i = 0
        while attempt.climb.phase == .climbing {
            let end = tick+schedule[frame%schedule.count]
            let draw = Double(end)/120
            while i<changes.count && changes[i].at<=draw {
                changes[i].deliver(&h,source)
                i += 1
            }
            while tick<end && attempt.climb.phase == .climbing {
                tick += 1
                let r = h.reading(at:late ? draw : Double(tick)/120)
                attempt.input.append(r)
                let events = attempt.climb.step(steer:r.demand)
                if !events.isEmpty {attempt.events[tick] = events}
            }
            frame += 1
        }
        return attempt
    }

    struct Score {
        var attempts = 0, ticks = 0, changed = 0, results = 0, finishes = 0
        mutating func assess(_ truth:Attempt,_ fresh:Attempt,_ old:Attempt) {
            precondition(fresh == truth, "Draw schedule changed steering, contacts or final state")
            attempts += 1
            ticks += fresh.input.count
            if truth.input != old.input {changed += 1}
            if truth.result != old.result {results += 1}
            if truth.climb.phase != old.climb.phase {finishes += 1}
        }
    }

    static func main() {
        edges()
        let draws = [[2],[4],[2,1,3,1,6,2,5,2],[1,2,2,12,1,2]]
        var total = 0, tried = 0, changed = 0, verdict = 0, wins = 0
        for source:Source in [.keys,.drag,.controller,.remote] {
            var scores = [Score](repeating:Score(),count:draws.count)
            // Fractional tick arrivals, including turns that just scrape a root.
            let strengths:[Float] = source == .keys || source == .remote ? [1] : [0.36,0.54,0.75,1]
            for strength in strengths {
                for length in stride(from:32,through:95,by:3) {
                    for reversal in stride(from:94,through:174,by:10) {
                        var stream = [Change]()
                        for (start,span,side) in [(120,length,-1),(390,reversal,1),(1050,reversal,-1)] {
                            let code: UInt16 = side<0 ? 123 : 124
                            let t = Double(start)+0.25
                            if source == .remote {
                                // A remote can repeat before the previous pulse expires.
                                // Vary the last repeat so each length is distinct.
                                let last = span-28
                                let repeats = Array(stride(from:0,to:last,by:28))+[last]
                                for delay in repeats {
                                    stream.append(Change(at:(t+Double(delay))/120,amount:Float(side),key:code))
                                }
                            } else {
                                stream.append(Change(at:t/120,amount:strength*Float(side),key:code))
                                stream.append(Change(at:(t+Double(span))/120,amount:0,key:code))
                            }
                        }
                        let truth = play(stream,source,[1])
                        for i in draws.indices {
                            let fresh = play(stream,source,draws[i])
                            let old = play(stream,source,draws[i],late:true)
                            scores[i].assess(truth,fresh,old)
                        }
                    }
                }
            }
            for (i,s) in scores.enumerated() {
                print(source.rawValue,draws[i],"matched",s.attempts,"ticks",s.ticks,
                      "frame-held differences",s.changed,"outcomes",s.results,"finish flips",s.finishes)
                total += s.ticks
                tried += s.attempts
                changed += s.changed
                verdict += s.results
                wins += s.finishes
            }
        }
        print(tried,"trials",total,"ticks. All matched the one-tick schedule.")
        print("Frame-held differences",changed,"outcomes",verdict,"finish flips",wins)
        precondition(tried == 7920 && changed>0 && verdict>0 && wins>0)
    }
}
