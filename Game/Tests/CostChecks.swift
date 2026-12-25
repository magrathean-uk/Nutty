import MetalKit
import Foundation

/// Off-screen timestamps for diagnosis. Both passes use the real geometry, camera and shader
/// library. Keep these separate from presentation evidence.
///
/// One run looks through the eyes, from behind, at the leap both ways and at the start screen. The
/// Mac has other work as well, so every picture is drawn in several rounds and its quickest one
/// counts. COST_VIEW names some of the views, COST_PARTS=1 leaves out each part of the picture in
/// turn, LOOPS is the number of rounds.
@main
struct CostChecks {
    private enum Failure: Error {case noCounters, invalid, missingImage}
    private enum View: String, CaseIterable {case eyes, behind, leap, leapBehind = "leap-behind", beside, menu}
    private static let parts = ["snow","twigs","shadow","sky","trunk","boughs","arms","squirrel","body shade","leaves","next","next leaves","far","moss","life","glow","contact","finds","fire"]
    private static let stages = ["command","shadow_vertex","shadow_fragment","colour_vertex","colour_fragment"]+(Lens.on ? ["camera"] : [])
    /// Two marks to each of them.
    private static let marks = (stages.count-1)*2
    private struct Key: Hashable {let view: View, variant: String}

    static func main() throws {
        let env = ProcessInfo.processInfo.environment
        let w = Int(env["FRAME_WIDTH"] ?? "") ?? 1206
        let h = Int(env["FRAME_HEIGHT"] ?? "") ?? 2622
        let loops = Int(env["LOOPS"] ?? "") ?? 5
        precondition(w > 0 && h > 0 && loops >= 1)
        let chosen = env["COST_VIEW"].map {$0.split(separator:",").map(String.init)}
        let views = View.allCases.filter {chosen?.contains($0.rawValue) ?? true}
        precondition(!views.isEmpty,"COST_VIEW takes eyes, behind, leap, leap-behind, beside and menu")
        let output = URL(fileURLWithPath:CommandLine.arguments[1]).appendingPathComponent("stages.csv")
        guard let device = MTLCreateSystemDefaultDevice(), device.supportsCounterSampling(.atStageBoundary),
              let clock = device.counterSets?.first(where: {$0.name == MTLCommonCounterSet.timestamp.rawValue})
        else { throw Failure.noCounters }

        // What it takes to come up, and what stays in memory.
        var began = CACurrentMediaTime()
        let renderer = try Renderer(device:device)
        print(String(format:"Renderer ready in %.2f s",CACurrentMediaTime()-began))
        func megabytes(_ bytes: Int) -> String {String(format:"%.1f MB",Double(bytes)/1e6)}
        let images = renderer.sceneTextures(shadowMap:try renderer.makeShadow()).sorted {$0.texture.allocatedSize > $1.texture.allocatedSize}
        print("Textures",megabytes(images.reduce(0) {$0+$1.texture.allocatedSize}))
        for (slot,image) in images {
            print("  slot",slot,image.label ?? "?",image.width,image.height,image.depth,megabytes(image.allocatedSize))
        }
        print("Buffers that stay",megabytes(renderer.sceneBuffers.reduce(0) {$0+$1.allocatedSize}))
        let forest = Forest(seed:7), old = forest.tree(0), new = forest.tree(1)
        began = CACurrentMediaTime()
        let first = try OakModel(device,bark:Bark(renderer.bark,course:old))
        print(String(format:"One tree in %.2f s,",CACurrentMediaTime()-began),megabytes(first.buffers.reduce(0) {$0+$1.allocatedSize}))
        for buffer in first.buffers {print("  ",buffer.label ?? "?",megabytes(buffer.allocatedSize))}
        let all = [Course.practice,old,new,Forest.opening]
        renderer.keep(all,adding:first)
        for course in [new,Forest.opening] {renderer.keep(all,adding:try OakModel(device,bark:Bark(renderer.bark,course:course)))}

        let descriptor = MTLCounterSampleBufferDescriptor()
        descriptor.counterSet = clock
        descriptor.storageMode = .shared
        descriptor.sampleCount = marks
        let counters = try device.makeCounterSampleBuffer(descriptor:descriptor)
        renderer.stageCounters = counters
        let pass = MTLRenderPassDescriptor()
        func surface(_ format: MTLPixelFormat) throws -> MTLTexture {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:format,width:w,height:h,mipmapped:false)
            d.usage = .renderTarget
            d.storageMode = .private
            guard let texture = device.makeTexture(descriptor:d) else {throw Failure.missingImage}
            return texture
        }
        pass.colorAttachments[0].texture = try surface(Renderer.colourFormat)
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        pass.depthAttachment.texture = try surface(.depth32Float)
        pass.depthAttachment.loadAction = .clear
        pass.depthAttachment.clearDepth = 1
        pass.depthAttachment.storeAction = .dontCare

