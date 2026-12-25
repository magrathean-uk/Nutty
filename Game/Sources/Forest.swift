import Foundation

/// The endless wood. The same seed always grows the same trees.
///
/// A tree is a few stretches of four rows, one on top of the other. Each stretch is drawn row by
/// row so that it is likely to be fair, then proved on the real `Climb`: a plain driver must finish
/// it with time to spare, and neither holding still nor holding a full turn may. A stretch that
/// fails is thrown away and the next one is drawn from the same stream.
struct Forest: Equatable, Sendable {
    let seed: UInt32
    let tempo: Tempo
    init(seed: UInt32, tempo: Tempo = .standard) {(self.seed,self.tempo) = (seed,tempo)}

    /// Every run starts on the same oak, so that a new player learns it and a retry never waits.
    static let opening = Forest(seed:2026).raise(0)
    /// Each pace has an opening oak of its own, grown when it is first asked for.
    static func opening(_ tempo: Tempo) -> Course {
        switch tempo {
        case .easy: easyOpening
        case .standard: opening
        case .hard: hardOpening
        }
    }
    private static let easyOpening = alike(Forest(seed:2026,tempo:.easy).raise(0))
    private static let hardOpening = alike(Forest(seed:2026,tempo:.hard).raise(0))
    /// They differ in their rows and in nothing that one sees from the ground, so that a tap on the pace never
    /// changes the tree of the start screen.
    private static func alike(_ course: Course) -> Course {
        var course = course
        (course.seed,course.barkTurn,course.stand) = (opening.seed,opening.barkTurn,opening.stand)
        return course
    }
    /// About 175 to 195 metres to a tree, and a leap every 38 seconds, or every 23 to 30 at `hard`, whose trees have
    /// more rows. The leap and the bark after it are the breath between two hard stretches.
    static let stretches = 4

    func tree(_ number: Int) -> Course {number == 0 ? Self.opening(tempo) : raise(number)}

    /// Puts the stretches of one tree on top of each other. Each was proved from the height at
    /// which a leap lands and from any angle, so the climb may as well come up from the one below.
    private func raise(_ number: Int) -> Course {
        // The first tree is where the squirrel picks up speed, so each part is made for the pace at
        // which it is met. From the second on, all are made for full speed.
        var parts: [Course] = [], below: Float = number == 0 ? 0 : Climb.Pace.ramp
        for i in 0..<Self.stretches {
            parts.append(grow(number*Self.stretches+i,warm:below).course)
            below = min(Climb.Pace.ramp,below+parts[i].length-Crossing.landingHeight)
        }
        var limbs: [Limb] = [], sides: [Limb] = [], finds: [Find] = []
        var foot: Float = 0, top: Float = 0, trails = 0
        for part in parts {
            func up(_ limb: Limb) -> Limb {
                Limb(height:limb.height+foot,angle:limb.angle,halfWidth:limb.halfWidth,radius:limb.radius)
            }
            limbs += part.limbs.map(up)
            sides += part.sideLimbs.map(up)
            finds += part.finds.map {
                Find(id:0,kind:$0.kind,height:$0.height+foot,angle:$0.angle,trail:$0.trail < 0 ? -1 : $0.trail+trails)
            }
            trails += (part.finds.map(\.trail).max() ?? -1)+1
            top = foot+part.length
            foot = top-Crossing.landingHeight
        }
        var course = Course(length:top,limbs:limbs,sideLimbs:sides)
        course.finds = finds.sorted {$0.height < $1.height}.enumerated().map {
            Find(id:$0.offset,kind:$0.element.kind,height:$0.element.height,angle:$0.element.angle,trail:$0.element.trail)
        }
        course.top = .broken
        course.seed = parts[0].seed
        course.barkTurn = parts[0].barkTurn
        course.stand = TreeKind.stand(wood:seed,tree:number)
        course.ground = number == 0 ? 0.5 : 6
        course.warm = parts[0].warm
        (course.tempo,course.stage,course.drive) = (tempo,number,tempo.drive(number))
        course.perch = perch(number,parts[0])
        return course
    }

    // MARK: - The bolder landing

    /// No leap before the one to this tree offers a choice. The player should have seen two of the plain ones.
    static let boldest = 3
    /// A second place to land on tree `number`, whose first stretch is `course`, or nil. It is proved from every
    /// side like the usual one, for on which side it lies follows from all the trees before.
    func perch(_ number: Int, _ course: Course) -> Perch? {
        guard number >= Self.boldest else {return nil}
        var random = Random(seed:seed,number:-3_000_000-number)
        // Close rows leave more of these ways open, so fewer are drawn. It comes to about one leap in three at every pace.
        if tempo != .easy && random.unit() >= 0.84 {return nil}
        let side: Float = random.unit() < 0.5 ? -1 : 1, heart = random.unit() < (tempo == .hard ? 0.11 : 0.22)
        // Another height moves the ways in against the limbs, so a few are tried.
        for _ in 0..<4 {
            let perch = Perch(side:side,turn:random.within(0.45,0.70),height:random.within(2.9,Crossing.highest),heart:heart)
            if holds(course,perch) {return perch}
        }
        return nil
    }
    /// What `stops` and `passes` ask of the usual landing, asked of the higher and faster one, from every degree
    /// round the trunk.
    private func holds(_ course: Course, _ perch: Perch) -> Bool {
        let patience = course.drive.patience
        if tempo != .easy && !held(course,Entry(course,angle:0,perch:perch)) {return false}
        for i in 0..<360 {
            let angle = Float(i) * .pi/180
            for steer: Float in i.isMultiple(of:5) ? [0,1,-1] : [] {
                var climb = Entry(course,angle:angle,perch:perch).climb
                while climb.phase == .climbing {_ = climb.step(steer:steer)}
                if climb.phase == .summit {return false}
            }
            if !Driver(reaction:patience).run(Entry(course,angle:angle,perch:perch)).clean {return false}
        }
        return course.boughs.allSatisfy {Driver(reaction:patience).run(Entry(course,angle:$0.angle,perch:perch)).clean}
    }

