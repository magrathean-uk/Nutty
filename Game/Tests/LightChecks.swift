import MetalKit
import Foundation

/// The light that rays leave on a tree, read back and compared with what must hold on every tree: no height
/// of a trunk is black, and limbs throw some shade but not everywhere. Then how the rays under the animal
/// give way when frames come late. Tools/light.sh runs it in a few seconds.
@main
struct LightChecks {
    static func main() throws {
        guard let gpu = MTLCreateSystemDefaultDevice() else {throw Renderer.Failure.noDevice}
        let renderer = try Renderer(device:gpu), forest = Forest(seed:7)
        let list = [("opening",Forest.opening)]+(0...3).map {("tree \($0)",forest.tree($0))}
        var faults = 0
        for (name,course) in list {
            let began = CACurrentMediaTime()
            let model = try OakModel(gpu,bark:Bark(renderer.bark,course:course))
            print(name,"length",course.length,"built in",CACurrentMediaTime()-began,"s")
            guard let light = model.buffers.first(where:{$0.label == "Light on the trunk"}) else {continue}
            let span = Grove.trunkColumns+1, rows = light.length/4/span
            let words = light.contents().bindMemory(to:UInt32.self,capacity:light.length/4)
            var line = "", shade: Float = 0, lines: Float = 0
            for row in stride(from:0,to:rows,by:46) {
                var sum = SIMD4<Float>.zero
                for k in 0..<span {
                    let x = words[4+row*span+k]
                    sum += SIMD4(Float(x & 255),Float(x>>8 & 255),Float(x>>16 & 255),Float(x>>24))
                }
                let mean = sum/Float(span*255), height = model.bark.grid.base+Float(row)/TrunkGrid.perMetre
                line += String(format:"%.0f:%.2f/%.2f/%.2f/%.2f ",height,mean.x,mean.y,mean.z,mean.w)
                shade += 1-mean.w
                lines += 1
                if mean.x < 0.2 {faults += 1}
            }
            print(line)
            if shade/lines < 0.005 || shade/lines > 0.5 {faults += 1; print("Odd shade of limbs",shade/lines)}
        }
        // Late frames take rays away one step at a time, a calm brings them back, and a second fall makes
        // the next calm longer. Heat alone does it as well.
        var policy = RayPolicy()
        func run(_ seconds: Int, late: Int = 0, hot: Bool = false) {
            for _ in 0..<seconds {
                policy.second(frames:60,late:late,load:0.5,hot:hot)
                for _ in 0..<4 {
                    let before = policy.step
                    policy.move()
                    if abs(policy.step-before) > 1 {faults += 1}
                }
            }
        }
        func expect(_ good: Bool, _ text: String) {if !good {faults += 1; print("FAILED:",text)}}
        run(20)
        expect(policy.step == RayPolicy.most,"calm keeps all rays")
        run(1,late:30)
        expect(policy.goal == RayPolicy.most,"one bad second is no trouble")
        run(4,late:30)
        expect(policy.step == 0,"lasting trouble takes them away")
        run(16)
        expect(policy.step == RayPolicy.most,"calm brings them back")
        run(4,late:30)
        run(12)
        expect(policy.step == 0,"the next calm has to be longer")
        run(20)
        expect(policy.step == RayPolicy.most,"and then they are back")
        run(3,hot:true)
        expect(policy.step == 0,"heat takes them away")
        print(faults == 0 ? "light checks passed" : "FAILED: \(faults) faults")
        exit(faults == 0 ? 0 : 1)
    }
}
