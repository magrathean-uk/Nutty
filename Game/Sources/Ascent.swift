import Foundation

/// The way from the top of one tree to the trunk of the next. The simulation only counts its
/// ticks. `Flight.swift` turns them into a picture.
struct Crossing: Equatable, Sendable {
    /// From the last grip on the old tree to the first on the new one, 1.4 s.
    static let ticks = 168
    /// Trunk to trunk, how far the squirrel drops, and where it lands above the new tree's foot.
    static let distance: Float = 5.6, drop: Float = 2.0, landingHeight: Float = 1.7
    /// Where it leaves the old bark. `landing` is on the new trunk, on the side that faces the
    /// old one, so the angle and the feel of left and right carry over.
    let launch, landing: Climb.Hold
    var tick = 0
    var progress: Float {Float(tick)/Float(Self.ticks)}
}

/// Losing the grip with a heart to spare: the claws drag down the bark towards the open side.
struct Slip: Equatable, Sendable {
    static let ticks = 108
    let from, to: Climb.Hold
    var tick = 0
}

/// What one tick brought, in order.
enum RunEvent: Equatable, Sendable {
    case contact(Contact)
    case took(Find)
    /// The last acorn of a trail. It is worth one more.
    case trail(Int)
    /// A square hit that cost a heart. The `.collision` contact comes just before it.
    case hurt(heartsLeft: Int)
    /// Back on the bark after a slip, steering again.
    case recovered
    /// The fireball went through this limb, an index into `course.boughs`.
    case broke(Int)
    case boost(Bool)
    case leapt
    case landed
    case ended
}

/// A whole run: one practice oak, or tree after tree until the hearts are gone. Every tick
/// depends only on the seed and the steering so far, so a run can be replayed.
struct Ascent: Equatable, Sendable {
    enum Kind: String, CaseIterable, Sendable {case practice, endless}
    static let fullHearts = 3
    static let boostTicks = 360, boostPace: Float = 1.25

    let kind: Kind
    let seed: UInt32
    /// The climb on the tree under the paws, or the one just left while in the air.
    private(set) var climb: Climb
    /// Trees left behind. The first one is number 0.
    private(set) var tree = 0
    private(set) var hearts = Ascent.fullHearts
    private(set) var acorns = 0
    private(set) var charged = false
    private(set) var boostLeft = 0
    /// Ids of the finds taken on this tree.
    private(set) var taken: Set<Int> = []
    private(set) var crossing: Crossing?
    private(set) var slip: Slip?
    private(set) var ticks = 0
    /// Fresh height on the trees before this one.
    private var climbed = 0.0

    init(_ kind: Kind = .practice, seed: UInt32 = 0) {
        self.kind = kind
        self.seed = seed
        climb = Climb(course:kind == .practice ? .practice : Forest(seed:seed).tree(0))
    }
    /// The next tree, once the squirrel is past the last limb of this one.
    var next: Course? {
        guard kind == .endless, climb.passed == climb.course.limbs.count else {return nil}
        return Forest(seed:seed).tree(tree+1)
    }
    /// Fresh metres of bark climbed. Falling, slipping and flying add nothing.
    var metres: Double {climbed+Double(climb.height)}
    var phase: RunPhase {climb.phase}

    mutating func start() {
        self = Ascent(kind,seed:seed)
        climb.start()
    }
    mutating func pause() {climb.pause()}
    mutating func resume() {climb.resume()}

    mutating func step(steer: Float) -> [RunEvent] {
        guard phase == .climbing else {return []}
        ticks += 1
        return climb.step(steer:steer).map {.contact($0)}
    }
}
