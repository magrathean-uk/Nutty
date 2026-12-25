import Foundation

/// The endless run at its new speed, climbed by model players and measured:
///   swiftc -O -swift-version 6 -parse-as-library Sources/{World,Climb,Tilt,Ascent,Season,Forest}.swift Tests/SpeedChecks.swift -o <out> && <out> [woods] [weather]
/// With `weather` at the end the bark is wet and icy and the gusts push, and the same bounds hold.
///
/// The players are models, not people. Their reactions, errors and lapses are guesses taken over from
/// the study of 24 December, so the numbers compare one set of rules with another. They do not say how
/// long somebody will last.

/// How one player sees and steers.
struct Player: Sendable {
    let name: String
    /// Reaction to a row coming into view, s: mean and spread, held within 0.25 to 0.6.
    let react, spread: Float
    /// Error of the place aimed for, rad.
    let aim: Float
    /// Chance per row of turning the wrong way, and of seeing that and going back.
    let wrong, notice: Float
    /// Chance per row of looking away for a further 0.4 to 1.2 s.
    let lapse: Float
    /// Fastest the hand swings the phone, degrees per second.
    let hand: Float
    /// How old the picture is that the hand acts on, s, and how far ahead the turn is foreseen, s.
    let lag, foresee: Float

    static let all = [
        Player(name:"weak",react:0.50,spread:0.08,aim:0.10,wrong:0.05,notice:0.6,lapse:0.020,hand:110,lag:0.14,foresee:0.12),
        Player(name:"middling",react:0.40,spread:0.06,aim:0.07,wrong:0.025,notice:0.75,lapse:0.010,hand:130,lag:0.11,foresee:0.14),
        Player(name:"good",react:0.32,spread:0.04,aim:0.05,wrong:0.010,notice:0.9,lapse:0.003,hand:150,lag:0.09,foresee:0.15),
    ]
}

struct Dice {
    var random: Forest.Random
    mutating func unit() -> Float {random.unit()}
    mutating func normal() -> Float {sqrtf(-2*logf(max(1e-7,random.unit())))*cosf(2 * .pi*random.unit())}
}

/// A player at work: sees a row, waits, picks the nearest opening and leans the phone.
struct Human {
    let player: Player
    private var dice: Dice
    private var tilt = Tilt()
    private var hand: Float = 0
    private var angles = [Float](repeating:0,count:64)
    private var demands = [Float](repeating:0,count:8)
    private var tick = 0
    private var row = -1, seen = 0, wait = 0, decided = false, again = -1
    private var target: Float?
    private var index = 0

    init(_ player: Player, seed: UInt32) {
        self.player = player
        dice = Dice(random:Forest.Random(seed:seed,number:77))
    }
    mutating func newTree() {row = -1; index = 0; target = nil}

    static func opening(_ climb: Climb, _ height: Float) -> Float {
        let limbs = climb.boughs.filter {$0.height == height}
            .map {(Climb.wrap($0.angle-climb.angle),$0.halfWidth+Forest.body)}.sorted {$0.0 < $1.0}
        var best = Float.infinity
        for i in limbs.indices {
            let a = limbs[i], b = limbs[(i+1)%limbs.count]
            let low = a.0+a.1, high = b.0-b.1+(i+1 == limbs.count ? 2 * .pi : 0)
            if high <= low {continue}
            let inset = min(0.12,(high-low)/2)
            for turn: Float in [-2 * .pi,0,2 * .pi] {
                let near = min(max(0,low+inset+turn),high-inset+turn)
                if abs(near) < abs(best) {best = near}
            }
        }
        return best.isFinite ? best : 0
    }

    mutating func steer(_ climb: Climb) -> Float {
        tick += 1
        let limbs = climb.course.limbs
        func top(_ i: Int) -> Float {limbs[i].height+0.19+Climb.Tuning.bodyHalfLength}
        index = min(index,limbs.count)
        while index > 0 && top(index-1) > climb.height {index -= 1}
        while index < limbs.count && top(index) <= climb.height {index += 1}
        if tick == 1 {angles = angles.map {_ in climb.angle}}
        angles[tick&63] = climb.angle

        if index < limbs.count && climb.height >= limbs[index].height-SpeedChecks.sight(climb.course,index) {
            if row != index {
                (row,seen,decided,again) = (index,0,false,-1)
                var time = min(0.6,max(0.25,player.react+player.spread*dice.normal()))
                if dice.unit() < player.lapse {time += 0.4+0.8*dice.unit()}
                wait = Int(time*120)
            }
            seen += 1
            if !decided && seen > wait {
                decided = true
                var turn = Self.opening(climb,limbs[row].height)
                if abs(turn) > 0.02 && dice.unit() < player.wrong {
                    turn = -turn
                    if dice.unit() < player.notice {again = seen+Int(player.react*120)}
                }
                target = climb.angle+turn+player.aim*dice.normal()
            }
            if decided && seen == again {
                target = climb.angle+Self.opening(climb,limbs[row].height)+player.aim*dice.normal()
            }
        }

        // The hand, acting on a picture a little old.
        let back = Int(player.lag*120)
        let was = angles[(tick-min(back,tick-1))&63], before = angles[(tick-min(back+6,tick-1))&63]
        var wanted: Float = 0
        if let target {
            let error = target-was-player.foresee*(was-before)*20
            // It asks for a rate of turn and knows the steering, so a stronger turn gets a smaller lean.
            if abs(error) > 0.06 {wanted = copysign(2+13*min(1,(0.24+3*abs(error))/SpeedChecks.turning),error)}
        }
        let most = player.hand/120
        hand += min(most,max(-most,wanted-hand))
        // A hand never holds quite still. The game's own dead zone and filter take it from here.
        let radians = Double(hand+0.3*dice.normal()) * .pi/180
        demands[tick&7] = tilt.read(x:sin(radians),y:-cos(radians),at:Double(tick)/120,idle:false)
        // 50 ms from the sensor to the physics.
        return tick > 6 ? demands[(tick-6)&7] : 0
    }
}

