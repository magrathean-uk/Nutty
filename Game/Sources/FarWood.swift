import Foundation
import simd

/// The oaks round about: where they stand and which of their storeys are in view. Every trunk of the
/// climb is as tall as a mast, so its neighbours are too. They are built of storeys of one height
/// that stand on top of each other, and the same ring stands round every tree of the climb.
enum FarOaks {
    typealias V = SIMD3<Float>
    /// Tools/farwood.py grows its meshes to this height.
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
    }

    /// The first stands well outside the longest limb of the climb and behind the next tree of a leap.
    static let ring: [Oak] = {
        var random = CanopySeed(seed:0x51f0a6c3)
        return (0..<18).map { i in
            // Nine close ones, then a looser round behind their gaps.
            let near = i < 9, step = 2*Float.pi/9
            let a = Float(i)*step+0.6*step*(random.next()-0.5)+(near ? 0 : 0.3)
            let far = near ? 8.6+2.6*random.next() : 12.5+6*random.next()
            let old = random.next()
            return Oak(x:sin(a)*far,z:cos(a)*far,girth:0.21+0.25*old*old,size:0.82+0.3*random.next(),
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
