import Foundation
import simd

/// Every leaf hangs on its shoot and every shoot on its twig, at rest and in the wind, and no two
/// leaves move as one.
extension CollarChecks {
    /// The leaves with every triangle the graphics card makes of them close by, for the checks that
    /// follow triangles. `reach` is how far each corner can go on top of its twig. A shoot counts
    /// as the bent line it is drawn along.
    static func unfolded(_ grove: Grove) -> (mesh: OakMesh, wind: [OakBreeze.Weight], reach: [SIMD3<Float>]) {
        var mesh = OakMesh(), wind = [OakBreeze.Weight](), reach = [SIMD3<Float>]()
        func add(_ p: SIMD3<Float>, _ weight: OakBreeze.Weight, _ more: SIMD3<Float>) {
            mesh.vertices.append(OakVertex(p,.zero,.zero,material:6))
            wind.append(weight)
            reach.append(more)
        }
        for (v,weight) in zip(grove.leaves.vertices,grove.leafWind) {
            let leaf = LeafRecord(v), first = UInt32(mesh.vertices.count)
            if leaf.cell == LeafRecord.shoot {
                add(leaf.anchor,weight,.zero)
                add(LeafShape.stem(leaf,0.5),weight,.zero)
                add(LeafShape.stem(leaf,1),weight,.zero)
                mesh.indices += [first,first+1,first+2]
                continue
            }
            for i in 0..<LeafShape.corners {
                let (at,_,lever) = LeafShape.corner(leaf,i)
                add(leaf.anchor+leaf.pose.act([at.x,at.y,at.z]),weight,
                    OakBreeze.flutterReach(leaf,along:at.w,lever:lever,weight:weight))
            }
            for row in 0..<4 {
                let a = first+UInt32(row*3)
                mesh.indices += [a,a+1,a+3,a+3,a+1,a+4,a+1,a+2,a+4,a+4,a+2,a+5]
            }
        }
        return (mesh,wind,reach)
    }

    static func checkLeaves(_ grove: Grove) {
        let records = grove.leaves.vertices
        precondition(records.count == grove.leafAnchors.count && records.count == grove.leafWind.count && !records.isEmpty)
        // One record to a leaf, in order, so that a limb that breaks takes its own leaves along.
        precondition(grove.leaves.indices == (0..<UInt32(records.count)).map {$0})
        var worst: Float = 0, furthest: Float = 0, off: Float = 0, leaves = 0, sprays = 0, adrift: Float = 0, strange: Float = 0
        // Where the shoots of the present spray end, as the next ones start there.
        var ends = [SIMD3<Float>]()
        var cells = Set<Int>()
        var shoot = LeafRecord(), twig = OakBreeze.Weight.zero
        for (i,anchor) in grove.leafAnchors.enumerated() {
            let leaf = LeafRecord(records[i])
            precondition(leaf.cell == grove.leafCells[i] && leaf.anchor == anchor)
            precondition(leaf.length>0 && leaf.length.isFinite && abs(leaf.pose.length-1)<0.0001)
            if leaf.cell == LeafRecord.shoot {
                // A shoot goes on from the end of another of its spray, or it is the first one on the
                // twig. `cluster` puts that one on the line between two rings of the wood.
                let gap = grove.leafWind[i] == twig ? ends.map {simd_distance($0,anchor)}.min() ?? 1 : 1
                if gap<0.001 {adrift = max(adrift,gap)} else {
                    sprays += 1
                    ends = []
                    // And it moves as the wood does there.
                    let there = OakBreeze.stalk(anchor)
                    for k in 0..<8 {
                        let clock = OakBreeze.clock(Float(k)*2.7)
                        strange = max(strange,simd_distance(OakBreeze.offset(there,clock),OakBreeze.offset(grove.leafWind[i],clock)))
                    }
                }
                (shoot,twig) = (leaf,grove.leafWind[i])
                ends.append(LeafShape.stem(leaf,1))
                continue
            }
            leaves += 1
            cells.insert(leaf.cell)
            // The stalk sits on the shoot before it, and both go with the same piece of twig.
            let up = simd_dot(anchor-shoot.anchor,shoot.pose.act([0,1,0]))/shoot.length
            off = max(off,simd_distance(anchor,LeafShape.stem(shoot,up)))
            precondition(up>0 && up<=1.0001 && grove.leafWind[i] == twig)
            // The middle of the last crosspiece is the end of the stalk.
            let (root,_,lever) = LeafShape.corner(leaf,13)
            worst = max(worst,simd_length(root),abs(lever))
            for j in 0..<LeafShape.corners {
                let at = LeafShape.corner(leaf,j).at
                furthest = max(furthest,simd_length(SIMD3(at.x,at.y,at.z)))
            }
        }
        // The outline that throws the shadow lies within the strip that is drawn.
        var spill: Float = 0
        for cell in 0..<LeafRecord.cells {
            for k in 0..<LeafShape.slices {
                let pair = LeafShape.outlines[cell*9+k/2], left = k%2 == 0 ? pair.x : pair.z, right = k%2 == 0 ? pair.y : pair.w
                let t = Float(k)/17*4, j = min(3,Int(t)), f = t-Float(j)
                let a = LeafShape.table[cell*6+1+j], b = LeafShape.table[cell*6+2+j]
                spill = max(spill,a.x+(b.x-a.x)*f-left,right-a.z-(b.z-a.z)*f,left-right)
            }
        }
        print("Shadow outside the blade",spill,"of a cell")
        print("Sprays",sprays,"worst joint mm",adrift*1000,"apart from the wood mm",strange*1000)
        print("Attached leaves",leaves,"shoots",records.count-leaves,"cells",cells.count,"worst stem error mm",worst*1000,
              "off the shoot mm",off*1000,"longest corner mm",furthest*1000)
        precondition(leaves>14000 && cells.count==LeafRecord.cells && worst<0.00001 && off<0.00002 && furthest<0.18 && adrift<0.00002 && strange<0.003 && spill<0.012)
    }

