import Foundation
import simd

/// The kinds of tree and the shape of the Scots pine. The kind may only change how a tree looks.
///   swiftc Sources/{World,Climb,Ascent,Forest,Oak,Pine,Foliage,FarWood}.swift Tests/PineChecks.swift -o <out> && <out> Assets
@main
struct PineChecks {
    static func expect(_ ok: Bool, _ why: @autoclosure () -> String, line: Int = #line) {
        if ok {return}
        print("Failed at line",line,why())
        exit(1)
    }
    static func main() {
        guard CommandLine.arguments.count > 1, let bundle = Bundle(path:CommandLine.arguments[1]) else {print("usage: pine <Assets>");exit(2)}
        let bark = Bark(bundle)
        expect(bark.complete,"no scans")
        expect(Course.practice.kind == .oak && Forest.opening.kind == .oak,"the practice tree and the first tree are oaks")
        var kinds = [TreeKind:Int](), pines = [(wood:UInt32,number:Int)](), mixed = 0
        for wood: UInt32 in 1...6 {
            let forest = Forest(seed:wood), row = (0..<8).map {forest.tree($0).kind}
            expect(row[0] == .oak,"wood \(wood) does not begin on an oak")
            expect(row == (0..<8).map {Forest(seed:wood).tree($0).kind},"a kind changes from one look to the next")
            for (i,kind) in row.enumerated() {
                kinds[kind,default:0] += 1
                if kind == .pine {pines.append((wood,i))}
            }
            if Set(row).count > 1 {mixed += 1}
        }
        print("Kinds in 6 woods of 8 trees",kinds)
        print("Wood 7:",(0..<14).map { i -> String in
            let course = Forest(seed:7).tree(i), habit = course.habit
            return "\(i) \(course.kind)"+(habit.torn > 0 ? " storm" : habit.lean > 0 ? " leaning" : "")+String(format:" %.0f m",course.length)+(course.kind == .pine ? String(format:", paper from %.0f m",habit.crust) : "")
        }.joined(separator:", "))
        for i in 0..<14 where Forest(seed:7).tree(i).habit.torn > 0 {
            let course = Forest(seed:7).tree(i), grove = Grove(bark:Bark(bark,course:course))
            print("Torn on tree \(i):",grove.torn.map {String(format:"%.1f m at %.2f",$0.height,$0.angle)}.joined(separator:", "))
            expect(!grove.torn.isEmpty,"a storm that broke nothing")
        }
        expect(mixed >= 4 && pines.count > 6,"hardly any pine")
        for (wood,number) in pines.prefix(4) {
            let course = Forest(seed:wood).tree(number), own = Bark(bark,course:course), clock = ContinuousClock()
            var made: Grove?
            let time = clock.measure {made = Grove(bark:own)}
            let grove = made!
            expect(grove.leaves.vertices.isEmpty && grove.tuftEnds.count == course.boughs.count && grove.tuftEnds.last == grove.tufts.count,"needles out of order")
            expect(grove.tufts.count == grove.tuftWind.count && MemoryLayout<Tuft>.stride == 48,"needles without wind")
            expect(zip(grove.tufts,Grove(bark:own).tufts).allSatisfy {$0.root == $1.root && $0.look == $1.look},"a pine grows differently the second time")
            var near: Float = 9, roof: Float = 9, adrift: Float = 0, thin = Int.max, first = 0
            for (i,end) in grove.tuftEnds.enumerated() {
                expect(grove.tufts[first..<end].allSatisfy {$0.limb == UInt32(i)},"needles on the wrong limb")
                thin = min(thin,end-first)
                first = end
            }
            for (one,wind) in zip(grove.tufts,grove.tuftWind) {
                let reach = OakBreeze.reach(wind), out = simd_normalize(SIMD2(one.root.x,one.root.z))
                // The nod of the shoot and the flutter of a needle add at most 15 mm. See Pine.h.
                near = min(near,hypotf(one.middle.x,one.middle.z)-one.reach-simd_dot(SIMD2(reach.x,reach.z),abs(out))-0.015)
                let r = hypotf(one.middle.x,one.middle.z)
                if r < 3.4 {roof = min(roof,course.length-0.25-0.12*r-one.middle.y-one.reach)}
                expect(one.length > 0.02 && one.length < 0.21 && one.needle >= 0.035 && one.needle <= 0.075,"a needle of \(one.needle) m")
            }
            // Every shoot sits on wood: a ring of some twig lies within a hand of it.
            var cells = [SIMD3<Int32>:[SIMD3<Float>]]()
            func cell(_ p: SIMD3<Float>) -> SIMD3<Int32> {SIMD3<Int32>((p/0.2).rounded(.down))}
            for v in grove.wood.vertices {let p = SIMD3(v.position.x,v.position.y,v.position.z);cells[cell(p),default:[]].append(p)}
            for one in stride(from:0,to:grove.tufts.count,by:17).map({grove.tufts[$0]}) {
                var least: Float = 9
                for x: Int32 in -1...1 {for y: Int32 in -1...1 {for z: Int32 in -1...1 {
                    for p in cells[cell(one.root)&+SIMD3(x,y,z)] ?? [] {least = min(least,simd_distance(p,one.root))}
                }}}
                adrift = max(adrift,least)
            }
            // The foot of each limb is the one that the rules know.
            var off: Float = 0
            for (i,limb) in course.boughs.enumerated() {
                let start = Int(grove.wood.indices[i == 0 ? 0 : grove.limbRanges[i-1].wood])
                for k in 0..<Grove.collarSides {
                    let p = grove.wood.vertices[start+Grove.collarSides+1+k].position
                    let x = (atan2(p.x,p.z)-limb.angle).remainder(dividingBy:2 * .pi)/limb.halfWidth, y = (p.y-limb.height)/limb.radius
                    off = max(off,abs(hypot(x,y)-1))
                }
            }
            print("Wood",wood,"tree",number,"grown in",time,"shoots",grove.tufts.count,"least on a limb",thin,"wood",grove.wood.vertices.count,
                  "needles from the axis",near,"m, under the leap",roof,"m, furthest from a ring",adrift,"m, foot off the outline",off)
            expect(near > 0.80,"needles hang in the way")
            expect(roof > 0,"needles stand in the way of the leap")
            expect(adrift < 0.2,"a shoot floats")
            expect(off < 0.01,"the foot of a limb has moved")
            expect(thin > 20,"a bare limb")
        }
        print("Pine checks passed")
    }
}
