import MetalKit
import simd

/// Which storeys of the ring are in view at one moment, and how the wood lies under the climb.
struct FarView {
    typealias V = SIMD3<Float>
    typealias Oak = FarOaks.Oak
    struct Piece {
        let oak: Oak
        /// The foot of the storey, and how much of the tree is still above that.
        let foot: V
        let above: Float
        let number: Int
        let crown: Bool
        let shown, distance: Float
    }

    /// Where the wood is measured from. Add it to a place in the frame of the climb.
    let shift: V
    /// The top of the old ring and, in a leap, of the new one, in the measure of the wood.
    let top: Float
    let next: Float?
    /// How far the wood has gone from the old tops to the new ones.
    let change: Float

    /// The ground of the next tree is no whole number of periods up. What is missing is made up
    /// little by little over a whole climb, so that a leap arrives in the wood that it left.
    static func missing(_ course: Course) -> Float {
        guard course.top == .broken else {return 0}
        let rise = course.length-Crossing.drop-Crossing.landingHeight
        return (rise/FarOaks.period).rounded()*FarOaks.period-rise
    }

    init(_ pose: ViewPose, _ frame: ForestFrame) {
        let arrived = pose.crossing.map {$0.progress >= Flight.rebase} == true
        let course = arrived ? pose.next?.course ?? pose.course : pose.course
        let made = Self.missing(pose.course)
        func climbed(_ height: Float) -> Float {
            min(1,max(0,(height-Crossing.landingHeight)/(pose.course.length-Crossing.landingHeight)))
        }
        let up = arrived ? 0 : pose.crossing == nil ? made*climbed(pose.height) : made
        shift = V(frame.skyShift.x,up,frame.skyShift.z)
        let crown: Float = course.top == .crown ? 14 : 1.5
        if let air = pose.crossing, let new = pose.next?.course {
            let rise = pose.course.length-Crossing.drop-Crossing.landingHeight
            let t = min(1,max(0,(air.progress-0.36)/0.14))
            change = t*t*(3-2*t)
            // Both tops in the frame that holds now.
            top = arrived ? pose.course.length-rise+1.5 : pose.course.length+made+1.5
            next = (arrived ? 0 : rise+made)+new.length+Self.missing(new)+1.5
        } else {
            // Counted as it will be at the top, so that no storey comes or goes on the way.
            top = course.length+made+crown
            next = nil
            change = 0
        }
    }

    /// The storeys in view, nearest first.
    func pieces(_ frame: ForestFrame) -> [Piece] {
        func xyz(_ p: F4) -> V {V(p.x,p.y,p.z)}
        let eye = xyz(frame.eyeTime), look = xyz(frame.look), right = xyz(frame.rightX), up = xyz(frame.upY)
        let wide = frame.rightX.w, tall = frame.upY.w
        let across = 1/(1+wide*wide).squareRoot(), along = 1/(1+tall*tall).squareRoot()
        let floor = eye.y-frame.floor.x+shift.y, sight: Float = 44
        var list = [Piece]()
        for oak in FarOaks.ring {
            let low = Int(((floor-oak.offset)/FarOaks.storey).rounded(.down))
            let high = Int(((eye.y+shift.y+sight-oak.offset)/FarOaks.storey).rounded(.up))
            let last = Int(((top+oak.top-oak.offset)/FarOaks.storey).rounded())-1
            let new = next.map {Int((($0+oak.top-oak.offset)/FarOaks.storey).rounded())-1}
            // Each tree changes in its own short while, so that never more than a few are half there.
            let turn = min(1,max(0,change*3-2*Float((oak.number*7)%18)/17))
            for n in low...max(low,high) {
                let foot = V(oak.x-shift.x,oak.offset+Float(n)*FarOaks.storey-shift.y,oak.z-shift.z)
                let middle = foot+V(0,FarOaks.storey*0.55,0)-eye
                let reach = 6.9*max(1,oak.size)
                let z = simd_dot(middle,look)
                guard z > -reach, z*wide+reach/across > abs(simd_dot(middle,right)),
                      z*tall+reach/along > abs(simd_dot(middle,up)) else {continue}
                let distance = simd_length(middle)
                let near = min(1,max(0,(sight-3-foot.y+eye.y)/7))
                func add(_ end: Int, _ share: Float, _ above: Float? = nil) {
                    guard n <= end, share*near > 0.01 else {return}
                    list.append(Piece(oak:oak,foot:foot,above:(above ?? Float(end+1-n))*FarOaks.storey,number:n,crown:n == end,
                                      shown:share*near,distance:distance))
                }
                if let new, new != last {
                    // Only what differs is exchanged. The rest stands still.
                    // Its girth goes over little by little, or there would be a step in the trunk.
                    if n < last {add(new,1,Float(last+1-n)+Float(new-last)*turn)} else {add(last,1-turn);add(new,turn)}
                } else {add(last,1)}
            }
        }
        return list.sorted {$0.distance < $1.distance}
    }
}

