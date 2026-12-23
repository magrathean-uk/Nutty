import Foundation
import MetalKit
import simd

/// Export the renderer's geometry and inputs without presenting a frame or changing the app.
@main
struct ReferenceData {
    enum Failure: Error { case missingResource }

    static func demand(_ id: Int, _ change: Int) -> [Float] {
        let obs = MotionCase(id).observations(mask: 3, deltaMS: change)
        return TiltRouteChecks.play(obs, draws: [1]).input
    }

    static func main() throws {
        let out = URL(filePath: CommandLine.arguments[1], directoryHint: .isDirectory)
        guard let gpu = MTLCreateSystemDefaultDevice(), let queue = gpu.makeCommandQueue() else {
            throw Failure.missingResource
        }
        let app = try Renderer(device: gpu)
        let library = try gpu.makeDefaultLibrary(bundle: .main)
        let grove = Grove(bark: app.bark)
        func data<T>(_ name: String, _ items: [T]) throws {
            let block = items.withUnsafeBytes { Data($0) }
            try block.write(to: out.appending(component: name), options: .withoutOverwriting)
        }
        func csv(_ name: String, _ rows: [String]) throws {
            try Data((rows.joined(separator: "\n") + "\n").utf8).write(
                to: out.appending(component: name), options: .withoutOverwriting)
        }

        func mesh(_ title: String, _ geo: OakMesh, _ wind: [F4]? = nil) throws {
            precondition(MemoryLayout<OakVertex>.stride == 48 && geo.indices.count % 3 == 0)
            try data(title + ".v12f", geo.vertices)
            try data(title + ".tri", geo.indices)
            if let wind {
                precondition(wind.count == geo.vertices.count)
                try data(title + ".wind4f", wind)
            }
            print(title, geo.vertices.count, "vertices", geo.indices.count / 3, "triangles")
        }
        let left = Paws.make(side: -1), right = Paws.make(side: 1)
        try mesh("trunk", grove.trunk)
        try mesh("boughs", grove.wood, grove.woodWind)
        try mesh("leaves", grove.leaves, grove.leafWind)
        try mesh("left", left)
        try mesh("right", right)
        try csv("collisions.csv", ["limb,primary,height_m,angle_rad,half_width_rad,radius_m"] +
                (Course.limbs + Course.sideLimbs).enumerated().map { k, obj in
                    "\(k),\(k < 4 ? 1 : 0),\(obj.height),\(obj.angle),\(obj.halfWidth),\(obj.radius)"
                })
        var frames = [ForestFrame]()
        var poses = ["sample,path,tick,settle_ticks,height_m,angle_rad,steer,phase,passed,stride,turn_rad_s,rustle"]
        var timeline = ["sample,path,tick,audio_sample_48k,event"]
        let paths: [(String, [Float], Bool)] = [
            ("clean", (0..<1500).map(traceSteer), true),
            ("graze", (0..<1518).map(grazeSteer), true),
            ("impact", Array(repeating: 0, count: 328), false),
            ("215-base", demand(215, 0), false),
            ("215-early50", demand(215, -50), true),
            ("4383-base", demand(4383, 0), true),
            ("4383-early100", demand(4383, -100), false)
        ]
        for (name, input, win) in paths {
            var sim = Climb()
            sim.start()
            func capture(_ step: Float, _ post: Int) {
                let pose = ViewPose(run: sim, tail: Float(post) / 120)
                let f = app.parameters(pose, aspect: 1206.0 / 2622)
                let sound = OakBreeze.rustle(time: pose.time, height: pose.height, angle: pose.angle)
                poses.append("\(frames.count),\(name),\(sim.ticks),\(post),\(sim.height),\(sim.angle),\(step),\(sim.phase),\(sim.passed),\(sim.stride),\(sim.angularVelocity),\(sound)")
                frames.append(f)
            }
            capture(0, 0)
            for s in input {
                precondition(sim.phase == .climbing)
                let changes = sim.step(steer: s)
                for event in changes {
                    timeline.append("\(frames.count),\(name),\(sim.ticks),\(sim.ticks * 400),\(event)")
                }
                capture(s, 0)
            }
            precondition(sim.phase == (win ? .summit : .impact) && sim.ticks == input.count)
            for i in 1...48 { capture(0, i) }
            print(name, sim.phase, sim.ticks, "steps")
        }
        precondition(MemoryLayout<ForestFrame>.stride == 15 * 16)
        try data("uniforms.f32", frames)
        try csv("samples.csv", poses)
        try csv("events.csv", timeline)
        func extract(_ kernel: String, _ vertices: [OakVertex]) throws -> [F4] {
            let n = vertices.count
            let bytes = n * MemoryLayout<F4>.stride
            guard let fn = library.makeFunction(name: kernel),
                  let shape = gpu.makeBuffer(bytes: vertices, length: 48 * n),
                  let input = gpu.makeBuffer(bytes: frames, length: frames.count * 240),
                  let output = gpu.makeBuffer(length: frames.count * bytes, options: .storageModeShared),
                  let command = queue.makeCommandBuffer(),
                  let e = command.makeComputeCommandEncoder() else { throw Failure.missingResource }
            e.setComputePipelineState(try gpu.makeComputePipelineState(function: fn))
            e.setBuffer(shape, offset: 0, index: 0)
            e.setBuffer(app.radialSamples, offset: 0, index: 3)
            for first in stride(from: 0, to: frames.count, by: 128) {
                e.setBuffer(input, offset: 240 * first, index: 1)
                e.setBuffer(output, offset: bytes * first, index: 2)
                e.dispatchThreads(.init(width:n, height:min(128, frames.count-first), depth:1),
                                  threadsPerThreadgroup:.init(width:8, height:8, depth:1))
            }
            e.endEncoding()
            command.commit()
            command.waitUntilCompleted()
            if let error = command.error { throw error }
            let src = output.contents().bindMemory(to: F4.self, capacity: frames.count * n)
            return Array(UnsafeBufferPointer(start: src, count: frames.count * n))
        }
        let nails = (left.vertices + right.vertices).filter { $0.position.w == 3 && $0.uvAux.y == 1 }
        precondition(nails.count == 8)
        let grip = try extract("inspectGrips", nails)
        try data("claws.f32", grip)
        let arm = try extract("inspectForearms", probeLine())
        try data("arms.f32", arm)
        var worst: Float = 0, on = 0
        for p in grip where p.w == 0 {
            let delta = hypotf(p.x, p.z) - meshRadius(SIMD3(p.x, p.y, p.z), grove)
            worst = max(worst, abs(delta + 0.00025))
            on += 1
        }
        print(frames.count, "poses", grip.count, "claws", arm.count, "arm points")
        print(on, "claws in contact, worst radial error in mm", worst * 1000)
        precondition(on > 0 && worst < 0.00001)
    }
}
