import Foundation

/// Starting at ground level, keep distinct reachable headings after each
/// clean pass. Release the controls at the next danger. If the squirrel
/// would hit, inspect the actual bough during the final decision window.
/// This is deliberately separate from the sweep over moving starts.
enum RouteChecks {
    struct Entry {
        var run: Climb
        var pulses: [Int]
    }
    struct Sample {
        let entry, pulse: Int
        let error: Float
    }
    typealias Section = LineChecks.Section
    typealias Pulse = LineChecks.Pulse
    static let limbs = Course.limbs + Course.sideLimbs

    /// Use only paths attained by a full-scale pulse after a 12-tick lag.
    /// To be a candidate, the heading must settle before the bough arrives.
    static func following(_ group:[Entry], _ s:Section, _ pulses:[Pulse]) -> [Entry] {
        let before = s.enter - LineChecks.lag, after = s.exit - LineChecks.lag
        let gaps = LineChecks.gaps(s.towards)
        var candidates = [Int:Sample]()
        let bin = Float.pi/36
        for (id,e) in group.enumerated() {
            for (p,motion) in pulses.enumerated() where motion.settled <= before {
                let finish = Climb.wrap(e.run.angle + motion.angle[after])
                guard gaps.contains(where:{$0.contains(finish,inset:LineChecks.margin)}) else {continue}
                let index = Int((finish/bin).rounded())
                let key = (index+72)%72, error = abs(finish-bin*Float(index))
                if error < (candidates[key]?.error ?? 1) {
                    candidates[key] = Sample(entry:id,pulse:p,error:error)
                }
            }
        }
        return candidates.keys.sorted().map { key in
            let sample = candidates[key]!
            var entry = group[sample.entry]
            entry.pulses.append(sample.pulse)
            let pulse = pulses[sample.pulse]
            for t in 0..<s.exit {
                let steer = t<LineChecks.lag ? 0 : pulse.demand[t-LineChecks.lag]
                let result = entry.run.step(steer:steer)
                precondition(!result.contains(.scrape) && entry.run.phase == .climbing)
            }
            precondition(abs(entry.run.angularVelocity)<0.0001)
            return entry
        }
    }

    /// Measure the encoded luma difference three pixels across the edge.
    /// Sample every exposed horizontal and vertical edge in the marked
    /// region. Keep the value descriptive. It is no human contrast test.
    static func contrast(_ mask:[UInt8],_ colour:[UInt8],_ label:UInt8,
                         _ w:Int,_ h:Int) -> (samples:Int,mean:Double,strong:Int) {
        var n = 0, sum = 0, strong = 0
        func inside(_ p:Int) -> Bool {mask[p*4+3] == label}
        func luma(_ p:Int) -> Int {
            let i = p*4
            return (54*Int(colour[i+2])+183*Int(colour[i+1])+19*Int(colour[i])) >> 8
        }
        func test(_ a:Int,_ stride:Int) {
            if inside(a+stride) || !inside(a-stride) || inside(a+2*stride) {return}
            let change = abs(luma(a-stride)-luma(a+2*stride))
            n += 1
            sum += change
            if change>=20 {strong += 1}
        }
        for y in (h*14/100+2)..<(h-2) {
            for p in (y*w+2)..<((y+1)*w-2) where inside(p) {
                test(p,1); test(p,-1); test(p,w); test(p,-w)
            }
        }
        return (n,Double(sum)/Double(max(1,n)),strong)
    }

