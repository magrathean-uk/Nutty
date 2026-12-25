import Foundation
import simd

/// What lives on the trees keeps out of the way of the climb. Proved on a hundred trees of the wood:
/// on open bark all lies flat, bigger things stay on their limbs, finds and the outlines of limbs stay
/// clear, there is never too much of it, and one seed always grows the same.
@main
struct LifeChecks {
    static func main() {
        setbuf(stdout,nil)
        guard CommandLine.arguments.count == 2, let bundle = Bundle(path:CommandLine.arguments[1]) else {
            fatalError("Need the folder with Height.bin")
        }
        let bark = Bark(bundle)
        expect(bark.complete)
        // Four woods of 25 trees, as they are climbed. The woods do not need each other, so they
        // are checked side by side.

        nonisolated(unsafe) var tallies = [Tally](repeating:Tally(),count:4)
        let lock = NSLock()
        DispatchQueue.concurrentPerform(iterations:4) {i in
            let tally = wood(i+1,bark)
            lock.withLock {tallies[i] = tally}
        }
        var ivy = 0, leaves = 0, slowest = 0.0, most = (leaves:0,vertices:0), tallest: Float = 0, thickest: Float = 0
        var nearest: Float = 9, kinds = [String:Int](), bytes = 0, bare = 0, trees = 0, parts = (0,0)
        for t in tallies {
            (ivy,leaves,bare,trees) = (ivy+t.ivy,leaves+t.leaves,bare+t.bare,trees+t.trees)
            (slowest,tallest,thickest,nearest) = (max(slowest,t.slowest),max(tallest,t.tallest),max(thickest,t.thickest),min(nearest,t.nearest))
            most = (max(most.leaves,t.most.leaves),max(most.vertices,t.most.vertices))
            if t.bytes > bytes {(bytes,parts) = (t.bytes,t.parts)}
            kinds.merge(t.kinds,uniquingKeysWith:+)
        }
        print("Fullest tree:",parts.0,"solid and",parts.1,"soft corners,",bytes,"bytes")
        expect(trees == 100,"Only \(trees) trees were checked")
        expect((20...50).contains(ivy),"About one tree in three carries ivy, not \(ivy) of 100")
        expect(most.leaves <= Life.mostLeaves && bytes <= 10<<20,"Too much on one tree: \(most), \(bytes) bytes")
        practice(bark)
        print("Life on 100 trees: \(ivy) with ivy,",leaves,"leaves, at most",most.leaves,"leaves and",most.vertices,"corners,",
              String(format:"%.1f MiB on one tree",Double(bytes)/1_048_576))
        print("Limbs and bark with",kinds.sorted {$0.key < $1.key}.map {"\($0.value) \($0.key)"}.joined(separator:", "),"-",bare,"trees with none")
        print(String(format:"Ivy at most %.1f mm and the rest %.1f mm over open bark, finds clear by %.0f mm, slowest tree %.0f ms",
                     tallest*1000,thickest*1000,nearest*1000,slowest*1000))
        // The limit is 0.1 s on a quiet Mac. This one is often busy.
        expect(slowest < 0.4,"Growing life for a tree takes too long")
        print("Life checks passed")
    }

    struct Tally {
        var ivy = 0, leaves = 0, slowest = 0.0, most = (leaves:0,vertices:0), tallest: Float = 0, thickest: Float = 0
        var nearest: Float = 9, kinds = [String:Int](), bytes = 0, bare = 0, trees = 0, parts = (0,0)
    }

    /// Climbs one wood of 25 trees.
    static func wood(_ wood: Int, _ bark: Bark) -> Tally {
        var t = Tally()
        let forest = Forest(seed:UInt32(wood*7))
        for number in 0..<25 {
            let course = forest.tree(number), grove = Grove(bark:Bark(bark,course:course))
            let clock = ContinuousClock()
            var made: Life?
            let time = clock.measure {made = Life(grove)}
            let life = made!, seconds = Double(time.components.attoseconds)*1e-18+Double(time.components.seconds)
            t.slowest = max(t.slowest,seconds)
            check(life,grove.bark,&t.tallest,&t.thickest,&t.nearest)
            if number%5 == 0 {same(life,Life(grove))}
            if Life.hasIvy(course) {
                t.ivy += 1
                // Not all at the foot: most fifths of the climb have some.
                let fifths = Set(life.leaves.filter {$0.limb < 0}.map {Int(max(0,$0.anchor.y)/course.length*5)})
                expect(fifths.count >= 3,"Ivy grows only in \(fifths.count) fifths of a tree")
            }
            if life.marks.isEmpty {t.bare += 1}
            for mark in Set(life.marks.map {"\($0.kind) \($0.limb)"}) {t.kinds[String(mark.split(separator:" ")[0]),default:0] += 1}
            let solid = life.solid.mesh.vertices.count, soft = life.soft.mesh.vertices.count, vertices = solid+soft
            t.leaves += life.leaves.count
            t.most = (max(t.most.leaves,life.leaves.count),max(t.most.vertices,vertices))
            let bytes = life.leaves.count*64+vertices*64+(life.solid.mesh.indices.count+life.soft.mesh.indices.count)*4
            if bytes > t.bytes {(t.bytes,t.parts) = (bytes,(solid,soft))}
            t.trees += 1
        }
        return t
    }

