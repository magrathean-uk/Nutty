import Foundation

/// One interval's error is the absolute difference between the advance of
/// the drawn pose and the time from one presentation to the next, in ms.
/// Presentation times are evidence only. The game cannot see them in advance.
@main
struct PoseTimingChecks {
    struct Spread {
        var base = [Double](), aligned = [Double]()
        mutating func add(_ gap:Double,_ before:Double,_ after:Double) {
            base.append(1000*abs(gap-before/120))
            aligned.append(1000*abs(gap-after/120))
        }
        func report(_ name:String) {
            for (key,v) in [("raw",base),("aligned",aligned)] {
                guard !v.isEmpty else {continue}
                let a=v.sorted()
                func q(_ n:Double) -> Double {a[Int(ceil(n*Double(a.count)))-1]}
                let rms = sqrt(a.reduce(0){$0+$1*$1}/Double(a.count))
                print(String(format:"%@ %@ %d p50 %.5f p95 %.5f p99 %.5f max %.5f RMS %.5f",
                             name,key,a.count,q(0.5),q(0.95),q(0.99),a.last!,rms))
            }
        }
    }

    /// The frame clock of the phone. Work begins 0.3 to 4 ms after a slot opens, and now and then so late
    /// that one or two slots are lost.
    static func slots() {
        for hz in [30,60,80,120] {
            var clock = FrameSlots(), last = 0.0, lastBegan = 0.0, worst = 0.0, rough = 0.0
            let period = 1/Double(hz)
            var slot = 0
            for i in 1...20000 {
                slot += i%997 == 0 ? 3 : i%331 == 0 ? 2 : 1
                let opened = 50+Double(slot)*period, luck = 0.5+0.5*sin(Double(i)*1.731)*sin(Double(i)*0.37)
                let began = opened+0.0003+0.0037*luck
                let moment = clock.moment(opened:opened,closes:opened+period,now:began)
                precondition(moment <= began && moment > last)
                if i > 1 {
                    // As many slots pass in the picture as on the display.
                    let gap = i%997 == 0 ? 3.0 : i%331 == 0 ? 2.0 : 1.0
                    worst = max(worst,abs(moment-last-gap*period))
                    rough = max(rough,abs(began-lastBegan-gap*period))
                }
                (last,lastBegan) = (moment,began)
            }
            print(String(format:"Frame clock %d Hz: worst step off by %.4f ms, %.2f ms without it",hz,worst*1000,rough*1000))
            precondition(worst < 1e-6 && rough > 0.002)
        }
        // The callback itself comes too late for its slot, and the next one right behind it.
        var clock = FrameSlots()
        let p = 1/60.0
        _ = clock.moment(opened:10,closes:10+p,now:10.001)
        let late = clock.moment(opened:10+p,closes:10+2*p,now:10+2*p+0.004)
        precondition(abs(late-(10+2*p)) < 1e-9)
        var last = late
        for i in 0..<60 {
            let opened = 10+Double(2+i)*p, next = clock.moment(opened:opened,closes:opened+p,now:opened+0.005)
            precondition(next-last > 0.89*p && next-last < 1.01*p)
            last = next
        }
        precondition(abs(last-(10+61*p)) < 0.01*p,"It does not find back to its slot")
        // Nonsense from the system, and a rest of a minute.
        for (opened,closes) in [(Double.nan,1.0),(5,5),(5,4),(0,100)] {
            precondition(clock.moment(opened:opened,closes:closes,now:70) == 70)
        }
        precondition(clock.moment(opened:130,closes:130+p,now:130.002) == 130)
    }

    static func synthetic() {
        // Perfect delivery of frames but noisy start times. A callback can
        // be early or late. The pose can never borrow from a future step.
        for hz in [60,120] {
            var clock = PoseTiming(), bypass = PoseTiming()
            var last = 0.0, lastRaw = 0.0, errors = Spread()
            let hardware = Double(hz)
            for i in 1...12000 {
                let due = Double(i)/hardware
                let noise = 0.00018*sin(Double(i)*1.731)+0.00043*sin(Double(i)*0.2)
                let time = due+0.0038+noise
                let stamp = time*120
                let index = Int(stamp)
                let raw = Float(stamp-Double(index))
                let value = clock.blend(step:index+1,raw:raw,drawn:time,target:due+0.025)
                precondition(bypass.blend(step:index+1,raw:raw,drawn:time,target:nil)==raw)
                precondition((0...1).contains(value) && abs(value-raw)<0.226)
                let at = Double(index)+Double(value)
                precondition(at>last)
                if i>1 {errors.add(1/hardware,stamp-lastRaw,at-last)}
                last = at
                lastRaw = stamp
            }
            errors.report("Synthetic \(hz) Hz")
            precondition(errors.aligned.reduce(0,+) < 0.2*errors.base.reduce(0,+))
        }
        // Very short intervals, repeated estimates, large gaps, bad clocks
        // and a restart. No path may reverse, skip ahead or retain old bias.
        var clock = PoseTiming()
        var at = 100.0, previous = 0.0
        for i in 0..<24000 {
            at += [0.002,0.0005,0.004,0.006,0.009,0.017,0.084,0.012][i%8]
            let target:Double?
            switch i%19 {
            case 0: target = .nan
            case 1: target = nil
            case 2: target = .infinity
            case 3: target = at-0.01
            case 4: target = at+1.0
            default: target = (at*120).rounded()/120+0.03
            }
            let tick = 120*(at-100)
            let base = Int(tick)
            let raw = Float(tick-Double(base))
            let value = clock.blend(step:base+1,raw:raw,drawn:at,target:target)
            let t = Double(base)+Double(value)
            precondition((0...1).contains(value) && abs(value-raw)<0.226 && t>previous)
            previous = t
        }
        precondition(clock.blend(step:0,raw:0,drawn:at,target:at+0.02)==0)
        precondition(clock.blend(step:1,raw:0.36,drawn:at+0.01,target:at+0.035)==0.36)
        print("Passed 48000 pose clock checks and restart")
    }

