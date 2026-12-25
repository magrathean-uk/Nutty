import Foundation
import simd

/// The trees round about: where they stand and which of their storeys are in view. Every trunk of the
/// climb is as tall as a mast, so its neighbours are too. Each has two storeys of its own that stand on top
/// of each other by turns, and the same ring stands round every tree of the climb.
enum FarOaks {
    typealias V = SIMD3<Float>
    /// Tools/RingWood.cpp grows them to this height.
    static let storey: Float = 8
    /// After so many metres the wood repeats, in the ring and in the picture behind it.
    static let period: Float = 16

    struct Oak {
        /// Its foot, measured from the trunk of the climb.
        let x, z: Float
        let girth, size, turn: Float
        /// How far its joints lie above those of the first, and its top above that of the climb.
        let offset, top: Float
        let number: Int
        var kind: TreeKind {FarOaks.kinds[number]}
    }
    /// Oaks, pines and birches in the share of a mixed wood. Tools/RingWood.cpp has the same row.
    static let kinds: [TreeKind] = [.oak,.pine,.oak,.birch,.oak,.oak,.pine,.oak,.birch,.oak,
                                    .birch,.oak,.pine,.oak,.birch,.pine,.oak,.birch,.pine]

    /// The first stands behind the next tree of a leap, and far enough behind it that its limbs keep clear of
    /// the squirrel when it lands there, for the wood does not move with it.
    static let ring: [Oak] = {
        var random = CanopySeed(seed:0x51f0a6c3)
        return (0..<19).map { i in
            // Ten close ones, then a looser round behind their gaps.
            let near = i < 10, step = 2*Float.pi/(near ? 10 : 9)
            let a = Float(i)*step+0.6*step*(random.next()-0.5)+(near ? 0 : 0.3)
            let far = near ? 11.4+1.8*random.next() : 14.5+5*random.next()
            let old = random.next()
            return Oak(x:sin(a)*far,z:cos(a)*far,girth:0.21+0.25*old*old,size:near ? 0.80+0.14*random.next() : 0.86+0.26*random.next(),
                       turn:2 * .pi*random.next(),offset:storey*random.next(),top:3+9*random.next(),number:i)
        }
    }()
    /// What grows on the floor under them.
    struct Plant {
        /// 0 a fern, 1 a thicket of hazel and bramble, 2 a fallen limb.
        let kind: Int
        let x, z, size, turn, own: Float
    }
    /// They stand in loose groups, as seed falls and light allows, and leave the foot of the climb free.
    static let undergrowth: [Plant] = {
        var random = CanopySeed(seed:0x2b7e1516)
        var list = [Plant]()
        for _ in 0..<48 {
            let a = 2 * .pi*random.next(), far = 2.4+19*random.next().squareRoot(), thick = random.next() < 0.45
            for _ in 0..<5 {
                let x = sin(a)*far+2.6*(random.next()-0.5), z = cos(a)*far+2.6*(random.next()-0.5)
                let kind = random.next() < (thick ? 0.7 : 0.15) ? 1 : 0
                let size = 0.65+0.6*random.next(), turn = 2 * .pi*random.next(), own = random.next()
                guard hypotf(x,z) > 1.5 else {continue}
                list.append(Plant(kind:kind,x:x,z:z,size:size,turn:turn,own:own))
            }
        }
        for (a,far): (Float,Float) in [(0.7,4.6),(2.9,8.8),(4.6,7.1),(5.6,11.5),(1.6,12.5),(3.7,14)] {
            list.append(Plant(kind:2,x:sin(a)*far,z:cos(a)*far,size:0.8+0.4*random.next(),turn:2 * .pi*random.next(),own:random.next()))
        }
        return list
    }()
}