    /// One stretch, counted through the whole wood, and how many drawings were thrown away.
    func grow(_ number: Int) -> (course: Course, redraws: Int) {
        var below: Float = 0
        for lower in 0..<number where below < Climb.Pace.ramp {
            if lower >= Self.stretches {below = Climb.Pace.ramp;break}
            below = min(Climb.Pace.ramp,below+grow(lower,warm:below).course.length-Crossing.landingHeight)
        }
        return grow(number,warm:number >= Self.stretches ? Climb.Pace.ramp : below)
    }

    /// `warm` is how far up its ramp the squirrel can be at the foot of the stretch.
    private func grow(_ number: Int, warm: Float) -> (course: Course, redraws: Int) {
        var random = Random(seed:seed,number:number)
        var redraws = 0
        let sweep = Sweep(warm:warm,ground:number == 0,tempo:tempo,stage:number/Self.stretches)
        while true {
            // A wood that will not come out is eased a little, so that growing always ends.
            let eased = Float(redraws/60)*0.1, level = max(0,tempo.demand(number)-eased), strain = max(0,1-Float(redraws/120)*0.1)
            if let course = draw(number,level,strain,warm,sweep,&random) {return (course,redraws)}
            redraws += 1
        }
    }

    /// Which stretch offers what, worked out from the number alone. Fire lies where `burns` has it, instead of
    /// whatever else there was, and beyond the first tree most hearts are left out.
    func special(_ number: Int) -> Find.Kind? {
        if burns(number) {return .fireball}
        let kind = slot(number)
        if kind == .fireball {return nil}
        guard kind == .heart, tempo != .easy, number >= Self.stretches else {return kind}
        // One in eight stretches has a heart, and one in sixteen at `hard`.
        let rare = tempo == .hard ? 4 : 2
        return (number-3)/4%rare == rare-1 ? kind : nil
    }
    /// What a stretch was drawn round when fire was common. A heart is on the second one and then on one in each four.
    /// In each twelve after that, four of the rest offer speed and three once offered fire. The easy woods are still
    /// drawn round all of it, or their limbs would move.
    private func slot(_ number: Int) -> Find.Kind? {
        if number == 1 {return .heart}
        if number < 3 {return nil}
        let block = (number-3)/12, place = (number-3)%12
        // Never in the last of its four, so that two hearts cannot follow each other.
        let hearts = (0..<3).map {four -> Int in
            var random = Random(seed:seed,number:-1-(block*3+four))
            return four*4+random.below(3)
        }
        if hearts.contains(place) {return .heart}
        var random = Random(seed:seed,number:-1_000_000-block)
        var free = (0..<12).filter {!hearts.contains($0)}
        for i in stride(from:free.count-1,to:0,by:-1) {free.swapAt(i,random.below(i+1))}
        let turn = free.firstIndex(of:place)!
        return turn < 4 ? .speed : turn < 7 ? .fireball : nil
    }
    /// Fire is rare: the first on the third or fourth tree, at `hard` on the second, where most runs still get to, and
    /// then every sixth, seventh or eighth. It lies in one of
    /// the middle stretches, so that the whole of the blaze is on bark that has something to burn.
    func burns(_ stretch: Int) -> Bool {
        let tree = stretch/Self.stretches
        var random = Random(seed:seed,number:-2_000_000), next = 2+random.below(2)
        if tempo == .hard {next = 1}
        while next < tree {next += 6+random.below(3)}
        guard next == tree else {return false}
        var here = Random(seed:seed,number:-2_100_000-tree)
        return stretch%Self.stretches == 1+here.below(2)
    }

    /// SplitMix64, started from the wood's seed and a tree's number.
    struct Random {
        private var state: UInt64
        init(seed: UInt32, number: Int) {
            state = UInt64(seed)<<32 ^ UInt64(bitPattern:Int64(number))&*0xD1B54A32D192ED03
            _ = next()
        }
        mutating func next() -> UInt64 {
            state &+= 0x9E3779B97F4A7C15
            var z = state
            z = (z ^ z>>30) &* 0xBF58476D1CE4E5B9
            z = (z ^ z>>27) &* 0x94D049BB133111EB
            return z ^ z>>31
        }
        mutating func unit() -> Float {Float(next()>>40)/Float(1<<24)}
        mutating func within(_ low: Float, _ high: Float) -> Float {low+(high-low)*unit()}
        mutating func below(_ count: Int) -> Int {Int(next()%UInt64(count))}
    }

    // MARK: - Rules

    static let body = Climb.Tuning.bodyHalfWidth
    /// Rows, sight and finds stand further apart where the squirrel is faster: once at the pace of the
    /// old climb, 1.5 m/s, and a little over three times at 5 m/s. `warm` is how far up the ramp it is.
    static func room(_ warm: Float, speed: Float = 1) -> Float {
        Climb.Pace.room(warm,speed:speed)
    }
    /// How far below a row it comes into view, times `room`: 4.6 m at the first pace, 8.1 m at full speed.
    /// The other paces have their own in `Drive`, and so has the time that is left to turn. With limbs much
    /// wider than 0.44 rad, one met dead on could not be left that late.
    static let sight = Drive.usual.sight
    /// Bark above the last row of a stretch, times `room`. On top of a tree the next one can be seen there.
    static let runOut: Float = 1.3
    /// The same between two stretches of a tree where rows are close.
    static let link: Float = 0.35
    /// The plain driver's reaction, 0.45 s.
    static let reaction = 54
    /// The same after a trail, where rows are so close that the next one is in sight all the way along it.
    static let quick = 14
    /// A speed find lies at least this far below the next row, times `room`: 1.1 s and the turn at the
    /// faster pace.
    static let speedRoom: Float = 3.3
    /// Clear bark between a find and the outline of any limb, m.
    static let findRoom: Float = 0.25

