import Foundation
import simd

/// Intersect the actual root triangles with the displaced bark. The root of a
/// branch is the outline that matters during a grazing pass, even round the back.
@main
struct CollarChecks {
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

    /// Use an enclosing half-space per triangle, including the space
    /// between vertices. The result holds between sampled poses, even if
    /// the travelling waves and the individual blade all peak together.
    static func windEnvelope(_ mesh:OakMesh, _ wind:[OakBreeze.Weight], leaves:Bool) {
        typealias Vec = SIMD3<Float>
        typealias Axis = SIMD2<Float>
        precondition(mesh.vertices.count == wind.count && mesh.indices.count%3 == 0)
        var maximum = Vec.zero, bounds = [Vec]()
        for i in mesh.vertices.indices {
            var offset = OakBreeze.reach(wind[i])
            if leaves {offset += OakBreeze.flutterReach(mesh.vertices[i],weight:wind[i])}
            maximum = simd_max(maximum,offset)
            bounds.append(offset)
        }
        func position(_ i:Int) -> Axis {
            let p = mesh.vertices[i].position
            return Axis(p.x,p.z)
        }
        var radius = Float.infinity, lower = 0, count = 0
        for k in stride(from:0,to:mesh.indices.count,by:3) {
            let a = Int(mesh.indices[k]), b = Int(mesh.indices[k+1]), c = Int(mesh.indices[k+2])
            if bounds[a] == .zero && bounds[b] == .zero && bounds[c] == .zero {continue}
            count += 1
            let ids = [a,b,c]
            guard ids.contains(where:{mesh.vertices[$0].position.y-bounds[$0].y<=Course.length+0.4}) else {continue}
            lower += 1
            let axis = simd_normalize(position(a)+position(b)+position(c))
            precondition(axis.x.isFinite && axis.y.isFinite)
            for i in ids {
                // Every convex combination of these projected points is
                // at least as far from the axis as the smallest projection.
                let r = simd_dot(position(i),axis)-simd_dot(Axis(bounds[i].x,bounds[i].z),abs(axis))
                radius = min(radius,r)
            }
        }
        print(leaves ? "Leaf" : "Wood","moving triangles",count,"near route",lower,
              "continuous minimum radius m",radius,"offset bounds mm",maximum*1000)
        // GripChecks keeps the sampled eye inside the same 510 mm radius.
        precondition(lower>0 && radius>0.510 && maximum.max()<OakBreeze.extent)
    }

