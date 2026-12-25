import Foundation

/// How long people last, as far as models of them can say it, at every pace:
///   swiftc -O -swift-version 6 -parse-as-library Sources/{World,Climb,Tilt,Ascent,Season,Forest}.swift Tests/PlayerChecks.swift -o <out> && <out> [woods] [seconds]
///
/// Three players with human limits. The middle one stands for the owner. Its slips and lapses were set so that
/// it is hit as often as the owner was on 25 December on the hard pace of that day, once in 150 seconds. Everything else
/// follows from that. With OLD the program measures the rules of that day.

struct Player: Sendable {
    let name: String
    /// From sight to decision, s: the mean and its spread, never under 0.2. The hand, the filter and the way
    /// from the sensor to the climb add about 0.2 s of their own.
    let react, spread: Float
    /// Error of the place aimed for, rad.
    let aim: Float
    /// Chance for each row of turning the wrong way, and of noticing that.
    let wrong, notice: Float
    /// Chance for each row of looking away for a further 0.3 to 1 s.
    let lapse: Float
    /// Fastest the hand swings the phone, degrees per second. How old the picture is on which it acts, s, and how
    /// far ahead it foresees the turn, s.
    let hand, lag, foresee: Float
    /// Chance of having looked at the row after next once the turn for the next one is done.
    let ahead: Float
    /// Chance of going for a heart that would help, or for a fireball.
    let greed: Float

    static let all = [
        Player(name:"beginner",react:0.46,spread:0.10,aim:0.115,wrong:0.09,notice:0.55,lapse:0.06,hand:100,lag:0.14,foresee:0.11,ahead:0.10,greed:0.4),
        Player(name:"owner",react:0.34,spread:0.07,aim:0.09,wrong:0.055,notice:0.7,lapse:0.03,hand:130,lag:0.11,foresee:0.14,ahead:0.35,greed:0.6),
        Player(name:"very good",react:0.27,spread:0.04,aim:0.05,wrong:0.010,notice:0.9,lapse:0.005,hand:170,lag:0.09,foresee:0.15,ahead:0.85,greed:0.8),
    ]
}

struct Dice {
    var random: Forest.Random
    mutating func unit() -> Float {random.unit()}
    mutating func normal() -> Float {sqrtf(-2*logf(max(1e-7,random.unit())))*cosf(2 * .pi*random.unit())}
}

/// A player at work: sees a row, waits, picks the nearest opening and leans the phone. It looks at one row, now and
/// then at two, and never further than it can make out a branch.
struct Human {
    let player: Player
    private var dice: Dice
    private var tilt = Tilt()
    private var hand: Float = 0
    private var angles = [Float](repeating:0,count:64)
    private var demands = [Float](repeating:0,count:8)
    private var tick = 0
    /// The row that is being looked at, since when, and when the hand may begin.
    private var row = -1, seen = 0, wait = 0, decided = false, again = -1
    private var target: Float?
    private var index = 0
    private var wanted = Set<Int>(), left = Set<Int>()
    private var going: Find?
    /// Metres at which a branch in the wood can be told from its neighbours.
    static let view: Float = 12

    init(_ player: Player, seed: UInt32) {
        self.player = player
        dice = Dice(random:Forest.Random(seed:seed,number:77))
    }
    mutating func newTree() {(row,index,target,decided,going) = (-1,0,nil,false,nil); wanted = []; left = []}

    /// The nearest opening, a little in from its edge, from `angle`.
    static func opening(_ climb: Climb, _ height: Float, from angle: Float) -> Float {
        let limbs = climb.boughs.filter {$0.height == height}
            .map {(Climb.wrap($0.angle-angle),$0.halfWidth+Forest.body)}.sorted {$0.0 < $1.0}
        guard !limbs.isEmpty else {return 0}
        var best = Float.infinity
        for i in limbs.indices {
            let a = limbs[i], b = limbs[(i+1)%limbs.count]
            let low = a.0+a.1, high = b.0-b.1+(i+1 == limbs.count ? 2 * .pi : 0)
            if high <= low {continue}
            let inset = min(0.14,(high-low)/2)
            for turn: Float in [-2 * .pi,0,2 * .pi] {
                let near = min(max(0,low+inset+turn),high-inset+turn)
                if abs(near) < abs(best) {best = near}
            }
        }
        return best.isFinite ? best : 0
    }
    private mutating func look(_ next: Int) {
        (row,seen,decided,again) = (next,0,false,-1)
        var time = max(0.2,player.react+player.spread*dice.normal())
        if dice.unit() < player.lapse {time += 0.3+0.7*dice.unit()}
        wait = Int(time*120)
    }

