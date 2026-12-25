import Foundation
import MetalKit
import simd

@main
struct GripChecks {
    static func main() throws {
        setvbuf(stdout,nil,_IOLBF,0)
        let device = MTLCreateSystemDefaultDevice()!
        let render = try Renderer(device:device)
        let grove = Grove(bark:render.bark)
        let library = try device.makeDefaultLibrary(bundle:.main)
        let state = try device.makeComputePipelineState(function:library.makeFunction(name:"inspectGrips")!)
        let queue = device.makeCommandQueue()!
        var tips = [OakVertex]()
        for side: Float in [-1,1] {
            let paw = Paws.make(side:side)
            precondition(paw.indices.count/3 <= Paws.triangleLimit)
            let ends = paw.vertices.filter { $0.position.w == 3 && $0.uvAux.w == 1 }
            precondition(ends.count == 4)
            tips += ends
        }
        let points = device.makeBuffer(bytes:tips,length:tips.count*MemoryLayout<OakVertex>.stride)!
        var frames = [ForestFrame]()
        var starts: Set<Int> = []
        // Full rotations on both sides deliberately cross the UV seam. An empty
        // obstacle list lets the hand sample the roots all the way to the crown.
        for path in 0..<4 {
            starts.insert(frames.count)
            var run = path==0 ? Climb() : Climb(limbs:[])
            run.start()
            for tick in 0..<1_600 where run.phase == .climbing {
                let previous = run
                let demand: Float = path==0 ? traceSteer(tick) : (path==1 ? 1 : (path==2 ? -1 : (tick%100<50 ? -1 : 1)))
                _ = run.step(steer:demand)
                let pose = ViewPose(from:previous,to:run,blend:Float(tick%7)/6)
                frames.append(render.parameters(pose,aspect:9/19.5))
            }
        }
        // Every terminal pose and the approaches under different turn times
        // and strengths. Keep these separate from the unconstrained rotations.
        let firstApproach = frames.count
        let roots = Course.limbs + Course.sideLimbs
        var route = [Int](), terminal = Set<Int>(), impactRoutes = 0
        for path in 0..<135 {
            var run = Climb()
            run.start()
            var gap = true
            for tick in 0..<2000 where run.phase == .climbing {
                let power = Float((path-3)%11-5)/5
                let launch = 65+((path-3)/11)*23
                let demand: Float
                switch path {
                case 0: demand = 0
                case 1: demand = grazeSteer(tick)
                case 2: demand = traceSteer(tick)
                default:
                    let t = tick%320
                    demand = t>=launch && t<launch+110 ? power : 0
                }
                _ = run.step(steer:demand)
                if Course.limbs.contains(where:{abs($0.height-run.height)<0.4}) {
                    if gap {starts.insert(frames.count);gap=false}
                    if run.phase == .impact {terminal.insert(frames.count);impactRoutes += 1}
                    frames.append(render.parameters(ViewPose(run:run),aspect:9/19.5))
                    route.append(path)
                } else {gap = true}
            }
        }
        let throughOak = route.count
        print("From the ground",throughOak,"approach poses",impactRoutes,"impacts")
        // Isolate each of the 24 edges. Rotate the start onto the
        // desired line and rotate the rendered arms back to the real
        // bark. These boundary cases need not be reachable from below.
        let tests:[(overlap:Float,steer:Float,at:Float)] = [
            (-0.015,0,0), (0.001,0,0), (0.05,0,0), (0.099,0,0), (0.101,0,0),
            (-0.020,-1,-0.34), (0.079,1,-0.20), (0.080,-1,-0.055), (0.08,-1,0.085)
        ]
        var cases = 0, grazed = 0
        for b in roots {
            for side:Float in [-1,1] {
                for item in tests {
                    let offset = b.angle + side*(b.halfWidth + Climb.Tuning.bodyHalfWidth - item.overlap)
                    let shifted = Limb(height:b.height,angle:b.angle-offset,halfWidth:b.halfWidth,radius:b.radius)
                    var run = Climb(limbs:[shifted])
                    run.start()
                    starts.insert(frames.count)
                    cases += 1
                    while run.phase == .climbing && run.height < b.height+0.37 {
                        let c = run.step(steer:run.height-b.height<item.at ? 0 : side*item.steer)
                        if c.contains(.scrape) {grazed += 1}
                        if run.height<b.height-0.40 {continue}
                        var pose = ViewPose(run:run)
                        pose.angle += offset
                        pose.leftHold!.angle += offset
                        pose.rightHold!.angle += offset
                        pose.boughs = roots
                        if run.phase == .impact {terminal.insert(frames.count)}
                        frames.append(render.parameters(pose,aspect:9/19.5))
                        route.append(134+cases)
                    }
                }
            }
        }
        print("Isolated sides",cases,"approaches",route.count-throughOak,"poses",grazed,"grazes")
        precondition(cases==216 && grazed>60)
        var largest: Float = 0, highest: Float = 0
        var minimum: Float = 1
        for i in firstApproach..<frames.count where !starts.contains(i) {
            let f = frames[i], last = frames[i-1]
            for (k,p) in [f.left,f.right].enumerated() {
                let before = k == 0 ? last.left : last.right
                let delta = SIMD3((p.x-before.x)*Course.radius,p.y-before.y,p.w-before.w)
                let velocity = simd_length(delta)*120
                let reach = p.y-f.eyeTime.y
                minimum = min(reach,minimum)
                highest = max(reach,highest)
                largest = max(largest,velocity)
            }
        }
        print("Primary routes peak m/s",largest,"reach",minimum,highest)
        precondition(largest<3.6 && minimum>0.030 && highest<0.18)
        // Check the narrowest span, lowest, nearest to wood and
        // fastest points in each sweep, plus the settled impact.
        let extended = ProcessInfo.processInfo.environment["CHECK_ARMS"]=="1"
        let batches = min(8,max(1,Int(ProcessInfo.processInfo.environment["ARM_BATCHES"] ?? "1") ?? 1))
        let seedStart = UInt64(ProcessInfo.processInfo.environment["ARM_STREAM"] ?? "0") ?? 0
        print("Initial stream",seedStart)
        for trial in 0...(extended ? batches : 0) {
            let offset = trial==0 ? 0 : 5712+(trial-1)*9600
            let startIndex = frames.count
            ArmSweep.sample(varied:trial>0,stream:seedStart &+ UInt64(max(0,trial-1))) { pose,id in
                starts.insert(frames.count)
                if pose.liftFactor == 0 {terminal.insert(frames.count)}
                route.append(135+cases+offset+id)
                frames.append(render.parameters(pose,aspect:9/19.5))
            }
            print("Series",trial,"indices",startIndex,frames.count)
        }
        // Move across the bisector between every pair of adjacent root
        // edges. An arm should not snap when one branch becomes nearer.
        let firstPair = frames.count
        for centre in Course.limbs {
            let row = roots.filter{$0.height==centre.height}.sorted{$0.angle<$1.angle}
            for i in row.indices {
                let b = row[i], next = row[(i+1)%row.count]
                let hi = next.angle-next.halfWidth+(i==row.count-1 ? 2*Float.pi:0)
                let middle = (b.angle+b.halfWidth+hi)*0.5
                for turn:Float in [-1,0,1] {
                    for k in -36...33 {
                        let y = centre.height + Float(k)*0.01
                        for dx:Float in [-0.0005,0.0005] {
                            var p = ViewPose(height:y,angle:middle+dx,stride:y/Climb.Tuning.strideLength,time:0)
                            p.turning = turn*Climb.Tuning.turnSpeed
                            p.boughs = row
                            starts.insert(frames.count)
                            route.append(-1-Int(centre.height)*3-i)
                            frames.append(render.parameters(p,aspect:9/19.5))
                        }
                    }
                }
            }
        }
        let inputs = device.makeBuffer(bytes:frames,length:frames.count*MemoryLayout<ForestFrame>.stride)!
        let rigs = try bend(device,render,frames)
        let size = frames.count*8*MemoryLayout<SIMD4<Float>>.stride
        let results = device.makeBuffer(length:size,options:.storageModeShared)!
        let command = queue.makeCommandBuffer()!
        let encoder = command.makeComputeCommandEncoder()!
        encoder.setComputePipelineState(state)
        encoder.setBuffer(points,offset:0,index:0)
        encoder.setBuffer(render.radialSamples,offset:0,index:3)
        for start in stride(from:0,to:frames.count,by:128) {
            let n = min(128,frames.count-start)
            encoder.setBuffer(inputs,offset:start*MemoryLayout<ForestFrame>.stride,index:1)
            encoder.setBuffer(results,offset:start*8*MemoryLayout<SIMD4<Float>>.stride,index:2)
            encoder.setBuffer(rigs,offset:start*pair,index:4)
            encoder.dispatchThreads(.init(width:8,height:n,depth:1),threadsPerThreadgroup:.init(width:8,height:8,depth:1))
        }
        encoder.endEncoding()
        command.commit()
        command.waitUntilCompleted()
        if let error = command.error { throw error }
        let data = results.contents().bindMemory(to:SIMD4<Float>.self,capacity:frames.count*8)
        var planted = 0, flying = 0, covered = 0, blockedTips = 0
        var deep: Float = 0, blocked = Set<Int>(), badRoutes = Set<Int>()
        var maxError: Float = 0, minClear: Float = 1, worstSlide: Float = 0
        for i in 0..<(frames.count*8) {
            let p = data[i]
            precondition(p.x.isFinite && p.y.isFinite && p.z.isFinite && p.w.isFinite)
            let point = SIMD3(p.x,p.y,p.z)
            let gap = hypot(p.x,p.z)-meshRadius(point,grove)
            let view = i/8
            if view >= firstApproach {
                for b in roots where abs(p.y-b.height) < b.radius {
                    let rx = Climb.wrap(atan2(p.x,p.z)-b.angle)/b.halfWidth
                    let ry = (p.y-b.height)/b.radius
                    let d = hypotf(rx,ry)
                    if d<1 {
                        deep = max(deep,(1-d)*min(b.radius,b.halfWidth*Course.radius))
                        blocked.insert(view)
                        covered += 1
                        badRoutes.insert(route[view-firstApproach])
                        if terminal.contains(view) {blockedTips += 1}
                    }
                }
            }
            if p.w==0 {
                planted += 1
                maxError = max(maxError,abs(gap+0.00025))
                if !starts.contains(i/8) && data[i-8].w==0 {
                    let last = data[i-8]
                    worstSlide = max(worstSlide,simd_distance(point,SIMD3(last.x,last.y,last.z)))
                }
            } else if p.w>0.003 {
                flying += 1
                minClear = min(minClear,gap)
            }
        }
        print("Bough approaches",route.count,"poses",terminal.count,"terminal, inside root:",
              covered,"tips at",blocked.count,"poses across",badRoutes.count,"routes, terminal tips",
              blockedTips,"deepest mm",deep*1000)
        fflush(stdout)
        precondition(impactRoutes>80 && covered==0,"One or more claws entered a bough")
        print("Metal claw tips",planted,"planted, worst seating error mm",maxError*1000,
              "slide mm",worstSlide*1000,"in flight",flying,"minimum clearance mm",minClear*1000)
        fflush(stdout)
        precondition(planted>7000 && flying>20_000 && maxError<0.00003 && worstSlide<0.00001 && minClear>0.003)
        try forearms(device,queue,library,render,inputs,rigs,frames,firstPair)
        // Compare the full range of programmed and sampled camera poses
        // with the all-phase lower bounds from CollarChecks.windEnvelope.
        let eyeRadius = frames.map {hypotf($0.eyeTime.x,$0.eyeTime.z)}.max()!
        let eyeHeight = frames.map {$0.eyeTime.y}.max()!
        print("Largest eye radius m",eyeRadius,"height m",eyeHeight,"over",frames.count,"poses")
        precondition(eyeRadius<0.510 && eyeHeight<Course.length+0.4)
        sunTrack(frames)
        try volumes(device:device,library:library,queue:queue,render:render,poses:inputs,rigs:rigs,
                    frames:frames,approach:firstApproach,planted:planted,roots:roots,terminal:terminal)
    }

