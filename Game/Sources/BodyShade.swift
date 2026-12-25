import MetalKit
import simd

/// The soft shade of the squirrel's body on the bark, for the view from behind and the start screen.
/// Its solid parts are laid along the bones that it is drawn with. Shade.h works out what they hide.
final class BodyShade: ScenePart {
    private typealias Rig = SquirrelRig
    /// `bodySolids` in Shade.h.
    private static let solids = 22, copies = 16
    private static let grid = (across:61,along:89)
    /// Half its width, and how far it reaches up and down from the middle of the body, in metres.
    private static let size = F4(0.125,0.155,0.215,0)
    private let state: MTLRenderPipelineState
    private let order: MTLBuffer
    private let bodies: [MTLBuffer]
    private var turn = 0
    var pipelines: [MTLRenderPipelineState] {[state]}
    var buffers: [MTLBuffer] {[order]+bodies}

    init(_ kit: SceneKit) throws {
        state = try kit.pipeline("bodyShadeVertex","bodyShadePixel",blended:true)
        let (across,along) = Self.grid
        var list: [UInt16] = []
        for y in 0..<along-1 {for x in 0..<across-1 {
            let a = UInt16(y*across+x), b = a+UInt16(across)
            list += [a,a+1,b+1,a,b+1,b]
        }}
        order = try kit.buffer(list,"Shade of the body")
        bodies = try (0..<Self.copies).map {_ in try kit.buffer([F4](repeating:.zero,count:Self.solids*2),"Solid parts of the body")}
    }

    /// Where the parts stand and how thick they are with their coat, in metres.
    private static func parts(_ bones: [SquirrelRig.Segment]) -> [F4] {
        var all = [F4]()
        func solid(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ from: Float, _ to: Float) {all += [F4(a,from),F4(b,to)]}
        let spine: [(Float,Float)] = [(0.026,0.030),(0.030,0.029),(0.029,0.026),(0.024,0.019),(0.019,0.015)]
        for (i,wide) in spine.enumerated() {solid(bones[i].a,bones[i].b,wide.0,wide.1)}
        for side in 0..<2 {
            let arm = Rig.arms+side*3, leg = Rig.legs+side*3
            solid(bones[arm].a,bones[arm].b,0.011,0.008)
            solid(bones[arm+1].a,bones[arm+1].b,0.008,0.006)
            solid(bones[arm+2].a,bones[arm+2].b+(bones[arm+2].b-bones[arm+2].a)*0.6,0.006,0.005)
            solid(bones[leg].a,bones[leg].b,0.018,0.012)
            solid(bones[leg+1].a,bones[leg+1].b,0.011,0.007)
            solid(bones[leg+2].a,bones[leg+2].b+(bones[leg+2].b-bones[leg+2].a)*0.3,0.006,0.005)
        }
        // The brush is mostly air, so it counts for less than it measures.
        for i in stride(from:0,to:Rig.tailBones,by:2) {
            solid(bones[Rig.tail+i].a,bones[Rig.tail+i+1].b,i == 0 ? 0.010 : 0.017,i == 8 ? 0.010 : 0.018)
        }
        return all
    }

    /// Before anything that stands on the bark. `soft` leaves the depth as it is.
    func draw(_ e: some ForestDrawing, pose: ViewPose, flight: Flight?, bark: Bark, shown: Float) {
        let body = Squirrel.Body(pose,flight:flight,bark:bark)
        guard shown*(1-body.air) > 0.01 else {return}
        let list = Self.parts(Squirrel.skeleton(body,bark:bark))
        precondition(list.count == Self.solids*2)
        turn = (turn+1)%Self.copies
        list.withUnsafeBytes {bodies[turn].contents().copyMemory(from:$0.baseAddress!,byteCount:$0.count)}
        let (across,along) = Self.grid
        let place = Placement(origin:F4(0,0,0,shown*(1-body.air)),
                              spin:F4(Float(across),Float(along),body.pose.angle,body.pose.height),tone:Self.size,grow:[0,1,0,0])
        e.pipeline(state)
        e.mesh(order,offset:0,place:place,wind:bodies[turn])
        e.indexed(order,count:(across-1)*(along-1)*6,type:.uint16,offset:0,base:0)
    }
}
