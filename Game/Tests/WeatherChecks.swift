import Foundation

/// The year, the slippery places and the gusts, and whether every tree can still be climbed in them:
///   swiftc -O -swift-version 6 -parse-as-library Sources/{World,Climb,Ascent,Season,Forest}.swift Tests/WeatherChecks.swift -o <out> && <out> [woods] [stretches in each]

struct Findings: Sendable {
    var checks = 0, failed = 0, lines: [String] = []
    var runs = 0, careful = 0, grazed = 0, skids = 0, trees = 0, boosted = 0
    mutating func expect(_ right: Bool, _ what: @autoclosure () -> String) {
        checks += 1
        if right {return}
        failed += 1
        if lines.count < 8 {lines.append(what())}
    }
    mutating func add(_ o: Findings) {
        checks += o.checks; failed += o.failed; lines += o.lines
        runs += o.runs; careful += o.careful; grazed += o.grazed; skids += o.skids; boosted += o.boosted; trees += o.trees
    }
}

/// Somebody who reacts as late as the rules allow and knows how far a turn runs on here: it holds still
/// until then, turns at full tilt to the nearest opening and lets go in time to stop there.
struct Learner {
    let reaction: Int
    private var row = 0, seen = 0
    private var target: Float?
    private var settled = false
    /// Goes on turning when the ice ends and the turn would stop short, as anybody would who looks.
    let corrects: Bool
    init(reaction: Int, corrects: Bool = true) {(self.reaction,self.corrects) = (reaction,corrects)}

    /// How far a turn runs on after letting go, by the slipperiness in tenths.
    private static let coasts: [[(rate: Float, angle: Float)]] = (0...10).map {tenth in
        (1...60).map {press in
            var climb = Climb(course:Course(length:120,limbs:[],sideLimbs:[]),legs:.quick)
            climb.start()
            climb.barefoot()
            climb.footing.slick = Float(tenth)/10
            for _ in 0..<press {_ = climb.step(steer:1)}
            let rate = climb.angularVelocity, from = climb.angle
            while climb.angularVelocity > 0 {_ = climb.step(steer:0)}
            return (rate,climb.angle-from)
        }
    }
    static func coast(_ rate: Float, _ slick: Float) -> Float {
        let table = coasts[min(10,max(0,Int((slick*10).rounded(.up))))]
        return rate <= 0 ? 0 : (table.first {$0.rate >= rate} ?? table.last!).angle
    }
    static func top(_ climb: Climb, _ row: Int) -> Float {
        let height = climb.course.limbs[row].height
        return height+Climb.Tuning.bodyHalfLength+(climb.boughs.filter {$0.height == height}.map(\.radius).max() ?? 0)
    }
    /// The nearest opening in a row, as the way to its near edge and to its middle.
    static func opening(_ climb: Climb, _ height: Float) -> Float {
        let limbs = climb.boughs.filter {$0.height == height}
            .map {(Climb.wrap($0.angle-climb.angle),$0.halfWidth+Forest.body)}.sorted {$0.0 < $1.0}
        var best = Float.infinity
        for i in limbs.indices {
            let a = limbs[i], b = limbs[(i+1)%limbs.count]
            let low = a.0+a.1, high = b.0-b.1+(i+1 == limbs.count ? 2 * .pi : 0)
            if high <= low {continue}
            let inset = min(0.07,(high-low)/2)
            for turn: Float in [-2 * .pi,0,2 * .pi] {
                let near = min(max(0,low+inset+turn),high-inset+turn)
                if abs(near) < abs(best) {best = near}
            }
        }
        return best.isFinite ? best : 0
    }
    mutating func steer(_ climb: Climb) -> Float {
        while row < climb.course.limbs.count && climb.height > Self.top(climb,row) {
            (row,seen,target,settled) = (row+1,0,nil,false)
        }
        guard row < climb.course.limbs.count, climb.height >= climb.course.limbs[row].height-climb.course.sight(row),
              !settled else {return 0}
        seen += 1
        if seen <= reaction {return 0}
        if target == nil {target = climb.angle+Self.opening(climb,climb.course.limbs[row].height)}
        let left = target!-climb.angle, way: Float = left < 0 ? -1 : 1
        if abs(left) <= Self.coast(climb.angularVelocity*way,climb.footing.slick)+0.005 {settled = !corrects; return 0}
        return way
    }
}