    /// Bytes of both arms of one pose.
    static let pair = 2*ArmPose.rows*MemoryLayout<SIMD4<Float>>.stride

    /// The bones of both arms in every pose, as the game works them out for a picture.
    static func bend(_ device:MTLDevice,_ render:Renderer,_ frames:[ForestFrame]) throws -> MTLBuffer {
        guard let made = device.makeBuffer(length:frames.count*pair,options:.storageModeShared) else {throw Renderer.Failure.noBuffer}
        nonisolated(unsafe) let out = made.contents().bindMemory(to:SIMD4<Float>.self,capacity:made.length/16)
        let bark = render.bark
        nonisolated(unsafe) var elbows = [SIMD4<Float>](repeating:.zero,count:frames.count*2)
        elbows.withUnsafeMutableBufferPointer {found in
            nonisolated(unsafe) let found = found
            DispatchQueue.concurrentPerform(iterations:frames.count) {i in
                for (k,side) in [Float(-1),1].enumerated() {
                    let arm = ArmPose(frames[i],side:side,radius:ArmPose.wood(bark))
                    for (j,row) in arm.rows(side:side).enumerated() {out[(i*2+k)*ArmPose.rows+j] = row}
                    // The bend inside the elbow and at the wrist, in degrees, and how far the bones stretch.
                    let one = arm.bones[Paws.upper], two = arm.bones[Paws.fore], three = arm.bones[Paws.hand]
                    func between(_ a: SIMD3<Float>, _ b: SIMD3<Float>) -> Float {
                        acos(max(-1,min(1,simd_dot(simd_normalize(a),simd_normalize(b)))))*180 / .pi
                    }
                    let stretch = max(simd_distance(one.a,one.b)/(simd_distance(Paws.shoulder,Paws.elbow)*Paws.scale),
                                      simd_distance(two.a,two.b)/(simd_distance(Paws.elbow,Paws.wrist)*Paws.scale))
                    found[i*2+k] = SIMD4(between(one.a-one.b,two.b-two.a),between(two.b-two.a,three.b-three.a),stretch,0)
                }
            }
        }
        let inside = elbows.map(\.x), wrists = elbows.map(\.y), stretch = elbows.map(\.z).max()!
        print("Elbow inside",inside.min()!,inside.max()!,"degrees, wrist bend",wrists.max()!,"bones stretched",stretch)
        fflush(stdout)
        // A living joint: never folded shut, never bent back, and bones keep their length.
        precondition(inside.allSatisfy(\.isFinite) && inside.min()! > 25 && inside.max()! < 178)
        precondition(wrists.max()! < 100 && stretch < 1.01)
        return made
    }

