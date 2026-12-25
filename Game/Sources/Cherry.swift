import Foundation

/// The kinds of plates an oak can have. `Bark.h` has the same numbers.
enum Rind: Int, CaseIterable, Sendable {
    /// The first is that of Tools/Plates.cpp. The last is the thin bark that all oaks have high up.
    case old = 0, ropes, flakes, blocks, net, young
    var picture: String {
        switch self {
        case .old: "Plates"
        case .ropes: "Ropes"
        case .flakes: "Flakes"
        case .blocks: "Blocks"
        case .net: "Net"
        case .young: "Young"
        }
    }
    /// What an oak wears at its foot comes from its seed, and partly from what else marks it out.
    static func of(_ seed: UInt32, _ mark: Habit.Mark) -> Rind {
        var x = (seed ^ 0x1b873593) &* 0xcc9e2d51
        x = (x ^ (x >> 15)) &* 0x846ca68b
        let drawn = Int((x ^ (x >> 16))%100)
        switch mark {
        // A trunk that turns shows it best in long ridges.
        case .spiral: return drawn < 60 ? .ropes : .net
        case .fluted: return drawn < 50 ? .ropes : .flakes
        case .silver: return drawn < 55 ? .net : .flakes
        // The scar was made to stand in the first kind.
        case .scarred: return drawn < 70 ? .old : .blocks
        default: return [.old,.ropes,.flakes,.blocks,.net][drawn%5]
        }
    }
}

extension Habit {
    /// A wild cherry or a beech: a straight stem with a smooth skin and next to no moss. See Cherry.h.
    init(smooth course: Course) {
        self.init(0)
        var random = CanopySeed(seed:(course.seed ^ 0x7ed55d16) &* 0x9e3779b1)
        _ = random.next()
        func between(_ a: Float, _ b: Float) -> Float {a+(b-a)*random.next()}
        grain = between(-0.03,0.03)
        (plates,moss) = (2,-0.55)
        // Picks the piece of the marks, as on a birch.
        crust = random.next()
        (relief,figure) = (0.22,0.55)
        (girth,twigs,stubs) = (0.86,3,0)
        if course.kind == .beech {
            // Its limbs are stout and its foot is fluted. The shader knows it by the tiles.
            (plates,girth,figure) = (10,1.04,0.8)
            flutes = 0.004
        }
    }
}