struct Outcome: Sendable {
    var seconds: Float = 0, hits = 0, dead = false, metres = 0.0
    /// Seconds from each landing to the next leap, without a hit in between.
    var legs: [Float] = []
}

/// What the players and the held steering made of one wood.
struct Wooded: Sendable {
    var players: [Outcome] = []
    /// How long somebody lasts who never steers, or holds a full turn.
    var held: [Float] = []
}

@main
struct SpeedChecks {
    #if OLD
    static func sight(_ course: Course, _ row: Int) -> Float {Forest.sight}
    static let turning = Climb.Tuning.turnSpeed
    #else
    static func sight(_ course: Course, _ row: Int) -> Float {course.sight(row)}
    static let turning = Climb.Tuning.turnSpeed*Climb.Legs.quick.turn
    #endif
    static let limit: Float = 180
    static let weather = CommandLine.arguments.contains("weather")
    nonisolated(unsafe) static var failures = 0, checks = 0
    static func expect(_ passed: Bool, _ what: String) {
        checks += 1
        if !passed {failures += 1; print("FAIL",what)}
    }

    static func play(_ trees: inout [Course], _ seed: UInt32, limit: Float, _ steer: (Ascent) -> Float,
                     _ news: (RunEvent) -> Void = {_ in}) -> Outcome {
        #if OLD
        var run = Ascent(.endless,seed:seed,first:trees[0]), out = Outcome(), given = 0
        #else
        var run = Ascent(.endless,seed:seed,first:trees[0],weather:weather), out = Outcome(), given = 0
        #endif
        run.start()
        var landed: Int?, clean = true
        while run.phase == .climbing && Float(run.ticks) < limit*120 {
            if given == run.tree {
                given += 1
                if trees.count == given {trees.append(Forest(seed:seed,tempo:trees[0].tempo).tree(given))}
                run.expect(trees[given],number:given)
            }
            for event in run.step(steer:run.crossing == nil && run.slip == nil ? steer(run) : 0) {
                news(event)
                switch event {
                case .hurt: out.hits += 1; clean = false
                case .landed: landed = run.ticks; clean = true
                case .leapt: if let landed, clean {out.legs.append(Float(run.ticks-landed)/120)}
                case .ended: out.dead = true
                default: break
                }
            }
        }
        out.seconds = Float(run.ticks)/120
        out.metres = run.metres
        return out
    }

    /// The easy pace is the one that must not become harder. How long people last at the others is a matter of
    /// Tests/PlayerChecks.swift. TEMPO=standard or hard plays those here, without the bounds.
    static let tempo = ProcessInfo.processInfo.environment["TEMPO"].flatMap(Tempo.init) ?? .easy
    static func wood(_ seed: UInt32) -> Wooded {
        var trees = [Forest.opening(tempo)], wood = Wooded()
        for player in Player.all {
            var human = Human(player,seed:seed &* 31 &+ UInt32(player.react*1000))
            // The hand and the eye are closures' own, so that the run stays a pure function of steering.
            var fresh = false
            wood.players.append(play(&trees,seed,limit:limit,{run in
                if fresh {human.newTree(); fresh = false}
                return human.steer(run.climb)
            },{event in
                switch event {
                case .hurt, .landed: fresh = true
                default: break
                }
            }))
        }
        for steer: Float in [0,1,-1] {wood.held.append(play(&trees,seed,limit:limit,{_ in steer}).seconds)}
        return wood
    }

