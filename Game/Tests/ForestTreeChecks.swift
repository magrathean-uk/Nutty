import Foundation

/// Grows 10,000 stretches over many seeds and checks each one, its finds and the join to the next,
/// then the 2,500 trees that they stack up to:
///   swiftc -O -swift-version 6 -parse-as-library Sources/World.swift Sources/Climb.swift Sources/Ascent.swift Sources/Forest.swift Tests/ForestTreeChecks.swift -o <out> && <out>
/// Two numbers give other counts of seeds and of trees per seed.

/// What one wood brought.
struct Tally: Sendable {
    var trees = 0, redraws = 0, mostRedraws = 0
    var rows: [Int: Int] = [:], widths = [Int](repeating:0,count:6), finds: [Int: Int] = [:]
    var perches = 0, trails = 0, acorns = 0, specials = 0
    var react: [Float] = [], times: [Double] = [], lengths: [Float] = []
    var failures: [String] = []
    var failed = 0

    mutating func expect(_ condition: Bool, _ message: @autoclosure () -> String) {
        if condition {return}
        failed += 1
        if failures.count < 6 {failures.append(message())}
    }
    mutating func add(_ other: Tally) {
        trees += other.trees; redraws += other.redraws; mostRedraws = max(mostRedraws,other.mostRedraws)
        rows.merge(other.rows,uniquingKeysWith:+); finds.merge(other.finds,uniquingKeysWith:+)
        for i in widths.indices {widths[i] += other.widths[i]}
        perches += other.perches; trails += other.trails; acorns += other.acorns; specials += other.specials
        react += other.react; times += other.times; lengths += other.lengths
        failures += other.failures; failed += other.failed
    }
}

@main
struct ForestTreeChecks {
    static let body = Climb.Tuning.bodyHalfWidth

    static func main() async {
        let arguments = CommandLine.arguments.dropFirst().compactMap {Int($0)}
        let seeds = arguments.first ?? 250, depth = arguments.count > 1 ? arguments[1] : 40
        // The usual pace in full, then the other two with a third as many woods each. TEMPO names only one.
        let only = ProcessInfo.processInfo.environment["TEMPO"].flatMap(Tempo.init)
        var failed = false
        for tempo in [Tempo.standard,.easy,.hard] where only == nil || only == tempo {
            print("pace            \(tempo)")
            if await !woods(only == nil && tempo != .standard ? max(1,seeds/3) : seeds,depth,tempo) {failed = true}
        }
        exit(failed ? 1 : 0)
    }

    static func woods(_ seeds: Int, _ depth: Int, _ tempo: Tempo) async -> Bool {
        var total = Tally()
        await withTaskGroup(of:Tally.self) {group in
            var next = 0
            func add() {
                if next == seeds {return}
                let seed = UInt32(truncatingIfNeeded:next &* 2_654_435_761 &+ 7)
                next += 1
                group.addTask {wood(seed,depth,tempo)}
            }
            for _ in 0..<max(3,ProcessInfo.processInfo.activeProcessorCount/2) {add()}
            for await tally in group {
                total.add(tally)
                add()
            }
        }
        // Different seeds grow different woods.
        let firsts = (0..<200).map {Forest(seed:UInt32($0),tempo:tempo).grow(1).course}
        for (a,b) in zip(firsts,firsts.dropFirst()) {total.expect(a.limbs != b.limbs,"neighbouring seeds grew the same tree")}

        report(total)
        return total.failed == 0
    }

    /// One wood from its foot: each tree alone, then entered at the angle the last one was left.
    static func wood(_ seed: UInt32, _ depth: Int, _ tempo: Tempo) -> Tally {
        var tally = Tally()
        let forest = Forest(seed:seed,tempo:tempo)
        var angle: Float = 0, previous: Course?, hearted = false
        for number in 0..<depth {
            let started = DispatchTime.now().uptimeNanoseconds
            let (course,redraws) = forest.grow(number)
            tally.times.append(Double(DispatchTime.now().uptimeNanoseconds-started)/1e6)
            let name = "seed \(seed) tree \(number)"
            tally.trees += 1
            tally.redraws += redraws
            tally.mostRedraws = max(tally.mostRedraws,redraws)
            if number % 13 == 0 {tally.expect(forest.grow(number).course == course,"\(name): the same seed did not repeat")}

            shape(course,number,name,&tally)
            finds(course,number,name,&tally)
            let heart = course.finds.contains {$0.kind == .heart}
            tally.expect(number != 1 || heart,"\(name): no heart on the second tree")
            tally.expect(!(heart && hearted),"\(name): hearts on two trees running")
            hearted = heart
            if let previous {tally.expect(!alike(previous,course),"\(name): looks like the tree before")}
            previous = course

            idle(course,number,angle,name,&tally)
            angle = join(course,number,angle,name,&tally)
            trails(course,number,angle,name,&tally)
        }
        for number in 0..<depth/Forest.stretches {whole(number == 0 ? Forest.opening(tempo) : forest.tree(number),number,&tally)}
        return tally
    }