    static func check(_ folder:URL,_ w:Int,_ h:Int,_ pulses:[Pulse],
                      render:(ViewPose,Bool) throws -> [UInt8]) throws {
        var ground = Climb()
        ground.start()
        var group = [Entry(run:ground,pulses:[])]
        var csv = "gate,route,pulses,release_tick,heading_deg,outcome,branch,latest_hand_tick,min_area,min_span,min_area_tick,weak_frames,min_edge_delta,edges,edges_delta_20\n"
        var frames = "gate,route,branch,tick,component,span_x,span_y,mean_edge_delta,edges,edges_delta_20\n"
        let size = w*h, window = 132
        var tested = 0, weak = 0, marked = Set<Int>()
        for gate in Course.limbs.indices {
            let section = Section(gate)
            var hits = 0, grazes = 0, smallest = size, worst = 255.0
            let first = weak
            for (id,entry) in group.enumerated() {
                precondition(Int((entry.run.elapsed*120).rounded()) == section.release)
                precondition(entry.run.passed == gate)
                let path = entry.pulses.map {String($0%2==0 ? -($0/2) : ($0/2))}.joined(separator:"/")
                let theta = Climb.wrap(entry.run.angle)
                let deg = theta*180/Float.pi
                csv += "\(gate+1),\(id),\(path),\(section.release),\(deg),"
                var neutral = entry.run
                var brushed = false
                for _ in 0..<section.exit {
                    if neutral.step(steer:0).contains(.scrape) {brushed = true}
                }
                guard neutral.phase == .impact else {
                    if brushed {grazes += 1}
                    csv += (brushed ? "scrape" : "clean") + String(repeating:",",count:9) + "\n"
                    continue
                }
                hits += 1
                let candidates = limbs.indices.filter {
                    let b = limbs[$0]
                    return b.height == Course.limbs[gate].height &&
                        abs(Climb.wrap(b.angle-theta)) < b.halfWidth+Climb.Tuning.bodyHalfWidth
                }
                precondition(candidates.count == 1 && !brushed)
                let branch = candidates[0]+1
                marked.insert(branch)
                let answers = LineChecks.search(section,.init(run:entry.run,courseRotation:0),0,pulses)
                let last = answers.compactMap({$0?.wait}).max()!
                precondition(last >= window)
                var run = entry.run
                var minArea = size, minSpan = max(w,h), areaTick = 0, fails = 0
                var minEdge = 255.0, totalEdges = 0, strongEdges = 0
                for t in 0...last {
                    if t >= last-window && (last-t).isMultiple(of:2) {
                        let pose = ViewPose(run:run)
                        let ids = try render(pose,true)
                        let rgb = try render(pose,false)
                        let (_,area,x,y) = VisibilityChecks.coverage(ids,UInt8(branch),w,h)
                        let (samples,mean,strong) = contrast(ids,rgb,UInt8(branch),w,h)
                        let tick = section.release+t
                        frames += "\(gate+1),\(id),\(branch),\(tick),\(area),\(x),\(y),\(mean),\(samples),\(strong)\n"
                        tested += 1
                        if area < minArea {minArea=area;areaTick=tick}
                        minSpan = min(minSpan,x,y)
                        minEdge = min(minEdge,mean)
                        totalEdges += samples
                        strongEdges += strong
                        if area < size/1000 || min(x,y)<min(w,h)/22 {fails += 1}
                    }
                    if t<last {_ = run.step(steer:0)}
                }
                smallest = min(smallest,minArea)
                worst = min(worst,minEdge)
                weak += fails
                csv += "impact,\(branch),\(section.release+last),\(minArea),\(minSpan),\(areaTick),\(fails),\(minEdge),\(totalEdges),\(strongEdges)\n"
            }
            print("Gate",gate+1,"headings",group.count,"hits",hits,"scrapes",grazes,"small frames",weak-first,
                  "least connected pixels",smallest,"weakest mean edge",String(format:"%.2f",worst))
            if gate < Course.limbs.count-1 {group = following(group,section,pulses)}
        }
        print("Covered bough IDs",marked.sorted(),"total paired frames",tested,"below size threshold",weak)
        try csv.write(to:folder.appendingPathComponent("routes.csv"),atomically:true,encoding:.utf8)
        try frames.write(to:folder.appendingPathComponent("decisions.csv"),atomically:true,encoding:.utf8)
        precondition(marked.count>=6 && tested>500 && weak==0, "A late route needs inspection")
    }
}