@main
struct WeatherChecks {
    /// TEMPO=easy or hard proves the weather at another pace.
    static let tempo = Tempo(rawValue:ProcessInfo.processInfo.environment["TEMPO"] ?? "") ?? .standard
    static func main() async {
        let given = CommandLine.arguments.dropFirst().compactMap {Int($0)}
        // Enough for every edit. The long proof runs elsewhere, with more woods.
        let woods = given.first ?? 24, deep = given.count > 1 ? given[1] : 10
        let clock = ContinuousClock(), began = clock.now
        var all = Findings()
        year(&all)
        gusts(&all)
        rules(&all)
        runOut()
        await withTaskGroup(of:Findings.self) {group in
            var next = 0
            func add() {
                if next == woods {return}
                let seed = UInt32(truncatingIfNeeded:next &* 2_654_435_761 &+ 11)
                next += 1
                group.addTask {
                    var found = Findings()
                    worst(seed,deep,&found)
                    whole(seed,careful:true,&found)
                    whole(seed,careful:false,&found)
                    return found
                }
            }
            for _ in 0..<max(3,ProcessInfo.processInfo.activeProcessorCount/2) {add()}
            for await found in group {all.add(found); add()}
        }
        print("late climbs in the worst weather  \(all.runs)")
        print("the same, letting go early for the ice \(all.careful), \(all.grazed) with a graze")
        print("whole trees in their own weather  \(all.trees), \(all.skids) slips, \(all.boosted) hearts lost in a boost")
        for line in all.lines.prefix(20) {print("FAIL",line)}
        print("took",began.duration(to:clock.now))
        print("\(all.checks-all.failed)/\(all.checks) weather checks passed")
        exit(all.failed == 0 ? 0 : 1)
    }

    static let seeds = (0..<60).map {UInt32($0*7919+1)}