    struct Frame {
        let time, raw, adjusted:Double
        let run:Int
    }

    /// Supply an independently verified mixed capture. Read CSV on stdin
    /// so a compressed trace need never be expanded on disk.
    static func examine(_ path: String) throws {
        let report = try String(contentsOfFile:path,encoding:.utf8)
        precondition(report.hasPrefix("COMPLETE\n") && report.contains("scenario mixed,"))
        let header = report.split(separator:"\n").map { $0.split(separator:" ") }
        let duration = header.first { $0.first=="requested" }!
        let hz = Double(duration[4])!
        let due = Double(header.first { $0.first=="first_due_s" }![1].dropLast())!
        let minTime = due-0.5/hz, maxTime = minTime+Double(duration[1])!
        let fields = readLine()!.split(separator:",")
        let live = fields.count==22
        precondition(fields.count==20 || live)
        precondition(fields[5]=="tick" && fields[17]=="link_presentation_s")
        if live { precondition(fields[20]=="simulation_step" && fields[21]=="unadjusted_tick") }
        var all = Spread(), steady = Spread(), near = Spread()
        var last:Frame?, phase = PoseTiming(), run = -1, initial = -1
        var shifts=0, sum = 0.0, peak = 0.0, checked=0
        var position = -1.0
        while let record = readLine() {
            let r = record.split(separator:",",omittingEmptySubsequences:false)
            precondition(r.count == fields.count)
            let number = Int(r[4])!, time = Double(r[2]) ?? 0
            if number != run {
                if initial<0 {initial=number}
                last = nil
                phase = PoseTiming()
                run = number
                position = -1
            }
            let end = [1500,1518,328,1500][(number-1)%4]
            let tick = Double(r[5])!
            let raw = live ? Double(r[21])! : tick
            // Earlier traces predate the step column. Interpolated ticks
            // from inside a step identify that step without a second clock.
            let step = live ? Int(r[20])! : (raw==0 ? 0 : min(end,Int(raw)+1))
            let base = Double(max(0,step-1))
            precondition(raw>=base && raw<=Double(step))
            let fraction = phase.blend(step:step,raw:Float(raw-base),
                                       drawn:Double(r[14])!,target:Double(r[17]))
            let simulated = step==end ? raw : base+Double(fraction)
            let aligned = live ? tick : simulated
            if live && number>initial {
                // The first run is already in progress when capture starts.
                precondition(abs(simulated-aligned)<0.000001)
                checked += 1
            }
            precondition(aligned>=position && abs(aligned-raw)<=0.225001)
            position = aligned
            guard time>=minTime && time<maxTime && step>0 && step<end else {continue}
            let shift = (aligned-raw)*1000/120
            shifts += 1
            sum += shift
            peak = max(peak,abs(shift))
            if let previous=last, previous.run==run, time>previous.time {
                let gap = time-previous.time, a=raw-previous.raw, b=aligned-previous.adjusted
                all.add(gap,a,b)
                if abs(gap*hz-1)<=0.05 {steady.add(gap,a,b)}
                if r[9]=="1" {near.add(gap,a,b)}
            }
            last=Frame(time:time,raw:raw,adjusted:aligned,run:run)
        }
        precondition(shifts>0 && !all.base.isEmpty)
        print(live ? "Recorded poses" : "Reconstructed proposal",Int(hz),"Hz, checked",checked,
              "observed",shifts,"mean shift ms",sum/Double(shifts),"largest absolute shift ms",peak)
        all.report("All")
        near.report("Near")
        steady.report("Regular")
    }

    static func main() throws {
        slots()
        if CommandLine.arguments.count == 2 {try examine(CommandLine.arguments[1])}
        else {synthetic()}
    }
}
