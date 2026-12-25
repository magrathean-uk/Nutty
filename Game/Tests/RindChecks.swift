import Foundation
import simd

/// The kinds of bark and the mix of trees. Neither may change a rule of the climb.
///   Tools/rind-check.sh
@main
struct RindChecks {
    static func expect(_ ok: Bool, _ why: @autoclosure () -> String, line: Int = #line) {
        if ok {return}
        print("Failed at line",line,why())
        exit(1)
    }
    static func main() {
        guard CommandLine.arguments.count > 1, let bundle = Bundle(path:CommandLine.arguments[1]) else {print("usage: rind <Assets>");exit(2)}
        // How the wood is mixed, over many woods, by the numbers of the trees alone.
        var kinds = [TreeKind:Int](), rinds = [Rind:Int](), same = 0, pairs = 0
        for wood: UInt32 in 1...12 {
            let forest = Forest(seed:wood), row = (0..<14).map {forest.tree($0)}
            expect(row[0].kind == .oak,"wood \(wood) does not begin on an oak")
            for (i,tree) in row.enumerated() {
                kinds[tree.kind,default:0] += 1
                if tree.kind == .oak {rinds[tree.habit.rind,default:0] += 1}
                if i > 1 {pairs += 1;same += tree.kind == row[i-1].kind ? 1 : 0}
                let shown = tree.habit.shown
                if tree.kind == .oak {
                    // What Bark.h reads back out of the one number.
                    let rind = Int(shown.y*0.125), rest = shown.y-8*Float(rind)
                    expect(rind == tree.habit.rind.rawValue && rest.rounded(.down) == tree.habit.plates && abs(2*(rest-rest.rounded(.down))-tree.habit.own) < 0.01,"the bark of tree \(i) reads \(shown.y)")
                }
            }
            if wood == 7 {print("Wood 7:",row.map {"\($0.kind)"+($0.kind == .oak ? " \($0.habit.rind)" : "")}.joined(separator:", "))}
        }
        print("Kinds",kinds,"\nBark of the oaks",rinds,"\nThe next tree is of the same kind",same,"times in",pairs)
        let all = kinds.values.reduce(0,+)
        expect(kinds[.oak]!*5 > all*2,"too few oaks")
        expect(kinds.count == 5 && kinds.values.allSatisfy {$0 >= 4},"a kind is missing")
        expect(Rind.allCases.dropLast().allSatisfy {rinds[$0,default:0] >= 3},"a kind of oak bark is hardly ever seen")
        expect(Course.practice.habit.rind == .old && Course.practice.habit.shown.y == 2,"the practice oak has changed")

        // A hollow is only told to the shader. The wood that claws and eyes meet stays as it is, and none lies at a limb.
        let scans = Bark(bundle)
        expect(scans.complete,"no scans")
        let course = (0..<40).lazy.map {Forest(seed:UInt32(1+$0/8)).tree(1+$0%8)}.first {$0.kind == .oak && $0.habit.hollows > 0}!
        let bark = Bark(scans,course:course), holes = bark.holes
        expect(!holes.isEmpty,"a stormy oak without a hollow")
        for h in holes {
            for limb in course.boughs where abs(limb.height-h.y) < 0.7 {
                let x = (h.x-limb.angle).remainder(dividingBy:2 * .pi)/limb.halfWidth, y = (h.y-limb.height)/limb.radius
                expect(hypot(x,y) > 1.5,"a hollow at \(h.y) m in the foot of a limb")
            }
            expect(bark.swollen(bark.burrs(near:h.y),h.x,h.y) > 0.9,"a hollow at \(h.y) m has no hole")
        }
        print("Hollows on an oak of",course.length,"m:",holes.count)
        print("Rind checks passed")
    }
}
