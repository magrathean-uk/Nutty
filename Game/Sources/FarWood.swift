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
        /// Slim, and bowed towards some gap in the crown that has long closed. FarWood.h knows them by their number.
        var young: Bool {number >= FarOaks.old}
        /// Dressed as one of the kinds that are climbed. Its form is that of the oaks.
        let kind: TreeKind
    }
    /// How many of the ring are old. The young ones come after them.
    static let old = 19

    /// The first stands behind the next tree of a leap, and far enough behind it that its limbs keep clear of
    /// the squirrel when it lands there, for the wood does not move with it.
    ///
    /// Pines stand with pines and birches with birches, as they do where the wood is climbed. The ring is the
    /// same place on every tree, so its kinds never change.
    private static let kinds: [Int:TreeKind] = [3:.pine,11:.pine,12:.pine,7:.birch,8:.birch,17:.birch,5:.cherry,13:.beech]
    static let ring: [Oak] = {
        var random = CanopySeed(seed:0x51f0a6c3)
        var list = (0..<old).map { i in
            // Ten close ones, then a looser round behind their gaps.
            let near = i < 10, step = 2*Float.pi/(near ? 10 : 9)
            let a = Float(i)*step+0.6*step*(random.next()-0.5)+(near ? 0 : 0.3)
            let far = near ? 11.4+1.8*random.next() : 14.5+5*random.next()
            let old = random.next()
            return Oak(x:sin(a)*far,z:cos(a)*far,girth:0.21+0.25*old*old,size:near ? 0.80+0.14*random.next() : 0.86+0.26*random.next(),
                       turn:2 * .pi*random.next(),offset:storey*random.next(),top:3+9*random.next(),number:i,kind:kinds[i] ?? .oak)
        }
        // A wood sows itself. Between the old ones stand three young trees, wherever there was light for them, and
        // they keep as clear of the next trunk as the others do.
        while list.count < old+3 {
            let a = 2*Float.pi*random.next(), far = 10.6+5*random.next(), x = sin(a)*far, z = cos(a)*far
            let girth = 0.055+0.05*random.next(), size = 0.44+0.14*random.next(), turn = 2*Float.pi*random.next(), offset = storey*random.next(), top = -2+5*random.next()
            guard !list.contains(where:{hypotf($0.x-x,$0.z-z) < ($0.young ? 3 : 1.9)}) else {continue}
            list.append(Oak(x:x,z:z,girth:girth,size:size,turn:turn,offset:offset,top:top,number:list.count,kind:.oak))
        }
        return list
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
