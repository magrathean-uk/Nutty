import Foundation
import simd

/// The way a trunk really grew. For the rules every trunk is a straight post: a height along it and an angle
/// round it. Only the picture knows that it leans, sweeps to one side and comes back to the light. A place
/// (x, s, z) of the straight tree stands at C(s) + R(s)·(x, 0, z), where C is the middle of the trunk and R the
/// shortest turn from upright to the way it runs there. `grown` in Common.h has the same sums.
///
/// C is a cubic spline over evenly spaced knots, so place, direction and curvature all run on without a step.
/// It comes back to the upright line, and to the foot of the tree, where a leap ends and where the next begins.
/// So a leap, and everything that is measured from one tree to the next, need not know about any of this.
struct TrunkLine: Sendable {
    typealias V = SIMD3<Float>
    typealias Knot = SIMD2<Int16>
    /// Metres between two knots.
    static let step: Float = 4
    /// Knots are kept in these parts of a metre, the same for both chips.
    static let grain: Float = 4096
    /// Radians in a metre: the tightest bend anywhere, where a row of limbs comes, and at a kink. A tighter
    /// one would hide the next row behind the trunk, and squash the bark on its inner side.
    static let bend: Float = 0.026*bold, calm: Float = 0.020*(1+(bold-1)*0.6), kink: Float = 0.036*(1+(bold-1)*0.8)
    /// How strongly they bend. Tools/bend.sh measures what more or less of it would do to the view and to fairness.
    #if BEND_SWEEP
    static let bold = Float(ProcessInfo.processInfo.environment["BOLD"] ?? "") ?? 1.5
    private static let wide = bold/1.5
    #else
    static let bold: Float = 1.5
    private static let wide: Float = 1
    #endif
    /// How far down a neighbour is ever seen, and how far a line goes on over the top.
    private static let deep: Float = 240, over: Float = 60

    private let low: Int
    private let knots: [Knot]

    private func knot(_ i: Int) -> SIMD2<Float> {
        let k = knots[min(knots.count-1,max(0,i-low))]
        return SIMD2(Float(k.x),Float(k.y))/Self.grain
    }
    /// The middle of the trunk as x and z, and how far it goes aside in a metre of height.
    func at(_ height: Float) -> (place: SIMD2<Float>, tilt: SIMD2<Float>) {
        let x = height/Self.step, whole = x.rounded(.down), i = Int(whole)
        return Self.spline(knot(i-1),knot(i),knot(i+1),knot(i+2),x-whole)
    }
    static func spline(_ a: SIMD2<Float>, _ b: SIMD2<Float>, _ c: SIMD2<Float>, _ d: SIMD2<Float>, _ u: Float) -> (place: SIMD2<Float>, tilt: SIMD2<Float>) {
        let v = 1-u, u2 = u*u, u3 = u2*u
        var place = a*(v*v*v/6)+b*((3*u3-6*u2+4)/6)
        place += c*((3*u2-3*u3+3*u+1)/6)+d*(u3/6)
        var tilt = a*(-0.5*v*v)+b*(1.5*u2-2*u)
        tilt += c*(0.5+u-1.5*u2)+d*(0.5*u2)
        return (place,tilt/step)
    }
    /// The shortest turn from upright to a trunk that goes `tilt` aside in a metre.
    static func turn(_ tilt: SIMD2<Float>) -> simd_float3x3 {
        let t = simd_normalize(V(tilt.x,1,tilt.y)), w = V(t.z,0,-t.x), k = 1/(1+t.y)
        func act(_ v: V) -> V {let c = simd_cross(w,v);return v+c+simd_cross(w,c)*k}
        return simd_float3x3(act(V(1,0,0)),act(V(0,1,0)),act(V(0,0,1)))
    }
    /// The knots a shader is given: this many, the third of them just below `bottom`.
    static let window = 32
    /// Below its landing a tree stands beside the one before, which is `old`, and its foot is `lift` up that one. Two
    /// that bend each for itself would lean into each other, and the limbs of one hang before the eye on the other.
    /// So the lower trunk follows the bends of `old`, as neighbours do that reach for the same light.
    func around(_ bottom: Float, beside old: TrunkLine? = nil, lift: Float = 0) -> (first: Int, knots: [Knot]) {
        let first = Int((bottom/Self.step).rounded(.down))-2
        return (first,(0..<Self.window).map {
            let i = first+$0, own = knots[min(knots.count-1,max(0,i-low))]
            // A knot reaches two steps up. From its foot on the tree must stand as it does once it has been landed on.
            guard let old, i < -1 else {return own}
            let more = old.at(Float(i)*Self.step+lift).place*Self.grain
            return Knot(Int16((Float(own.x)+more.x).rounded()),Int16((Float(own.y)+more.y).rounded()))
        })
    }