    static func checkWind(_ grove:Grove) {
        windEnvelope(grove.wood,grove.woodWind,leaves:false)
        windEnvelope(grove.leaves,grove.leafWind,leaves:true)
        var clock = ForestClock()
        precondition(clock.sample(at:0,running:true)==0)
        let at = clock.sample(at:0.063,running:true)
        for i in 0...16 {
            precondition(clock.sample(at:0.07+Double(i),running:false)==at)
        }
        precondition(abs(clock.sample(at:16.08,running:true)-at-0.01)<0.00001)
        precondition(abs(clock.sample(at:80,running:true)-at-0.11)<0.00001)
        // Uneven steps through lulls and gusts over ten minutes.
        let gust = (0..<32).map { OakBreeze.clock(Float($0)*19.3*OakSun.wind) }
        var movement:Float = 0, moving = 0, pinned = 0
        var closest:Float = .infinity
        let row = Grove.collarSides+1
        var fixed = Set<Int>()
        var leaders = Set<[Int]>()
        for (_,base) in grove.collars {
            let start = Grove.shoulderEnd-4
            for k in 0..<(Grove.shoulderEnd+2)*row {
                precondition(grove.woodWind[base+k] == .zero)
                fixed.insert(base+k)
                pinned += 1
            }
            var shape = [Int]()
            for ring in [10,16,22,28,32] {
                let p = grove.wood.vertices[base+(start+ring)*row].position
                shape.append(Int((p.y*100).rounded())%100)
                shape.append(Int((hypotf(p.x,p.z)*100).rounded()))
            }
            leaders.insert(shape)
        }
        precondition(leaders.count==12)
        for (i,w) in grove.woodWind.enumerated() {
            let p = grove.wood.vertices[i].position
            precondition(p.x.isFinite && p.y.isFinite && p.z.isFinite)
            if !fixed.contains(i) && p.y < Course.length+0.4 {
                let radius = hypotf(p.x,p.z)
                let reach = OakBreeze.reach(w)
                closest = min(closest,radius-hypotf(reach.x,reach.z))
            }
            if w == .zero {continue}
            moving += 1
            for t in gust {
                movement = max(movement,simd_length(OakBreeze.offset(w,t)))
            }
        }
        print("Leaders",leaders.count,"fixed shoulder vertices",pinned,"moving wood",moving,
              "max swing mm",movement*1000,"closest outboard wood m",closest)
        precondition(movement>0.06 && movement<OakBreeze.extent && closest>0.44)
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

    static func checkMoss(_ grove: Grove) {
        let radii = grove.trunk.vertices.map { hypotf($0.position.x,$0.position.z) }
        let bed = MossBeds(bark:grove.bark,radii:radii)
        precondition(MemoryLayout<MossBeds.Shoot>.stride == 48)
        precondition(bed.starts.first == 0 && bed.starts.last == bed.shoots.count)
        precondition(bed.starts.count == 2305)
        var error: Float = 0, tallest: Float = 0
        var counts = [Int](repeating:0,count:9)
        for row in 0..<MossBeds.rows {
            for i in bed.starts[row]..<bed.starts[row+1] {
                let shoot = bed.shoots[i]
                let p = SIMD3(shoot.root.x,shoot.root.y,shoot.root.z)
                let axis = SIMD3(shoot.axis.x,shoot.axis.y,shoot.axis.z)
                let radial = simd_normalize(SIMD3(p.x,0,p.z))
                precondition(simd_dot(axis,radial)>0)
                precondition((0...18).contains(p.y) && (0...8).contains(Int(shoot.root.w)))
                precondition(abs(p.y-(Float(row)+0.5)/128)<0.006)
                precondition(grove.bark.growth(atan2(p.x,p.z),p.y)>0.139)
                error = max(error,abs(meshRadius(p,grove)-hypot(p.x,p.z)-0.00038))
                tallest = max(tallest,simd_length(axis))
                counts[min(8,Int(p.y/2))] += 1
            }
        }
        precondition(counts.allSatisfy { $0 > 0 } && tallest < 0.012 && error < 0.00001)
        print("Moss shoots",bed.shoots.count,counts,"longest mm",tallest*1000,"worst root error mm",error*1000)
    }
    static func main() {
        setbuf(stdout,nil)
        precondition(Bundle.main.url(forResource:"Height", withExtension:"bin") != nil)
        let bark = Bark()
        let grove = Grove(bark:bark)
        precondition(grove.collars.count == 12)
        for j in 0...Grove.trunkRows {
            let start = j*(Grove.trunkColumns+1)
            let a = grove.trunk.vertices[start], b = grove.trunk.vertices[start+Grove.trunkColumns]
            precondition(a.position == b.position && a.normal == b.normal)
            precondition(a.uvAux.x == 0 && b.uvAux.x == 1 && a.uvAux.y == b.uvAux.y)
        }
        print("Closed trunk joins",Grove.trunkRows+1)
        checkMoss(grove)
        checkLeaves(grove)
        checkWind(grove)
        var worst: Float = 0
        var count = 0, folded = 0, buried = 0, samples = 0
        var minGap: Float = 1, surfaceWorst: Float = 0
        for (limb, base) in grove.collars {
            func vertex(_ i: Int) -> SIMD3<Float> {
                let v = grove.wood.vertices[base+i].position
                return SIMD3(v.x,v.y,v.z)
            }
            func gap(_ p: SIMD3<Float>) -> Float {
                hypot(p.x,p.z) - bark.radius(atan2(p.x,p.z),p.y)
            }
            let row = Grove.collarSides + 1
            for k in 0..<Grove.collarSides {
                for m in 0..<8 {
                    let u = Float(m)/8
                    let a = vertex(k), b = vertex(k+1), c = vertex(k+row), d = vertex(k+row+1)
                    func sample(_ v: Float) -> SIMD3<Float> {
                        if u+v <= 1 { return a+(b-a)*u+(c-a)*v }
                        return d+(b-d)*(1-v)+(c-d)*(1-u)
                    }
                    precondition(gap(sample(0)) < 0 && gap(sample(1)) > 0)
                    var lo: Float = 0, hi: Float = 1
                    for _ in 0..<15 {
                        let v = (lo+hi)*0.5
                        if gap(sample(v)) < 0 { lo = v } else { hi = v }
                    }
                    let p = sample(hi)
                    let x = Climb.wrap(atan2(p.x,p.z) - limb.angle)/limb.halfWidth
                    let y = (p.y-limb.height)/limb.radius
                    let error = abs(hypot(x,y)-1) * max(limb.halfWidth*Course.radius,limb.radius)
                    worst = max(worst,error)
                    lo=0; hi=1
                    for _ in 0..<15 {
                        let mid = (lo+hi)*0.5, p = sample(mid)
                        if hypot(p.x,p.z) < meshRadius(p,grove) { lo = mid } else { hi = mid }
                    }
                    let w = sample(hi)
                    let along = Climb.wrap(atan2(w.x,w.z)-limb.angle)/limb.halfWidth
                    let v = (w.y-limb.height)/limb.radius
                    let bound = abs(hypot(along,v)-1)*max(limb.halfWidth*Course.radius,limb.radius)
                    surfaceWorst = max(surfaceWorst,bound)
                    count += 1
                }
            }
            // Include both rows on either side of the texture seam.
            for j in 0...Grove.shoulderEnd {
                let v = grove.wood.vertices[base+j*row]
                let w = grove.wood.vertices[base+j*row+Grove.collarSides]
                precondition(simd_distance(v.position,w.position)<1e-5)
                precondition(simd_distance(v.normal,w.normal)<1e-5)
                precondition(abs(w.uvAux.x-v.uvAux.x-1)<1e-5 && abs(w.uvAux.y-v.uvAux.y)<1e-5)
            }
            for j in 1..<Grove.shoulderEnd {
                for k in 0..<Grove.collarSides {
                    let a = j*row+k, b = a+1, c = a+row, d = c+1
                    for (i,m,n) in [(a,b,c),(c,b,d)] {
                        let p = vertex(i), q = vertex(m), r = vertex(n)
                        let face = simd_normalize(simd_cross(q-p,r-p))
                        let normal = grove.wood.vertices[base+i].normal
                            + grove.wood.vertices[base+m].normal + grove.wood.vertices[base+n].normal
                        let smooth = simd_normalize(SIMD3(normal.x,normal.y,normal.z))
                        let agreement = simd_dot(face,smooth)
                        if !agreement.isFinite || agreement <= 0 {folded += 1}
                        // Keep the mesh and analytic surfaces under the rounded root.
                        if j<=Grove.bendEnd {
                            for a in 0...4 {
                                for b in 0...(4-a) {
                                    let x = p+(q-p)*(Float(a)/4)+(r-p)*(Float(b)/4)
                                    let g = min(gap(x),hypot(x.x,x.z)-meshRadius(x,grove))
                                    minGap = min(minGap,g)
                                    samples += 1
                                    if g <= 0 {buried += 1}
                                }
                            }
                        }
                    }
                }
            }
            for side:Float in [-1,1] {
                // Shift both angles equally so a neutral climb runs exactly along the test line.
                for (delta, expected) in [(Float(0.16),Contact.clear),(0.14,.scrape),(0.04,.collision)] {
                    let at = Limb(height:limb.height,angle:side*(limb.halfWidth+delta),
                                  halfWidth:limb.halfWidth,radius:limb.radius)
                    var run = Climb(limbs:[at])
                    run.start()
                    var first: Contact?
                    while run.phase == .climbing && first == nil {
                        first = run.step(steer:0).first { $0 == .clear || $0 == .scrape || $0 == .collision }
                    }
                    precondition(first == expected, "unexpected contact at \(limb) on side \(side)")
                }
            }
        }
        print("Fillet mesh worst mm",surfaceWorst*1000,"folds",folded,"buried",buried,"of",samples,"min gap mm",minGap*1000)
        precondition(surfaceWorst < 0.003 && folded == 0 && buried == 0 && minGap > 0 && samples > 0,
                     "branch shoulder detached, folded or buried in the rendered trunk")
        print("Wood at bark",count,"samples / 72 passes, maximum ellipse deviation bound",worst*1000,"mm")
        precondition(worst < 0.003, "maximum metres \(worst)")
    }
}