    static func forearms(_ device:MTLDevice,_ queue:MTLCommandQueue,_ library:MTLLibrary,
                         _ render:Renderer,_ input:MTLBuffer,_ rigs:MTLBuffer,_ frames:[ForestFrame],_ firstPair:Int) throws {
        let state = try device.makeComputePipelineState(function:library.makeFunction(name:"inspectForearms")!)
        // Ten points along the upper arm and twelve along the forearm, on the bones themselves.
        // Each bone has to stay all but straight, however a branch pushes it. The elbow between
        // them is a real joint now: its range is checked in `bend`.
        var line = [OakVertex]()
        let elbow = 10
        for side:Float in [-1,1] {
            for j in 0..<22 {
                let upper = j<elbow, t = upper ? Float(j)/Float(elbow) : Float(j-elbow)/11
                let from = upper ? Paws.shoulder : Paws.elbow, to = upper ? Paws.elbow : Paws.wrist
                let p = (from+(to-from)*t)*Paws.scale
                line.append(OakVertex([p.x*side,p.y,p.z],[0,0,1],[Float(upper ? Paws.upper : Paws.fore)*33,(upper ? 0 : 1)+t],material:2))
            }
        }
        let points = device.makeBuffer(bytes:line,length:line.count*MemoryLayout<OakVertex>.stride)!
        let bytes = line.count*MemoryLayout<SIMD4<Float>>.stride
        let out = device.makeBuffer(length:frames.count*bytes,options:.storageModeShared)!
        let cmd = queue.makeCommandBuffer()!, e=cmd.makeComputeCommandEncoder()!
        e.setComputePipelineState(state)
        e.setBuffer(points,offset:0,index:0)
        e.setBuffer(render.radialSamples,offset:0,index:3)
        for i in stride(from:0,to:frames.count,by:128) {
            e.setBuffer(input,offset:i*MemoryLayout<ForestFrame>.stride,index:1)
            e.setBuffer(out,offset:i*bytes,index:2)
            e.setBuffer(rigs,offset:i*pair,index:4)
            e.dispatchThreads(.init(width:line.count,height:min(128,frames.count-i),depth:1),
                              threadsPerThreadgroup:.init(width:16,height:4,depth:1))
        }
        e.endEncoding()
        cmd.commit()
        cmd.waitUntilCompleted()
        if let error=cmd.error {throw error}
        let p = out.contents().bindMemory(to:SIMD4<Float>.self,capacity:out.length/16)
        var movement:Float = 0, jumps = 0
        for i in stride(from:firstPair,to:frames.count,by:2) {
            var shift:Float = 0
            for j in 0..<44 {
                shift = max(shift,simd_distance(p[i*44+j],p[(i+1)*44+j]))
            }
            if shift>0.001 {jumps += 1}
            movement = max(movement,shift)
        }
        print("Across gap centres",(frames.count-firstPair)/2,"pairs, worst shift mm",movement*1000,"over 1 mm",jumps)
        fflush(stdout)
        var turns = [Float](), longest:Float=0, worst:Float=0, whereWorst=0, joint=0
        for i in frames.indices {
            for side in 0...1 {
                let start = i*44+side*22
                var bend:Float = 0
                for k in 1..<21 where k != elbow {
                    let m = start+k
                    let u = p[m]-p[m-1], v = p[m+1]-p[m]
                    let c = simd_dot(simd_normalize(u),simd_normalize(v))
                    precondition(c.isFinite)
                    let degrees = acosf(max(-1,min(1,c)))*180/Float.pi
                    longest = max(longest,simd_length(u),simd_length(v))
                    bend = max(bend,degrees)
                    if degrees>worst {worst=degrees;whereWorst=i;joint=k}
                }
                turns.append(bend)
            }
        }
        turns.sort()
        let q = turns.count
        print("Forearm",q,"p95",turns[q*95/100],"p99",turns[q*99/100],"worst",worst,"at",whereWorst,joint,
              "over 30",turns.filter{$0>30}.count,"peak segment mm",longest*1000)
        fflush(stdout)
        precondition(jumps==0 && movement>0)
        precondition(turns[q*95/100]<16 && turns[q*99/100]<20 && worst<30 && longest<0.014)
    }

