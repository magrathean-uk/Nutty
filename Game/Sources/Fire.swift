import Metal
import simd

/// Everything that burns: the flames about the squirrel, the limb it goes through, the stump that is left and the clot of
/// resin on the bark. What is hot is laid into a small box of gas, and Fire.h follows the lines of sight through it into
/// one small picture ahead of the wood. In the wood that picture is a single plate for each fire. Sparks and smoke are
/// worked out from their number and the clock. All of it follows from the pose, so a still shows what a run shows.
final class FireModel: ScenePart {
    typealias V = SIMD3<Float>
    /// A simulator has no slot for the picture of the flames.
    static let on: Bool = {
        #if targetEnvironment(simulator)
        return false
        #else
        return true
        #endif
    }()
    static let slot = 42

    /// Matches FireJob in Fire.h.
    struct Job {
        var middle = F4.zero, x = F4(1,0,0,0.1), y = F4(0,1,0,0.1), z = F4(0,0,1,0.1)
        var flow = F4.zero, view = F4.zero, post = F4.zero, postWay = F4(0,1,0,0)
        var state = F4.zero, clock = F4.zero
        var eye = F4.zero, look = F4.zero, right = F4.zero, up = F4.zero
        var tile = SIMD4<UInt32>.zero
    }
    /// Matches FireBone in Fire.h.
    struct Bone {var a, b: F4}
    private struct Plate {let place: Placement, far: Float}

    private static let copies = 3, wide = 576, high = 640
    /// The animal has the left part of the picture. The others share a column beside it.
    private static let own = (wide:400,high:640), small = (wide:176,high:160,most:4)
    private static let room = (x:44,y:92,z:40), grain = 64
    private let flames: [MTLTexture]
    private let field, noise: MTLTexture
    private let paint, lay, march: MTLComputePipelineState
    private let plate, spark, landed, smoke, mark, leaf: MTLRenderPipelineState
    /// The drawing wants a buffer of corners. Nothing here has any.
    private let none: MTLBuffer
    private var turn = 0, ready = false
    private var plates: [Plate] = []

    var pipelines: [MTLRenderPipelineState] {[plate,spark,landed,smoke,mark,leaf]}
    var buffers: [MTLBuffer] {[none]}
    /// They change from picture to picture, so the renderer asks for them with the traced maps.
    var now: [Int:MTLTexture] {Self.on ? [Self.slot:flames[turn]] : [:]}
    var all: [MTLTexture] {flames}

    init(_ kit: SceneKit) throws {
        let device = kit.device, library = kit.library
        func kernel(_ name: String) throws -> MTLComputePipelineState {
            guard let f = library.makeFunction(name:name) else {throw Renderer.Failure.noShader}
            return try device.makeComputePipelineState(function:f)
        }
        (paint,lay,march) = (try kernel("fireGrain"),try kernel("fireField"),try kernel("fireMarch"))
        func over(_ vertex: String, _ pixel: String) throws -> MTLRenderPipelineState {
            let d = MTLRenderPipelineDescriptor()
            guard let v = library.makeFunction(name:vertex), let p = library.makeFunction(name:pixel) else {throw Renderer.Failure.noShader}
            (d.label,d.vertexFunction,d.fragmentFunction,d.rasterSampleCount) = (vertex,v,p,kit.samples)
            d.depthAttachmentPixelFormat = .depth32Float
            let a = d.colorAttachments[0]!
            (a.pixelFormat,a.isBlendingEnabled) = (Lens.sceneFormat,true)
            (a.sourceRGBBlendFactor,a.destinationRGBBlendFactor) = (.one,.oneMinusSourceAlpha)
            (a.sourceAlphaBlendFactor,a.destinationAlphaBlendFactor) = (.zero,.one)
            return try kit.book.make(device,d)
        }
        plate = try over("fireVertex","firePixel")
        spark = try over("sparkVertex","sparkPixel")
        landed = try over("landedVertex","sparkPixel")
        smoke = try over("smokeVertex","smokePixel")
        mark = try over("markVertex","markPixel")
        leaf = try over("fireLeafVertex","fireLeafPixel")
        func texture(_ wide: Int, _ high: Int, _ deep: Int, _ label: String) throws -> MTLTexture {
            let d = MTLTextureDescriptor()
            (d.width,d.height,d.depth) = (wide,high,deep)
            d.textureType = deep > 1 ? .type3D : .type2D
            (d.pixelFormat,d.storageMode,d.usage) = (.rgba16Float,.private,[.shaderRead,.shaderWrite])
            guard let made = device.makeTexture(descriptor:d) else {throw Renderer.Failure.noBuffer}
            made.label = label
            return made
        }
        flames = try (0..<Self.copies).map {_ in try texture(Self.on ? Self.wide : 1,Self.on ? Self.high : 1,1,"Flames")}
        field = try texture(Self.room.x,Self.room.y,Self.room.z,"What burns")
        noise = try texture(Self.grain,Self.grain,Self.grain,"Grain of fire")
        none = try kit.buffer([F4.zero],"No corners")
    }