    /// A whole tree, as it is climbed: the stretches must meet, and the driver must get to the top.
    static func whole(_ tree: Course, _ number: Int, _ tally: inout Tally) {
        let tempo = tree.tempo, drive = tree.drive, begin = max(drive.gaps,drive.near/Drive.usual.near), name = "whole \(tempo) tree \(number)", heights = tree.limbs.map(\.height)
        tally.lengths.append(tree.length)
        // The same bounds as when a tree was 52 to 68 m, for the pace at which each metre is met.
        let room = heights.map {Forest.room(tree.warm+$0,speed:drive.speed)}, long = stride(from:0 as Float,to:tree.length,by:0.5).reduce(0) {$0+0.5/Forest.room(tree.warm+$1,speed:drive.speed)}
        let rows = Float(drive.rows)/4
        tally.expect(long > 48*drive.gaps*rows && long < 68*max(1,drive.gaps)*rows,"\(name): \(tree.length) m")
        // At least 25 s from one leap to the next, however fast the squirrel is, and 18 where the rows are close. The next tree
        // is grown and built within a few seconds.
        tally.expect((tree.length-(number == 0 ? Climb.Pace.ramp : 0))/Climb.Pace.full/drive.speed+(number == 0 ? 14.5/drive.speed : 0) > (tempo == .easy ? 25.5 : 18),"\(name): too short a climb")
        tally.expect(heights.count == drive.rows*Forest.stretches && tree.sideLimbs.count == 2*heights.count,"\(name): rows")
        for i in 1..<heights.count {
            let apart = (heights[i]-heights[i-1])/room[i-1]
            tally.expect(apart >= 3.399*min(drive.gaps,begin*0.76) && apart <= 5.4*max(1,drive.gaps),"\(name): rows \(apart) apart")
        }
        // Wherever a boost lies, it is over before the row after next comes into view.
        for find in tree.finds where find.kind == .speed {
            let ahead = heights.indices.filter {heights[$0] > find.height}
            tally.expect(ahead.count < 2 || heights[ahead[1]]-tree.sight(ahead[1])-find.height > Self.boosted(tempo,drive)*drive.speed,"\(name): a boost meets the row after next")
        }
        tally.expect(tree.finds.map(\.id) == Array(tree.finds.indices)
                     && zip(tree.finds,tree.finds.dropFirst()).allSatisfy {$0.height <= $1.height},"\(name): finds")
        let trails = Dictionary(grouping:tree.finds.filter {$0.kind == .acorn},by:\.trail)
        tally.expect(trails.values.allSatisfy {(3...5).contains($0.count) && $0.last!.height-$0[0].height < 2.6*Self.spread(tree,$0[0].height)},"\(name): trails run together")
        // The bolder landing is as fair as the usual one: nobody gets by without steering, and the late driver does.
        if let perch = tree.perch {
            tally.perches += 1
            tally.expect(number >= Forest.boldest && perch.height >= 2.89 && perch.height <= 3.21 && perch.turn < 0.71,"\(name): perch \(perch)")
            for steer: Float in [-1,0,1] {
                for i in 0..<ways {
                    var climb = Forest.Entry(tree,angle:Float(i)*2 * .pi/Float(ways),perch:perch).climb
                    while climb.phase == .climbing && climb.height < heights[drive.rows-1]+0.5 {_ = climb.step(steer:steer)}
                    tally.expect(climb.phase == .impact,"\(name): steer \(steer) gets by from the bolder landing, turn \(i)")
                }
            }
            for angle in tree.boughs.filter({$0.height <= heights[drive.rows-1]}).map(\.angle)+(0..<ways).map({Float($0)*2 * .pi/Float(ways)}) {
                var climb = Forest.Entry(tree,angle:angle,perch:perch).climb, driver = Forest.Driver(reaction:drive.patience), clean = true
                while climb.phase == .climbing && climb.height < heights[drive.rows-1]+0.5 {if climb.step(steer:driver.steer(climb)).contains(.scrape) {clean = false}}
                tally.expect(climb.phase == .climbing && clean,"\(name): the late driver fails from the bolder landing at \(angle)")
            }
        }
        for i in 0..<6 {
            let entry = Forest.Entry(tree,angle:Float(i) * .pi/3,rate:0,ground:number == 0)
            // From the third tree on, `hard` leaves less than the plain driver's 0.45 s.
            tally.expect(Forest.Driver(reaction:min(Forest.reaction,drive.patience)).run(entry).clean,"\(name): the driver does not get to the top")
        }
    }