/// The trees round about, drawn after everything near, so that what is hidden costs nothing.
final class FarWoodModel: ScenePart {
    private struct Storey {let limbs, twigs, leaves: Range<Int>}
    private static let sides = 14, rings = 16
    private let behind, wood, fading, sprays: MTLRenderPipelineState
    private let vertices, indices, trunk, trunkOrder: MTLBuffer
    private let storeys: [Storey]
    private let solid, soft: MTLDepthStencilState
    let textures: [Int:MTLTexture]
    var pipelines: [MTLRenderPipelineState] {[behind,wood,fading,sprays]}
    var buffers: [MTLBuffer] {[vertices,indices,trunk,trunkOrder]}

    init(_ kit: SceneKit) throws {
        behind = try kit.pipeline("farLayersVertex","farLayersPixel",blended:true)
        wood = try kit.pipeline("farOakVertex","farBarkPixel")
        fading = try kit.pipeline("farOakVertex","farFadingPixel",blended:true)
        sprays = try kit.pipeline("farOakVertex","farLeafPixel",blended:true)
        textures = [16:try kit.texture("FarSprays"),17:try kit.texture("FarStrip"),18:try kit.texture("FarFloor")]
        guard let url = kit.bundle.url(forResource:"FarOaks",withExtension:"bin"),
              let data = try? Data(contentsOf:url,options:.mappedIfSafe), data.count > 16 else {
            throw Renderer.Failure.missingAsset("FarOaks")
        }
        func number(_ i: Int) -> Int {data.withUnsafeBytes {Int($0.loadUnaligned(fromByteOffset:i*4,as:UInt32.self))}}
        let kinds = number(0), points = number(1), corners = number(2), start = 16+kinds*16
        let stride = MemoryLayout<OakVertex>.stride
        guard kinds == 5, data.count == start+points*stride+corners*4 else {throw Renderer.Failure.missingAsset("FarOaks")}
        storeys = (0..<kinds).map { k in
            let at = (0..<4).map {number(4+k*4+$0)}
            return Storey(limbs:at[0]..<at[1],twigs:at[1]..<at[2],leaves:at[2]..<at[3])
        }
        let made = data.withUnsafeBytes { bytes in
            (kit.device.makeBuffer(bytes:bytes.baseAddress!+start,length:points*stride),
             kit.device.makeBuffer(bytes:bytes.baseAddress!+start+points*stride,length:corners*4))
        }
        guard let v = made.0, let i = made.1 else {throw Renderer.Failure.noBuffer}
        (v.label,i.label) = ("Far oaks","Far oak indices")
        (vertices,indices) = (v,i)
        // One storey of trunk with a radius of one. The shader gives it girth, bends and a foot.
        var ring = [OakVertex](), order = [UInt32]()
        for j in 0...Self.rings {
            for k in 0...Self.sides {
                let a = 2*Float.pi*Float(k%Self.sides)/Float(Self.sides), n = SIMD3(sin(a),0,cos(a))
                let y = FarOaks.storey*Float(j)/Float(Self.rings)
                ring.append(OakVertex(n+SIMD3(0,y,0),n,[Float(k)/Float(Self.sides),y],material:0,aux:[y,0]))
                guard j > 0 && k > 0 else {continue}
                let here = UInt32(j*(Self.sides+1)+k), below = here-UInt32(Self.sides+1)
                order += [below-1,below,here-1,here-1,below,here]
            }
        }
        trunk = try kit.buffer(ring,"Far trunk")
        trunkOrder = try kit.buffer(order,"Far trunk indices")
        func state(_ writes: Bool) throws -> MTLDepthStencilState {
            let d = MTLDepthStencilDescriptor()
            d.depthCompareFunction = .less
            d.isDepthWriteEnabled = writes
            guard let made = kit.device.makeDepthStencilState(descriptor:d) else {throw Renderer.Failure.noBuffer}
            return made
        }
        (solid,soft) = (try state(true),try state(false))
    }