        // The climb of the tests, at 47 places.
        var climb = [ViewPose]()
        var state = Climb()
        state.start()
        for tick in 0..<1500 {
            if tick%32 == 16 {climb.append(ViewPose(run:state))}
            _ = state.step(steer:traceSteer(tick))
        }
        if env["COST_TREE"] == "1" {
            // The second tree instead of the practice oak, at 47 places from its foot to its top. With
            // NUTTY_KIND=oak and NUTTY_KIND=pine that is the same climb on two kinds of tree.
            climb = (0..<47).map { i in
                let height = 2.3+(new.length-4)*Float(i)/46
                var p = ViewPose(height:height,angle:0.4+0.37*Float(i),stride:height/0.42,time:Float(i)*0.7)
                (p.course,p.boughs,p.finds,p.tree) = (new,new.boughs,new.finds,1)
                // COST_AT=280 is that many metres into the wood of the tests: winter there, at noon.
                if let at = Float(env["COST_AT"] ?? "") {
                    (p.wood,p.climbed) = (7,at)
                    p.light = Daylight(hour:Daylight.hour(metres:at)).under(rain:p.sky.x)
                }
                return p
            }
        }
        func poses(_ view: View) -> [ViewPose] {
            switch view {
            case .eyes: return climb
            case .behind: return climb.map {var p = $0;p.chase = 1;return p}
            case .beside:
                // All round the trunk with the next tree beside it, which the climb of the tests does not have.
                return (0..<48).map { i in
                    let height = 12+Float(i)*3.4
                    var p = ViewPose(height:height,angle:Float(i)*2.4,stride:height/0.42,time:Float(i)/34)
                    (p.course,p.boughs,p.finds,p.next,p.chase) = (old,old.boughs,old.finds,(new,0.2,1),1)
                    return p
                }
            case .leap, .leapBehind:
                return (0..<48).map { i in
                    var p = ViewPose(height:old.length,angle:0.5,stride:old.length/0.42,time:Float(i)/34)
                    (p.course,p.boughs,p.finds,p.next) = (old,old.boughs,old.finds,(new,0.2,1))
                    p.crossing = (Crossing(launch:.init(height:old.length,angle:0.5),
                                           landing:.init(height:Crossing.landingHeight,angle:0.2)),Float(i)/47)
                    if view == .leapBehind {p.chase = 1}
                    return p
                }
            case .menu:
                // The wood behind it is drawn afresh in each of these pictures. MENU_PACE=0.0167 has them follow one
                // another as on the screen, where that is so in one of three.
                let pace = Float(ProcessInfo.processInfo.environment["MENU_PACE"] ?? "") ?? 0.4
                return (0..<12).map { i in
                    var p = ViewPose(height:0,angle:0,stride:0,time:Float(i)*pace)
                    p.course = Forest.opening
                    p.boughs = p.course.boughs
                    p.light = Daylight(hour:9.5)
                    (p.menu,p.perch,p.chase) = (1,1,1)
                    return p
                }
            }
        }
        /// What the processor took to put the last picture together: only the time that this thread really ran, for the
        /// clock on the wall also counts what else the Mac does meanwhile.
        var encoding = 0.0
        var busy = [View:[Double]]()
        /// Command time in milliseconds and the eight marks of the counter.
        func render(_ pose: ViewPose) throws -> (ms: Double, ticks: [UInt64]) {
            var pose = pose
            // COST_BLAZE=2.5 has the squirrel burn, COST_FIREBALL=1 lays a clot of burning resin a metre ahead.
            if let t = Float(ProcessInfo.processInfo.environment["COST_BLAZE"] ?? "") {pose.blaze = .at(since:t,left:Blaze.burns-t,out:nil)}
            if let d = Float(ProcessInfo.processInfo.environment["COST_FIREBALL"] ?? "") {pose.finds.append(Find(id:990,kind:.fireball,height:pose.height+d,angle:pose.angle+0.1))}
            return try autoreleasepool {
                let before = clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)
                let cmd = try renderer.encode(pose,into:pass,aspect:Float(w)/Float(h))
                encoding = Double(clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)-before)/1e6
                cmd.commit()
                cmd.waitUntilCompleted()
                if let error = cmd.error {throw error}
                guard let data = try counters.resolveCounterRange(0..<marks), data.count == marks*8 else {throw Failure.invalid}
                let t = data.withUnsafeBytes { p in (0..<marks).map { p.loadUnaligned(fromByteOffset:$0*8,as:UInt64.self) } }
                guard cmd.gpuEndTime > cmd.gpuStartTime else {throw Failure.invalid}
                return ((cmd.gpuEndTime-cmd.gpuStartTime)*1000,t)
            }
        }
        // Metal's counter does not necessarily have the units of mach_absolute_time. Calibrate it to
        // a known clock in seconds.
        func anchor() -> (time: Double, gpu: UInt64) {
            var best = Double.infinity, mark = (0.0, UInt64(0))
            for _ in 0..<9 {
                let a = CACurrentMediaTime(), stamp = device.sampleTimestamps(), b = CACurrentMediaTime()
                if b-a < best {best = b-a;mark = ((a+b)*0.5,stamp.gpu)}
            }
            return mark
        }
        print(device.name,w,h,"colour samples",renderer.samples,"rounds",loops)
        for i in 0..<36 { _ = try render(climb[i]) }
        // The rays go ahead of both passes, where the counter has no mark. So the clock is set by pictures
        // without them, and what they take is what a command has beyond its passes.
        var spans = [(Double,UInt64)]()
        func calibrate() throws {
            renderer.without = ["contact"]
            for pose in climb {
                let now = try render(pose)
                guard now.ticks.allSatisfy({ $0 != UInt64.max && $0 > 0 }) else {throw Failure.invalid}
                spans.append((now.ms,now.ticks.max()!-now.ticks.min()!))
            }
            renderer.without = []
        }
        if env["COST_COUNT"] == "1" {
            // What a renderer that works tile by tile has to carry: triangles by pipeline, and how often each
            // one covers the whole picture. More than once in all is light worked out and thrown away, except
            // where solid things hide each other: there the phone only lights the front one.
            let seen = SceneCount(device), sun = SceneCount(device)
            (renderer.count,renderer.shadowCount) = (seen,sun)
            for view in views {
                var sums = [[String:(Double,Double)]](repeating:[:],count:2), draws = [[String:Double]](repeating:[:],count:2)
                let list = poses(view)
                for pose in list {
                    _ = try render(pose)
                    for (k,(tally,area)) in [(sun,1536*1536),(seen,w*h*renderer.samples)].enumerated() {
                        for (i,name) in tally.names.enumerated() {
                            let old = sums[k][name] ?? (0,0)
                            sums[k][name] = (old.0+Double(tally.triangles[i]+tally.passed(i))/Double(list.count),
                                             old.1+Double(tally.samples(i))/Double(area*list.count))
                            draws[k][name,default:0] += Double(tally.draws[i])/Double(list.count)
                        }
                    }
                }
                for (k,title) in ["sun's map","picture"].enumerated() {
                    let all = sums[k].values.reduce((0,0)) {($0.0+$1.0,$0.1+$1.1)}
                    print(view.rawValue,title,String(format:"%.0f triangles, %.0f draws, covered %.2f times:",all.0,draws[k].values.reduce(0,+),all.1),
                          sums[k].sorted {$0.value.1 > $1.value.1}.map {$0.key+String(format:" %.0fk/%.0f/%.2f",$0.value.0/1000,draws[k][$0.key]!,$0.value.1)}.joined(separator:"  "))
                }
            }
            (renderer.count,renderer.shadowCount) = (nil,nil)
        }
        if env["COST_RAYS"] == "1" {
            // What the rays take by themselves: the skin, its boxes and the rays, in shares that only compare
            // with each other. Then what is odd about the skin they meet.
            let d = MTLCounterSampleBufferDescriptor()
            (d.counterSet,d.storageMode,d.sampleCount) = (clock,.shared,4)
            let marks = try device.makeCounterSampleBuffer(descriptor:d)
            renderer.rayMarks = marks
            let leap = poses(.leap), behind = poses(.leapBehind)
            let running = poses(.behind)
            let looks: [(String,[ViewPose])] = [("eyes",Array(climb[4..<10])),("leap",Array(leap[0..<9])),
                                                ("behind",Array(running[4..<8])),("leap behind",Array(behind[0..<5]))]
            for (name,list) in looks {
                for (i,pose) in list.enumerated() {
                    var best = [UInt64](repeating:.max,count:3), whole = Double.infinity
                    for _ in 0..<6 {
                        whole = min(whole,try render(pose).ms)
                        let t = try marks.resolveCounterRange(0..<4)!.withUnsafeBytes {p in (0..<4).map {p.loadUnaligned(fromByteOffset:$0*8,as:UInt64.self)}}
                        for (k,v) in [t[1] &- t[0],t[2] &- t[1],t[3] &- t[2]].enumerated() {best[k] = min(best[k],v)}
                    }
                    var low = SIMD3<Float>(repeating:.infinity), high = -low, broken = 0, longest: Float = 0
                    if let skin = renderer.raySkin {
                        let p = skin.contents().bindMemory(to:Float.self,capacity:skin.length/4)
                        var last = SIMD3<Float>.zero
                        for c in 0..<skin.length/12 {
                            let v = SIMD3(p[c*3],p[c*3+1],p[c*3+2])
                            guard v.x.isFinite && v.y.isFinite && v.z.isFinite else {broken += 1;continue}
                            if c%3 > 0 {longest = max(longest,simd_distance(v,last))}
                            (low,high,last) = (simd_min(low,v),simd_max(high,v),v)
                        }
                    }
                    let share = best.map {Double($0)/1000}
                    print(name,i,String(format:"%.2f ms, skin %.0f boxes %.0f rays %.0f",whole,share[0],share[1],share[2]),
                          "broken",broken,"longest side",longest,"size",high-low)
                }
            }
            renderer.rayMarks = nil
        }
        let start = anchor()
        try calibrate()
        // COST_PARTS may also name the parts, with commas between them.
        let variants = [""]+(env["COST_PARTS"] == "1" ? parts : parts.filter {(env["COST_PARTS"] ?? "").split(separator:",").map(String.init).contains($0)})
        var quickest = [Key:[(ms: Double, ticks: [UInt64])]]()
        let places = Dictionary(uniqueKeysWithValues:views.map {($0,poses($0))})
        for _ in 0..<loops {
            for view in views {
                for variant in variants {
                    renderer.without = variant.isEmpty ? [] : [variant]
                    let key = Key(view:view,variant:variant)
                    var best = quickest[key] ?? []
                    // The parts only need a rough answer.
                    let list = variant.isEmpty ? places[view]! : stride(from:0,to:places[view]!.count,by:4).map {places[view]![$0]}
                    for (i,pose) in list.enumerated() {
                        // The places lie a quarter of a second apart, and then all the shade of the crown is drawn
                        // anew. COST_STEADY=1 comes to each of them in sixtieths, as the game does.
                        if env["COST_STEADY"] == "1" {
                            for k in 1...4 {
                                var before = pose
                                before.time -= Float(5-k)/60
                                _ = try render(before)
                            }
                        }
                        let now = try render(pose)
                        if variant.isEmpty {
                            // With a part left out, a stage may have nothing to do and leaves no mark.
                            guard now.ticks.allSatisfy({ $0 != UInt64.max && $0 > 0 }),
                                  (0..<marks/2).allSatisfy({ now.ticks[2*$0+1] >= now.ticks[2*$0] }) else {throw Failure.invalid}
                        }
                        if variant.isEmpty {
                            if busy[view,default:[]].count <= i {busy[view,default:[]].append(encoding)}
                            else {busy[view]![i] = min(busy[view]![i],encoding)}
                        }
                        if i == best.count {best.append(now)} else if now.ms < best[i].ms {best[i] = now}
                    }
                    quickest[key] = best
                }
            }
        }
        try calibrate()
        // The same with fewer samples, which is what a hot phone falls back to.
        var fewer = [Int:[View:[Double]]]()
        for count in [2,1] where env["COST_SAMPLES"] == "1" && renderer.samples == 4 {
            renderer.keep(try renderer.book.twins(samples:count))
            renderer.sample(count)
            for round in 0..<loops {
                for view in views {
                    for (i,pose) in places[view]!.enumerated() {
                        let now = try render(pose).ms
                        if round == 0 {fewer[count,default:[:]][view,default:[]].append(now)}
                        else {fewer[count]![view]![i] = min(fewer[count]![view]![i],now)}
                    }
                }
            }
            renderer.sample(4)
        }
        let end = anchor()
        let tick = (end.time-start.time)*1000/Double(end.gpu-start.gpu)
        let ratios = spans.map {Double($0.1)*tick/$0.0}.sorted(), median = ratios[ratios.count/2]
        print("Median counter span / Metal command interval",median)
        guard median > 0.9, median < 1.05 else {throw Failure.invalid}

        func p(_ list: [Double], _ share: Double) -> Double {list.sorted()[max(0,Int((share*Double(list.count)).rounded(.up))-1)]}
        var csv = "view,place," + stages.map {$0+"_ms"}.joined(separator:",") + "\n"
        for view in views {
            let rows = quickest[Key(view:view,variant:"")]!
            let columns = rows.map { r in [r.ms]+(0..<marks/2).map {Double(r.ticks[2*$0+1]-r.ticks[2*$0])*tick} }
            for (i,row) in columns.enumerated() {csv += "\(view.rawValue),\(i)," + row.map {String($0)}.joined(separator:",") + "\n"}
            print(view.rawValue.padding(toLength:12,withPad:" ",startingAt:0),stages.indices.map { j in
                let list = columns.map {$0[j]}
                return stages[j]+String(format:" %.2f/%.2f",p(list,0.5),p(list,0.95))
            }.joined(separator:"  "),"ms p50/p95, rays",String(format:"%.2f",p(columns.map {$0[0]-$0[1...].reduce(0,+)},0.5)),
                  String(format:"processor %.2f/%.2f",p(busy[view]!,0.5),p(busy[view]!,0.95)))
            for count in [2,1] {
                if let list = fewer[count]?[view] {print("    samples",count,String(format:"command %.2f/%.2f",p(list,0.5),p(list,0.95)))}
            }
            guard variants.count > 1 else {continue}
            let some = stride(from:0,to:rows.count,by:4).map {rows[$0].ms}, whole = some.reduce(0,+)/Double(some.count)
            print("   ",variants.dropFirst().map { name in
                let left = quickest[Key(view:view,variant:name)]!.map(\.ms)
                return name+String(format:" %.2f",whole-left.reduce(0,+)/Double(left.count))
            }.joined(separator:"  "),"ms each on average")
            // The same for the vertex stage alone, by its marks.
            let corners = {(list: [(ms: Double, ticks: [UInt64])]) in
                let good = list.filter {$0.ticks[4] != UInt64.max && $0.ticks[5] != UInt64.max && $0.ticks[5] >= $0.ticks[4]}
                return good.map {Double($0.ticks[5]-$0.ticks[4])*tick}.reduce(0,+)/Double(max(1,good.count))
            }
            let all = corners(stride(from:0,to:rows.count,by:4).map {rows[$0]})
            print("    vertex",variants.dropFirst().map {$0+String(format:" %.2f",all-corners(quickest[Key(view:view,variant:$0)]!))}.joined(separator:"  "))
        }
        try Data(csv.utf8).write(to:output)
    }
}