    static func shape(_ course: Course, _ number: Int, _ name: String, _ tally: inout Tally) {
        let landing: Float = number == 0 ? 0 : Crossing.landingHeight
        let heights = course.limbs.map(\.height)
        tally.rows[heights.count,default:0] += 1
        tally.expect(course.top == .broken,"\(name): top")
        // Measured in what the pace of the place makes of a metre. The bounds are those of the old climb.
        let drive = course.drive
        func room(_ height: Float) -> Float {Forest.room(course.warm+height,speed:drive.speed)}
        let first = (heights[0]-landing)/room(landing), gapped = drive.gaps, begin = max(gapped,drive.near/Drive.usual.near)
        let inner = drive.rows > 4 && number%Forest.stretches < Forest.stretches-1, more = Float(drive.rows-4)*3.5
        let gaps = zip(heights,heights.dropFirst()).map {($1-$0)/room($0)}, long = landing+first+gaps.reduce(0,+)+1.3
        tally.expect(long >= (14.5+more)*min(1,gapped) && long <= (17.4+more)*max(1,gapped),"\(name): length \(long)")
        tally.expect(abs((course.length-heights.last!)/room(heights.last!)-(inner ? Forest.link : 1.3)) < 0.001,"\(name): run above the last row")
        tally.expect(first >= (number == 0 ? 3.6 : 2.6)*begin-0.001,"\(name): first row at \(first)")
        for apart in gaps {tally.expect(apart >= 3.399*gapped && apart <= 4.601*max(1,gapped),"\(name): rows \(apart) apart")}
        tally.expect(course.warm == Climb.Pace.ramp || number < Forest.stretches,"\(name): made for too slow a pace")
        tally.expect(course.limbs.count == drive.rows && course.sideLimbs.count == 2*drive.rows,"\(name): too many limbs")
        tally.expect(course.sideLimbs.allSatisfy {heights.contains($0.height)},"\(name): side limb between rows")
        tally.expect(course.barkTurn >= 0 && course.barkTurn <= 2 * .pi,"\(name): bark turn")
        for height in heights {
            let row = course.boughs.filter {$0.height == height}.sorted {$0.angle < $1.angle}
            var widest: Float = 0
            for i in row.indices {
                let a = row[i], b = row[(i+1)%row.count]
                let clear = b.angle-a.angle+(i+1 == row.count ? 2 * .pi : 0)-a.halfWidth-b.halfWidth
                tally.expect(-clear <= 2*min(a.halfWidth,b.halfWidth)/3+0.001,"\(name): limbs overlap at \(height)")
                widest = max(widest,clear)
                if clear > 0 {tally.widths[min(5,max(0,Int((clear-0.5)/0.25)))] += 1}
                tally.expect(a.radius >= 0.0999 && a.radius <= 0.1901,"\(name): radius \(a.radius)")
            }
            tally.expect(widest >= 2*(body+0.12),"\(name): widest opening \(widest) at \(height)")
        }
    }

    /// How far a boost carries at full speed, m.
    static func boosted(_ tempo: Tempo, _ drive: Drive) -> Float {Climb.Pace.full*tempo.boost*Float(tempo.boostTicks(drive))/Climb.Tuning.ticksPerSecond}
    /// How much further apart acorns lie than at the old pace, so that a turn can follow them.
    static func spread(_ course: Course, _ height: Float) -> Float {
        max(1,Climb.Pace.speed(course.warm+height)*course.drive.speed/Climb.Tuning.climbSpeed/Climb.Legs.quick.turn)
    }