    /// Metres that a trunk is thicker than round for the way it grew. A pine that leans builds wood on its lower side
    /// and pushes, an oak or a birch on its upper side and pulls. It is stouter under a row of limbs than over it, and
    /// a little slimmer the higher one comes. All of it is small: the claws and the rules stand on this bark.
    func swelling(_ course: Course, _ theta: Float, _ height: Float) -> Float {
        let tilt = at(height).tilt, side = simd_dot(tilt,SIMD2(sin(theta),cos(theta)))*(course.kind == .pine ? 1 : -1)
        var out = 0.085*side+0.012*(1-2*min(1,max(0,height/course.length)))
        for limb in course.limbs where abs(limb.height-0.9-height) < 1.5 {
            let y = (limb.height-0.9-height)/0.55
            out += 0.012*exp(-y*y)
        }
        return out
    }

    // MARK: How trees grow

    /// NUTTY_BEND=0 leaves every trunk straight, to compare the two in one place.
    static let on = ProcessInfo.processInfo.environment["NUTTY_BEND"] != "0"
    private final class Kept: @unchecked Sendable {
        private let lock = NSLock()
        private var lines: [SIMD2<UInt32>:TrunkLine] = [:]
        func line(_ course: Course) -> TrunkLine {
            let key = SIMD2(course.seed,course.length.bitPattern)
            lock.lock()
            defer {lock.unlock()}
            if let line = lines[key] {return line}
            if lines.count > 24 {lines = [:]}
            let line = TrunkLine(course)
            lines[key] = line
            return line
        }
    }
    private static let kept = Kept()
    /// None for the practice oak, on which records are set and pictures compared.
    static func of(_ course: Course) -> TrunkLine? {
        on && course.top == .broken && course.seed != 0 ? kept.line(course) : nil
    }

    /// What one kind of tree does: metres from one turn of its line to the next, how far those lie from the
    /// upright, the steepest lean as a slope, how round its turns are, and how many trees in a hundred have a kink.
    private struct Way {let apart, aside: ClosedRange<Float>, lean: Float, round: Int, kinked: Float}
    private static func way(_ kind: TreeKind) -> Way {
        switch kind {
        // One or two long sweeps, and a kink where a leader was lost and a side shoot took over.
        case .oak: Way(apart:13...25,aside:1.1...1.9,lean:0.232,round:1,kinked:0.6)
        // Long and clean, a slight S.
        case .pine: Way(apart:22...38,aside:1.2...2.1,lean:0.19,round:3,kinked:0.12)
        // Slim and quick to give way: more turns, and none of them wide.
        case .birch: Way(apart:11...19,aside:0.9...1.9,lean:0.23,round:2,kinked:0.2)
        // A cherry forks early and leans out for light. A beech is a smooth, heavy column.
        case .cherry: Way(apart:12...21,aside:1.0...1.9,lean:0.225,round:2,kinked:0.35)
        case .beech: Way(apart:20...34,aside:0.9...1.6,lean:0.17,round:2,kinked:0.1)
        }
    }