    /// Metres on the bark from a point to the outline of a limb.
    static func distance(_ height: Float, _ angle: Float, _ limb: Limb) -> Float {
        let x = abs(Climb.wrap(angle-limb.angle))*Course.radius, y = abs(height-limb.height)
        let a = limb.halfWidth*Course.radius, b = limb.radius
        if y > b+1 {return y-b}
        if (x/a)*(x/a)+(y/b)*(y/b) <= 1 {return 0}
        var least = Float.infinity
        for i in 0...48 {
            let t = Float(i)/48 * .pi/2
            least = min(least,hypotf(x-a*cos(t),y-b*sin(t)))
        }
        return least
    }

    // MARK: - Drawing

    private struct Row {
        let limb, left, right: Limb
        /// Where the plain driver is expected to be after this row.
        let line: Float
        /// The way this row turns the player: 1 to the right, -1 to the left.
        let turn: Float
        func each(_ body: (Limb) -> Void) {body(limb); body(left); body(right)}
    }

    /// Which entry angles each way of not steering is already stopped from, one bit per 64th of a turn.
    private struct Cover {
        var still: UInt64 = 0, left: UInt64 = 0, right: UInt64 = 0
        mutating func add(_ row: Row, _ sweep: Sweep) {
            let swing = sweep.at(row.limb.height)
            row.each {limb in
                still |= Self.arc(limb.angle,limb.halfWidth+0.04)
                right |= Self.arc(limb.angle-swing,limb.halfWidth+0.08)
                left |= Self.arc(limb.angle+swing,limb.halfWidth+0.08)
            }
        }
        static func arc(_ centre: Float, _ half: Float) -> UInt64 {
            let step = 2 * Float.pi/64
            let first = Int(((centre-half)/step).rounded(.up)), last = Int(((centre+half)/step).rounded(.down))
            guard last >= first else {return 0}
            let run: UInt64 = (1 << UInt64(last-first+1)) &- 1
            let shift = (first%64+64)%64
            return run << shift | (shift == 0 ? 0 : run >> (64-shift))
        }
        var count: Int {still.nonzeroBitCount+left.nonzeroBitCount+right.nonzeroBitCount}
    }

    /// The sampled cover can step over a sliver, so the arcs are then joined exactly.
    private func closed(_ rows: [Row], _ sweep: Sweep) -> Bool {
        for (steer,margin) in [(0 as Float,0.045 as Float),(1,0.06),(-1,0.06)] {
            var arcs: [(from: Float, to: Float)] = []
            for row in rows {
                row.each {limb in
                    var from = (limb.angle-steer*sweep.at(limb.height)-limb.halfWidth-margin)
                        .truncatingRemainder(dividingBy:2 * .pi)
                    if from < 0 {from += 2 * .pi}
                    arcs.append((from,from+2*(limb.halfWidth+margin)))
                }
            }
            arcs.sort {$0.from < $1.from}
            var reached = arcs.map {$0.to-2 * .pi}.max()!
            for arc in arcs {
                if arc.from > reached {return false}
                reached = max(reached,arc.to)
            }
            if reached < 2 * .pi {return false}
        }
        return true
    }

    /// Open bark without limbs.
    private static let bare = Course(length:120,limbs:[],sideLimbs:[])

    /// How far round a full turn has carried the body by each height, sampled from the real climb at
    /// the pace of the stretch.
    private struct Sweep {
        private var table: [Float] = [0]
        private let start: Float
        init(warm: Float, ground: Bool, tempo: Tempo, stage: Int) {
            let entry = Entry(Course(length:120,limbs:[],sideLimbs:[],warm:warm,tempo:tempo,stage:stage,drive:tempo.drive(stage)),angle:0,rate:0,ground:ground)
            var climb = entry.climb
            start = ground ? 0 : Crossing.landingHeight
            while climb.phase == .climbing {
                _ = climb.step(steer:1)
                while climb.height-start >= Float(table.count)*0.1 {table.append(climb.angle)}
            }
        }
        func at(_ height: Float) -> Float {table[min(table.count-1,max(0,Int(((height-start)*10).rounded())))]}
    }