    static func finds(_ course: Course, _ number: Int, _ name: String, _ tally: inout Tally) {
        let finds = course.finds
        tally.expect(finds.map(\.id) == Array(finds.indices),"\(name): ids")
        tally.expect(zip(finds,finds.dropFirst()).allSatisfy {$0.height <= $1.height},"\(name): finds out of order")
        for find in finds {
            tally.finds[find.kind.rawValue,default:0] += 1
            // Measured here on its own, against a finely drawn outline.
            var near = Float.infinity
            for limb in course.boughs where abs(limb.height-find.height) < 0.6 {
                let across = Climb.wrap(find.angle-limb.angle)*Course.radius, up = find.height-limb.height
                for i in 0..<400 {
                    let t = Float(i)/400*2 * .pi
                    near = min(near,hypotf(across-limb.halfWidth*Course.radius*cos(t),up-limb.radius*sin(t)))
                }
                let x = across/(limb.halfWidth*Course.radius), y = up/limb.radius
                if x*x+y*y < 1 {near = 0}
            }
            tally.expect(near >= 0.25,"\(name): \(find.kind) \(near) m from a limb")
            if find.kind == .speed {
                let next = course.limbs.firstIndex {$0.height > find.height} ?? 99
                tally.expect(next < course.limbs.count-1,"\(name): no row after a boost to be sure of")
                if next < course.limbs.count-1 {
                    tally.expect(course.limbs[next].height-find.height >= Forest.speedRoom*Forest.room(course.warm+course.limbs[next].height,speed:course.drive.speed),"\(name): speed too near the next row")
                    tally.expect(course.limbs[next+1].height-find.height-course.sight(next+1) > boosted(course.tempo,course.drive)*course.drive.speed,"\(name): still fast when the row after next appears")
                }
            }
            if find.kind == .fireball {
                tally.expect(number >= (course.tempo == .hard ? 1 : 2)*Forest.stretches && course.limbs.contains {$0.height > find.height && abs(Climb.wrap($0.angle-find.angle)) < 0.13},"\(name): fireball")
            }
        }
        let specials = finds.filter {$0.kind != .acorn}
        tally.specials += specials.count
        tally.expect(specials.count <= 1,"\(name): two special finds")
        let trails = Dictionary(grouping:finds.filter {$0.kind == .acorn},by:\.trail)
        tally.expect((1...2).contains(trails.count),"\(name): \(trails.count) trails")
        for trail in trails.values {
            tally.trails += 1
            tally.acorns += trail.count
            tally.expect((3...5).contains(trail.count),"\(name): trail of \(trail.count)")
            for (a,b) in zip(trail,trail.dropFirst()) {
                let apart = hypotf(Climb.wrap(b.angle-a.angle)*Course.radius,b.height-a.height)
                // Every acorn of a trail keeps the spacing of its first.
                let wide = spread(course,trail[0].height)
                tally.expect(apart >= 0.449*wide*0.97 && apart <= 0.601*wide,"\(name): acorns \(apart) m apart")
            }
        }
        if number == 0 {
            tally.expect(finds.first.map {$0.kind == .acorn && abs($0.height-1.8) < 0.05} == true,"\(name): no opening trail")
        }
    }

    /// Two trees look alike when their rows stand at much the same heights and places.
    static func alike(_ a: Course, _ b: Course) -> Bool {
        guard a.limbs.count == b.limbs.count else {return false}
        let turn = b.limbs[0].angle-a.limbs[0].angle
        return zip(a.boughs,b.boughs).allSatisfy {
            abs($0.height-$1.height) < 0.3 && abs(Climb.wrap($1.angle-$0.angle-turn)) < 0.2 && abs($0.halfWidth-$1.halfWidth) < 0.1
        }
    }

    static let ways = ProcessInfo.processInfo.environment["WAYS"].flatMap {Int($0)} ?? 37
    /// Holding still or hard over never finishes, at angles between those the wood tried itself.
    static func idle(_ course: Course, _ number: Int, _ angle: Float, _ name: String, _ tally: inout Tally) {
        // WAYS=1009 looks more closely. At Hard that still finds a sliver in 3 of 10,000 stretches.
        let ways = Self.ways
        for steer: Float in [-1,0,1] {
            for i in 0..<ways {
                var climb = Forest.Entry(course,angle:angle+Float(i)*2 * .pi/Float(ways),rate:0,ground:number == 0).climb
                while climb.phase == .climbing {_ = climb.step(steer:steer)}
                tally.expect(climb.phase != .summit,"\(name): steer \(steer) finishes from turn \(i)")
            }
        }
    }

