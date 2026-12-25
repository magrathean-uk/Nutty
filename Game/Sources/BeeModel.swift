import MetalKit
import simd

/// The bramble of one tree.
struct Bramble {
    let spray: Bee.Spray?
    private let vertices, indices: MTLBuffer?
    var buffers: [MTLBuffer] {[vertices,indices].compactMap {$0}}
    init(_ device: MTLDevice, _ grove: Grove) throws {
        spray = Bee.spray(grove)
        guard let spray else {(vertices,indices) = (nil,nil);return}
        let mesh = Bee.mesh(spray)
        guard let v = device.makeBuffer(bytes:mesh.vertices,length:mesh.vertices.count*MemoryLayout<OakVertex>.stride),
              let i = device.makeBuffer(bytes:mesh.indices,length:mesh.indices.count*4) else {throw Renderer.Failure.noBuffer}
        v.label = "Bramble"
        i.label = "Bramble indices"
        (vertices,indices) = (v,i)
    }
    func draw(_ e: some ForestDrawing, foot: SIMD3<Float>) {
        guard let vertices, let indices else {return}
        var place = Placement.on(ForestFrame.line(foot))
        place.origin = F4(foot,1)
        e.mesh(vertices,offset:0,place:place,wind:nil)
        e.indexed(indices,count:indices.length/4,type:.uint32,offset:0,base:0)
    }
}

/// Draws the bramble and its bee. Hair and skin go through the pipelines of the robin.
final class BeeModel: ScenePart {
    private static let copies = 12, rows = 20, columns = 14
    private let vertices, indices, strands, ribbon, sheet: MTLBuffer
    private let rigs: [MTLBuffer]
    private let clumps: [RobinBody.Clump]
    private let plant, plantShade, wing: MTLRenderPipelineState
    private let soft, solid: MTLDepthStencilState
    private var turn = 0
    /// The bee of the picture that is being drawn.
    private var flying: (rig: MTLBuffer, stroke: Float)?
    var isOn = true
    var pipelines: [MTLRenderPipelineState] {[plant,plantShade,wing]}
    var buffers: [MTLBuffer] {[vertices,indices,strands,ribbon,sheet]+rigs}

    init(_ kit: SceneKit) throws {
        let body = Bee.Body()
        clumps = body.clumps
        vertices = try kit.buffer(body.mesh.vertices,"Bee")
        indices = try kit.buffer(body.mesh.indices,"Bee indices")
        strands = try kit.buffer(body.strands,"Bee hair")
        ribbon = try kit.buffer((0..<RobinBody.clump).flatMap {i -> [UInt16] in
            let a = UInt16(i*5)
            return [a,a+1,a+3,a,a+3,a+2,a+2,a+3,a+4]
        },"Bee ribbons")
        var list: [UInt16] = []
        for y in 0..<Self.rows-1 {for x in 0..<Self.columns-1 {
            let a = UInt16(y*Self.columns+x), b = a+UInt16(Self.columns)
            list += [a,a+1,b+1,a,b+1,b]
        }}
        sheet = try kit.buffer(list,"Bee wing")
        rigs = try (0..<Self.copies).map {_ in try kit.buffer([SIMD4<Float>](repeating:.zero,count:4+body.clumps.count),"Bee bones")}
        plant = try kit.pipeline("brambleVertex","bramblePixel")
        plantShade = try kit.pipeline("brambleDepth")
        wing = try kit.pipeline("beeWingVertex","beeWingPixel",blended:true)
        let ds = MTLDepthStencilDescriptor()
        ds.depthCompareFunction = .less
        ds.isDepthWriteEnabled = true
        guard let one = kit.device.makeDepthStencilState(descriptor:ds) else {throw Renderer.Failure.noBuffer}
        ds.isDepthWriteEnabled = false
        guard let two = kit.device.makeDepthStencilState(descriptor:ds) else {throw Renderer.Failure.noBuffer}
        (solid,soft) = (one,two)
    }

    /// Where the bee is, while there is one near enough to be seen.
    private(set) var place: SIMD3<Float>?