    // MARK: What burns

    private static func soft(_ x: Float) -> Float {let t = min(1,max(0,x));return t*t*(3-2*t)}
    private static func xyz(_ v: F4) -> V {V(v.x,v.y,v.z)}
    /// A flame flickers six to twelve times a second and never evenly.
    static func flicker(_ t: Float, _ own: Float = 0) -> Float {
        let x = t+own*7.3
        return 1+0.13*sin(x*41+2.1*sin(x*9.7))+0.10*sin(x*67+1.7*sin(x*13.1+0.6))+0.09*sin(x*17.3+0.8)
    }
    private static func clots(_ pose: ViewPose) -> [Find] {
        guard pose.crossing == nil, pose.menu <= 0 else {return []}
        return pose.finds.filter {$0.kind == .fireball && (-0.9...reach).contains($0.height-pose.height)}.sorted {$0.height < $1.height}
    }
    /// So far off a clot of resin is seen. It is smaller than a few pixels there.
    static let reach: Float = 26
    static func burns(_ pose: ViewPose) -> Bool {
        on && (pose.blaze.heat > 0 || pose.blaze.embers > 0 || !pose.broken.isEmpty || !clots(pose).isEmpty)
    }

    /// The middle and the strength of the light of whatever burns brightest here, in the space of `frame`.
    static func light(_ pose: ViewPose, frame: ForestFrame, flight: Flight?, bark: Bark) -> F4 {
        guard on else {return .zero}
        let t = pose.time
        if pose.blaze.heat > 0 {
            let body = Squirrel.Body(pose,flight:flight,bark:bark), eyes = pose.chase < 0.45 && pose.menu <= 0
            var p = body.origin+body.back*(eyes ? 0.045 : 0.075)+body.forward*(eyes ? 0.05 : -0.04)
            p += (body.right*sin(t*31+1.3*sin(t*11))+body.forward*sin(t*23+2))*0.010
            // Out of the straight space of the animal into the wood.
            let q = p-V(frame.home.0.w,frame.home.1.w,frame.home.2.w)
            var w = xyz(frame.home.0)*q.x+xyz(frame.home.1)*q.y+xyz(frame.home.2)*q.z, much = (eyes ? 0.10 : 0.26)*pose.blaze.heat*flicker(t)
            // A limb that bursts throws its light on the trunk for a twelfth of a second, from where it stood.
            if pose.crossing == nil, let burst = pose.broken.min(by:{$0.age < $1.age}), burst.age < 0.14, pose.course.boughs.indices.contains(burst.limb) {
                let limb = pose.course.boughs[burst.limb], flash = soft(burst.age/0.025)*(1-soft((burst.age-0.03)/0.10))
                let from = frame.trunk(1).grown(Course.radial(limb.angle)*(Course.radius+0.20)+V(0,limb.height,0))
                w += (from-w)*(0.6*flash)
                much += 0.55*flash
            }
            return F4(w,much)
        }
        guard pose.crossing == nil else {return .zero}
        let stand = frame.trunk(1)
        if let burst = pose.broken.min(by:{$0.age < $1.age}), burst.age < 1.2, pose.course.boughs.indices.contains(burst.limb) {
            let limb = pose.course.boughs[burst.limb]
            return F4(stand.grown(Course.radial(limb.angle)*(Course.radius+0.16)+V(0,limb.height+0.1,0)),0.25*soft(burst.age/0.05)*(1-soft(burst.age/1.2))*flicker(t))
        }
        guard let near = clots(pose).min(by:{abs($0.height-pose.height) < abs($1.height-pose.height)}) else {return .zero}
        let out = bark.radius(near.angle,near.height)+0.045
        return F4(stand.grown(Course.radial(near.angle)*out+V(0,near.height+0.03,0)),0.046*flicker(t,Float(near.id)))
    }