    private func draw(_ number: Int, _ level: Float, _ strain: Float, _ warm: Float, _ sweep: Sweep, _ random: inout Random) -> Course? {
        let stage = number/Self.stretches
        var drive = tempo.drive(stage)
        (drive.ask,drive.wall,drive.tight) = (drive.ask*strain,drive.wall*strain,drive.tight*strain)
        let teaching = number < 2 && tempo != .hard
        // The easy woods and the oak on which everybody learns keep every limb where it was.
        let known = tempo == .easy || (tempo == .standard && stage == 0)
        let given = known ? slot(number) : special(number) == .fireball ? nil : special(number)
        // Where a boost finds no place in several hundred drawings, the stretch goes without, so that growing always ends.
        let offer = !known && given == .speed && strain < 0.45 ? nil : given
        let landing: Float = number == 0 ? 0 : Crossing.landingHeight
        func mix(_ easy: Float, _ hard: Float) -> Float {easy+(hard-easy)*level}
        /// How far apart things stand at a height, for the pace the squirrel can have there.
        func room(_ height: Float) -> Float {Self.room(warm+height,speed:drive.speed)}

        // Heights. The first tree leaves room for its opening trail below the first row. Odd and even
        // trees start their rows at different heights, so that no tree repeats the one before.
        let low = number%2 == 1
        // Three rows of limbs this narrow cannot stop holding still and both full turns, so there are four.
        // Where the ways through are narrow and rows ask for a turn, there are five.
        let count = drive.rows, more = Float(count-4)*3.5
        // The first row must leave the whole warning, however close the others are.
        let begin = max(drive.gaps,drive.near/Drive.usual.near)
        var heights: [Float] = [], wide = -1, tall: Float = 0
        repeat {
            // `tall` counts what the stretch would measure at the old pace, and stays within its old bounds.
            let first = number == 0 ? random.within(4.95,5.25) : low ? random.within(2.6,2.9) : random.within(3.25,3.6)
            tall = landing+first
            heights = [landing+first*begin*room(landing)]
            // Speed needs a long clear run before a row: the first one, or a wide gap higher up. There is
            // always a row after it in the same stretch, far enough on for the boost to have ended.
            wide = offer != .speed ? -1 : low ? 1+random.below(count-2) : random.below(count-1)
            if wide == 0 {
                let need = Self.speedRoom+random.within(0.25,0.5)
                heights[0] = max(heights[0],landing+need*room(landing))
                tall = max(tall,landing+need)
            }
            for i in 1..<count {
                var gap = random.within(mix(3.5,3.4),mix(4.1,3.55))
                if i == wide {gap = random.within(Self.speedRoom+0.5,4.3)}
                heights.append(heights[i-1]+gap*(i == wide ? max(1,drive.gaps) : drive.gaps)*room(heights[i-1]))
                tall += gap
            }
        } while tall < 13.2+more || tall > 16.1+more
        let inner = drive.rows > 4 && number%Self.stretches < Self.stretches-1
        let length = heights[count-1]+(inner ? Self.link : Self.runOut)*room(heights[count-1])

        // Rows. Each is drawn many ways below each of the best few trees so far, and the best few of
        // those are carried on, so that together they stop as many ways of not steering as they can.
        struct Growth {
            var rows: [Row] = []
            var cover = Cover()
            var line: Float
            var turn: Float
            var score: Float = 0
        }
        var beam = [Growth(line:number == 0 ? 0 : random.within(-.pi,.pi),turn:low ? -1 : 1)]
        for (i,height) in heights.enumerated() {
            var grown: [Growth] = []
            for base in beam {
                // The first two trees teach one turn and then a return.
                let turn = i > 0 && (teaching && i == 1 || random.unit() < mix(0.4,0.8)) ? -base.turn : base.turn
                for _ in 0..<(i == count-1 ? 32 : 12) {
                    let half = random.within(teaching ? 0.35 : 0.33,teaching ? 0.39 : mix(0.41,0.44))
                    // How far the driver has to go to clear the limb ahead. The teaching turns ask
                    // for one. Later a limb may also stand aside of the line and only guard it.
                    let clear = half+Self.body+0.07
                    let most = teaching ? 0.45 : mix(0.45,0.55)
                    var aside = teaching && i < 2 ? random.within(clear-most,clear-0.2) : random.within(clear-most,1.35)
                    // The harder woods ask for a turn at most of their rows, and at some for a long one, round a wall
                    // of two limbs. The usual ones draw nothing here and stay as they are.
                    var wall = false
                    if drive.ask > 0 && !(number < 2 && i < 2) {
                        let drawn = random.unit(), far = random.unit()
                        wall = drawn < drive.wall
                        if wall {aside = clear-(0.60+0.20*far)} else if drawn < drive.wall+drive.ask {aside = clear-(0.25+0.35*far)}
                    }
                    let shift = max(0,clear-aside)
                    let centre = base.line-turn*aside
                    let radius = random.within(0.10,mix(0.15,0.17))
                    func flank(_ side: Float) -> Limb {
                        var reach = random.within(mix(2.0,1.74)-0.24*drive.tight,mix(2.38,2.05)-0.30*drive.tight)
                        // The second limb of a wall stands close on the near side.
                        if wall && side != turn {reach = half+0.30}
                        return Limb(height:height,angle:Climb.wrap(centre+side*reach),
                                    halfWidth:random.within(teaching ? 0.36 : mix(0.36,0.39),teaching ? 0.42 : mix(0.43,0.44)),
                                    radius:random.within(0.10,mix(0.15,0.17)))
                    }
                    let row = Row(limb:Limb(height:height,angle:Climb.wrap(centre),halfWidth:half,radius:radius),
                                  left:flank(-1),right:flank(1),line:base.line+turn*shift,turn:turn)
                    var cover = base.cover
                    cover.add(row,sweep)
                    // Holding still is the hardest to stop, so it counts for more.
                    let score = Float(cover.count+cover.still.nonzeroBitCount)+random.unit()*mix(6,3)
                    if grown.count == 6 && score <= grown[5].score {continue}
                    let place = grown.firstIndex {$0.score < score} ?? grown.count
                    grown.insert(Growth(rows:base.rows+[row],cover:cover,line:row.line,turn:turn,score:score),at:place)
                    if grown.count > 6 {grown.removeLast()}
                }
            }
            beam = grown
        }
        guard let grown = beam.first(where:{$0.cover.count == 192 && closed($0.rows,sweep)}) else {return nil}
        let rows = grown.rows

        var course = Course(length:length,limbs:rows.map(\.limb),sideLimbs:rows.flatMap {[$0.left,$0.right]})
        course.top = .broken
        course.seed = UInt32(truncatingIfNeeded:random.next())
        course.barkTurn = random.within(0,2 * .pi)
        course.warm = warm
        (course.tempo,course.stage,course.drive) = (tempo,stage,tempo.drive(stage))

        if known {
            // The order of the proofs belongs to the drawing.
            guard stops(course,ground:number == 0,random.within(0,2 * .pi)),
                  passes(course,ground:number == 0,random.within(0,2 * .pi)),
                  let finds = scatter(course,number,offer,wide,rows,&random),
                  grazed(course,rows,sweep), combed(course,ground:number == 0) else {return nil}
            course.finds = kindled(finds,course,number)
            return course
        }
        // What fails most often comes first, and what takes longest last.
        guard stops(course,ground:number == 0,random.within(0,2 * .pi)), grazed(course,rows,sweep), held(course,Entry(course,angle:0,rate:0,ground:number == 0)),
              passes(course,ground:number == 0,random.within(0,2 * .pi)),
              let finds = scatter(course,number,offer,wide,rows,&random) else {return nil}
        course.finds = kindled(finds,course,number)
        return course
    }