    mutating func steer(_ run: Ascent) -> Float {
        let climb = run.climb
        tick += 1
        let limbs = climb.course.limbs
        func top(_ i: Int) -> Float {limbs[i].height+0.17+Climb.Tuning.bodyHalfLength}
        index = min(index,limbs.count)
        while index > 0 && top(index-1) > climb.height {index -= 1}
        while index < limbs.count && top(index) <= climb.height {index += 1}
        if tick == 1 {angles = angles.map {_ in climb.angle}}
        angles[tick&63] = climb.angle
        if row >= 0 && row < index && !decided {row = -1}

        #if OLD
        let blind = false
        #else
        // While it burns nobody dodges. In the last second one sees it end.
        let blind = run.burning > 120
        #endif
        if !blind {
            // The next row, or the one after it when the turn for the next is done and the player is one who looks on.
            if index < limbs.count, climb.height >= limbs[index].height-Self.view, row < index {
                look(index)
                if dice.unit() < player.ahead {wanted.insert(index+1)}
            } else if row == index, decided, again < 0, wanted.contains(index+1), index+1 < limbs.count,
                      climb.height >= limbs[index+1].height-Self.view, target.map({abs($0-climb.angle) < 0.12}) ?? true {
                look(index+1)
                if dice.unit() < player.ahead {wanted.insert(index+2)}
            }
            if row >= index && row < limbs.count {
                seen += 1
                // What was seen early is acted on as soon as the row before it is passed.
                if !decided && going == nil && seen > wait && row == index {
                    decided = true
                    going = nil
                    var turn = Self.opening(climb,limbs[row].height,from:climb.angle)
                    if abs(turn) > 0.02 && dice.unit() < player.wrong {
                        turn = -turn
                        if dice.unit() < player.notice {again = seen+Int(player.react*120)}
                    }
                    target = climb.angle+turn+player.aim*dice.normal()
                }
                if decided && seen == again {
                    target = climb.angle+Self.opening(climb,limbs[row].height,from:climb.angle)+player.aim*dice.normal()
                    again = -1
                }
            }
            greed(run)
        }

        // The hand, acting on a picture a little old.
        let back = Int(player.lag*120)
        let was = angles[(tick-min(back,tick-1))&63], before = angles[(tick-min(back+6,tick-1))&63]
        var lean: Float = 0
        if let target {
            let error = target-was-player.foresee*(was-before)*20
            if abs(error) > 0.05 {lean = copysign(2+13*min(1,(0.24+3*abs(error))/(Climb.Tuning.turnSpeed*Climb.Legs.quick.turn)),error)}
        }
        let most = player.hand/120
        hand += min(most,max(-most,lean-hand))
        let radians = Double(hand+0.3*dice.normal()) * .pi/180
        demands[tick&7] = tilt.read(x:sin(radians),y:-cos(radians),at:Double(tick)/120,idle:false)
        return tick > 6 ? demands[(tick-6)&7] : 0
    }
    /// Goes for a heart that would help and for fire, where there is time to look at the next row after it.
    private mutating func greed(_ run: Ascent) {
        let climb = run.climb
        if let find = going {
            if climb.height > find.height+0.1 || run.taken.contains(find.id) {
                going = nil
                // Back to what stands ahead.
                if index < climb.course.limbs.count {look(index); wait = Int(0.2*120)}
            }
            return
        }
        for find in climb.course.finds where find.height > climb.height+1 && find.height < climb.height+Self.view && !left.contains(find.id) {
            guard find.kind == .fireball || (find.kind == .heart && run.hearts < SpanChecks.full(run)) else {continue}
            // Only on the bark right ahead, and after a look at it.
            guard index == climb.course.limbs.count || find.height < climb.course.limbs[index].height else {continue}
            left.insert(find.id)
            if dice.unit() > player.greed {continue}
            going = find
            target = climb.angle+Climb.wrap(find.angle-climb.angle)+player.aim*0.6*dice.normal()
            return
        }
    }
}

struct Outcome: Sendable {
    var seconds: Float = 0, hits = 0, dead = false, metres = 0.0, trees = 0, fires = 0, burnt = 0, hearts = 0
    var hitAt: [Float] = []
}

@main
struct SpanChecks {
    nonisolated(unsafe) static var failures = 0, checks = 0
    static func expect(_ passed: Bool, _ what: String) {
        checks += 1
        if !passed {failures += 1; print("FAIL",what)}
    }
    /// PLAYER=owner plays that one alone.
    static func plays(_ player: Player) -> Bool {
        ProcessInfo.processInfo.environment["PLAYER"].map {$0 == player.name} ?? true
    }
    static func full(_ run: Ascent) -> Int {
        #if OLD
        Ascent.fullHearts
        #else
        run.full
        #endif
    }
    static func play(_ trees: inout [Course], _ seed: UInt32, _ player: Player, limit: Float, weather: Bool) -> Outcome {
        var run = Ascent(.endless,seed:seed,first:trees[0],weather:weather), out = Outcome(), given = 0
        run.start()
        var human = Human(player,seed:seed &* 31 &+ UInt32(player.react*1000))
        while run.phase == .climbing && Float(run.ticks) < limit*120 {
            if given == run.tree {
                given += 1
                if trees.count == given {trees.append(Forest(seed:seed,tempo:trees[0].tempo).tree(given))}
                run.expect(trees[given],number:given)
            }
            for event in run.step(steer:run.crossing == nil && run.slip == nil ? human.steer(run) : 0) {
                switch event {
                case .hurt: out.hits += 1; out.hitAt.append(Float(run.ticks)/120); human.newTree()
                case .landed: human.newTree()
                case .ended: out.dead = true
                case .took(let find) where find.kind == .fireball: out.fires += 1
                case .took(let find) where find.kind == .heart: out.hearts += 1
                case .broke: out.burnt += 1
                default: break
                }
            }
        }
        (out.seconds,out.metres,out.trees) = (Float(run.ticks)/120,run.metres,run.tree+1)
        return out
    }