    static func main() async {
        let count = CommandLine.arguments.dropFirst().first.flatMap {Int($0)} ?? 200
        let clock = ContinuousClock(), began = clock.now
        var woods: [Wooded] = []
        await withTaskGroup(of:Wooded.self) {group in
            var next = 0
            func add() {
                if next == count {return}
                let seed = UInt32(4001+next*101)
                next += 1
                group.addTask {wood(seed)}
            }
            for _ in 0..<ProcessInfo.processInfo.activeProcessorCount {add()}
            for await wood in group {woods.append(wood); add()}
        }
        print("\(count) woods, runs of at most \(Int(limit)) s, \(weather ? "in all weathers" : "on firm bark")")
        print("player     alive 1 min  2 min  3 min  hits a minute  median metres")
        var alive: [[Double]] = [], hits: [Double] = []
        for (i,player) in Player.all.enumerated() {
            let runs = woods.map {$0.players[i]}
            let left = [60,120,180].map {t in Double(runs.filter {!$0.dead || $0.seconds > Float(t)}.count)/Double(count)}
            let rate = Double(runs.reduce(0) {$0+$1.hits})/Double(runs.reduce(0) {$0+$1.seconds})*60
            alive.append(left)
            hits.append(rate)
            print(player.name.padding(toLength:10,withPad:" ",startingAt:0),
                  String(format:"%9.1f%% %5.1f%% %5.1f%%  %8.2f  %12.0f",left[0]*100,left[1]*100,left[2]*100,rate,
                         runs.map(\.metres).sorted()[count/2]))
        }
        let legs = woods.flatMap {$0.players}.flatMap(\.legs).sorted()
        let held = (0..<3).map {k in woods.map {$0.held[k]}.max()!}
        print(String(format:"from landing to leap: least %.1f s, median %.1f s",legs.first ?? 0,legs.isEmpty ? 0 : legs[legs.count/2]))
        print(String(format:"longest run without steering %.1f s, holding a full turn right %.1f s, left %.1f s",held[0],held[1],held[2]))
        #if !OLD
        table()
        // Bounds with room for the luck of the woods. The models were at 99% and 0.13 in the old climb.
        if tempo == .easy {
        expect(alive[1][0] >= 0.98 && alive[1][2] >= 0.95,"the middling player lasts")
        expect(alive[2][2] >= 0.985,"the good player lasts")
        expect(alive[0][0] >= 0.90,"the weak player gets through the first minute")
        expect(hits[2] < hits[1] && hits[1] < hits[0],"skill counts")
        expect((legs.first ?? 0) >= 25,"at least 25 s between two leaps")
        }
        expect(held.allSatisfy {$0 < 60},"nobody lasts a minute without steering")
        #endif
        let took = began.duration(to:clock.now)
        print("took",took)
        print("\(checks-failures)/\(checks) speed checks passed")
        exit(failures == 0 ? 0 : 1)
    }

    #if !OLD
    /// The run itself, climbed cleanly: speed, bounds and the time a row is in view.
    static func table() {
        let open = Course(length:4000,limbs:[],sideLimbs:[])
        var run = Ascent(.endless,seed:1,first:open)
        run.start()
        var top: Float?, jump: Float = 0, last: Float = 0, quickest: Float = 0, strides: [Float] = []
        print("second  speed m/s  metres  stride m  bounds a second  row in view s  rows apart m")
        for tick in 1...7200 {
            _ = run.step(steer:0)
            let climb = run.climb, speed = climb.speed
            jump = max(jump,abs(speed-last)*120)
            last = speed
            strides.append(climb.stride)
            if tick > 120 {quickest = max(quickest,climb.stride-strides[tick-121])}
            if top == nil && speed >= 4.999 {top = Float(tick)/120}
            if [120,600,900,1200,1800,3600,7200].contains(tick) {
                let room = Forest.room(climb.warm)
                print(String(format:"%6d %10.2f %7.1f %9.2f %16.2f %14.2f %13.1f",tick/120,speed,run.metres,climb.strideLength,
                             speed/climb.strideLength,Forest.sight*room/speed,3.47*room))
            }
        }
        expect((top ?? 99) <= 15.05,"full speed within 15 s, \(top ?? 99)")
        expect(run.climb.speed == Climb.Pace.full,"and it stays there")
        expect(jump <= Climb.Pace.gain+0.01,"speed never jumps, \(jump) m/s²")
        expect(quickest <= 6,"no more than six bounds a second, \(quickest)")
        // A hit costs a little of the ramp, and the pace comes back.
        let limb = Limb(height:200,angle:0,halfWidth:0.5,radius:0.15)
        run = Ascent(.endless,seed:1,first:Course(length:4000,limbs:[limb],sideLimbs:[]))
        run.start()
        while run.slip == nil {_ = run.step(steer:0)}
        while run.slip != nil {_ = run.step(steer:0)}
        let freed = run.ticks
        var brisk: Float = 0
        while run.climb.speed < 4.999 {
            _ = run.step(steer:0)
            if brisk == 0 && run.climb.speed > 4.2 {brisk = Float(run.ticks-freed)/120}
        }
        print(String(format:"after a hit: 4.2 m/s in %.1f s, full speed in %.1f s",brisk,Float(run.ticks-freed)/120))
        expect(brisk > 0 && brisk < 2 && Float(run.ticks-freed)/120 < 6,"the pace comes back quickly after a hit")
    }
    #endif
}
