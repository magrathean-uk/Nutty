import Foundation
import simd

/// Right-handed, Y towards the crown. A positive turn moves clockwise on the bark
/// when facing up from outside the trunk, with the right paw at positive X at zero.
struct Limb: Equatable, Sendable {
    let height: Float
    let angle: Float
    let halfWidth: Float
    let radius: Float
}

/// Something to pick up on the way, resting on the bark. Contact is enough to take it.
struct Find: Equatable, Sendable {
    enum Kind: Int, Sendable, CaseIterable {case acorn, heart, speed, fireball}
    /// Counted from the foot of its own tree.
    let id: Int
    let kind: Kind
    let height: Float
    let angle: Float
    /// Acorns of one trail share a number. Taking all of them earns one more.
    var trail: Int = -1
}

/// The fire that a fireball sets to the squirrel, as pictures and sound need it. The rules count the ticks, see
/// `Ascent`, and everything seen or heard follows these few numbers, so that flames, coat and sound go together.
struct Blaze: Equatable, Sendable {
    /// Seconds of the whole blaze, and of the time in which the coat is whole again.
    static let burns: Float = 6, heals: Float = 9
    /// 0 without a flame, 1 in full fire. It rises within 0.35 s and dies down over the last second.
    var heat: Float = 0
    /// Seconds since it caught, and until the last flame is out.
    var age: Float = 0, left: Float = 0
    /// How burnt the coat is: 0 whole, 1 at the end of the fire, then back to 0 while the hair grows again.
    var singe: Float = 0
    /// Embers in what is left of the hair, 1 while it burns and gone about 2.5 s after the last flame.
    var embers: Float = 0

    /// `since` counts from when it caught and `out` from the last flame, both in seconds.
    static func at(since: Float?, left: Float, out: Float?) -> Blaze {
        func soft(_ x: Float) -> Float {let t = min(1,max(0,x));return t*t*(3-2*t)}
        if let since, left > 0 {
            return Blaze(heat:soft(since/0.35)*soft(left/1),age:since,left:left,singe:soft((since-0.6)/3.5),embers:soft(since/1.2))
        }
        guard let out, out < heals else {return Blaze()}
        // It smokes for a moment, then the new hair comes, quickly at first.
        return Blaze(singe:1-soft((out-1.2)/(heals-1.2)),embers:1-soft(out/2.5))
    }
}

/// How fast the player wants the endless run to be. A wood is grown for one of these and proved at it.
/// `easy` is the same all the way. The other two ask a little more with every tree, see `Drive`.
enum Tempo: String, CaseIterable, Codable, Sendable {
    case easy, standard, hard
    /// Hearts at the start of a run, and the most that one can have.
    var hearts: Int {self == .hard ? 2 : 3}
    /// What an acorn counts.
    var worth: Int {self == .hard ? 2 : 1}
    /// Metres of the ramp that a square hit costs.
    var fall: Float {self == .hard ? 34 : 20}
    /// A winged seed: how much faster, and for how many ticks. It is over before the row after next can be seen.
    /// At full speed the usual one gives 6.25 m/s for two seconds, or for 1.7 where the rows are close.
    var boost: Float {self == .hard ? 1.32 : 1.25}
    func boostTicks(_ drive: Drive) -> Int {self == .hard ? 174 : drive.rows > 4 ? 200 : 240}
    /// How much worse wet bark, ice and gusts are than usual.
    var bite: Float {self == .hard ? 1.4 : 1}
    /// How far the rows of a stretch have gone from easy ones, 0, to the hardest, 1.
    func demand(_ stretch: Int) -> Float {
        switch self {
        case .easy: min(0.35,Float(stretch-1)/20)
        case .standard: min(1,Float(stretch-1)/10)
        case .hard: min(1,Float(stretch+4)/10)
        }
    }
}

/// What one tree asks of the player. Lengths are shares of `Forest.room`, which grows with the speed.
struct Drive: Equatable, Sendable {
    /// A share of the usual speed.
    var speed: Float
    /// How far apart its rows stand, against the usual woods.
    var gaps: Float
    /// How far below a row it is in view at least, and at most. A row is never counted as seen before the one below it
    /// is left behind.
    var near, sight: Float
    /// Seconds from a row coming into view to the latest turn that must still work.
    var warning: Float
    /// How many of its rows force a turn, how many have their way through on the far side of a wall of two limbs,
    /// and how much narrower the ways through are. All 0 in the usual woods.
    var ask: Float = 0, wall: Float = 0, tight: Float = 0
    /// Rows to a stretch.
    var rows = 4
    /// The same warning in ticks, with a little to spare.
    var patience: Int {Int(warning*120)+1}

