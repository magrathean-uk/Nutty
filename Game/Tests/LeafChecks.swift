import Foundation
import simd

/// Every leaf hangs on its twig, at rest and in the wind, and no two move as one.
extension CollarChecks {
    static func checkLeaves(_ grove: Grove) {
        let mesh = grove.leaves
        precondition(mesh.vertices.count == 6*grove.leafAnchors.count && !grove.leafAnchors.isEmpty)
        var worst: Float = 0, furthest: Float = 0
        var cells = Set<Int>()
        for (i,anchor) in grove.leafAnchors.enumerated() {
            let v = mesh.vertices[i*6]
            let cell = grove.leafCells[i]
            precondition(Grove.atlas(cell,.zero)==SIMD2(v.uvAux.x,v.uvAux.y))
            cells.insert(cell)
            // The stalk lies on the midrib, between its two ends.
            let root = Grove.petioles[cell]
            let ends = [(mesh.vertices[i*6+1],1-root.y),(mesh.vertices[i*6+4],root.y)]
            var rest = SIMD3<Float>.zero
            var movement: Float = 0
            for (p,weight) in ends {
                rest += SIMD3(p.position.x,p.position.y,p.position.z)*weight
                movement += p.uvAux.w*weight
            }
            precondition(ends[0].0.normal == ends[1].0.normal && ends[0].0.normal.w == 0.5)
            for j in 0..<6 {
                let p = mesh.vertices[i*6+j]
                precondition((6..<6.501).contains(p.position.w) && p.position.w == v.position.w)
                furthest = max(furthest,simd_distance(SIMD3(p.position.x,p.position.y,p.position.z),anchor))
            }
            worst = max(worst,simd_distance(rest,anchor) + abs(movement)*0.04)
        }
        print("Attached leaves",grove.leafAnchors.count,"cells",cells.count,
              "worst stem error mm",worst*1000,"longest corner mm",furthest*1000)
        precondition(cells.count==14 && worst<0.00001 && furthest<0.18)
    }

    static func checkSwing(_ grove:Grove, _ gust:[OakBreeze.Weight]) {
        var maxTip:Float = 0, minLeaf:Float = .infinity, worst:Float = 0
        for (i,anchor) in grove.leafAnchors.enumerated() {
            let id = 6*i, stem = Grove.petioles[grove.leafCells[i]]
            let w = grove.leafWind[id]
            for j in 1..<6 {precondition(w==grove.leafWind[id+j])}
            for t in 0..<16 {
                let clock = gust[t*2], phase = clock.x
                let branch = OakBreeze.offset(w,clock)
                var root = SIMD3<Float>.zero
                for j in 0..<6 {
                    let v = grove.leaves.vertices[id+j]
                    let blade = OakBreeze.tip(v,weight:w,phase:phase)
                    precondition(all(abs(blade) .<= OakBreeze.flutterReach(v,weight:w)+1e-6))
                    let move = branch+blade
                    let point = SIMD3(v.position.x,v.position.y,v.position.z)+move
                    if j==1 {root += point*(1-stem.y)}
                    if j==4 {root += point*stem.y}
                    maxTip = max(maxTip,simd_length(move))
                    if point.y < Course.length+0.4 {minLeaf = min(minLeaf,hypotf(point.x,point.z))}
                }
                worst = max(worst,simd_distance(root,anchor+branch))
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
        func blade(_ i:Int,_ time:Float) -> SIMD3<Float> {
            OakBreeze.tip(grove.leaves.vertices[6*i],weight:grove.leafWind[6*i],phase:time*OakSun.wind)
        }
        // The old pattern came round every 5.56 s. Neighbours on a twig share a place.
        var repeats = 0, together = 0, leaves = 0
        for i in stride(from:0,to:grove.leafAnchors.count-1,by:37) {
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