    // MARK: - Proof

    /// Neither holding still nor holding a full turn either way finishes, from any way in.
    private func stops(_ course: Course, ground: Bool, _ phase: Float) -> Bool {
        for steer: Float in [0,1,-1] {
            for i in 0..<24 {
                var climb = Entry(course,angle:phase+Float(i) * .pi/12,rate:0,ground:ground).climb
                while climb.phase == .climbing {_ = climb.step(steer:steer)}
                if climb.phase == .summit {return false}
            }
        }
        return true
    }

    /// A graze costs over half the speed and any turn into the limb, and so moves the rest of a full
    /// turn along the bark. Those narrow ways in are combed closely, along every edge of every limb.
    /// Each try begins just below the limb, unless a lower row had stopped it before.
    private func grazed(_ course: Course, _ rows: [Row], _ sweep: Sweep) -> Bool {
        let below: Float = 0.7
        for (j,row) in rows.enumerated() {
            for limb in [row.limb,row.left,row.right] {
                for steer: Float in [1,-1] {
                    let here = sweep.at(limb.height), low = limb.height-below, early = here-sweep.at(low)
                    for edge: Float in [-1,1] {
                        for past in stride(from:-0.05 as Float,through:0.25,by:0.004) {
                            let angle = limb.angle+edge*(limb.halfWidth+past)
                            var open = true
                            for lower in rows[..<j] where open {
                                let was = angle-steer*(here-sweep.at(lower.limb.height))
                                lower.each {if abs(Climb.wrap(was-$0.angle)) < $0.halfWidth+0.04 {open = false}}
                            }
                            if !open {continue}
                            var climb = Climb(course:course,legs:.quick)
                            climb.run(from:.init(height:low,angle:angle-steer*early),steer:steer)
                            // Past the limb untouched, it is a full turn like any other, and those are stopped.
                            let beyond = limb.height+limb.radius+Climb.Tuning.bodyHalfLength+0.05
                            var touched = false
                            while climb.phase == .climbing && (touched || climb.height < beyond) {
                                if climb.step(steer:steer).contains(.scrape) {touched = true}
                            }
                            if climb.phase == .summit {return false}
                        }
                    }
                }
            }
        }
        return true
    }

    /// At another pace a graze can lead past the ways that `grazed` tries. So there a full turn, or none, is held
    /// from all round the trunk, and more closely wherever two neighbours end differently. The usual woods stay as they are.
    private func combed(_ course: Course, ground: Bool) -> Bool {
        guard tempo != .standard else {return true}
        struct End: Equatable {var through = false, hit: Int?, grazes = 0}
        let step = 2 * Float.pi/720
        for steer: Float in [0,1,-1] {
            func hold(_ angle: Float) -> End {
                var climb = Entry(course,angle:angle,rate:0,ground:ground).climb, end = End()
                while climb.phase == .climbing {
                    if climb.step(steer:steer).contains(.scrape) {end.grazes += 1}
                }
                (end.through,end.hit) = (climb.phase == .summit,climb.hit)
                return end
            }
            var last = hold(-step)
            for i in 0..<720 {
                let next = hold(Float(i)*step)
                if next.through {return false}
                if next != last {
                    for part in 1..<8 where hold((Float(i-1)+Float(part)/8)*step).through {return false}
                }
                last = next
            }
        }
        return true
    }