    private func place(_ p: FarView.Piece, _ far: FarView, _ pose: ViewPose, _ frame: ForestFrame, _ veil: Float) -> Placement {
        // About a third of the neighbours keep their leaves when a tree has turned, or turn early.
        let own = Float((p.oak.number*37+11)%17)/17
        let turned = min(1,max(0,frame.weather.z*(0.55+0.9*own)))
        return Placement(origin:F4(p.foot,p.shown*veil),
                         spin:F4(p.oak.turn+Float(p.number&1)*2.1,p.oak.size,p.foot.y+far.shift.y,p.oak.girth),
                         part:[UInt32(p.oak.number),p.crown ? 1 : 0,0,0],tone:F4(own,p.above,turned,0))
    }

    func draw(_ e: some ForestDrawing, pose: ViewPose, frame: ForestFrame) {
        // On the start screen the wood is the blurred photograph of Sky.h.
        let veil = min(1,max(0,1-pose.menu*1.6))
        guard veil > 0 else {return}
        let far = FarView(pose,frame), pieces = far.pieces(frame)
        func kind(_ p: FarView.Piece) -> Storey {
            p.crown ? storeys[3+p.oak.number%2] : storeys[(p.oak.number+(p.number&1))%3]
        }
        // The wood itself from the front to the back.
        func timber(_ p: FarView.Piece) {
            let at = place(p,far,pose,frame,veil), k = kind(p)
            e.mesh(trunk,offset:0,place:at,wind:nil)
            e.indexed(trunkOrder,count:Self.sides*Self.rings*6,type:.uint32,offset:0,base:0)
            e.mesh(vertices,offset:0,place:at,wind:nil)
            // Thin limbs far off are hidden in the leaves and finer than a pixel. While a tree comes or
            // goes they would only double what is drawn.
            let end = p.distance < (p.shown > 0.7 ? 24 : 13) ? k.twigs.upperBound : k.limbs.upperBound
            e.indexed(indices,count:end-k.limbs.lowerBound,type:.uint32,offset:k.limbs.lowerBound*4,base:0)
        }
        e.pipeline(wood)
        for p in pieces where p.shown*veil >= 1 {timber(p)}
        // Then all that is soft, from the back to the front, each over what lies behind it.
        e.depth(soft)
        e.pipeline(behind)
        let whole = Placement(origin:F4(far.shift,veil),spin:F4(far.top,far.next ?? far.top,far.change,0),
                              tone:F4(0,0,frame.weather.z,0))
        e.mesh(trunk,offset:0,place:whole,wind:nil)
        e.draw(.triangle,count:3,instances:1)
        e.pipeline(sprays)
        for p in pieces.reversed() {
            if p.shown*veil < 1 {
                e.pipeline(fading)
                timber(p)
                e.pipeline(sprays)
            }
            let k = kind(p)
            // The sprays are shuffled, so the first part of them is a thinner crown. A tree that comes or
            // goes does so spray by spray, for two whole crowns in one place would cost double.
            let blades = k.leaves.count/24, share = (0.36-0.14*min(1,max(0,(p.distance-10)/24)))*p.shown
            guard Int(Float(blades)*share) > 0 else {continue}
            var at = place(p,far,pose,frame,veil)
            at.origin.w = min(1,3*p.shown)*veil
            e.mesh(vertices,offset:0,place:at,wind:nil)
            e.indexed(indices,count:Int(Float(blades)*share)*24,type:.uint32,offset:k.leaves.lowerBound*4,base:0)
        }
        e.depth(solid)
    }
}