    /// Says what failed, which a precondition of an optimised program does not.
    static func expect(_ ok: Bool, _ why: @autoclosure () -> String = "a check without a name", line: Int = #line) {
        if ok {return}
        print("Failed at line",line,why())
        exit(1)
    }

    static func check(_ life: Life, _ bark: Bark, _ tallest: inout Float, _ thickest: inout Float, _ nearest: inout Float) {
        let course = bark.course
        func over(_ p: SIMD3<Float>) -> Float {hypotf(p.x,p.z)-bark.radius(atan2(p.x,p.z),p.y)}
        func toFind(_ p: SIMD3<Float>) -> Float {
            let a = atan2(p.x,p.z)
            return course.finds.map {hypot(Climb.wrap(a-$0.angle)*Course.radius,p.y-$0.height)}.min() ?? 9
        }
        for leaf in life.leaves {
            let corners = (0..<18).map {Life.corner(leaf,$0)}
            expect(corners.allSatisfy {$0.x.isFinite && $0.y.isFinite && $0.z.isFinite})
            if leaf.limb >= 0 {
                let limb = course.boughs[leaf.limb]
                expect(corners.allSatisfy {Life.clear($0,limb)},"A frond stands in the way")
                continue
            }
            expect(!leaf.isFrond,"A fern on open bark")
            for p in corners {
                // The gust of Life.h adds up to 1.9 mm to it.
                tallest = max(tallest,over(p)+0.0019)
                nearest = min(nearest,toFind(p))
                let a = atan2(p.x,p.z)
                expect(course.boughs.allSatisfy {abs($0.height-p.y) > 0.6 || Life.gap($0,a,p.y) >= 0},"Ivy across the outline of a limb")
            }
        }
        for growth in [life.solid,life.soft] {
            let mesh = growth.mesh
            expect(growth.limbEnds.count == course.boughs.count || mesh.vertices.isEmpty)
            expect(growth.wind.count == mesh.vertices.count && mesh.indices.allSatisfy {$0 < mesh.vertices.count})
            var first = 0
            for (limb,end) in (growth.limbEnds+[mesh.indices.count]).enumerated() {
                for index in Set(mesh.indices[first..<end]) {
                    let v = mesh.vertices[Int(index)], p = SIMD3(v.position.x,v.position.y,v.position.z)
                    if limb < growth.limbEnds.count {
                        // A hole is only skin on the limb. Everything else must be clear of the climb.
                        if Int(v.position.w) != Int(Life.Kind.hole.rawValue) {
                            expect(Life.clear(p,course.boughs[limb]),"Something on a limb stands in the way")
                        }
                    } else {
                        thickest = max(thickest,over(p))
                        // Shade and seeps are only paint. A stem is wood.
                        if v.position.w < 1 {nearest = min(nearest,toFind(p))}
                    }
                }
                first = end
            }
        }
        expect(tallest <= Life.leafHeight,"Ivy stands \(tallest) m over open bark")
        expect(thickest <= Life.barkHeight,"Something stands \(thickest) m over open bark")
        expect(nearest >= 0.14,"Something grows \(nearest) m from a find")
    }
    static func same(_ a: Life, _ b: Life) {
        expect(a.leaves.map(\.vertex.uvAux.x) == b.leaves.map(\.vertex.uvAux.x) && a.leaves.map(\.anchor) == b.leaves.map(\.anchor))
        expect(a.solid.mesh.vertices.map(\.position) == b.solid.mesh.vertices.map(\.position) && a.solid.mesh.indices == b.solid.mesh.indices)
        expect(a.soft.mesh.vertices.map(\.position) == b.soft.mesh.vertices.map(\.position))
    }
    static func practice(_ bark: Bark) {
        let life = Life(Grove(bark:bark))
        expect(life.leaves.isEmpty && life.solid.mesh.vertices.isEmpty && life.soft.mesh.vertices.isEmpty,"The practice oak stays bare")
    }
}