    /// The same as `combed` in a tenth of the time. Up to the first limb that it touches, a held turn goes the same way
    /// from everywhere, only turned round the trunk. So it is climbed once on bare bark, and each try begins just below
    /// the first row that it can touch.
    private func held(_ course: Course, _ entry: Entry) -> Bool {
        struct End: Equatable {var through = false, hit: Int?, grazes = 0}
        let step = 2 * Float.pi/720, long = Climb.Tuning.bodyHalfLength, heights = course.limbs.map(\.height)
        let rows = heights.map {height in course.boughs.filter {$0.height == height}}
        for steer: Float in [0,1,-1] {
            // Just below each row, and what a turn still adds on the way past it.
            var free = entry.climb, below: [Climb] = [], past: [Float] = []
            var bare = Climb(course:Self.bare(course),legs:.quick)
            bare.take(free)
            for (row,height) in zip(rows,heights) {
                let reach = row.map(\.radius).max()!+long+0.03
                while bare.height < height-reach-0.1 {_ = bare.step(steer:steer)}
                free.take(bare)
                below.append(free)
                while bare.height < height+reach {_ = bare.step(steer:steer)}
                past.append(abs(bare.angle-free.angle))
            }
            func hold(_ angle: Float) -> End {
                var end = End()
                for i in rows.indices {
                    let from = below[i].angle+angle, middle = from+steer*past[i]/2
                    if rows[i].allSatisfy({abs(Climb.wrap(middle-$0.angle)) > $0.halfWidth+Self.body+past[i]/2+0.02}) {continue}
                    var climb = below[i]
                    climb.stand(at:from)
                    let top = heights[i]+rows[i].map(\.radius).max()!+long+0.03
                    while climb.phase == .climbing && (end.grazes > 0 || climb.height < top) {
                        if climb.step(steer:steer).contains(.scrape) {end.grazes += 1}
                    }
                    if climb.phase != .climbing {
                        (end.through,end.hit) = (climb.phase == .summit,climb.hit)
                        return end
                    }
                }
                end.through = true
                return end
            }
            var last = hold(-step)
            for i in 0..<720 {
                let next = hold(Float(i)*step)
                if next.through {return false}
                if next != last {
                    for part in 1..<8 where hold((Float(i-1)+Float(part)/8)*step).through {return false}
                }
                last = next
            }
        }
        return true
    }
    /// The trunk of a course without its limbs.
    private static func bare(_ course: Course) -> Course {
        Course(length:course.length+20,limbs:[],sideLimbs:[],warm:course.warm,tempo:course.tempo,stage:course.stage,drive:course.drive)
    }

    /// The plain driver finishes from twelve angles, turning either way as it lands. It does so
    /// cleanly even when every turn is left as late as the rules allow, also when it comes in dead
    /// on the middle of any limb, which asks for the longest turn.
    private func passes(_ course: Course, ground: Bool, _ phase: Float) -> Bool {
        let round = (0..<12).map {phase+Float($0) * .pi/6}
        for angle in course.boughs.map(\.angle)+round {
            if !Driver(reaction:course.drive.patience).run(Entry(course,angle:angle,rate:0,ground:ground)).clean {return false}
        }
        for angle in round {
            for rate: Float in [-0.5,0.5] {
                if !Driver(reaction:Self.reaction).run(Entry(course,angle:angle,rate:rate,ground:ground)).finished {return false}
            }
        }
        return course.drive.rows <= 4 || stands(course,ground,round)
    }
    /// The same in a gale from either side, on firm bark and on ice. Where rows are close, a gust can carry the squirrel
    /// across the middle of a limb just before it comes into sight, and the way round is then the longer one. About one
    /// stretch in seventy is drawn again for it.
    private func stands(_ course: Course, _ ground: Bool, _ round: [Float]) -> Bool {
        // A blink later than the rules allow, so that who lets go early on the ice has room as well.
        let late = Driver(reaction:course.drive.patience+3), gale = Footing.gale*tempo.bite
        let ways = course.boughs.map(\.angle)+(0..<8).map {Float($0) * .pi/4+0.1}+round
        for footing in [Footing(slick:0,push:-gale),Footing(slick:0,push:gale),Footing(slick:1,push:-gale),Footing(slick:1,push:gale)] {
            for angle in ways {
                if !late.run(Entry(course,angle:angle,rate:0,ground:ground),on:footing).clean {return false}
            }
        }
        return true
    }

    /// The squirrel as it comes into a stretch at `angle`: from a standstill on the ground, and higher up
    /// at the full pace of that place, turning steadily by `rate`.
    struct Entry {
        var climb: Climb
        /// Down from a bolder leap, and as warm as it can be there.
        init(_ course: Course, angle: Float, perch: Perch) {
            climb = Climb(course:course,legs:.quick)
            climb.warm = min(Climb.Pace.ramp,course.warm+perch.height)
            climb.land(at:.init(height:perch.height,angle:angle),speed:Dare.speed,ticks:0)
            climb.barefoot()
        }
        init(_ course: Course, angle: Float, rate: Float, ground: Bool) {
            climb = Climb(course:course,legs:.quick)
            if ground {
                climb.start()
                climb.barefoot()
                climb.stand(at:angle)
                climb.warm = course.warm
            } else {
                climb.run(from:.init(height:Crossing.landingHeight,angle:angle),steer:rate)
            }
        }
    }

    /// A plain player. It holds still until a row has been in view for `reaction` ticks, turns at
    /// full demand towards the nearest opening and lets go in time to come to rest there. Given a
    /// trail, it goes after the acorns first and only then looks at the row beyond them.
    struct Driver {
        let reaction: Int
        /// In the climb's own heights and angles.
        var trail: [Find] = []
        private(set) var row = 0
        private var seen = 0
        /// The height at which the body is clear of the row ahead, found once for each row.
        private var clear: Float?
        private var target: Float?
        private var settled = false

        init(reaction: Int, trail: [Find] = []) {
            self.reaction = reaction
            self.trail = trail
        }

        mutating func steer(_ climb: Climb) -> Float {
            let limbs = climb.course.limbs
            while row < limbs.count {
                let top = clear ?? past(row,climb)
                clear = top
                if climb.height <= top {break}
                clear = nil
                row += 1
                seen = 0
                target = nil
                settled = false
            }
            // Rows below the trail are driven as ever. After them it aims a little ahead up the curve.
            if let last = trail.last, climb.height < last.height,
               row == limbs.count || limbs[row].height > trail[0].height {
                let ahead = 0.12*max(1,climb.speed/Climb.Tuning.climbSpeed/climb.legs.turn)
                return min(max((Self.along(trail,climb.height+ahead)-climb.angle)*6,-1),1)
            }
            guard row < limbs.count, climb.height >= limbs[row].height-climb.course.sight(row), !settled else {return 0}
            seen += 1
            if seen <= reaction {return 0}
            if target == nil {target = climb.angle+opening(climb)}
            let left = target!-climb.angle
            if abs(left) <= Self.coast(abs(climb.angularVelocity))+0.005 {
                settled = true
                return 0
            }
            return left < 0 ? -1 : 1
        }