    init(_ course: Course) {
        let step = Self.step, way = Self.way(course.kind)
        var random = CanopySeed(seed:(course.seed ^ 0x6b43a9b5) &* 0x9e3779b1)
        for _ in 0..<3 {_ = random.next()}
        func between(_ a: Float, _ b: Float) -> Float {a+(b-a)*random.next()}
        func some(_ r: ClosedRange<Float>) -> Float {between(r.lowerBound,r.upperBound)}
        let first = -Int(Self.deep/step), last = Int((course.length+Self.over)/step), count = last-first+1
        var line = [SIMD2<Float>](repeating:.zero,count:count)
        // A knot reaches two steps either way. These two keep off the bark about a landing and below a leap.
        let start = Int((3.5/step).rounded(.up))+2, end = Int(((course.length-2)/step).rounded(.down))-2
        // On the ground no trunk begins with a bend, and what is below a landing is only seen from the tree before.
        let under = course.ground < 1 ? first-1 : Int((-1/step).rounded(.down))-2
        // Now and then one stands nearly straight.
        let grown: Float = random.next() < 0.12 ? 0.2 : 1
        var heading = between(0,2 * .pi)
        /// Points where the line turns, from a height at which it is upright to one at which it is so again.
        func turns(_ from: Float, _ to: Float, closed: Bool) -> [(height: Float, place: SIMD2<Float>)] {
            let span = abs(to-from), way1 = to > from ? Float(1) : -1
            var list = [(height:from,place:SIMD2<Float>.zero)], done: Float = 0
            while true {
                let next = some(way.apart)*(list.count == 1 ? 0.7 : 1)
                if done+next > span-(closed ? way.apart.lowerBound*0.6 : 0) {break}
                done += next
                // Rarely straight back: seen from below, high wood that crosses from one side to the other lies in the
                // picture like a felled log.
                heading += course.kind == .oak ? between(1.2,2.5) : between(1.9,3.9)
                list.append((from+way1*done,SIMD2(sin(heading),cos(heading))*(some(way.aside)*grown*Self.wide)))
            }
            list.append((to,closed ? .zero : list.last!.place))
            // No part of it may lean further than its kind does.
            func hold(_ i: Int, _ to: Int) {
                let most = way.lean*0.92*Self.wide*abs(list[i].height-list[to].height), d = list[i].place-list[to].place, far = simd_length(d)
                if far > most {list[i].place = list[to].place+d*(most/far)}
            }
            for i in list.indices.dropFirst() where i < list.count-1 {hold(i,i-1)}
            if closed {for i in list.indices.dropFirst().dropLast().reversed() {hold(i,i+1)}}
            return list
        }
        var limit = [Float](repeating:Self.bend,count:count)
        for row in course.limbs {
            for i in Int(((row.height-5)/step).rounded(.up))...Int((row.height+1)/step) where (first...last).contains(i) {limit[i-first] = Self.calm}
        }
        func lay(_ from: Int, _ to: Int, closed: Bool, kinks: Bool, share: Float = 1) {
            let a = min(from,to), b = max(from,to)
            guard b-a > 3 else {return}
            let list = turns(Float(from)*step,Float(to)*step,closed:closed)
            for i in a...b {
                let s = Float(i)*step
                for (p,q) in zip(list,list.dropFirst()) where (min(p.height,q.height)...max(p.height,q.height)).contains(s) && p.height != q.height {
                    line[i-first] = p.place+(q.place-p.place)*((s-p.height)/(q.height-p.height))
                }
            }
            // One turn stays tight: there a side shoot became the trunk.
            if kinks, list.count > 3, random.next() < way.kinked {
                let k = Int((list[1+Int(random.next()*Float(list.count-3))].height/step).rounded())
                if limit.indices.contains(k-first), limit[k-first] > Self.calm {limit[k-first] = Self.kink}
            }
            if share < 1 {for i in a...b {line[i-first] *= share}}
            let inner = (a+1)..<b
            for _ in 0..<way.round {
                let was = line
                for i in inner {line[i-first] = was[i-first]*0.5+(was[i-first-1]+was[i-first+1])*0.25}
            }
            // No trunk is drawn with a ruler between its turns either.
            for i in inner {line[i-first] += SIMD2(between(-1,1),between(-1,1))*(0.022*grown)}
            // What still bends too much gives way to its neighbours until it does not.
            for _ in 0..<400 {
                var worst: Float = 0
                for i in inner {
                    let k = i-first, off = (line[k-1]+line[k+1])*0.5-line[k], most = limit[k]*step*step*0.5, far = simd_length(off)
                    if far > most {
                        line[k] += off*(0.6*(1-most/far))
                        worst = max(worst,far/most)
                    }
                }
                // The knots beside the ends stand still and must not be bent either.
                for (k,away) in [(a-first,1),(b-first,-1)] where closed || k == from-first {
                    guard k > 0, k < count-1 else {continue}
                    let most = limit[k]*step*step, far = simd_length(line[k+away])
                    if far > most {line[k+away] *= 1-0.6*(1-most/far);worst = max(worst,far/most)}
                }
                if worst < 1.02 {break}
            }
        }
        lay(start-1,end+1,closed:true,kinks:true)
        if under > first {lay(under+1,first,closed:false,kinks:false,share:0.25)}
        low = first
        knots = line.map {Knot(Int16(($0.x*Self.grain).rounded()),Int16(($0.y*Self.grain).rounded()))}
    }
}