    /// Everything stays in bounds, comes slowly and repeats.
    static func year(_ f: inout Findings) {
        var begins = [0,0,0,0]
        let slow: [(KeyPath<Season,Float>,String)] = [(\.leaf,"leaf"),(\.colour,"colour"),(\.snow,"snow"),(\.frost,"frost"),
            (\.litter,"litter"),(\.falling,"falling"),(\.thaw,"thaw"),(\.buds,"buds")]
        let quick: [(KeyPath<Season,Float>,String)] = [(\.rain,"rain"),(\.snowing,"snowing"),(\.wet,"wet"),(\.fog,"fog"),(\.wind,"wind")]
        for seed in seeds {
            begins[Int(Season.start(seed))] += 1
            var last = Season(metres:0,seed:seed), from = last.year, whole = 0
            let step: Float = 0.5
            for i in 1...8000 {
                let m = Float(i)*step, now = Season(metres:m,seed:seed)
                func both(_ part: KeyPath<Season,Float>, _ most: Float, _ name: String) {
                    let a = last[keyPath:part], b = now[keyPath:part]
                    f.expect(b >= 0 && b <= 1 && abs(b-a) <= most*step,"seed \(seed) at \(m) m: \(name) \(a) to \(b)")
                }
                // What the wood wears takes hundreds of metres. At full pace a tenth is two seconds or more.
                for (part,name) in slow {both(part,0.016,name)}
                for (part,name) in quick {both(part,0.08,name)}
                both(\.gust,0.4,"gust")
                both(\.crown,0.4,"crown")
                f.expect(abs(Climb.wrap(now.windFrom-last.windFrom)) < 0.002 && abs(Climb.wrap(now.windFrom-Season.side(seed))) < 0.36,"the wind turns")
                if now.year < last.year {whole += 1}
                // A row of limbs in view always keeps its contrast.
                f.expect(now.veil(8.15) >= 0.6,"seed \(seed) at \(m) m: a branch is hidden")
                // Where the rules call the bark slippery it has looked so the whole way before.
                if i % 8 == 0 {
                    let counts = Season.counting(metres:m,seed:seed)
                    for back in stride(from:0 as Float,through:Season.notice,by:1) {
                        let seen = Season(metres:m-back,seed:seed)
                        for kind in Patch.Kind.allCases {
                            let patch = Patch(id:0,kind:kind,height:0,angle:0,halfWidth:1,halfLength:1)
                            f.expect(patch.slick(counts) <= patch.slick(seen)+0.02,"seed \(seed) at \(m) m: \(kind) comes unseen")
                            f.expect(patch.slick(counts) <= patch.shown(counts)+1e-5,"\(kind) is worse than it looks")
                        }
                    }
                }
                // No leaf turns green again while it hangs.
                if now.colour < last.colour {f.expect(now.leaf < 0.01 || Season.dress(now.year).leaf < 0.01,"leaves turn back")}
                last = now
            }
            from = Season.start(seed)
            f.expect(abs(Season(metres:4*Season.length,seed:seed).year-from) < 0.01 && whole >= 2,"a year is \(4*Season.length) m")
            let early = (0...100).map {Season(metres:Float($0),seed:seed)}
            f.expect(early.allSatisfy {$0.rain == 0 && $0.snowing == 0 && ($0.wet == 0 || $0.thaw > 0) && $0.gust == 0},"seed \(seed): a run begins in bad weather")
            let gentle = Season.gentle(from:seed)
            f.expect((0...110).allSatisfy {let s = Season(metres:Float($0),seed:gentle); return s.wet == 0 && s.frost == 0 && s.snow == 0 && s.leaf > 0.99},"the first run is not dry")
        }
        f.expect(begins.allSatisfy {$0 > 5},"runs begin in every season: \(begins)")
        print("runs begin in spring, summer, autumn, winter:",begins)
    }

    /// A gust is in the crowns before it is felt, for at least as long as a late player needs.
    static func gusts(_ f: inout Findings) {
        var count = 0
        for seed in seeds {
            var blowing = false
            for i in 0..<20000 {
                let m = Float(i)*0.2, now = Season(metres:m,seed:seed)
                if now.gust > 0.05 && !blowing {
                    count += 1
                    // 1.1 s at the pace of a boost is 6.9 m.
                    let before = stride(from:0.5 as Float,through:7,by:0.5).map {Season(metres:m-$0,seed:seed).crown}
                    f.expect(before.allSatisfy {$0 > 0.02},"seed \(seed) at \(m) m: a gust without a herald")
                }
                blowing = now.gust > 0.05
                for angle: Float in [-3,-2,-1,-0.3,0.3,1,2,3] {
                    let push = Footing.push(now.windFrom+angle,now)
                    f.expect(push*angle >= 0 && abs(push) <= Footing.gale,"the wind pushes away from where it comes")
                    if abs(angle) > 2.4 {f.expect(push == 0,"there is shelter behind the trunk")}
                }
            }
        }
        print("gusts: \(count) in \(seeds.count*4) km")
    }