    func draw(_ e: some ForestDrawing, trees: [(bramble: Bramble, number: Int, foot: SIMD3<Float>)], pose: ViewPose, frame: ForestFrame,
              volume: ClipVolume?, height: Int, robin: RobinModel, shadow: Bool, after: MTLRenderPipelineState) {
        if !shadow {place = nil}
        guard isOn else {return}
        for tree in trees {
            guard let spray = tree.bramble.spray else {continue}
            let eye = SIMD3(frame.eyeTime.x,frame.eyeTime.y,frame.eyeTime.z), pixels = Float(height)*0.5/frame.upY.w
            let stand = frame.trunk(at:tree.foot).stiff(tree.foot.y+spray.height)*simd_float4x4(F4(1,0,0,0),F4(0,1,0,0),F4(0,0,1,0),F4(tree.foot,1))
            let straight = Course.radial(spray.angle)*(Course.radius+0.04)+SIMD3(0,spray.height+0.03,0), at = stand*F4(straight,1), middle = SIMD3(at.x,at.y,at.z)
            // The whole shoot is under two pixels before it goes.
            guard pixels*0.4/simd_distance(eye,middle) > 2, volume?.touches(middle,SIMD3(repeating:0.28)) != false else {continue}
            e.pipeline(shadow ? plantShade : plant)
            tree.bramble.draw(e,foot:tree.foot)
            let climbed = pose.climbed+(tree.number == pose.tree ? spray.height-pose.height : spray.height+pose.course.length-pose.height)/3
            let far = simd_distance(eye,middle), scale = pixels/far
            // From two pixels on, a dark speck like any other.
            if !shadow, scale*0.012 > 2, Bee.flies(climbed:climbed,wood:pose.wood,autumn:pose.autumn(tree.number)) {
                let gap = hypotf(Climb.wrap(pose.angle-spray.angle)*Course.radius,pose.height+0.1-spray.height)
                let near = tree.number == pose.tree && pose.menu == 0 ? 1-RobinBody.ease(0.22,0.75,gap) : 0
                bee(e,Bee.pose(pose.time,spray,near:near),foot:tree.foot,stand:stand,eye:eye,pixels:pixels,robin:robin)
            }
            e.pipeline(after)
        }
    }

    private func bee(_ e: some ForestDrawing, _ now: Bee.Pose, foot: SIMD3<Float>, stand: simd_float4x4, eye: SIMD3<Float>, pixels: Float, robin: RobinModel) {
        let m = stand*now.body
        // Heard on the tree that is climbed. The next one is too far off for so small a thing.
        if foot == .zero {place = SIMD3(m.columns.3.x,m.columns.3.y,m.columns.3.z)}
        let t = m.transpose, place = SIMD3(m.columns.3.x,m.columns.3.y,m.columns.3.z), scale = pixels/max(0.03,simd_distance(eye,place))
        var rows: [SIMD4<Float>] = [SIMD4(1,0,0,0),t.columns.0,t.columns.1,t.columns.2]
        let share = max(0.10,min(1,0.000062*scale/0.75)), hairs = share*Float(RobinBody.clump), wider = pow(1/share,0.85)
        for (i,c) in clumps.enumerated() {
            let way = m*SIMD4(c.way,0), to = eye-place
            if simd_dot(SIMD3(way.x,way.y,way.z),to)/simd_length(to) > -0.55 {rows.append(SIMD4(Float(i),hairs,wider,0))}
        }
        turn = (turn+1)%Self.copies
        rows.withUnsafeBytes {rigs[turn].contents().copyMemory(from:$0.baseAddress!,byteCount:$0.count)}
        e.pipeline(robin.barbs)
        e.mesh(strands,offset:0,place:Placement(spin:F4(2,0,0,0),part:[6,4,0,0]),wind:rigs[turn])
        e.indexed(ribbon,count:Int(hairs.rounded(.up))*9,type:.uint16,offset:0,base:0,instances:rows.count-4)
        e.pipeline(robin.skin)
        e.mesh(vertices,offset:0,place:Placement(),wind:rigs[turn])
        e.indexed(indices,count:indices.length/4,type:.uint32,offset:0,base:0)
        flying = (rigs[turn],now.stroke)
    }

    /// The wings let through what lies behind, so they wait for the sky. The depth is left as for solid things.
    func wings(_ e: some ForestDrawing) {
        guard let (rig,stroke) = flying else {return}
        flying = nil
        e.depth(soft)
        e.pipeline(wing)
        for side: Float in [-1,1] {
            e.mesh(sheet,offset:0,place:Placement(spin:F4(Float(Self.columns),Float(Self.rows),side,stroke)),wind:rig)
            e.indexed(sheet,count:(Self.columns-1)*(Self.rows-1)*6,type:.uint16,offset:0,base:0)
        }
        e.depth(solid)
    }
}
