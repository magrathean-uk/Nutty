import MetalKit
import Foundation

/// Is anything left out that could be seen, now that trunks bend? Draws places of a run twice, once as in play and
/// once with every box and every strip of both trees, and counts the points that differ. Also the sun's map, by the
/// shade it throws. A short cousin of `inspect.sh --visibility`, over the trees that bend. PROOF_FROM and PROOF_STEP
/// choose the places. Tools/bend.sh --proof runs it.
@main
struct BendProof {
    static func main() throws {
        let env = ProcessInfo.processInfo.environment
        func setting(_ name: String, _ other: Double) -> Double {Double(env[name] ?? "") ?? other}
        let w = 603, h = 1311, began = Date()
        guard let gpu = MTLCreateSystemDefaultDevice() else {throw Renderer.Failure.noDevice}
        let renderer = try Renderer(device:gpu,colourSamples:1)
        func texture(_ format: MTLPixelFormat) -> MTLTexture {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:format,width:w,height:h,mipmapped:false)
            d.usage = [.renderTarget,.shaderRead]
            d.storageMode = format == .depth32Float ? .private : .shared
            return gpu.makeTexture(descriptor:d)!
        }
        let colour = texture(Renderer.colourFormat), depth = texture(.depth32Float)
        func picture(_ pose: ViewPose, all: Bool) throws -> [UInt8] {
            renderer.checkAll = all
            let pass = MTLRenderPassDescriptor()
            pass.colorAttachments[0].texture = colour
            pass.colorAttachments[0].loadAction = .clear
            pass.colorAttachments[0].storeAction = .store
            pass.depthAttachment.texture = depth
            pass.depthAttachment.loadAction = .clear
            pass.depthAttachment.storeAction = .dontCare
            pass.depthAttachment.clearDepth = 1
            let command = try renderer.encode(pose,into:pass,aspect:Float(w)/Float(h))
            command.commit()
            command.waitUntilCompleted()
            if let error = command.error {throw error}
            var bytes = [UInt8](repeating:0,count:w*h*4)
            colour.getBytes(&bytes,bytesPerRow:w*4,from:MTLRegionMake2D(0,0,w,h),mipmapLevel:0)
            return bytes
        }
        let seed = UInt32(setting("SEED",7)), forest = Forest(seed:seed)
        var run = Ascent(.endless,seed:seed), last = run, frame = 0, poses = [ViewPose]()
        run.start()
        let from = setting("PROOF_FROM",6), step = Int(setting("PROOF_STEP",150)), most = Int(setting("PROOF_COUNT",44))
        while run.phase == .climbing && poses.count < most {
            if run.next == nil {run.expect(forest.tree(run.tree+1),number:run.tree+1)}
            for _ in 0..<2 {last = run;_ = run.step(steer:AuditDriver.steer(run))}
            if frame.isMultiple(of:step) && Double(frame)/60 > from {
                var p = ViewPose(from:last,to:run,blend:1)
                p.chase = poses.count.isMultiple(of:2) ? 1 : 0
                poses.append(p)
            }
            frame += 1
        }
        var bad = 0, most1 = 0
        for (i,pose) in poses.enumerated() {
            for course in [pose.course]+(pose.next.map {[$0.course]} ?? []) where renderer.model(course) == nil {
                renderer.keep([pose.course]+(pose.next.map {[$0.course]} ?? []),adding:try OakModel(gpu,bark:Bark(renderer.bark,course:course)))
            }
            let play = try picture(pose,all:false), all = try picture(pose,all:true)
            var differ = 0, first = -1
            for k in stride(from:0,to:play.count,by:4) {
                let d = max(abs(Int(play[k])-Int(all[k])),max(abs(Int(play[k+1])-Int(all[k+1])),abs(Int(play[k+2])-Int(all[k+2]))))
                if d > 3 {differ += 1;if first < 0 {first = k/4}}
            }
            most1 = max(most1,differ)
            if differ > 0 {
                bad += 1
                print(String(format:"pose %d tree %d height %.1f chase %.0f leap %.2f: %d points differ, the first at %d,%d",i,pose.tree,pose.height,
                             pose.chase,pose.crossing?.progress ?? -1,differ,first%w,first/w))
            }
        }
        print("Places:",poses.count,"trees up to",run.tree,"with a difference:",bad,"most points",most1,String(format:"in %.0f s",-began.timeIntervalSinceNow))
        exit(most1 > 12 ? 1 : 0)
    }
}