    /// The driver comes in at the angle it left the last tree with and finishes. At each row the
    /// latest moment to start the turn is searched for. Returns the angle it leaves with.
    static func join(_ course: Course, _ number: Int, _ angle: Float, _ name: String, _ tally: inout Tally) -> Float {
        let entry = Forest.Entry(course,angle:angle,rate:0,ground:number == 0)
        var climb = entry.climb, driver = Forest.Driver(reaction:min(Forest.reaction,course.drive.patience))
        var row = 0, clean = true
        while climb.phase == .climbing {
            if row < climb.course.limbs.count && climb.height >= climb.course.limbs[row].height-climb.course.sight(row) {
                let react = latest(climb,driver,row)
                tally.react.append(react)
                tally.expect(react >= course.drive.warning,"\(name): \(react) s to react at row \(row)")
                row += 1
            }
            if climb.step(steer:driver.steer(climb)).contains(.scrape) {clean = false}
        }
        tally.expect(climb.phase == .summit && clean,"\(name): the driver failed the join from \(angle)")
        return Climb.wrap(climb.angle)
    }

    /// Seconds from a row coming into view to the last start of a turn that still clears it.
    static func latest(_ climb: Climb, _ driver: Forest.Driver, _ row: Int) -> Float {
        func clears(_ delay: Int) -> Bool {
            var climb = climb, late = Forest.Driver(reaction:delay)
            let end = driver.past(row,climb)
            while climb.phase == .climbing && climb.height <= end {
                if climb.step(steer:late.steer(climb)).contains(.scrape) {return false}
            }
            return climb.phase != .impact
        }
        // No turn needed counts as the whole time in view.
        var low = 0, high = Int(climb.course.sight(row)/climb.speed*Climb.Tuning.ticksPerSecond)
        if clears(high) {return Float(high)/Climb.Tuning.ticksPerSecond}
        if !clears(0) {return 0}
        while high-low > 1 {
            let middle = (low+high)/2
            if clears(middle) {low = middle} else {high = middle}
        }
        return Float(low)/Climb.Tuning.ticksPerSecond
    }

    /// Going after either trail from the arriving angle still finishes without a touch. Where rows are close the next one is in
    /// sight all the way along the trail, so the driver turns for it sooner after the last acorn, as in `Forest.follows`.
    static func trails(_ course: Course, _ number: Int, _ angle: Float, _ name: String, _ tally: inout Tally) {
        for trail in Set(course.finds.filter {$0.kind == .acorn}.map(\.trail)) {
            let entry = Forest.Entry(course,angle:angle,rate:0,ground:number == 0)
            var last = entry.climb.angle
            let acorns = course.finds.filter {$0.kind == .acorn && $0.trail == trail}.map {find -> Find in
                last += Climb.wrap(find.angle-last)
                return Find(id:find.id,kind:.acorn,height:find.height,angle:last)
            }
            tally.expect(Forest.Driver(reaction:course.drive.rows > 4 ? Forest.quick : Forest.reaction,trail:acorns).run(entry).clean,
                         "\(name): trail \(trail) leads into a limb")
        }
    }

    static func report(_ tally: Tally) {
        func share(_ count: Int, _ of: Int) -> String {String(format:"%.1f%%",100*Double(count)/Double(max(1,of)))}
        func each(_ count: Int) -> String {String(format:"%.3f",Double(count)/Double(tally.trees))}
        let react = tally.react.sorted(), times = tally.times.sorted()
        print("stretches       \(tally.trees)")
        print("redraws         \(String(format:"%.2f",Double(tally.redraws)/Double(tally.trees))) per tree, most \(tally.mostRedraws)")
        print("rows            "+tally.rows.keys.sorted().map {"\($0): \(share(tally.rows[$0]!,tally.trees))"}.joined(separator:", "))
        let openings = tally.widths.reduce(0,+)
        print("openings, rad   "+["<0.75","0.75","1.00","1.25","1.50",">=1.75"].enumerated()
            .map {"\($0.element): \(share(tally.widths[$0.offset],openings))"}.joined(separator:", "))
        print(String(format:"react, s        min %.3f, p5 %.3f, median %.3f",react[0],react[react.count/20],react[react.count/2]))
        print("finds per tree  trails \(each(tally.trails)), acorns \(each(tally.acorns)), "
            + [Find.Kind.heart,.speed,.fireball].map {"\($0) \(each(tally.finds[$0.rawValue] ?? 0))"}.joined(separator:", "))
        print(String(format:"time, ms        average %.1f, p99 %.1f, worst %.1f",
                     times.reduce(0,+)/Double(times.count),times[times.count*99/100],times.last!))
        print(String(format:"whole trees     %d, %.1f to %.1f m",tally.lengths.count,tally.lengths.min() ?? 0,tally.lengths.max() ?? 0))
        print("bolder landings \(tally.perches)")
        print("failures        \(tally.failed)")
        for line in tally.failures.prefix(12) {print("  "+line)}
    }
}