        /// The height at which the body is clear above every limb of a row.
        func past(_ row: Int, _ climb: Climb) -> Float {
            let height = climb.course.limbs[row].height
            var top: Float = 0
            for limb in climb.boughs where limb.height == height {top = max(top,limb.radius)}
            return height+top+Climb.Tuning.bodyHalfLength
        }

        /// The shortest turn from here to clear bark in the row ahead, a little in from its edge.
        private func opening(_ climb: Climb) -> Float {
            let height = climb.course.limbs[row].height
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

        /// Where the trail runs at a height, held level beyond its ends.
        static func along(_ trail: [Find], _ height: Float) -> Float {
            if height <= trail[0].height {return trail[0].angle}
            for (a,b) in zip(trail,trail.dropFirst()) where height <= b.height {
                return a.angle+Climb.wrap(b.angle-a.angle)*(height-a.height)/(b.height-a.height)
            }
            return trail.last!.angle
        }

        /// How much further a turn goes once let go, read off the real climb.
        private static let coasts: [(rate: Float, angle: Float)] = (1...48).map {press in
            var climb = Climb(course:Forest.bare,legs:.quick)
            climb.start()
            climb.barefoot()
            for _ in 0..<press {_ = climb.step(steer:1)}
            let rate = climb.angularVelocity, from = climb.angle
            while climb.angularVelocity > 0 {_ = climb.step(steer:0)}
            return (rate,climb.angle-from)
        }
        private static func coast(_ rate: Float) -> Float {
            rate == 0 ? 0 : (coasts.first {$0.rate >= rate} ?? coasts.last!).angle
        }

        /// Drives to the end of the climb, on firm bark or in weather that is as bad all the way up.
        func run(_ entry: Entry, on footing: Footing? = nil) -> (finished: Bool, clean: Bool, climb: Climb) {
            var driver = self, climb = entry.climb, scraped = false
            while climb.phase == .climbing {
                if let footing {climb.footing = Footing(slick:footing.slick,push:footing.push*Footing.open(climb))}
                if climb.step(steer:driver.steer(climb)).contains(.scrape) {scraped = true}
            }
            return (climb.phase == .summit,climb.phase == .summit && !scraped,climb)
        }
    }

    // MARK: - Finds

    /// The trails and the one special find. A window is the clear bark below a row.
    private func scatter(_ course: Course, _ number: Int, _ offer: Find.Kind?, _ wide: Int,
                         _ rows: [Row], _ random: inout Random) -> [Find]? {
        let landing: Float = number == 0 ? 0 : Crossing.landingHeight
        let boughs = course.boughs
        let drive = course.drive, close = min(1,drive.gaps)
        func room(_ height: Float) -> Float {Self.room(course.warm+height,speed:drive.speed)}
        func open(_ height: Float, _ angle: Float) -> Bool {
            boughs.allSatisfy {Self.distance(height,angle,$0) >= Self.findRoom+0.005}
        }
        /// Where the driver is expected to be on the way up to a row.
        func line(_ i: Int) -> Float {i > 0 ? rows[i-1].line : rows[0].line-rows[0].turn*0.35}
        /// The lowest and highest acorn that leave room to see the row above and turn.
        func window(_ i: Int) -> (low: Float, high: Float) {
            let low = i > 0 ? rows[i-1].limb.height+0.55 : number == 0 ? 1.8 : landing+0.35
            return (low,rows[i].limb.height-1.7*close*room(rows[i].limb.height))
        }

        var finds: [Find] = []
        var used: Set<Int> = []
        // The special find first, since speed has only one place to go.
        if let offer {
            let i: Int
            var height: Float
            switch offer {
            case .speed:
                i = wide
                height = rows[i].limb.height-Self.speedRoom*room(rows[i].limb.height)-random.within(0.02,0.1)
                // And low enough for the boost to be over when the row after next comes into sight.
                let far = Climb.Pace.full*drive.speed*tempo.boost*Float(tempo.boostTicks(drive))/Climb.Tuning.ticksPerSecond
                if i+1 < rows.count {height = min(height,rows[i+1].limb.height-course.sight(i+1)-far-0.01)}
                guard height >= (i > 0 ? rows[i-1].limb.height+0.45*room(rows[i-1].limb.height) : landing+0.15) else {return nil}
            case .heart:
                // Early in the clear run, to leave room to dodge after taking it.
                i = 1+random.below(rows.count-1)
                height = rows[i-1].limb.height+random.within(0.6,0.9)*close*room(rows[i-1].limb.height)
            default:
                i = 1+random.below(rows.count-1)
                height = rows[i].limb.height-random.within(1.2,1.8)*room(rows[i].limb.height)
            }
            let angle = Climb.wrap(line(i)+random.within(-0.3,0.3))
            guard open(height,angle) else {return nil}
            finds.append(Find(id:0,kind:offer,height:height,angle:angle))
            used.insert(i)
        }

        // One or two trails. On the first tree the first of them is the opening lesson.
        let wanted = random.unit() < 0.5 ? 1 : 2
        var windows = rows.indices.filter {!used.contains($0) && (number > 0 || $0 > 0)}
        for i in stride(from:windows.count-1,to:0,by:-1) {windows.swapAt(i,random.below(i+1))}
        if number == 0 {windows.insert(0,at:0)}
        var trails = 0
        for i in windows where trails < wanted {
            let (low,high) = window(i)
            for attempt in 0..<4 {
                let opening = number == 0 && i == 0
                // Spaced so that the paws can follow the curve at the pace of the place.
                let pace = Climb.Pace.speed(course.warm+low)*drive.speed/Climb.Tuning.climbSpeed/Climb.Legs.quick.turn
                let step = random.within(0.47,0.55)*max(1,pace)
                // Away from the easy line: against the way the row above will turn the player.
                let bend: Float = opening ? rows[0].turn : attempt < 2 ? -rows[i].turn : rows[i].turn
                let curve = random.within(0.16,0.28)
                var height = opening ? 1.8 : low, angle = opening ? bend*0.08 : line(i)
                var trail: [Find] = []
                let most = 3+random.below(3)
                while trail.count < most && height <= high && open(height,angle) {
                    trail.append(Find(id:0,kind:.acorn,height:height,angle:Climb.wrap(angle),trail:trails))
                    // Ease into the curve, keeping the same spacing along the bark.
                    let turn = curve*min(1,0.5+Float(trail.count-1)*0.35)
                    let across = turn*Course.radius
                    height += (step*step-across*across).squareRoot()
                    angle += bend*turn
                }
                guard trail.count >= 3, follows(course,ground:number == 0,trail,from:opening ? 0 : line(i)) else {continue}
                finds += trail
                trails += 1
                break
            }
        }
        guard trails > 0, number > 0 || finds.contains(where:{$0.kind == .acorn && $0.height < 1.85}) else {return nil}

        finds.sort {$0.height < $1.height}
        return finds.enumerated().map {Find(id:$0.offset,kind:$0.element.kind,height:$0.element.height,
                                            angle:$0.element.angle,trail:$0.element.trail)}
    }