    static func sunTrack(_ poses:[ForestFrame]) {
        var worst:Float = 0, margin:Float = 1, before:Float = 0, base:Float = 0
        var changes = 0
        // Sample the whole run, including roots and both sides of the seam.
        for p in poses {
            let light = SIMD3(p.light.x,p.light.y,p.light.z)
            let stamp = p.focus.y*p.sunY.y*1536/(2*ClipVolume.sunReach*ClipVolume.sunPull/(1+ClipVolume.sunPull))
            worst = max(worst,abs(stamp-stamp.rounded()))
            if p.focus.y != before { changes += 1 }
            before = p.focus.y
            for hand in [p.left,p.right] {
                let foot = Course.radial(hand.x)*hand.z + SIMD3(0,hand.y,0)
                // Where the layers of the crown's shade are read, when they lie two metres above the eye.
                func at(_ point:SIMD3<Float>) -> SIMD2<Float> {
                    let v = SIMD4(point-SIMD3(0,p.eyeTime.y+2,0),Float(0))
                    return SIMD2(simd_dot(p.sunX,v),simd_dot(p.sunY,v))/CrownVeils.reach
                }
                let uv = at(foot)
                margin = min(margin,1-abs(uv.x),1-abs(uv.y))
                base = max(base,simd_distance(uv,at(foot+light*9)))
            }
            precondition(abs(p.breeze.x-p.eyeTime.w*OakSun.wind)<0.00001)
        }
        print("Whole shadow pixel steps",changes,"max phase error px",worst,
              "margin within the layers",margin,"sun ray drift",base)
        precondition(changes>1000 && worst<0.002 && margin>0.025 && base<0.00001)
    }

