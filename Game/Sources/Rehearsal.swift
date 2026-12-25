import Foundation

/// The way one took up the tree that is being climbed, a few times a second. It is kept for the
/// picture of a miss and for the place from which the branch can be tried again.
struct Track: Equatable, Sendable {
    struct Mark: Equatable, Sendable {
        var height, angle, speed, warm: Float
    }
    private(set) var marks: [Mark] = []
    private var tree = -1
    /// Thirty a second. A tree takes under a minute.
    private static let every = 4

    /// One tick of the run. The tick that ends it is always kept.
    mutating func note(_ run: Ascent) {
        if run.tree != tree {
            tree = run.tree
            marks.removeAll(keepingCapacity:true)
        }
        guard run.crossing == nil, run.ticks.isMultiple(of:Self.every) || run.phase != .climbing else {return}
        let climb = run.climb
        marks.append(Mark(height:climb.height,angle:climb.angle,speed:climb.speed,warm:climb.warm))
    }
    /// The last time the squirrel came up past a height.
    func passing(_ height: Float) -> Mark? {
        for i in marks.indices.dropLast().reversed() where marks[i].height <= height && marks[i+1].height > height {return marks[i]}
        return nil
    }
}

/// The branch that ended a run: where it stood, which side of it was hit, and where to begin again.
struct Mishap: Equatable, Sendable {
    /// What stood in the strip of bark that the picture shows, and the limb that was hit.
    let limbs: [Limb]
    let struck: Limb
    /// Where the squirrel was, and on which side the limb was: -1 its left, 0 dead ahead, 1 its right.
    let place: Climb.Hold
    let side: Float
    /// The way up to it, the latest last. It is not longer than the picture is high.
    let way: [Climb.Hold]
    /// How far round the trunk the nearest gap began, metres, positive to the right. Nil if there was none.
    let gap: Float?
    /// Where practice begins.
    let start: Start
    struct Start: Equatable, Sendable {
        let place: Climb.Hold
        let speed, warm: Float
        /// The row to be tried, and the height at which it has been passed.
        let row: Int
        let done: Float
    }

    /// Metres of bark in the picture, below the squirrel and above it.
    static let below: Float = 3.6, above: Float = 0.7

    /// Nil unless a branch has just ended this run.
    init?(_ run: Ascent, track: Track) {
        let climb = run.climb, course = climb.course
        guard run.kind == .endless, run.phase == .impact, let hit = climb.hit,
              let row = course.limbs.firstIndex(where:{$0.height == course.boughs[hit].height}) else {return nil}
        struck = course.boughs[hit]
        place = .init(height:climb.height,angle:climb.angle)
        side = climb.contactSide
        let low = climb.height-Self.below, high = climb.height+Self.above
        limbs = climb.boughs.filter {$0.height+$0.radius > low && $0.height-$0.radius < high}
        // Only what led up to it: a slip further down on the same bark would cross the line.
        var seen: [Climb.Hold] = []
        for mark in track.marks.reversed() {
            if mark.height < low || mark.height > (seen.last?.height ?? .infinity)+0.05 {break}
            seen.append(.init(height:mark.height,angle:mark.angle))
        }
        way = seen.reversed()+[place]
        gap = Self.opening(climb,at:struck.height).map {$0*Course.radius}
        start = Self.start(climb,row:row,foot:run.tree == 0 ? 0 : Crossing.landingHeight,track:track)
    }

    /// The least turn to where the body has clear bark in a row, radians.
    static func opening(_ climb: Climb, at height: Float) -> Float? {
        let row = climb.boughs.filter {$0.height == height}, half = Climb.Tuning.bodyHalfWidth
        func open(_ turn: Float) -> Bool {
            row.allSatisfy {abs(Climb.wrap(climb.angle+turn-$0.angle)) >= $0.halfWidth+half-0.0005}
        }
        let edges = row.flatMap {limb -> [Float] in
            let middle = Climb.wrap(limb.angle-climb.angle), reach = limb.halfWidth+half
            return [Climb.wrap(middle-reach),Climb.wrap(middle+reach)]
        }
        return edges.filter(open).min {abs($0) < abs($1)}
    }

    /// On clear bark, early enough for the whole warning and a moment to settle, at the speed the
    /// squirrel had there. Where the bark below the row is too short for that, a row earlier.
    private static func start(_ climb: Climb, row: Int, foot: Float, track: Track) -> Start {
        let course = climb.course, limbs = course.limbs, long = Climb.Tuning.bodyHalfLength
        func top(_ row: Int) -> Float {
            limbs[row].height+course.boughs.filter {$0.height == limbs[row].height}.map(\.radius).max()!+long
        }
        var first = row
        func bottom(_ row: Int) -> Float {row > 0 ? top(row-1)+0.05 : foot}
        /// Metres to spare between the bark below a row and the place from which the row is in sight, 0.16 s at least.
        func spare(_ row: Int) -> Float {
            limbs[row].height-course.sight(row)-bottom(row)-0.16*Climb.Pace.speed(course.warm+limbs[row].height)*course.drive.speed
        }
        while first > 0 && spare(first) < 0 {
            // Where all rows are close, the one with the longest way up to it among the three before.
            if course.drive.rows > 4 {first = (max(0,row-3)..<row).reversed().max {spare($0) < spare($1)}!;break}
            first -= 1
        }
        let settle = 0.3*Climb.Pace.speed(course.warm+limbs[first].height)*course.drive.speed
        let height = max(bottom(first),limbs[first].height-course.sight(first)-settle)
        let mark = track.passing(height)
        let warm = mark?.warm ?? climb.warm, usual = Climb.Pace.speed(warm)*course.drive.speed
        return Start(place:.init(height:height,angle:mark?.angle ?? climb.angle),speed:min(usual,mark?.speed ?? usual),
                     warm:warm,row:row,done:top(row)+0.25*usual)
    }

    /// What happened, in a few words.
    var words: String {
        if abs(side) < 0.4 {return "Straight into a branch"}
        return "Caught the \(side > 0 ? "left" : "right") side of a branch"
    }
    /// And what would have helped.
    var advice: String? {
        guard let gap, abs(gap) > 0.001 else {return nil}
        return "The gap began \(max(1,Int((abs(gap)*100).rounded()))) cm to the \(gap > 0 ? "right" : "left")"
    }
}
