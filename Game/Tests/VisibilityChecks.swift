import MetalKit
import Foundation

/// Use the actual depth buffer, clipping and leaf coverage on Metal.
/// The ID pass includes the collar and about half a metre of wood.
@main
struct VisibilityChecks {
    static func main() throws {
        let folder = URL(fileURLWithPath: CommandLine.arguments[1])
        let env = ProcessInfo.processInfo.environment
        let width = Int(env["FRAME_WIDTH"] ?? "") ?? 390
        let height = Int(env["FRAME_HEIGHT"] ?? "") ?? 850
        let aspect = Float(width)/Float(height)
        guard let gpu = MTLCreateSystemDefaultDevice() else {throw Renderer.Failure.noDevice}
        // Marked pixels must not blend with their neighbours.
        let renderer = try Renderer(device:gpu,colourSamples:1)
        let reference = env["CHECK_ROUTES"] == "1" ? try Renderer(device:gpu,colourSamples:1) : nil
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:Renderer.colourFormat,
                                                         width:width,height:height,mipmapped:false)
        d.usage = [.renderTarget]
        d.storageMode = .shared
        let target = gpu.makeTexture(descriptor:d)!
        d.pixelFormat = .depth32Float
        d.storageMode = .private
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = target
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        pass.depthAttachment.texture = gpu.makeTexture(descriptor:d)
        pass.depthAttachment.loadAction = .clear
        pass.depthAttachment.storeAction = .dontCare
        let count = width*height
        func frame(_ pose: ViewPose, all: Bool, colour: Bool = false) throws -> ([UInt8],Double) {
            try autoreleasepool {
                let selected = colour ? reference! : renderer
                selected.checkAll = all
                let cmd = try selected.encode(pose,into:pass,aspect:aspect)
                cmd.commit()
                cmd.waitUntilCompleted()
                if let error = cmd.error {throw error}
                var bytes = [UInt8](repeating:0,count:count*4)
                bytes.withUnsafeMutableBytes {
                    target.getBytes($0.baseAddress!,bytesPerRow:width*4,from:MTLRegionMake2D(0,0,width,height),mipmapLevel:0)
                }
                return (bytes,(cmd.gpuEndTime-cmd.gpuStartTime)*1000)
            }
        }

        print(gpu.name,width,height)
        // The very first picture of a renderer differs from every later one of the same pose in a
        // dozen bytes, whatever is left out. Culling is judged from the second on.
        _ = try frame(ViewPose(height:0,angle:0,stride:0,time:0),all:true)
        var pixels = 0, biggest = 0, cost = [[Double](),[Double]()]
        let pairs = Int(env["CHECK_PAIRS"] ?? "") ?? 240
        for i in 0..<pairs {
            let t = Float(i)/Float(max(1,pairs-1)), h = t*18
            let pose = ViewPose(height:h,angle:Float.pi*(t*8-4)+0.35*sin(t*60),stride:h/0.42,time:t*12.5)
            // By turns with every row of the trunk, against the full mesh, and with fewer further off,
            // against the same rows all round.
            renderer.everyRow = i%4 < 2
            let a = try frame(pose,all:i%2==0)
            let b = try frame(pose,all:i%2 != 0)
            cost[i%2].append(a.1)
            cost[1-i%2].append(b.1)
            guard a.0 != b.0 else {continue}
            for pixel in 0..<count {
                var error = 0
                for k in 0...3 {
                    let j = pixel*4+k
                    error = max(error,abs(Int(a.0[j])-Int(b.0[j])))
                }
                if error>0 {pixels += 1;biggest = max(error,biggest)}
            }
        }
        if pairs > 0 {
            print("Culling, changed pixels",pixels,"of",count*pairs,"peak byte difference",biggest)
            for i in 0...1 {
                let values = cost[i].sorted()
                print(i == 0 ? "All" : "Culled", "GPU ms p50", values[pairs/2], "p95", values[pairs*95/100])
            }
        }
        precondition(pixels==0,"Culling changed the colour frame")
        renderer.everyRow = false
        if env["SKIP_CUES"] == "1" {return}

