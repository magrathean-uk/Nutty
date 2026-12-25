import Foundation

/// The one list of what a late or warm phone goes without: the order, that only one thing goes at a time, that it comes
/// back in the other order, and that nothing swings. Tools/thrift.sh builds it with the policies alone.
@main
struct ThriftChecks {
    static func main() {
        var bad = 0
        func check(_ good: Bool, _ what: String) {print(good ? "ok    " : "FAILED",what);if !good {bad += 1}}
        func gone(_ t: Thrift) -> [Thrift.Step] {Thrift.Step.allCases.filter {t.gone($0)}}
        func run(_ t: inout Thrift, _ seconds: Int, late: Int = 0, load: Double = 0.4, heat: Int = 0, covered: Bool = true) {
            for _ in 0..<seconds {
                t.second(frames:60,late:late,load:load,heat:heat)
                for _ in 0..<60 {t.move(1/60.0,covered:covered)}
            }
        }
        var t = Thrift()
        run(&t,300)
        check(gone(t).isEmpty,"calm keeps everything")
        for _ in 0..<40 {run(&t,1,late:30);run(&t,2)}
        check(gone(t).isEmpty,"single bad seconds change nothing")
        var order = [Int](), before = 0, most = 0
        for second in 0..<20 {
            run(&t,1,late:30)
            let now = gone(t).count
            if now != before {order.append(second);most = max(most,now-before)}
            before = now
        }
        check(gone(t) == Thrift.Step.allCases && most == 1,"lasting trouble takes them one after another, at seconds \(order)")
        // Calm again: the last one first.
        var back = [[Thrift.Step]]()
        for _ in 0..<120 {run(&t,1);if back.last != gone(t) {back.append(gone(t))}}
        check(back.map(\.count) == [4,3,2,1,0] && back[1] == [.rays,.relief,.finery],"calm brings them back, the last one first: \(back.map(\.count))")
        // Only half of it is needed: what is left alone stays.
        t = Thrift()
        for _ in 0..<60 {run(&t,1,late:t.gone(.rays) ? 0 : 30,load:0.8)}
        check(gone(t) == [.rays],"what helps is enough")
        t = Thrift()
        run(&t,10,heat:1)
        check(gone(t) == [.rays] && t.relief.plenty == 1 && t.finery.plenty == 1 && t.sampling.samples == 4,"a warm phone only follows fewer rays")
        run(&t,3,heat:2)
        check(gone(t).count == 4 && t.rays.step == 0,"a hot one gives all of it")
        run(&t,600,heat:2)
        check(gone(t).count == 4 && t.relief.plenty == 0,"and gets nothing back while it is hot")
        run(&t,300,covered:false)
        check(t.sampling.samples == 2,"samples wait for a moment that hides them")
        // The worst case: in time only without the last thing.
        t = Thrift()
        var changes = 0, was = 0
        for second in 0..<3600 {
            run(&t,1,late:t.gone(.samples) ? 0 : 30,covered:second%12 == 0)
            let now = gone(t).count
            if now != was {changes += 1;was = now}
        }
        check(changes <= 24,"it does not swing: \(changes) changes in an hour")
        print(bad == 0 ? "thrift checks passed" : "FAILED: \(bad)")
        exit(bad == 0 ? 0 : 1)
    }
}