    /// The longest that anybody lasts who never steers, or holds a full turn.
    static func idle(_ tempo: Tempo, _ woods: Int) async -> Float {
        await withTaskGroup(of:Float.self) {group in
            for i in 0..<woods {
                for steer: Float in [0,1,-1] {
                    group.addTask {
                        var run = Ascent(.endless,seed:UInt32(4001+i*101),first:Forest.opening(tempo),weather:true)
                        run.start()
                        while run.phase == .climbing && run.ticks < 12000 {_ = run.step(steer:steer)}
                        return Float(run.ticks)/120
                    }
                }
            }
            var longest: Float = 0
            for await one in group {longest = max(longest,one)}
            return longest
        }
    }

    static func main() async {
        let given = CommandLine.arguments.dropFirst().compactMap {Int($0)}
        let count = given.first ?? 60, limit = Float(given.count > 1 ? given[1] : 900)
        let only = ProcessInfo.processInfo.environment["TEMPO"].flatMap(Tempo.init)
        let clock = ContinuousClock(), began = clock.now
        var medians: [Tempo:[Float]] = [:]
        for tempo in Tempo.allCases.reversed() where only == nil || only == tempo {
            var runs: [[Outcome]] = []
            await withTaskGroup(of:[Outcome].self) {group in
                var next = 0
                func add() {
                    if next == count {return}
                    let seed = UInt32(4001+next*101)
                    next += 1
                    group.addTask {
                        var trees = [Forest.opening(tempo)]
                        return Player.all.map {plays($0) ? play(&trees,seed,$0,limit:limit,weather:true) : Outcome()}
                    }
                }
                for _ in 0..<ProcessInfo.processInfo.activeProcessorCount {add()}
                for await some in group {runs.append(some); add()}
            }
            // Nobody gets far without steering.
            let held = await idle(tempo,min(count,40))
            expect(held < 60,"\(tempo): \(held) s without steering")
            print("\(tempo), \(count) woods, runs of at most \(Int(limit)) s, in all weathers")
            print("player      p10 s   p25    median  p75    p90   hits/min  first minute  trees  fires a run  burnt by each  runs with a fire")
            for (i,player) in Player.all.enumerated() where plays(player) {
                let mine = runs.map {$0[i]}, spans = mine.map(\.seconds).sorted()
                func at(_ share: Double) -> Float {spans[min(count-1,Int(Double(count)*share))]}
                let all = Double(mine.reduce(0) {$0+$1.seconds}), early = mine.reduce(0.0) {$0+Double(min(60,$1.seconds))}
                medians[tempo,default:[]].append(at(0.5))
                print(player.name.padding(toLength:10,withPad:" ",startingAt:0),String(format:"%6.0f %6.0f %8.0f %6.0f %6.0f %8.2f %12.2f %8d %10.2f %12.2f %14.0f%%",
                    at(0.1),at(0.25),at(0.5),at(0.75),at(0.9),Double(mine.reduce(0) {$0+$1.hits})/all*60,
                    Double(mine.reduce(0) {$0+$1.hitAt.filter {$0 < 60}.count})/early*60,mine.map(\.trees).sorted()[count/2],
                    Double(mine.reduce(0) {$0+$1.fires})/Double(count),Double(mine.reduce(0) {$0+$1.burnt})/Double(max(1,mine.reduce(0) {$0+$1.fires})),
                    Double(mine.filter {$0.fires > 0}.count)/Double(count)*100))
            }
        }
        #if !OLD
        if limit >= 600 && Player.all.allSatisfy(plays) {
            if let hard = medians[.hard] {
                expect((45...90).contains(hard[1]),"the owner lasts 45 to 90 s at hard, \(hard[1])")
                expect(hard[0] < hard[1] && hard[1] < hard[2],"skill counts at hard")
            }
            if let usual = medians[.standard] {
                expect((120...240).contains(usual[1]),"the owner lasts two to four minutes at standard, \(usual[1])")
                expect(usual[0] < usual[1] && usual[1] < usual[2],"skill counts at standard")
            }
            if let easy = medians[.easy] {expect(easy[1] >= min(limit,600),"the owner lasts ten minutes at easy, \(easy[1])")}
        }
        #endif
        print("took",began.duration(to:clock.now))
        print("\(checks-failures)/\(checks) player checks passed")
        exit(failures == 0 ? 0 : 1)
    }
}