        renderer.markCollars()
        var pulses: [LineChecks.Pulse] = []
        for j in 0..<LineChecks.capacity {
            pulses.append(.init(0,-1,j))
            pulses.append(.init(0, 1,j))
        }
        if reference != nil {
            try RouteChecks.check(folder,width,height,pulses) { pose,mask in
                try frame(pose,all:false,colour:!mask).0
            }
            precondition(pixels==0)
            return
        }
        var csv = "gate,branch,release_tick,tick,latest_hand_tick,visible_area_pixels,biggest_component_pixels,span_x,span_y\n"
        let obstacles = Course.limbs + Course.sideLimbs
        for gate in Course.limbs.indices {
            let s = LineChecks.Section(gate)
            var run = Climb()
            run.start()
            // On the third approach, take the left-hand exit at the second
            // gate. The ordinary right-hand exit already clears gate three.
            let afterFirst = LineChecks.Section(1).release
            for i in 0..<s.release {
                let steer: Float
                if gate == 2 && i >= afterFirst {
                    steer = min(1,max(-1,(-1.49-run.angle)*6))
                } else {steer = traceSteer(i)}
                let log = run.step(steer:steer)
                precondition(run.phase == .climbing && !log.contains(.scrape))
            }
            precondition(abs(run.angularVelocity) < 0.0001)
            let who = obstacles.firstIndex {
                $0.height == Course.limbs[gate].height &&
                abs(Climb.wrap($0.angle-run.angle)) < $0.halfWidth+Climb.Tuning.bodyHalfWidth-Climb.Tuning.scrapeDepth
            }!
            let answers = LineChecks.search(s,.init(run:run,courseRotation:0),0,pulses)
            let last = answers.compactMap({$0?.wait}).max()!
            var since = 0, areaMin = count
            for tick in 0...last {
                if tick%2 == last%2 {
                    let bytes = try frame(ViewPose(run:run),all:false).0
                    let (area,connected,w,h) = coverage(bytes,UInt8(who+1),width,height)
                    csv += "\(gate+1),\(who+1),\(s.release),\(tick+s.release),\(last+s.release),\(area),\(connected),\(w),\(h)\n"
                    // A screen-space size test only. The first 14% is masked
                    // for the HUD. This cannot tell if players read the turn.
                    if connected < count/1000 || min(w,h)<min(width,height)/22 {since = tick+2}
                    if tick>=last-132 {areaMin = min(areaMin,connected)}
                }
                _ = run.step(steer:0)
            }
            while run.phase == .climbing && run.height < Course.limbs[gate].height+0.5 {
                _ = run.step(steer:0)
            }
            precondition(run.phase == .impact)
            precondition(last-since >= 132, "Branch fell below the screen-size threshold")
            print("Gate",gate+1,"branch",who+1,"release",s.release,"last hand tick",s.release+last,
                  "size threshold held s",Float(max(0,last-since))/120,"last 1.1 s min largest component",areaMin)
        }
        try csv.write(to:folder.appendingPathComponent("branch-coverage.csv"),atomically:true,encoding:.utf8)
        precondition(pixels==0,"Culling changed the colour frame")
    }

    static func coverage(_ rgba:[UInt8], _ label: UInt8, _ width: Int, _ height: Int) -> (Int,Int,Int,Int) {
        var mask = [UInt8](repeating:0,count:width*height)
        let start = (height*14/100)*width
        var area = 0
        for i in start..<mask.count where rgba[4*i+3] == label {
            mask[i] = 1
            area += 1
        }
        var biggest = 0, spanX = 0, spanY = 0
        var queue: [Int] = []
        func add(_ n: Int) {
            if mask[n] != 0 {mask[n] = 0;queue.append(n)}
        }
        for i in start..<mask.count where mask[i] != 0 {
            var minX = width, maxX = 0, minY = height, maxY = 0
            queue.removeAll(keepingCapacity:true)
            add(i)
            var next = 0
            while next < queue.count {
                let p = queue[next], x = p%width, y = p/width
                next += 1
                minX = min(minX,x); maxX = max(maxX,x)
                minY = min(minY,y); maxY = max(maxY,y)
                if x>0 {add(p-1)}
                if x+1<width {add(p+1)}
                if y>0 {add(p-width)}
                if y+1<height {add(p+width)}
            }
            if next>biggest {biggest = next; spanX = maxX-minX+1; spanY = maxY-minY+1}
        }
        return (area,biggest,spanX,spanY)
    }
}