    static func checkSwing(_ grove:Grove, _ gust:[OakBreeze.Weight]) {
        var maxTip:Float = 0, minLeaf:Float = .infinity, worst:Float = 0
        for (i,v) in grove.leaves.vertices.enumerated() {
            let leaf = LeafRecord(v), w = grove.leafWind[i]
            guard leaf.cell<LeafRecord.shoot else {
                precondition(OakBreeze.tip(leaf,along:1,lever:0,weight:w,phase:3) == .zero)
                continue
            }
            let shape = (0..<LeafShape.corners).map {LeafShape.corner(leaf,$0)}
            for t in 0..<16 {
                let clock = gust[t*2], phase = clock.x
                let branch = OakBreeze.offset(w,clock)
                let (tip,twist) = OakBreeze.swing(leaf,weight:w,phase:phase), n = leaf.pose.act([0,0,1])
                for (j,corner) in shape.enumerated() {
                    // As OakBreeze.tip has it, with the sums of the whole leaf done once.
                    let blade = tip*corner.at.w+n*(corner.lever*twist*min(1,4*corner.at.w))
                    if i%64 == 0 {
                        let same = OakBreeze.tip(leaf,along:corner.at.w,lever:corner.lever,weight:w,phase:phase)
                        precondition(simd_distance(same,blade)<1e-6)
                    }
                    precondition(all(abs(blade) .<= OakBreeze.flutterReach(leaf,along:corner.at.w,lever:corner.lever,weight:w)+1e-6))
                    let move = branch+blade
                    let point = leaf.anchor+leaf.pose.act([corner.at.x,corner.at.y,corner.at.z])+move
                    if j==13 {worst = max(worst,simd_distance(point,leaf.anchor+branch))}
                    maxTip = max(maxTip,simd_length(move))
                    if point.y < Course.length+0.4 {minLeaf = min(minLeaf,hypotf(point.x,point.z))}
                }
            }
        }
        print("Wind times",16,"max leaf swing mm",maxTip*1000,
              "worst moving anchor error mm",worst*1000,"closest blade m",minLeaf)
        precondition(maxTip<OakBreeze.extent && worst<0.000011 && minLeaf>0.47)
        checkGust(grove)
    }

    /// What a player would notice: leaves moving as one, the same pattern
    /// coming round again, no lull, or a stalk coming off its twig.
    static func checkGust(_ grove:Grove) {
        let blades = grove.leaves.vertices.indices.filter {grove.leafCells[$0]<LeafRecord.shoot}
        func blade(_ i:Int,_ time:Float) -> SIMD3<Float> {
            // The corner the flat cards were judged by: the left one at the tip.
            let k = blades[i], leaf = LeafRecord(grove.leaves.vertices[k]), corner = LeafShape.corner(leaf,0)
            return OakBreeze.tip(leaf,along:corner.at.w,lever:corner.lever,weight:grove.leafWind[k],phase:time*OakSun.wind)
        }
        // The old pattern came round every 5.56 s. Neighbours on a twig share a place.
        var repeats = 0, together = 0, leaves = 0
        for i in stride(from:0,to:blades.count-1,by:37) {
            var again:Float = 0, apart:Float = 0, swing:Float = 0
            for k in 0..<24 {
                let t = Float(k)*0.37
                swing = max(swing,simd_distance(blade(i,t),blade(i,0)))
                again = max(again,simd_distance(blade(i,t),blade(i,t+5.56)))
                apart = max(apart,simd_distance(blade(i,t),blade(i+1,t)))
            }
            leaves += 1
            // Against its own swing, as a sheltered blade hardly moves.
            if again<0.2*swing {repeats += 1}
            if apart<0.002 {together += 1}
        }
        // A ring between two others takes their blend. Its stalks must sit
        // where their own blend says, on the longest twig segments too.
        var adrift:Float = 0
        var lull:Float = 1, peak:Float = 0, lee:Float = 0, open:Float = 0
        for i in 0..<600 {
            let t = Float(i)*0.97, a = Float(i)*2.4
            let p = Course.radial(a)*(0.8+Float(i%29)*0.11)+SIMD3(0,Float(i%19),0)
            let span = simd_normalize(SIMD3(sin(a*1.7),0.3,cos(a*2.3)))*0.15
            let u = OakBreeze.weight(p-span), v = OakBreeze.weight(p+span), clock = OakBreeze.clock(t*OakSun.wind)
            let blended = (OakBreeze.offset(u,clock)+OakBreeze.offset(v,clock))*0.5
            adrift = max(adrift,simd_distance(OakBreeze.offset((u+v)*0.5,clock),blended))
            // Face the wind. The lee is meant to be quiet.
            let rustle = OakBreeze.rustle(time:t,height:8,angle:atan2(-OakBreeze.bearing.x,-OakBreeze.bearing.z))
            lull = min(lull,rustle)
            peak = max(peak,rustle)
            // Close to the trunk, downwind against upwind.
            let side = OakBreeze.bearing*0.9
            lee += OakBreeze.gust(time:t,at:side)
            open += OakBreeze.gust(time:t,at:-side)
        }
        print("Gust: repeating",repeats,"moving together",together,"of",leaves,"twig error mm",adrift*1000,
              "rustle",lull,peak,"lee to open",lee/open)
        precondition(repeats<leaves/50 && together<leaves/20 && adrift<0.001)
        precondition(lull<0.15 && peak>0.8 && lee<open*0.4)
    }
}