    /// How well a part of the animal burns. The fire runs over it from the paws, and it goes out part by part, last of
    /// all at the ears and at the tip of the tail.
    private static func fuel(_ blaze: Blaze, from: Float, until: Float) -> Float {
        soft((blaze.age-from)/0.12)*soft((blaze.left-until)/0.28)
    }

    // MARK: The picture of the flames

    /// Ahead of the wood. `arms` are the bones of both arms when it looks through its own eyes. Says whether there was a flame.
    func encode(_ command: MTLCommandBuffer, pose: ViewPose, frame: ForestFrame, flight: Flight?, bark: Bark, height: Int) -> Bool {
        plates = []
        guard Self.burns(pose) else {return false}
        var jobs = [Job](), bones = [Bone]()
        let pixels = Float(height)*0.5/frame.upY.w

        /// Fits the plate of a box to the picture and gives it its room among the flames.
        func add(_ given: Job, _ frame: ForestFrame, near: Float, steps: Float, smoke: Float, bright: Float) {
            var job = given
            (job.eye,job.look,job.right,job.up) = (frame.eyeTime,frame.look,frame.rightX,frame.upY)
            // The light that smoke scatters, as the picture of the flames counts light.
            job.look.w = (0.3*(frame.skylight.x+frame.skylight.y+frame.skylight.z)+0.05*frame.sun.x)*max(0.05,frame.ground.w).squareRoot()
            let eye = Self.xyz(frame.eyeTime), look = Self.xyz(frame.look), right = Self.xyz(frame.rightX), up = Self.xyz(frame.upY)
            var low = SIMD2<Float>(repeating:.infinity), top = -low, close = Float.infinity, far = -Float.infinity
            for k in 0..<8 {
                var p = Self.xyz(job.middle)-eye
                p += Self.xyz(job.x)*job.x.w*(k & 1 == 0 ? -0.95 : 0.95)
                p += Self.xyz(job.y)*job.y.w*(k & 2 == 0 ? -0.95 : 0.95)
                p += Self.xyz(job.z)*job.z.w*(k & 4 == 0 ? -0.95 : 0.95)
                let z = simd_dot(p,look)
                (close,far) = (min(close,z),max(far,z))
                let at = SIMD2(simd_dot(p,right),simd_dot(p,up))/max(z,0.001)
                (low,top) = (simd_min(low,at),simd_max(top,at))
            }
            guard far > 0.05 else {return}
            let edge = SIMD2(frame.rightX.w,frame.upY.w)
            if close < 0.06 {(low,top) = (-edge,edge)}
            (low,top) = (simd_max(low,-edge),simd_min(top,edge))
            guard top.x-low.x > 0.0005, top.y-low.y > 0.0005 else {return}
            let own = job.middle.w == 0, others = jobs.lazy.filter {$0.middle.w != 0}.count
            if !own && others >= Self.small.most {return}
            let most = own ? SIMD2(Self.own.wide,Self.own.high) : SIMD2(Self.small.wide,Self.small.high)
            // Half of the points of the picture each way, while there is room.
            let want = (top-low)*pixels*0.5
            let size = SIMD2(max(8,min(most.x,Int(want.x.rounded(.up)))),max(8,min(most.y,Int(want.y.rounded(.up)))))
            let place = own ? SIMD2(0,0) : SIMD2(Self.own.wide,others*Self.small.high)
            job.view = F4(low.x,low.y,top.x,top.y)
            job.tile = [UInt32(place.x),UInt32(place.y),UInt32(size.x),UInt32(size.y)]
            job.clock = F4(pose.time,smoke,bright,steps)
            jobs.append(job)
            let all = SIMD2(Float(Self.wide),Float(Self.high))
            let one = (SIMD2<Float>(SIMD2<Int32>(Int32(place.x),Int32(place.y)))+0.5)/all, two = (SIMD2<Float>(SIMD2<Int32>(Int32(place.x+size.x),Int32(place.y+size.y)))-0.5)/all
            let middle = simd_dot(Self.xyz(job.middle)-eye,look)
            plates.append(Plate(place:Placement(origin:job.view,spin:F4(one.x,one.y,two.x,two.y),tone:F4(max(0.05,middle-near),0,0,0)),far:middle))
        }

        let stand = frame.trunk(1)
        /// A box that stands on the bark there, one way out of it and one up the trunk.
        func onBark(_ angle: Float, _ high: Float, out: Float, up: Float, kind: Float, half: V) -> Job {
            // Where a limb grew, the bark swells out into it. The fire sits on that collar and not out along the limb.
            let (middle,round) = stand.stand(high), r = kind > 1 ? min(Course.radius+0.05,bark.radius(angle,high)) : bark.radius(angle,high)
            var job = Job()
            let z = round*Course.radial(angle), y = round*V(0,1,0), x = simd_cross(y,z)
            job.middle = F4(stand.grown(Course.radial(angle)*(r+out)+V(0,high,0))+y*up,kind)
            (job.x,job.y,job.z) = (F4(x,half.x),F4(y,half.y),F4(z,half.z))
            (job.post,job.postWay) = (F4(middle,kind > 1 ? r-0.03 : r-0.004),F4(y,0))
            // Hot air rises, whichever way the trunk leans.
            let rise = simd_normalize(V(x.y,y.y,z.y)+V(0.10*sin(pose.time*2.3+high),0,0.10+0.06*sin(pose.time*3.1)))
            job.flow = F4(rise,0)
            return job
        }
        /// On the side of the trunk that is seen, its fire stands clear of the collar below it. On the far side it stays behind.
        func clear(_ job: Job, _ least: Float, _ most: Float) -> Float {
            let to = Self.xyz(frame.eyeTime)-Self.xyz(job.post), flat = to-Self.xyz(job.y)*simd_dot(to,Self.xyz(job.y))
            return least+(most-least)*Self.soft((simd_dot(simd_normalize(flat+V(1e-5,0,0)),Self.xyz(job.z))+0.1)/0.5)
        }
        // From far off it is a few pixels, and only its brightness says: here.
        for find in Self.clots(pose).prefix(2).reversed() {
            var job = onBark(find.angle,find.height,out:0.045,up:0.055,kind:1,half:V(0.050,0.090,0.060))
            job.flow.w = pose.time*0.62
            job.state = F4(1,1,1,Float(find.id%13)*0.31)
            add(job,frame,near:0.05,steps:find.height-pose.height > 5 ? 6 : 12,smoke:0.5,bright:3.4*(1+min(2,max(0,find.height-pose.height-5)*0.18)))
        }
        if pose.crossing == nil {
            for hole in pose.broken where hole.age < 4.5 && pose.course.boughs.indices.contains(hole.limb) {
                let limb = pose.course.boughs[hole.limb]
                guard (-1.4...4).contains(limb.height-pose.height) else {continue}
                let own = Float(hole.limb%11)*0.7
                if hole.age > 0.05 {
                    var job = onBark(limb.angle,limb.height,out:0.10,up:0.13,kind:3,half:V(0.20,0.27,0.12))
                    job.flow.w = pose.time*1.1
                    job.state = F4(Self.soft(hole.age/0.2)*(1-Self.soft((hole.age-0.8)/3.6)),hole.age,0,limb.radius)
                    add(job,frame,near:clear(job,0.12,0.42),steps:14,smoke:0.7,bright:3.4)
                }
                if hole.age < 0.75 {
                    var job = onBark(limb.angle,limb.height,out:0.27,up:0.20,kind:2,half:V(0.40,0.42,0.30))
                    job.flow.w = hole.age*1.8+own
                    job.state = F4(1,hole.age,0,own)
                    add(job,frame,near:clear(job,0.20,0.62),steps:18,smoke:1,bright:4.2)
                }
            }
        }
        if pose.blaze.heat > 0 {
            let near = frame.near, body = Squirrel.Body(pose,flight:flight,bark:bark), blaze = pose.blaze
            let eyes = pose.menu <= 0 && ChaseView.shown(pose.chase) < 0.5
            let w = Self.wake(pose,body), to = simd_float3x3(rows:[body.right,body.forward,body.back]), flow = simd_normalize(to*w)
            // The box reaches down the wind.
            let shift = V(0.03*flow.x,(eyes ? 0.03 : -0.02)+(eyes ? 0.10 : 0.17)*flow.y,0.115)
            let middle = body.origin+body.right*shift.x+body.forward*shift.y+body.back*shift.z
            func bone(_ a: V, _ b: V, _ r: Float, _ from: Float, _ until: Float) {
                let fuel = Self.fuel(blaze,from:from,until:until)
                bones.append(Bone(a:F4(to*(a-middle),r),b:F4(to*(b-middle),fuel)))
            }
            if eyes {
                let wood = ArmPose.wood(bark)
                for (i,side) in [Float(-1),1].enumerated() {
                    let arm = ArmPose(near,side:side,radius:wood).bones
                    guard arm.count > 2 else {continue}
                    bone(arm[0].a,arm[0].b,0.0085,0.12,0.55+0.1*Float(i))
                    bone(arm[1].a,arm[1].b,0.0065,0.05,0.35+0.2*Float(i))
                    bone(arm[2].a,arm[2].b,0.0055,0,0.15+0.25*Float(i))
                }
            } else {
                let s = Squirrel.skeleton(body,bark:bark), rig = SquirrelRig.self
                bone(s[0].a,s[1].b,0.027,0.12,0.70)
                bone(s[2].a,s[2].b,0.026,0.09,0.80)
                bone(s[3].a,s[4].b,0.017,0.14,0.60)
                for i in 0..<2 {
                    let late = Float(i)*0.13, ear = s[rig.ears+i], arm = rig.arms+i*3, leg = rig.legs+i*3
                    bone(ear.a,ear.b+(ear.b-ear.a)*0.3,0.004,0.20,0.10+late)
                    bone(s[arm].a,s[arm].b,0.010,0.05,0.62-late)
                    bone(s[arm+1].a,s[arm+2].b,0.007,0,0.50+late)
                    bone(s[leg].a,s[leg].b,0.014,0.06,0.74-late)
                    bone(s[leg+1].a,s[leg+2].b,0.007,0,0.55+late)
                }
                for i in 0..<5 {
                    let k = rig.tail+i*2
                    bone(s[k].a,s[k+1].b,0.015-0.0012*Float(i),0.16+0.03*Float(i),0.42-0.10*Float(i))
                }
            }
            var job = Job()
            job.middle = F4(middle,0)
            (job.x,job.y,job.z) = (F4(body.right,0.17),F4(body.forward,eyes ? 0.27 : 0.36),F4(body.back,0.150))
            // The lumps of gas stand in the air more than they go with the animal.
            job.flow = F4(flow,pose.time*1.5+pose.height*0.22)
            job.state = F4(blaze.heat,blaze.age,blaze.left,0)
            if body.air < 0.3 {
                let axis = V(0,1,0), out = simd_length(V(body.origin.x,0,body.origin.z))
                (job.post,job.postWay) = (F4(V(0,body.origin.y,0),out-0.004),F4(axis,0))
            }
            // The tail swings far out towards the eye, and nothing of the animal may stand before its flames.
            add(job,near,near:eyes ? 0.13 : 0.34,steps:eyes ? 18 : 19,smoke:0.8,bright:!eyes ? 2.6 : pose.crossing == nil ? 2.0 : 2.8)
        }
        guard !jobs.isEmpty, let e = command.makeComputeCommandEncoder() else {return false}
        e.label = "Flames"
        func run(_ state: MTLComputePipelineState, _ size: MTLSize, group: MTLSize) {
            e.setComputePipelineState(state)
            e.dispatchThreads(size,threadsPerThreadgroup:group)
        }
        if !ready {
            e.setTexture(noise,index:0)
            run(paint,MTLSize(width:Self.grain,height:Self.grain,depth:Self.grain),group:MTLSize(width:4,height:4,depth:4))
            ready = true
        }
        turn = (turn+1)%Self.copies
        if var own = jobs.first(where:{$0.middle.w == 0}), !bones.isEmpty {
            var count = UInt32(bones.count)
            e.setTexture(field,index:0)
            e.setBytes(&own,length:MemoryLayout<Job>.stride,index:0)
            e.setBytes(bones,length:bones.count*MemoryLayout<Bone>.stride,index:1)
            e.setBytes(&count,length:4,index:2)
            run(lay,MTLSize(width:Self.room.x,height:Self.room.y,depth:Self.room.z),group:MTLSize(width:4,height:4,depth:4))
        }
        e.setTexture(flames[turn],index:0)
        e.setTexture(field,index:1)
        e.setTexture(noise,index:2)
        for var job in jobs {
            e.setBytes(&job,length:MemoryLayout<Job>.stride,index:0)
            run(march,MTLSize(width:Int(job.tile.z),height:Int(job.tile.w),depth:1),group:MTLSize(width:8,height:8,depth:1))
        }
        e.endEncoding()
        plates.sort {$0.far > $1.far}
        return true
    }

