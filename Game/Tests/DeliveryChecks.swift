import Foundation

/// Given a verified mixed audit, replay the three routes. Compare the
/// recorded camera height in every command buffer with the route at the
/// reported fractional tick. Events come from the simulation, never from
/// an assumed number of frames per climb.
@main
struct DeliveryChecks {
    enum Kind:String, CaseIterable {
        case turn, release, grip, scrape, clear, impact, finish
    }

    struct Mark {
        let tick:Int
        let kind:Kind
    }

    struct Route {
        var height:[Float] = [0]
        var events = [Mark]()

        init(_ path:AuditScenario.Path) {
            var run = Climb(), demand:Float = 0
            run.start()
            for tick in 0..<path.terminalTick {
                let next = path.steer(tick)
                if next != demand {
                    events.append(Mark(tick:tick+1,kind:next == 0 ? .release : .turn))
                    demand = next
                }
                for contact in run.step(steer:next) {
                    let k:Kind
                    switch contact {
                    case .left,.right,.hind:k = .grip
                    case .collision:k = .impact
                    case .clear:k = .clear
                    case .finish:k = .finish
                    case .scrape:k = .scrape
                    }
                    events.append(Mark(tick:tick+1,kind:k))
                }
                height.append(run.height)
            }
            let grazes = events.filter { $0.kind == .scrape }.count
            precondition(path.matches(tick:run.ticks,grazes:grazes,phase:run.phase))
        }

        func metres(_ tick:Double) -> Float {
            let a = Int(tick), b = min(height.count-1,a+1)
            return height[a]+(height[b]-height[a])*Float(tick-Double(a))
        }
    }

    struct Samples {
        var values = [Double]()
        var unseen = 0
        func report(_ name:String) {
            let sorted = values.sorted()
            func percentile(_ q:Double) -> String {
                guard !sorted.isEmpty else {return "none"}
                return String(format:"%.3f",sorted[Int(ceil(q*Double(sorted.count)))-1])
            }
            print(name,"n",sorted.count,"unseen",unseen,"p50",percentile(0.5),
                  "p95",percentile(0.95),"p99",percentile(0.99),"max",percentile(1))
        }
    }

    /// Time from the step deadline to the first presentation reaching or
    /// passing that tick. A turn can start to blend earlier. This measures
    /// neither delivery of physical input nor audio output or scan-out.
    struct Track {
        let window: Range<Double>
        var samples = [Kind:Samples]()
        var marks = [Mark]()
        var start = 0.0
        var next = 0
        mutating func begin(_ events:[Mark], at origin:Double) {
            finish()
            marks = events
            start = origin
            next = 0
        }
        mutating func show(_ tick:Double, at stamp:Double) {
            while next < marks.count && Double(marks[next].tick) <= tick {
                let event = marks[next]
                let deadline = start+Double(event.tick)/120
                if window.contains(deadline) {
                    precondition(stamp >= deadline)
                    samples[event.kind,default:Samples()].values.append(1000*(stamp-deadline))
                }
                next += 1
            }
        }
        mutating func finish() {
            for event in marks.dropFirst(next) where window.contains(start+Double(event.tick)/120) {
                samples[event.kind,default:Samples()].unseen += 1
            }
            next = marks.count
        }
    }

    static func synthetic() {
        let clean = Route(.clean), brush = Route(.graze), hit = Route(.impact)
        precondition(clean.height.last == 18 && brush.height.last == 18 && hit.height.last! < 3.6)
        precondition(clean.events.filter { $0.kind == .turn }.map(\.tick) == [121,391,1051])
        precondition(clean.events.filter { $0.kind == .release }.map(\.tick) == [206,548,1208])
        var track = Track(window:9..<12)
        track.begin([Mark(tick:120,kind:.turn),Mark(tick:125,kind:.grip),
                     Mark(tick:130,kind:.impact),Mark(tick:240,kind:.clear)],at:10)
        track.show(119.9,at:11.01)
        precondition(track.samples.isEmpty)
        track.show(126,at:11.07)
        track.show(126,at:11.09)
        track.finish()
        precondition(track.samples[.turn]!.values.count == 1)
        precondition(abs(track.samples[.turn]!.values.first!-70)<0.00001)
        precondition(track.samples[.grip]!.values.count == 1)
        precondition(track.samples[.impact]!.unseen == 1 && track.samples[.clear] == nil)
        print("Verified scripted routes, fractional progress, skipped frames and terminal omissions")
    }