    /// The finds as they lie in the end. Fire is laid in last, so that no limb depends on it: right before a limb, in
    /// sight all the way up to it. Who misses it has to be quick.
    private func kindled(_ finds: [Find], _ course: Course, _ number: Int) -> [Find] {
        let mine = finds.filter {$0.kind != .fireball}
        guard burns(number) else {return Self.numbered(mine)}
        let others = mine.filter {$0.kind == .acorn}, drive = course.drive
        var random = Random(seed:seed,number:-2_200_000-number), best: Find?, most = -Float.infinity
        for _ in 0..<24 {
            let row = course.limbs[1+random.below(course.limbs.count-1)]
            let height = row.height-random.within(0.75,1)*min(1,drive.gaps)*Self.room(course.warm+row.height,speed:drive.speed)
            let angle = Climb.wrap(row.angle+random.within(-0.12,0.12))
            guard course.boughs.allSatisfy({Self.distance(height,angle,$0) >= Self.findRoom+0.005}) else {continue}
            // As far as may be from any acorn, up to where it no longer matters.
            let near = others.map {hypotf(Climb.wrap($0.angle-angle)*Course.radius,$0.height-height)}.min() ?? 9
            if min(near,0.5) > most {(best,most) = (Find(id:0,kind:.fireball,height:height,angle:angle),min(near,0.5))}
        }
        return Self.numbered(others+(best.map {[$0]} ?? []))
    }
    private static func numbered(_ finds: [Find]) -> [Find] {
        finds.sorted {$0.height < $1.height}.enumerated().map {
            Find(id:$0.offset,kind:$0.element.kind,height:$0.element.height,angle:$0.element.angle,trail:$0.element.trail)
        }
    }

    /// Going after a trail never leads into a limb, from any of twelve ways in, or 120 where rows are close, and from at least
    /// one of them every acorn is taken.
    private func follows(_ course: Course, ground: Bool, _ trail: [Find], from line: Float) -> Bool {
        var whole = false
        let ways = course.drive.rows > 4 ? 120 : 12
        for i in 0..<ways {
            let entry = Entry(course,angle:line+Float(i) * .pi/Float(ways/2),rate:0,ground:ground)
            // Unwrap the curve from where the climb starts, so it goes the short way round.
            var last = entry.climb.angle
            let moved = trail.map {find -> Find in
                last += Climb.wrap(find.angle-last)
                return Find(id:0,kind:.acorn,height:find.height,angle:last)
            }
            var driver = Driver(reaction:course.drive.rows > 4 ? Self.quick : Self.reaction,trail:moved)
            var climb = entry.climb, next = 0, taken = 0
            while climb.phase == .climbing {
                if climb.step(steer:driver.steer(climb)).contains(.scrape) {return false}
                if next < moved.count && climb.height >= moved[next].height {
                    if abs(Climb.wrap(climb.angle-moved[next].angle))*Course.radius <= 0.07 {taken += 1}
                    next += 1
                }
            }
            if climb.phase != .summit {return false}
            if taken == moved.count {whole = true}
        }
        return whole
    }
}

extension Course {
    /// Whose limbs and length the figure of the trunk is laid out by. For all first trees that is the same oak.
    var figured: Course {top == .broken && ground < 1 ? Forest.opening : self}
    /// How far below a row it comes into view.
    func sight(_ row: Int) -> Float {
        let far = drive.sight*Forest.room(warm+limbs[row].height,speed:drive.speed)
        guard tempo != .easy, stage > 0 || tempo == .hard, row > 0 else {return far}
        // As soon as the row below is left behind, if it stands so close.
        return min(far,limbs[row].height-limbs[row-1].height-0.19-Climb.Tuning.bodyHalfLength)
    }
}