    static func rules(_ f: inout Findings) {
        // Without weather, and with it on dry, still bark, a run is the same to the last bit.
        let bare = Course(length:400,limbs:[Limb(height:300,angle:3,halfWidth:0.4,radius:0.15)],sideLimbs:[],top:.broken)
        let gentle = Season.gentle(from:5)
        var dry = Ascent(.endless,seed:gentle,first:bare), wet = Ascent(.endless,seed:gentle,first:bare,weather:true)
        dry.start(); wet.start()
        var same = true
        while wet.metres < 85 {
            let steer: Float = wet.ticks/90%3 == 0 ? 1 : wet.ticks/90%3 == 1 ? -0.4 : 0
            same = same && dry.step(steer:steer) == wet.step(steer:steer) && dry.climb.height == wet.climb.height
                && dry.climb.angle == wet.climb.angle && dry.climb.speed == wet.climb.speed && dry.climb.steps == wet.climb.steps
        }
        f.expect(same,"dry bark is as it was, to the tick")
        var oak = Ascent(.practice,seed:3,weather:true), plain = Climb()
        oak.start(); plain.start()
        f.expect(!oak.weather && oak.patches.isEmpty,"the practice oak has weather")
        for _ in 0..<400 {_ = oak.step(steer:0.3); _ = plain.step(steer:0.3)}
        f.expect(oak.climb == plain,"the practice oak climbs as ever")
        // A slip costs speed, once for each patch, and never a heart.
        var random = Forest.Random(seed:9,number:1), slips = 0
        for seed in seeds {
            var run = Ascent(.endless,seed:seed,first:bare,weather:true), before = run
            run.start()
            var on = Set<Int>()
            while run.metres < 290 {
                before = run
                let events = run.step(steer:random.unit() < 0.02 ? 0 : run.ticks/200%2 == 0 ? 1 : -1)
                f.expect(run.hearts == 3,"a slip cost a heart")
                if let skid = run.skid, skid != before.skid {
                    slips += 1
                    f.expect(events.contains(.contact(.scrape)) && on.insert(skid.patch.id).inserted,"a slip twice on one patch")
                    f.expect(run.climb.speed > before.climb.speed*(Footing.kept-0.05) && run.climb.speed < before.climb.speed,"what a slip costs")
                    f.expect(skid.patch.cover(before.climb.height,before.climb.angle) > 0,"a slip off the patch")
                }
            }
        }
        print("slips on bare trunks:",slips)
        // Off in the middle of a run: at once as firm as ever.
        var run = Ascent(.endless,seed:1,first:bare,weather:true)
        run.start()
        run.heed(false)
        for _ in 0..<2000 {_ = run.step(steer:1); f.expect(run.climb.footing == .firm && run.skid == nil,"off takes the effect away")}
    }

    static func runOut() {
        let firm = Learner.coast(9,0)
        let far = [0,0.3,0.5,0.7,1].map {String(format:"%.0f%% %.1f cm",$0*100,Learner.coast(9,Float($0))*Course.radius*100)}
        print("a full turn runs on:",far.joined(separator:", "),"(firm \(firm) rad)")
    }

    /// Every stretch with the bark at its most slippery all over and the strongest gust without end, from
    /// either side. Real weather is milder, in patches and in puffs.
    static func worst(_ seed: UInt32, _ deep: Int, _ f: inout Findings) {
        let forest = Forest(seed:seed,tempo:tempo)
        for number in 0..<deep {
            let course = forest.grow(number).course
            let ways = course.boughs.map(\.angle)+(0..<8).map {Float($0) * .pi/4+0.1}
            for slick: Float in [0,0.5,1] {
                for push: Float in [-1,0,1] where slick > 0 || push != 0 {
                    for angle in ways {
                        func climb(_ steer: (Climb) -> Float) -> (Climb,scrapes: Int) {
                            var climb = Forest.Entry(course,angle:angle,rate:0,ground:number == 0).climb, scrapes = 0
                            while climb.phase == .climbing {
                                climb.footing = Footing(slick:slick,push:push*Footing.gale*tempo.bite*Footing.open(climb))
                                if climb.step(steer:steer(climb)).contains(.scrape) {scrapes += 1}
                            }
                            return (climb,scrapes)
                        }
                        var late = Learner(reaction:course.drive.patience)
                        let (end,scrapes) = climb {late.steer($0)}
                        // Who lets go early because of the ice, after waiting to the last moment, comes to the
                        // edge a little later. That may cost a graze here, but never a heart.
                        let place = "seed \(seed) stretch \(number) from \(angle), slick \(slick), push \(push)"
                        f.careful += 1
                        if scrapes > 0 {f.grazed += 1}
                        f.expect(end.phase == .summit,"\(place): the careful one is hit at row \(end.passed)")
                        // The plain driver of the wood itself, as late as the rules allow, gets through untouched.
                        var plain = Forest.Driver(reaction:course.drive.patience)
                        let (over,touches) = climb {plain.steer($0)}
                        f.runs += 1
                        f.expect(over.phase == .summit && touches == 0,"\(place): the late one is touched")
                    }
                }
            }
        }
    }

