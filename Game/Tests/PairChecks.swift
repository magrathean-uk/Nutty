import MetalKit
import Foundation

/// Which of several builds of the shaders is quicker? Each gets a renderer of its own in one program, and they take turns
/// at the same places, so that whatever else the Mac does falls on all of them alike. The quickest picture of a place
/// counts. The first build comes twice: what lies between its two rows is noise.
///
/// PairChecks OUT a.metallib b.metallib ... with PAIR_VIEW=behind,leap,leap-behind,eyes and ROUNDS. The clock goes on by a
/// sixtieth from picture to picture as in the game, for the shade of the crown is drawn a part at a time.
@main
struct PairChecks {
    static func main() throws {
        let env = ProcessInfo.processInfo.environment, rounds = Int(env["ROUNDS"] ?? "") ?? 3
        let views = (env["PAIR_VIEW"] ?? "behind,leap").split(separator:",").map(String.init), w = 1206, h = 2622
        let paths = CommandLine.arguments.dropFirst(2)
        guard let device = MTLCreateSystemDefaultDevice(), let first = paths.first else {fatalError("name a metallib")}
        let forest = Forest(seed:7), old = forest.tree(0), new = forest.tree(1), all = [Course.practice,old,new]
        func surface(_ format: MTLPixelFormat) -> MTLTexture {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:format,width:w,height:h,mipmapped:false)
            (d.usage,d.storageMode) = (.renderTarget,.private)
            return device.makeTexture(descriptor:d)!
        }
        let pass = MTLRenderPassDescriptor()
        (pass.colorAttachments[0].texture,pass.colorAttachments[0].loadAction,pass.colorAttachments[0].storeAction) = (surface(Renderer.colourFormat),.clear,.store)
        (pass.depthAttachment.texture,pass.depthAttachment.loadAction,pass.depthAttachment.storeAction,pass.depthAttachment.clearDepth) = (surface(.depth32Float),.clear,.dontCare,1)
        var trees = [OakModel]()
        let ways = try (Array(paths)+[first]).map {path in
            let r = try Renderer(device:device,shaders:try device.makeLibrary(URL:URL(fileURLWithPath:path)))
            if trees.isEmpty {trees = try [old,new].map {try OakModel(device,bark:Bark(r.bark,course:$0))}}
            for tree in trees {r.keep(all,adding:tree)}
            // One whose name says so is that of a hot phone.
            if path.contains("hot") {r.relief = 0;r.lens?.plenty = 0;r.rays = 0} else if path.contains("flat") {r.relief = 0}
            return r
        }
        var names = paths.map {URL(fileURLWithPath:$0).deletingPathExtension().lastPathComponent}
        names.append(names[0]+" again")
        var climb = [ViewPose](), run = Climb()
        run.start()
        for tick in 0..<1500 {
            if tick%125 == 60 {climb.append(ViewPose(run:run))}
            _ = run.step(steer:traceSteer(tick))
        }
        // The second tree and the wood of the tests in the evening, in rain and in snow, for what the practice oak lacks.
        for (at,height) in [(30,14),(110,12),(235,20),(280,18)] {
            var p = ViewPose(height:Float(height),angle:1.2,stride:Float(height)/0.42,time:Float(at)/1.5)
            (p.course,p.boughs,p.finds,p.tree,p.wood,p.climbed) = (new,new.boughs,new.finds,1,7,Float(at))
            p.light = Daylight(hour:Daylight.hour(metres:p.climbed)).under(rain:p.shaded)
            climb.append(p)
        }
        func poses(_ view: String) -> [ViewPose] {
            if !view.hasPrefix("leap") {return climb.map {var p = $0;p.chase = view == "behind" ? 1 : 0;return p}}
            return (0..<12).map { i in
                var p = ViewPose(height:old.length,angle:0.5,stride:old.length/0.42,time:Float(i)/9)
                (p.course,p.boughs,p.finds,p.next,p.chase) = (old,old.boughs,old.finds,(new,0.2,1),view == "leap" ? 0 : 1)
                p.crossing = (Crossing(launch:.init(height:old.length,angle:0.5),landing:.init(height:Crossing.landingHeight,angle:0.2)),Float(i)/11)
                return p
            }
        }
        func render(_ r: Renderer, _ pose: ViewPose) throws -> Double {
            try autoreleasepool {
                let command = try r.encode(pose,into:pass,aspect:Float(w)/Float(h))
                command.commit()
                command.waitUntilCompleted()
                if let error = command.error {throw error}
                return (command.gpuEndTime-command.gpuStartTime)*1000
            }
        }
        var csv = "view,build,place,ms\n"
        for view in views {
            let places = poses(view)
            var best = [[Double]](repeating:[Double](repeating:.infinity,count:places.count),count:ways.count)
            for round in 0..<rounds {
                for (i,place) in places.enumerated() {
                    for turn in ways.indices {
                        // Another one begins each time.
                        let k = (turn+round+i)%ways.count
                        for step in 0..<7 {
                            var p = place
                            p.time += Float(step+round*7)/60
                            let ms = try render(ways[k],p)
                            // The first ones still draw all the layers anew.
                            if step > 2 {best[k][i] = min(best[k][i],ms)}
                        }
                    }
                }
            }
            let base = best[0].reduce(0,+)/Double(places.count)
            print("==",view,places.count,"places, samples",ways[0].samples)
            for (k,name) in names.enumerated() {
                let mean = best[k].reduce(0,+)/Double(places.count), worst = best[k].max()!
                // The middle one of the differences does not mind a place that was disturbed.
                let gaps = zip(best[k],best[0]).map {$0-$1}.sorted()
                print(name.padding(toLength:22,withPad:" ",startingAt:0),String(format:"mean %.2f  worst %.2f  against the first %+.2f  middle %+.2f",mean,worst,mean-base,gaps[gaps.count/2]))
                for (i,ms) in best[k].enumerated() {csv += "\(view),\(name),\(i),\(ms)\n"}
            }
        }
        try csv.write(toFile:CommandLine.arguments[1]+"/pairs.csv",atomically:true,encoding:.utf8)
    }
}