    static let easy = Drive(speed:0.8,gaps:1.15,near:2.95,sight:2.95,warning:1.3)
    static let usual = Drive(speed:1,gaps:1,near:2.6,sight:2.6,warning:1.1)
    init(speed: Float, gaps: Float, near: Float, sight: Float, warning: Float, ask: Float = 0, wall: Float = 0, tight: Float = 0, rows: Int = 4) {
        (self.speed,self.gaps,self.near,self.sight,self.warning) = (speed,gaps,near,sight,warning)
        (self.ask,self.wall,self.tight,self.rows) = (ask,wall,tight,rows)
    }
}

/// A second place on a tree, higher up and further round than the usual one. It is proved when the tree is grown.
struct Perch: Equatable, Sendable {
    /// 1 to the right of the usual landing and -1 to its left, and how far, in radians.
    let side, turn: Float
    /// Metres above the foot of the tree.
    let height: Float
    /// A strawberry lies at the end of the string.
    let heart: Bool
}

/// One tree to climb: where its limbs are, what lies on the bark and where the climb ends.
/// Heights are metres above the foot of this tree. Every trunk has the same nominal radius.
struct Course: Equatable, Sendable {
    enum Top: Equatable, Sendable {
        /// The trunk goes on into a leafy crown. Reaching `length` is the finish.
        case crown
        /// The trunk is broken off just above `length`, and the squirrel leaps on from there.
        case broken
    }
    let length: Float
    /// Ordered by height. Side limbs share the height of one of these.
    let limbs: [Limb]
    let sideLimbs: [Limb]
    var finds: [Find] = []
    var top = Top.crown
    /// Turns the bark round the trunk in radians, so that two trees do not show the same scars.
    var barkTurn: Float = 0
    /// What sort of stretch of the wood it stands in. See TreeKind.
    var stand = 0
    /// Picks the shapes of the outer boughs, the twigs and the trees around.
    var seed: UInt32 = 0
    /// How far the forest floor lies below the foot. A run starts just above it, and a leap ends
    /// a few metres up the next trunk, so that the trees around can be seen to stand on something.
    var ground: Float = 0.5
    /// How far up its ramp the squirrel is at the foot, at most. The tree is made for that pace.
    var warm: Float = 0
    /// The pace for which its rows were laid out, and at which it is climbed.
    var tempo = Tempo.standard
    /// Its number in the run, which says how much it asks for.
    var stage = 0
    /// `tempo.drive(stage)`, kept here because every tick of a climb asks for it.
    var drive = Drive.usual
    /// A second place on which a leap to this tree may end, if it has one. See `Dare` in Ascent.swift.
    var perch: Perch?
    /// The wood has pale, grey, brown and dark oaks. The practice oak keeps the scanned colour.
    var tone: SIMD4<Float> {
        let tones: [SIMD4<Float>] = [[1.16,0.99,0.80,0],[0.90,0.98,1.10,0],[1,1,1,0],[1.32,1.29,1.22,0],
                                     [0.70,0.69,0.68,0],[0.94,1.10,0.80,0]]
        return seed == 0 ? [1,1,1,0] : tones[Int(seed/7%6)]
    }
    var boughs: [Limb] {limbs+sideLimbs}

    static let radius: Float = 0.30
    /// The old oak, kept as it is for practice, records and measurements.
    static let practice = Course(length: length, limbs: limbs, sideLimbs: sideLimbs)
    static let length: Float = 18
    static let limbs: [Limb] = [
        .init(height: 3.6, angle: 0.22, halfWidth: 0.51, radius: 0.136),
        .init(height: 7.6, angle: -0.58, halfWidth: 0.62, radius: 0.155),
        .init(height: 12.0, angle: -0.35, halfWidth: 0.57, radius: 0.15),
        .init(height: 16.0, angle: 0.47, halfWidth: 0.65, radius: 0.166)
    ]
    /// Side boughs, two at each primary height. They are ordinary solid limbs and must all be
    /// drawn. None comes within 1.2 rad of the front, so the front route is left to `limbs`;
    /// together with `limbs` they block the tested fixed tilts and most lines followed
    /// after a single timed turn. Each height keeps an opening round the back, staggered from the next.
    /// The angles were searched for that; rerun the bypass checks after changing any of them.
    static let sideLimbs: [Limb] = [
        .init(height: 3.6, angle: 2.92, halfWidth: 0.50, radius: 0.15),
        .init(height: 3.6, angle: -1.83, halfWidth: 0.60, radius: 0.15),
        .init(height: 7.6, angle: 1.70, halfWidth: 0.50, radius: 0.15),
        .init(height: 7.6, angle: -2.43, halfWidth: 0.65, radius: 0.15),
        .init(height: 12.0, angle: 1.80, halfWidth: 0.60, radius: 0.15),
        .init(height: 12.0, angle: -2.00, halfWidth: 0.65, radius: 0.15),
        .init(height: 16.0, angle: 3.00, halfWidth: 0.60, radius: 0.15),
        .init(height: 16.0, angle: -1.63, halfWidth: 0.40, radius: 0.15)
    ]
    static func radial(_ theta: Float) -> SIMD3<Float> { SIMD3(sin(theta), 0, cos(theta)) }
    static func tangent(_ theta: Float) -> SIMD3<Float> { SIMD3(cos(theta), 0, -sin(theta)) }
}