    /// Where the air goes past the animal: against its way, and up where it is slow.
    private static func wake(_ pose: ViewPose, _ body: Squirrel.Body) -> V {
        let speed = pose.crossing.map {max(5,$0.leap.speed)} ?? pose.speed*(pose.liftFactor < 1 ? pose.liftFactor : 1)
        return -(body.forward*speed+body.right*(pose.turning*0.7))+V(0,1.2,0)+body.back*0.5
    }

    // MARK: Drawing

    /// What the fire leaves on the bark, right after the wood.
    func marks(_ e: some ForestDrawing, pose: ViewPose, soft: MTLDepthStencilState, solid: MTLDepthStencilState) {
        guard Self.burns(pose), pose.crossing == nil else {return}
        var list = [Placement]()
        for find in Self.clots(pose) where find.height-pose.height < 6 {
            list.append(Placement(spin:F4(find.angle,find.height+0.012,0.085,0),part:[7,2,0,0],grow:Placement.on(1).grow))
        }
        for hole in pose.broken where hole.age < 8 && pose.course.boughs.indices.contains(hole.limb) {
            let limb = pose.course.boughs[hole.limb]
            guard abs(limb.height-pose.height) < 5 else {continue}
            list.append(Placement(spin:F4(limb.angle,limb.height+0.05,limb.radius*2.6,hole.age),part:[7,1,0,0],tone:F4(limb.radius,0,0,0),grow:Placement.on(1).grow))
        }
        if pose.blaze.heat > 0, let steps = pose.steps, pose.slip == 0 {
            // Where each paw was last. By the time it lands again the old place is out of sight and has faded.
            for paw in Climb.Paw.allCases {
                let step = steps[paw], share = (pose.stride-step.landed)/max(0.2,step.next-step.landed)
                let much = pose.blaze.heat*Self.soft((pose.stride-step.landed)/0.08)*(1-Self.soft((share-0.55)/0.45))
                if much > 0.01 {
                    list.append(Placement(spin:F4(step.hold.angle,step.hold.height+0.004,0.034,(pose.stride-step.landed)*pose.length/max(1,pose.speed)),part:[7,3,0,0],
                                          tone:F4(much,0,0,0),grow:Placement.on(1).grow))
                }
            }
        }
        guard !list.isEmpty else {return}
        e.depth(soft)
        e.pipeline(mark)
        for place in list {
            e.mesh(none,offset:0,place:place,wind:nil)
            // Fire.h has the same number of rows.
            e.draw(.triangleStrip,count:2*(14+1),instances:14)
        }
        e.depth(solid)
    }