    /// Runs as they are played: trees, patches, gusts and leaps in the weather that belongs to them.
    static func whole(_ seed: UInt32, careful: Bool, _ f: inout Findings) {
        var run = Ascent(.endless,seed:seed,tempo:tempo,weather:true), late = Learner(reaction:tempo.drive(0).patience), plain = Forest.Driver(reaction:tempo.drive(0).patience), tree = 0
        run.start()
        var checked = -1, calm = 0
        while run.tree < 5 && run.phase == .climbing {
            if checked != run.tree {
                checked = run.tree
                places(run,&f)
            }
            if run.tree != tree {tree = run.tree; late = Learner(reaction:tempo.drive(tree).patience); plain = Forest.Driver(reaction:tempo.drive(tree).patience)}
            let flying = run.crossing != nil
            // A row that came into sight in a boost was met at the pace of the boost, even if that ran out a moment before.
            calm = run.climb.speed > Climb.Pace.full*tempo.drive(run.tree).speed+0.05 ? 0 : calm+1
            let before = run.skid, fast = calm < 120
            let steer = flying || run.slip != nil ? 0 : careful ? late.steer(run.climb) : plain.steer(run.climb)
            for event in run.step(steer:steer) {
                // At the pace of a boost the latest reaction that the rules allow is too late on dry bark as
                // well. That is counted and shown, and weather is not to blame. At any other pace it must not be.
                if case .hurt = event, fast {f.boosted += 1}
                if case .hurt = event, !fast {f.expect(false,"seed \(seed) tree \(run.tree): a late \(careful ? "and careful " : "")player lost a heart at \(run.climb.height)")}
                if case .leapt = event {
                    f.trees += 1
                    f.expect(abs(Climb.wrap(run.climb.angle-run.crossingAngle!)) < 2.2,"seed \(seed): too far round for the leap")
                }
            }
            if let skid = run.skid, skid != before {f.skids += 1}
        }
    }

    /// The slippery places of a tree: seen in time, away from rows, and always with a better line.
    static func places(_ run: Ascent, _ f: inout Findings) {
        let course = run.climb.course, name = "seed \(run.seed) tree \(run.tree)"
        f.expect(run.patches == Patch.all(on:course,seed:run.seed) && run.patches.map(\.id) == Array(run.patches.indices),"\(name): patches")
        f.expect(!run.patches.isEmpty,"\(name): no patches at all")
        for patch in run.patches {
            f.expect(patch.height-patch.halfLength >= Crossing.landingHeight+Season.notice-0.001,"\(name): a patch right after the landing")
            for limb in course.limbs {
                f.expect(abs(patch.height-limb.height) >= patch.halfLength+0.65,"\(name): a patch at a row")
            }
            f.expect(patch.height < course.limbs.last!.height,"\(name): a patch above the last row")
        }
        // With everything at its worst at once, more than half of the bark is firm at any height, and the
        // lee is firmer than the weather side.
        var bad = Season()
        (bad.wet,bad.frost,bad.snow,bad.litter,bad.windFrom) = (1,1,1,1,Season.side(run.seed))
        for h in stride(from:0 as Float,to:course.length,by:0.2) {
            let firm = (0..<48).filter {Footing.slick(h,Float($0) * .pi/24,run.patches,bad,furrows:0).value < Footing.loose}.count
            f.expect(firm >= 26,"\(name): only \(firm) of 48 parts are firm at \(h)")
        }
        f.expect(Footing.slick(0,bad.windFrom + .pi,[],bad,furrows:0).value < 0.4*Footing.slick(0,bad.windFrom,[],bad,furrows:0).value,"the lee is no drier")
    }
}