    static func main() throws {
        guard CommandLine.arguments.count == 2 else {synthetic();return}
        let summary = try String(contentsOfFile:CommandLine.arguments[1],encoding:.utf8)
        precondition(summary.hasPrefix("COMPLETE\n") && summary.contains("scenario mixed,"))
        let lines = summary.split(separator:"\n").map { $0.split(separator:" ") }
        let request = lines.first { $0.first == "requested" }!
        let duration = Double(request[1])!, hz = Double(request[4])!
        let first = Double(lines.first { $0.first == "first_due_s" }![1].dropLast())!-0.5/hz
        let last = first+duration
        // Exclude the in-progress first climb and the last 100 ms of
        // event deadlines. Keep the presentation tail to resolve those
        // already due, including a missing final frame at a retry.
        var track = Track(window:first..<(last-0.1))
        var climb = 0, checked = 0, completeStarts = 0
        var worst:Float = 0, epochError = 0.0
        var near = Samples(), progress = Samples()
        var prior:(time:Double, height:Double)?
        let routes:[AuditScenario.Path:Route] = [.clean:Route(.clean),.graze:Route(.graze),.impact:Route(.impact)]
        let fields = readLine()!.split(separator:",")
        precondition((fields.count==22 || fields.count==20) && fields[15]=="metres")
        while let line = readLine() {
            let r = line.split(separator:",",omittingEmptySubsequences:false)
            precondition(r.count == fields.count)
            let id = Int(r[4])!, tick = Double(r[5])!, height = Float(r[15])!
            let path = AuditScenario.mixed.path(id), route = routes[path]!
            let drawn = Double(r[14])!
            if climb != id {
                if climb > 0 {
                    precondition(tick==0)
                    track.begin(route.events,at:drawn)
                    completeStarts += 1
                }
                prior = nil
                climb = id
            }
            let delta = abs(route.metres(tick)-height)
            precondition(delta<0.00001,"Logged height diverged from the replay")
            checked += 1
            worst = max(worst,delta)
            let raw = fields.count==22 ? Double(r[21])! : tick
            if completeStarts>0 && raw>0 && raw<Double(path.terminalTick) {
                // Detect any pause, capped catch-up or lost step before
                // using elapsed time to compute deadlines.
                let origin = drawn-(raw+1)/120
                epochError = max(epochError,abs(origin-track.start))
            }
            guard let stamp = Double(r[2]), stamp>0 else {continue}
            if completeStarts>0 {track.show(tick,at:stamp)}
            if let old = prior, old.time>=first && stamp<last && stamp>old.time {
                let advance = 1000*(Double(height)-old.height)
                precondition(advance >= -0.01)
                progress.values.append(advance)
                if r[9]=="1" {near.values.append(advance)}
            }
            prior = (stamp,Double(height))
        }
        track.finish()
        precondition(checked>0 && !progress.values.isEmpty)
        print("Replayed heights",checked,"max error mm",Double(worst)*1000)
        progress.report("Advance_mm")
        near.report("Near_mm")
        print("Observed starts after first",completeStarts,"max clock deviation ms",1000*epochError)
        guard epochError < 0.00001 else {
            print("Event delays unavailable where the physics clock changed")
            return
        }
        for kind in Kind.allCases {
            (track.samples[kind] ?? Samples()).report(kind.rawValue+"_ms")
        }
    }
}