    /// Flames, sparks and smoke, over the finished wood.
    func draw(_ e: some ForestDrawing, pose: ViewPose, flight: Flight?, bark: Bark, soft: MTLDepthStencilState, solid: MTLDepthStencilState) {
        guard Self.burns(pose) else {return}
        let blaze = pose.blaze, still = pose.reduced
        e.depth(soft)
        let body = Squirrel.Body(pose,flight:flight,bark:bark), eyes = ChaseView.shown(pose.chase) < 0.5 && pose.menu <= 0
        let speed = pose.crossing.map {max(5,$0.leap.speed)} ?? pose.speed, velocity = body.forward*speed
        let alive = max(blaze.heat,0.35*blaze.embers), since = blaze.heat > 0 ? blaze.age : 99
        let from = body.origin+body.back*0.045+body.forward*(eyes ? 0.05 : -0.06)
        let own = Placement(origin:F4(from,blaze.heat > 0 ? 0 : 1),spin:F4(velocity,0.8*alive),part:[8,0,0,0],tone:F4(body.forward,0.11),grow:[0,1,0,0],dress:F4(pose.time,since,0,0))
        if alive > 0 && !still && !eyes {
            var place = own
            place.spin.w = blaze.heat > 0 ? 0.34*blaze.heat : 0.40*blaze.embers
            e.pipeline(smoke)
            e.mesh(none,offset:0,place:place,wind:nil)
            e.draw(.triangleStrip,count:4,instances:12)
        }
        let fresh = pose.crossing == nil ? pose.broken.filter {$0.age < 1.8 && pose.course.boughs.indices.contains($0.limb)} : []
        func burst(_ hole: (limb: Int, age: Float)) -> Placement {
            let limb = pose.course.boughs[hole.limb], p = Course.radial(limb.angle)*(Course.radius+0.10)+V(0,limb.height,0)
            return Placement(origin:F4(p,0),spin:F4(0,0,0,1),part:[8,UInt32(hole.limb%50)+1,0,0],tone:F4(0,1,0,limb.radius),dress:F4(pose.time,hole.age,0,2))
        }
        if !still {
            for hole in fresh {
                var place = burst(hole)
                place.spin.w = 0.42
                e.pipeline(smoke)
                e.mesh(none,offset:0,place:place,wind:nil)
                e.draw(.triangleStrip,count:4,instances:9)
            }
        }
        for hole in fresh {
            var place = burst(hole)
            place.grow = Placement.on(1).grow
            e.pipeline(leaf)
            e.mesh(none,offset:0,place:place,wind:nil)
            // Fire.h has the same number of rows.
            e.draw(.triangleStrip,count:2*(6+1),instances:22)
        }
        if !plates.isEmpty {
            e.pipeline(plate)
            for one in plates {
                e.mesh(none,offset:0,place:one.place,wind:nil)
                e.draw(.triangleStrip,count:4,instances:1)
            }
        }
        if !still {
            e.pipeline(spark)
            if alive > 0 {
                e.mesh(none,offset:0,place:own,wind:nil)
                e.draw(.triangleStrip,count:4,instances:120)
            }
            for hole in fresh {
                e.mesh(none,offset:0,place:burst(hole),wind:nil)
                e.draw(.triangleStrip,count:4,instances:110)
            }
            for find in Self.clots(pose) where find.height-pose.height < 12 {
                let p = Course.radial(find.angle)*(bark.radius(find.angle,find.height)+0.02)+V(0,find.height+0.02,0)
                e.mesh(none,offset:0,place:Placement(origin:F4(p,0),spin:F4(0,0,0,1),part:[8,60+UInt32(find.id%8),0,0],tone:F4(0,1,0,0.02),dress:F4(pose.time,99,0,1)),wind:nil)
                e.draw(.triangleStrip,count:4,instances:22)
            }
            if alive > 0, pose.crossing == nil, pose.slip == 0 {
                e.pipeline(landed)
                e.mesh(none,offset:0,place:Placement(spin:F4(pose.angle,pose.height,pose.speed,0.75*alive),grow:Placement.on(1).grow),wind:nil)
                e.draw(.triangleStrip,count:4,instances:76)
            }
        }
        e.depth(solid)
    }
}