    static func volumes(device:MTLDevice, library:MTLLibrary, queue:MTLCommandQueue, render:Renderer,
                        poses:MTLBuffer, rigs:MTLBuffer, frames:[ForestFrame], approach:Int, planted:Int,
                        roots:[Limb], terminal:Set<Int>) throws {
        let pipeline = try device.makeComputePipelineState(function:library.makeFunction(name:"inspectPawVolume")!)
        let coat = try device.makeComputePipelineState(function:library.makeFunction(name:"inspectCoat")!)
        let bounds = roots.map {SIMD4<Float>($0.angle,$0.height,$0.halfWidth,$0.radius)}
        let limbs = device.makeBuffer(bytes:bounds,length:bounds.count*MemoryLayout<SIMD4<Float>>.stride)!
        let count = frames.count*2*4*6
        guard let results = device.makeBuffer(length:count*MemoryLayout<UInt32>.stride,options:.storageModeShared)
        else {throw Renderer.Failure.noBuffer}
        let slices = frames.count*2*66
        let sections = device.makeBuffer(length:slices*MemoryLayout<UInt32>.stride,options:.storageModeShared)!
        memset(sections.contents(),0,sections.length)
        memset(results.contents(),0,results.length)
        var total = 0
        for part in 1...2 {
            let paw = Paws.make(side:part==1 ? -1:1)
            let points = device.makeBuffer(bytes:paw.vertices,length:paw.vertices.count*MemoryLayout<OakVertex>.stride)!
            precondition(paw.vertices.allSatisfy {(2..<6).contains(Int($0.position.w))})
            let grown = Paws.coat(side:part==1 ? -1:1), locks = grown.short+grown.long
            let hairs = device.makeBuffer(bytes:locks,length:locks.count*MemoryLayout<SquirrelRig.Strand>.stride)!
            total += paw.vertices.count+locks.count/5*4
            for base in stride(from:0,to:frames.count,by:512) {
                guard let cmd = queue.makeCommandBuffer(),let e = cmd.makeComputeCommandEncoder()
                else {throw Renderer.Failure.encoding}
                e.setBuffer(results,offset:0,index:2)
                e.setBuffer(render.radialSamples,offset:0,index:3)
                e.setBuffer(limbs,offset:0,index:4)
                e.setBuffer(sections,offset:0,index:6)
                for first in stride(from:base,to:min(base+512,frames.count),by:128) {
                    var params = SIMD4<UInt32>(UInt32(part),UInt32(first),UInt32(bounds.count),UInt32(approach))
                    e.setBytes(&params,length:16,index:5)
                    e.setBuffer(poses,offset:first*MemoryLayout<ForestFrame>.stride,index:1)
                    e.setBuffer(rigs,offset:first*pair,index:7)
                    e.setComputePipelineState(pipeline)
                    e.setBuffer(points,offset:0,index:0)
                    e.dispatchThreads(.init(width:paw.vertices.count,height:min(frames.count-first,128),depth:1),
                                      threadsPerThreadgroup:.init(width:64,height:1,depth:1))
                    e.setComputePipelineState(coat)
                    e.setBuffer(hairs,offset:0,index:0)
                    e.dispatchThreads(.init(width:locks.count/5,height:min(frames.count-first,128),depth:1),
                                      threadsPerThreadgroup:.init(width:64,height:1,depth:1))
                }
                e.endEncoding()
                cmd.commit()
                cmd.waitUntilCompleted()
                if let error = cmd.error {throw error}
            }
        }
        print("Both paws",total,"vertices per pose",frames.count,"poses",total*frames.count,"vertex samples")
        let bins = sections.contents().bindMemory(to:UInt32.self,capacity:slices)
        var clearance = 5000, closest = 0
        var eye = 1_000_000, gap = 1_000_000, n = 0, whereClosest = 0, crosses = 0
        for i in frames.indices {
            let start = i*132
            let root = 5000-Int(max(bins[start+65],bins[start+131]))
            if root<clearance {clearance=root;closest=i}
            for j in 0..<64 {
                let left = Int(bins[start+j]), right = Int(bins[start+66+j])
                guard left>0 && right>0 else {continue}
                n += 1
                let g = 1_000_000-left-right
                if g<gap {whereClosest=i;gap=g}
                if g<=0 {
                    if g==gap || crosses<4 {
                        let f = frames[i]
                        print("Cross",g,i,j,f.eyeTime.y,f.feedback.x,f.left,f.right,f.rootLeft,f.rootRight)
                    }
                    crosses += 1
                }
            }
            eye = min(eye,1_000_000-Int(max(bins[start+64],bins[start+130])))
        }
        print("Nearest eye um",eye,"pairs",n,"minimum lateral gap um",gap,"at",whereClosest,"crosses",crosses)
        print("Minimum projected gap um",clearance,"at",closest)
        let f = frames[closest]
        print("Tightest",f.eyeTime.y,f.feedback.x,f.left,f.right,f.rootLeft,f.rootRight)
        fflush(stdout)
        precondition(n>500_000 && crosses==0 && gap>0 && eye>20_000 && clearance>0)
        let raw = results.contents().bindMemory(to:UInt32.self,capacity:count)
        var seen = 0, inside = 0, deep = 0
        for (k,label) in ["coat","claw","skin","hair"].enumerated() {
            var bark = 0, bough = 0, barkMax = 0, rootMax = 0, terminalCount = 0, over = 0
            var barkPoses = Set<Int>(), rootPoses = Set<Int>()
            var worst = 0
            for i in 0..<frames.count {
                for hand in 0...1 {
                    let p = ((i*2+hand)*4+k)*6
                    let soil = Int(raw[p]), branch = Int(raw[p+2])
                    if soil>0 {barkPoses.insert(i)}
                    if branch>0 {rootPoses.insert(i)}
                    if terminal.contains(i) {terminalCount += branch}
                    bark += soil
                    bough += branch
                    if Int(raw[p+1])>barkMax {barkMax=Int(raw[p+1]);worst=i}
                    rootMax = max(rootMax,Int(raw[p+3]))
                    over += Int(raw[p+4])
                    seen += Int(raw[p+5])
                }
            }
            inside += bough
            deep += over
            precondition(k==1 ? (bark>0 && barkMax<=255) : bark==0)
            print(label,"bark beyond 10 um",bark,"in",barkPoses.count,"poses over 0.5 mm",over,
                  "max um",barkMax,"at",frames[worst].eyeTime.y,"m")
            print(label,"root envelope",bough,"in",rootPoses.count,"poses, terminal",terminalCount,"max um",rootMax)
        }
        print("All vertex checks, seated tips",seen,"bark beyond 0.5 mm",deep,"inside root envelope",inside)
        precondition(seen==planted && seen>0 && deep==0 && inside==0)
    }
}
