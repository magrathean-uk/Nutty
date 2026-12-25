import MetalKit
import Foundation

/// Off-screen timestamps for diagnosis. Both passes use the real geometry,
/// camera and shader library. Keep these separate from presentation evidence.
@main
struct CostChecks {
    struct Measurement {
        let pass, tick: Int
        let height: Float
        let commandMs: Double
        let counters: [UInt64]
    }
    private enum Failure: Error {case noCounters, invalid, missingImage}

    static func main() throws {
        let env = ProcessInfo.processInfo.environment
        let w = Int(env["FRAME_WIDTH"] ?? "") ?? 1206
        let h = Int(env["FRAME_HEIGHT"] ?? "") ?? 2622
        let loops = Int(env["LOOPS"] ?? "") ?? 3
        let step = Int(env["STEP"] ?? "") ?? 4
        precondition(w > 0 && h > 0 && loops >= 1 && 1...120 ~= step)
        let output = URL(fileURLWithPath:CommandLine.arguments[1]).appendingPathComponent("stages.csv")
        guard let device = MTLCreateSystemDefaultDevice(), device.supportsCounterSampling(.atStageBoundary),
              let clock = device.counterSets?.first(where: {$0.name == MTLCommonCounterSet.timestamp.rawValue})
        else { throw Failure.noCounters }
        let renderer = try Renderer(device:device)
        let descriptor = MTLCounterSampleBufferDescriptor()
        descriptor.counterSet = clock
        descriptor.storageMode = .shared
        descriptor.sampleCount = 8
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

        // COST_VIEW=behind looks from behind the squirrel. COST_VIEW=leap hangs between two trees,
        // where two crowns are in view, once through the leap in every 96 ticks.
        let view = env["COST_VIEW"] ?? ""
        // COST_VIEW=leapivy leaps to a tree that has ivy at its foot.
        let first = view == "leapivy" ? 1 : 0
        let forest = Forest(seed:7), old = forest.tree(first), new = forest.tree(first+1)
        if view.hasPrefix("leap") {
            renderer.keep([old,new],adding:try OakModel(device,bark:Bark(renderer.bark,course:old)))
            renderer.keep([old,new],adding:try OakModel(device,bark:Bark(renderer.bark,course:new)))
        }
        // COST_VIEW=life and lifebehind climb through ivy on the first tree of the wood. With BARE=1
        // nothing lives on it, for a comparison.
        // The six metres with the most leaves are found on the full tree, so both runs climb the same bark.
        var thickest: (low: Float, leaves: Int) = (0,0), side: Float = 0
        if view.hasPrefix("life") {
            let own = Bark(renderer.bark,course:old)
            renderer.keep([old],adding:try OakModel(device,bark:own))
            let leaves = Life(Grove(bark:own),bare:false).leaves.filter {$0.limb < 0}
            for low in stride(from:Float(1),to:old.length-8,by:1) {
                let here = leaves.filter {$0.anchor.y > low+0.5 && $0.anchor.y < low+6.5}
                if here.count > thickest.leaves {
                    let middle = here.reduce(SIMD3<Float>.zero) {$0+$1.anchor}
                    (thickest,side) = ((low,here.count),atan2(middle.x,middle.z))
                }
            }
            print("Ivy from",thickest.low,"m with",thickest.leaves,"leaves in six metres")
            precondition(thickest.leaves > 500)
        }
        func pose(_ state: Climb, _ tick: Int) -> ViewPose {
            var p = ViewPose(run:state)
            if view.hasPrefix("life") {
                p = ViewPose(height:thickest.low+state.height/3,angle:side+state.angle*0.4,stride:state.stride,time:Float(tick)/120)
                (p.course,p.boughs,p.finds,p.wood) = (old,old.boughs,old.finds,7)
                p.chase = view == "lifebehind" ? 1 : 0
                return p
            }
            if view == "behind" {p.chase = 1}
            guard view.hasPrefix("leap") else {return p}
            p = ViewPose(height:old.length,angle:0.5,stride:old.length/0.42,time:Float(tick)/120)
            (p.course,p.boughs,p.finds,p.next) = (old,old.boughs,old.finds,(new,0.2,1))
            p.crossing = (Crossing(launch:.init(height:old.length,angle:0.5),landing:.init(height:Crossing.landingHeight,angle:0.2)),
                          Float(tick%96)/95)
            return p
        }
        func render(_ state: Climb, _ lap: Int, _ tick: Int) throws -> Measurement {
            try autoreleasepool {
                let cmd = try renderer.encode(pose(state,tick),into:pass,aspect:Float(w)/Float(h))
                cmd.commit()
                cmd.waitUntilCompleted()
                if let error = cmd.error {throw error}
                guard let data = try counters.resolveCounterRange(0..<8), data.count == 64 else {throw Failure.invalid}
                let numbers = data.withUnsafeBytes { p in
                    (0..<8).map { p.loadUnaligned(fromByteOffset:$0*8,as:UInt64.self) }
                }
                guard numbers.allSatisfy({ $0 != UInt64.max && $0 > 0 }),
                      (0..<4).allSatisfy({ numbers[2*$0+1] >= numbers[2*$0] }),
                      cmd.gpuEndTime > cmd.gpuStartTime else {throw Failure.invalid}
                return Measurement(pass:lap,tick:tick,height:state.height,
                                   commandMs:(cmd.gpuEndTime-cmd.gpuStartTime)*1000,counters:numbers)
            }
        }
        var rows = [Measurement]()
        print(device.name,w,h,"colour samples",renderer.samples,"rounds",loops,"step",step)
        for tick in 0..<36 { _ = try render(Climb(),0,tick) }
        // Metal's CPU timestamp does not necessarily have the same units as
        // mach_absolute_time. Calibrate to a known clock in seconds.
        func anchor() -> (time: Double, gpu: UInt64) {
            var best = Double.infinity, mark = (0.0, UInt64(0))
            for _ in 0..<9 {
                let a = CACurrentMediaTime()
                let stamp = device.sampleTimestamps()
                let b = CACurrentMediaTime()
                if b-a < best {best = b-a;mark = ((a+b)*0.5,stamp.gpu)}
            }
            return mark
        }
        let start = anchor()
        for i in 1...loops {
            var state = Climb()
            state.start()
            for tick in 0...1500 {
                if tick.isMultiple(of:step) { rows.append(try render(state,i,tick)) }
                if tick < 1500 { _ = state.step(steer:traceSteer(tick)) }
            }
            precondition(state.phase == .summit)
        }
        let end = anchor()
        let gpuTickMs = (end.time-start.time)*1000/Double(end.gpu-start.gpu)
        print("GPU timestamp scale in ns",gpuTickMs*1e6)
        let labels = ["command","shadow_vertex","shadow_fragment","colour_vertex","colour_fragment","whole_span"]
        var columns = Array(repeating:[Double](),count:labels.count)
        var csv = "round,tick,height_m," + labels.map{$0+"_ms"}.joined(separator:",") + "\n"
        for row in rows {
            let times = row.counters
            func ms(_ a: UInt64,_ b: UInt64) -> Double { Double(b-a)*gpuTickMs }
            let stages = (0..<4).map { ms(times[$0*2],times[$0*2+1]) }
            let values = [row.commandMs] + stages + [ms(times.min()!,times.max()!)]
            for j in labels.indices { columns[j].append(values[j]) }
            csv += "\(row.pass),\(row.tick),\(row.height)," + values.map { String($0) }.joined(separator:",") + "\n"
        }
        let ratios = zip(columns.first!,columns.last!).map { $1/$0 }.sorted()
        let median = ratios[ratios.count/2]
        print("Median counter span / Metal command interval",median)
        guard median > 0.9, median < 1.05 else {throw Failure.invalid}
        for (label,values) in zip(labels,columns) {
            let ordered = values.sorted()
            func p(_ c: Double) -> Double {ordered[Int(ceil(c*Double(ordered.count)))-1]}
            print(label,"n",ordered.count,String(format:"p50 %.4f p95 %.4f p99 %.4f max %.4f ms",p(0.5),p(0.95),p(0.99),p(1)))
        }
        try Data(csv.utf8).write(to:output,options:.withoutOverwriting)
    }
}