/// Shared Swift / Metal vertex, three consecutive float4. The integer part of
/// position.w selects the material. On wood only, its fraction stores one quarter
/// of the trunk blend weight. uvAux.zw then carries the trunk chart at the joint.
/// On leaves the fraction stores half a wind cycle, uvAux.w is distance along
/// the leaf from the anchored petiole in units of the texture cell height.
struct OakVertex {
    var position: SIMD4<Float>
    var normal: SIMD4<Float>
    var uvAux: SIMD4<Float>
    init(_ p: SIMD3<Float>, _ n: SIMD3<Float>, _ uv: SIMD2<Float>, material: Float = 0, occlusion: Float = 1, aux: SIMD2<Float> = .zero) {
        position = SIMD4(p, material)
        normal = SIMD4(n, occlusion)
        uvAux = SIMD4(uv.x, uv.y, aux.x, aux.y)
    }
}
struct OakMesh {
    var vertices: [OakVertex] = []
    var indices: [UInt32] = []
}

enum RunPhase: Equatable { case ready, climbing, paused, impact, summit }
/// `hind` is both hind feet landing in a bound.
enum Contact: Equatable { case left, right, hind, scrape, collision, clear, finish }

/// What sort of tree a course is dressed as. It changes how the wood looks and nothing that the rules know:
/// the trunk, the foot of every limb and all that lies on the bark stay where the course has them.
///
/// To add one: a case here with its share in `of`, its `Habit`, its limbs in `Grove.init`, pixel functions
/// with a KIND of their own in Kinds.h, and a line in `KindModel`.
enum TreeKind: UInt32, CaseIterable, Sendable {
    case oak = 0, pine = 1, birch = 2, cherry = 3, beech = 4

    /// The practice oak and the first tree of every run stay oaks. They alone stand on the floor of the wood.
    /// All others draw their kind from their own seed, which comes from that of the wood and their number.
    static func of(_ course: Course) -> TreeKind {
        guard course.top == .broken, course.ground > 1 else {return .oak}
        #if targetEnvironment(simulator)
        // It has no room for the pictures of the others. See HIGH in Common.h.
        return .oak
        #else
        if let forced {return forced}
        var x = course.seed ^ 0x3c6ef372
        x = (x ^ (x >> 16)) &* 0x7feb352d
        x = (x ^ (x >> 15)) &* 0x846ca68b
        let drawn = Float((x ^ (x >> 16)) >> 8)/16777216, share = shares[course.stand%shares.count]
        var sum: Float = 0
        for (kind,part) in share {
            sum += part
            if drawn < sum {return kind}
        }
        return .oak
        #endif
    }
    /// A wood is no lucky dip. Trees of a kind stand together for a stretch, where the ground or the light suits
    /// them: oaks most, then pines on sand, birches where a gap let the light in, and a cherry now and then.
    private static let shares: [[(TreeKind,Float)]] = [
        [(.cherry,0.10),(.beech,0.12),(.birch,0.07),(.pine,0.03)],
        [(.pine,0.76),(.birch,0.12)],
        [(.birch,0.62),(.cherry,0.14)]
    ]
    /// Which of these stretches tree `number` stands in, 0 to 2. Each is three to six trees long.
    static func stand(wood: UInt32, tree number: Int) -> Int {
        var end = 0, n: UInt32 = 0, last = 0
        while true {
            var x = (wood &+ n &* 0x9e3779b9) ^ 0x2545f491
            x = (x ^ (x >> 16)) &* 0x7feb352d
            x = (x ^ (x >> 15)) &* 0x846ca68b
            x ^= x >> 16
            let drawn = Int(x%100)
            // Never the same twice, so that a stretch of pines ends.
            var kind = drawn < 44 ? 0 : drawn < 74 ? 1 : 2
            if n > 0 && kind == last {kind = kind == 0 ? 1+Int(x>>8 & 1) : 0}
            end += 3+Int((x >> 10)%4)
            if number < end {return kind}
            (last,n) = (kind,n+1)
        }
    }
    /// NUTTY_KIND=pine dresses every tree after the first as one kind, to compare two in one place.
    private static let forced: TreeKind? = {
        guard let name = ProcessInfo.processInfo.environment["NUTTY_KIND"] else {return nil}
        return allCases.first {"\($0)" == name}
    }()
}
extension Course {
    var kind: TreeKind {TreeKind.of(self)}
    var birch: Bool {kind == .birch}
}
