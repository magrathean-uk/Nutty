import Foundation
import MetalKit
import simd

@main
struct GripChecks {
    static func main() throws {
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
            let ends = paw.vertices.filter { $0.position.w == 3 && $0.uvAux.y == 1 }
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
        let inputs = device.makeBuffer(bytes:frames,length:frames.count*MemoryLayout<ForestFrame>.stride)!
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
        print("Bough approaches",route.count,"poses",impactRoutes,"impacts, inside root:",
              covered,"tips at",blocked.count,"poses across",badRoutes.count,"routes, terminal tips",
              blockedTips,"deepest mm",deep*1000)
        precondition(impactRoutes>80 && covered==0,"One or more claws entered a bough")
        print("Metal claw tips",planted,"planted, worst seating error mm",maxError*1000,
              "slide mm",worstSlide*1000,"in flight",flying,"minimum clearance mm",minClear*1000)
        precondition(planted>7000 && flying>20_000 && maxError<0.00003 && worstSlide<0.00001 && minClear>0.003)
    }
}
