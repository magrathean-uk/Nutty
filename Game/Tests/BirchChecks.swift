import Foundation
import simd

/// What a birch must keep of the oak it stands in for: its limbs leave the bark on the very ovals that the rules
/// know, its trunk is slim but never thinner than allowed, nothing of it hangs into the way of the climb, and every
/// leaf holds on to its twig. Built with CHECK_COLLARS and run in a folder with Height.bin and Growth.bin.
@main
struct BirchChecks {
    typealias V = SIMD3<Float>
    static func main() {
        let forest = Forest(seed:7)
        guard let number = (1..<40).first(where:{forest.tree($0).birch}), !forest.tree(0).birch else {fatalError("No birch in the wood")}
        let course = forest.tree(number)
        // The same rows on an oak: the kind hangs on the seed of the tree alone.
        var oak = course
        while oak.kind != .oak {oak.seed &+= 1}
        let began = Date(), scans = Bark(Bundle(path:CommandLine.arguments[1])!)
        precondition(scans.complete)
        let bark = Bark(scans,course:course), grove = Grove(bark:bark), took = Date().timeIntervalSince(began)
        let old = Bark(scans,course:oak), other = Grove(bark:old)
        print("Birch grown in",took,"s. Wood",grove.wood.vertices.count,"against",other.wood.vertices.count,"triangles",
              grove.wood.indices.count/3,"against",other.wood.indices.count/3)

        // The two rings that cross the bark lie on the same directions and heights as those of the oak.
        precondition(grove.collars.count == other.collars.count && grove.collars.count == course.boughs.count)
        var apart: Float = 0
        let row = Grove.collarSides+1
        for (a,b) in zip(grove.collars,other.collars) {
            precondition(a.limb == b.limb)
            for k in 0..<2*row {
                let p = grove.wood.vertices[a.base+k].position, q = other.wood.vertices[b.base+k].position
                apart = max(apart,abs(atan2f(p.x,p.z)-atan2f(q.x,q.z))*Course.radius,abs(p.y-q.y))
            }
        }
        print("Roots off the rules mm",apart*1000)
        precondition(apart < 0.0001)

        // Girth, all round and all the way up.
        var least = Float.infinity, most: Float = 0, sum: Float = 0, count: Float = 0, near: Float = 0, jolt: Float = 0
        for i in 0..<Int(course.length*50) {
            let y = Float(i)*0.02
            for k in 0..<36 {
                let a = (Float(k)/36-0.5)*2 * .pi, r = bark.radius(a,y)
                (least,most,sum,count) = (min(least,r),max(most,r),sum+r,count+1)
                for limb in course.boughs where abs(limb.height-y) < 0.4 {
                    let x = Climb.wrap(a-limb.angle)/limb.halfWidth, h = (y-limb.height)/limb.radius
                    if x*x+h*h < 1.3 {near = max(near,abs(r-old.radius(a,y)))}
                }
                if k%6 == 0 {jolt = max(jolt,abs(bark.stance(a,y+0.02)-bark.stance(a,y))/0.02)}
            }
        }
        print("Radius",least,"to",most,"mean",sum/count,"slimmer than",Course.radius,". At the limbs off by mm",near*1000,"steepest path of the eye",jolt)
        precondition(least > 0.88*Course.radius-0.012 && sum/count > 0.88*Course.radius && sum/count < Course.radius)
        precondition(near < 0.022 && jolt < 0.45)

        // Leaves and twigs.
        var closest = Float.infinity, leaves = 0, shoots = 0, off: Float = 0, adrift: Float = 0, highest = -Float.infinity
        var stem = LeafRecord(), last = LeafRecord(), weight = OakBreeze.Weight.zero, long: Float = 0
        for (v,w) in zip(grove.leaves.vertices,grove.leafWind) {
            let leaf = LeafRecord(v)
            precondition(leaf.length > 0 && leaf.length < 0.12 || leaf.cell == LeafRecord.shoot && leaf.length < 0.2)
            let end = leaf.cell == LeafRecord.shoot ? LeafShape.stem(leaf,1) : leaf.anchor+leaf.pose.act([0,leaf.length,0])
            // The wood's own swing, then that of the twig as birchHang in Birch.h has it at its widest.
            let low = (leaf.cell == LeafRecord.shoot ? (leaf.twist+1)/2 : leaf.age)*BirchTwig.long
            let sway = simd_length(OakBreeze.reach(w))+0.19*low*low/(0.35+low)
            closest = min(closest,hypotf(leaf.anchor.x,leaf.anchor.z)-sway,hypotf(end.x,end.z)-sway-0.03)
            if hypotf(end.x,end.z) < 4 {highest = max(highest,end.y)}
            long = max(long,low)
            if leaf.cell == LeafRecord.shoot {
                shoots += 1
                if leaf.age > 0 && w == weight {adrift = max(adrift,simd_distance(leaf.anchor,LeafShape.stem(last,1)))}
                (stem,last,weight) = (leaf,leaf,w)
            } else {
                leaves += 1
                let t = simd_dot(leaf.anchor-stem.anchor,stem.pose.act([0,1,0]))/stem.length
                off = max(off,simd_distance(leaf.anchor,LeafShape.stem(stem,t)))
                precondition(w == weight,"a leaf goes with its twig")
            }
        }
        let oaks = other.leaves.vertices.count
        print("Leaves",leaves,"twigs",shoots,"against",oaks,"records of the oak. Longest twig",long)
        print("Nearest to the axis",closest,"off the twig mm",off*1000,"joints mm",adrift*1000,"highest",highest,"of",course.length)
        precondition(leaves > 14000 && closest > 0.51 && off < 0.001 && adrift < 0.001 && highest < course.length)
        for (v,w) in zip(grove.wood.vertices,grove.woodWind) where w.x > 0 {
            precondition(hypotf(v.position.x,v.position.z)-simd_length(OakBreeze.reach(w)) > 0.51)
        }
        // The outline that throws the shadow lies within the strip that is drawn.
        var spill: Float = 0
        for cell in 0..<LeafRecord.cells {
            for k in 0..<LeafShape.slices {
                let pair = BirchLeaf.outlines[cell*9+k/2], left = k%2 == 0 ? pair.x : pair.z, right = k%2 == 0 ? pair.y : pair.w
                let t = Float(k)/17*4, j = min(3,Int(t)), f = t-Float(j)
                let a = BirchLeaf.table[cell*6+1+j], b = BirchLeaf.table[cell*6+2+j]
                spill = max(spill,a.x+(b.x-a.x)*f-left,right-a.z-(b.z-a.z)*f,left-right)
            }
        }
        let curls = BirchCurls(bark)
        print("Shadow outside the blade",spill,"of a cell. Curls",curls.list.count)
        precondition(spill < 0.012 && curls.starts == curls.starts.sorted() && !curls.list.isEmpty)
        print("birch checks passed")
    }
}
