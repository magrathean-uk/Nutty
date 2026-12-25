import MetalKit

/// What the slippery places cost. Several sets of shaders draw the same place in turn, picture by picture in one
/// program, so whatever else the Mac does falls on all of them alike. The first run of each round is without any.
///
///     Inspect PLACES ROUNDS NAME=forest.metallib ...
///
/// PLACES is as AT of Inspect.swift. It prints the quickest picture, and the middle of the differences between a picture
/// and the one without patches drawn just before or after it.
@main
struct SlickCost {
    static func main() throws {
        let words = CommandLine.arguments, rounds = Int(words[2])!, w = 1206, h = 2622
        guard let gpu = MTLCreateSystemDefaultDevice() else {return}
        let forest = Forest(seed:7)
        let places = words[1].split(separator:";").map {$0.split(separator:",").compactMap {Float($0)}}
        func image(_ format: MTLPixelFormat) -> MTLTexture {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:format,width:w,height:h,mipmapped:false)
            (d.usage,d.storageMode) = (.renderTarget,.private)
            return gpu.makeTexture(descriptor:d)!
        }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = image(Renderer.colourFormat)
        (pass.colorAttachments[0].loadAction,pass.colorAttachments[0].storeAction) = (.clear,.store)
        pass.depthAttachment.texture = image(.depth32Float)
        (pass.depthAttachment.loadAction,pass.depthAttachment.storeAction,pass.depthAttachment.clearDepth) = (.clear,.dontCare,1)
        var sets = [(name: String, renderer: Renderer)]()
        for word in words[3...] {
            let part = word.split(separator:"=",maxSplits:1).map(String.init)
            sets.append((part[0],try Renderer(device:gpu,shaders:gpu.makeLibrary(URL:URL(fileURLWithPath:part[1])))))
        }
        for v in places {
            let course = forest.tree(Int(v[0]))
            var p = ViewPose(height:v[1],angle:v[2],stride:v[1]/0.42,time:3)
            (p.course,p.boughs,p.finds,p.chase) = (course,course.boughs,course.finds,v[4])
            (p.tree,p.wood,p.climbed) = (Int(v[0]),forest.seed,v[3])
            p.light = Daylight(hour:Daylight.hour(metres:p.climbed))
            p.light = p.light.under(rain:p.shaded)
            for one in sets where one.renderer.model(course) == nil {
                one.renderer.keep([course],adding:try OakModel(gpu,bark:Bark(one.renderer.bark,course:course)))
            }
            func draw(_ r: Renderer, _ without: Set<String>) throws -> Double {
                try autoreleasepool {
                    r.without = without
                    let c = try r.encode(p,into:pass,aspect:Float(w)/Float(h))
                    c.commit()
                    c.waitUntilCompleted()
                    if let error = c.error {throw error}
                    return (c.gpuEndTime-c.gpuStartTime)*1000
                }
            }
            for one in sets {for _ in 0..<3 {_ = try draw(one.renderer,[])}}
            var best = [Double](repeating:.infinity,count:sets.count), bare = best, more = [[Double]](repeating:[],count:sets.count)
            for round in 0..<rounds {
                for k in sets.indices {
                    let i = (k+round)%sets.count, r = sets[i].renderer
                    let a = try draw(r,["snow"]), b = try draw(r,[]), c = try draw(r,[]), d = try draw(r,["snow"])
                    best[i] = min(best[i],b,c)
                    bare[i] = min(bare[i],a,d)
                    more[i].append((b+c-a-d)/2)
                }
            }
            print(v.map {String(format:"%g",$0)}.joined(separator:","),sets.indices.map {i in
                String(format:"  %@ %.2f over %.2f = +%.2f, middle of pairs +%.2f",sets[i].name,best[i],bare[i],best[i]-bare[i],more[i].sorted()[rounds/2])
            }.joined())
        }
    }
}
