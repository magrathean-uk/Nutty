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
}
