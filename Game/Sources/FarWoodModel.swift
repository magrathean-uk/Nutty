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
        let floor = eye.y-frame.floor.x+shift.y, sight: Float = 38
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

    /// The plants of the floor in view, with their places in the frame of the climb, nearest first.
    func plants(_ frame: ForestFrame) -> [(plant: FarOaks.Plant, foot: V, distance: Float)] {
        func xyz(_ p: F4) -> V {V(p.x,p.y,p.z)}
        let eye = xyz(frame.eyeTime), look = xyz(frame.look), right = xyz(frame.rightX), up = xyz(frame.upY)
        let wide = frame.rightX.w, tall = frame.upY.w
        let across = 1/(1+wide*wide).squareRoot(), along = 1/(1+tall*tall).squareRoot()
        // From high up they are lost in the leaves below.
        guard frame.floor.x < 14 else {return []}
        return FarOaks.undergrowth.compactMap { p in
            let foot = V(p.x-shift.x,eye.y-frame.floor.x,p.z-shift.z), middle = foot+V(0,0.5,0)-eye
            let reach: Float = p.kind == 2 ? 3 : 1.6, z = simd_dot(middle,look), distance = simd_length(middle)
            guard distance < 28, z > -reach, z*wide+reach/across > abs(simd_dot(middle,right)),
                  z*tall+reach/along > abs(simd_dot(middle,up)) else {return nil}
            return (p,foot,distance)
        }.sorted {$0.distance < $1.distance}
    }
}

/// The trees round about, drawn after everything near, so that what is hidden costs nothing.
final class FarWoodModel: ScenePart {
    private struct Storey {let coarse, limbs, twigs, leaves, plain: Range<Int>}
    private static let sides = 14, rings = 16
    /// A tree is drawn with fewer corners beyond so many metres.
    private static let plain: Float = 15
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
        sprays = try kit.pipeline("farSprayVertex","farLeafPixel",blended:true)
        textures = [16:try kit.texture("FarSprays"),17:try kit.texture("FarStrip"),18:try kit.texture("FarFloor")]
        guard let url = kit.bundle.url(forResource:"FarOaks",withExtension:"bin"),
              let data = try? Data(contentsOf:url,options:.mappedIfSafe), data.count > 16 else {
            throw Renderer.Failure.missingAsset("FarOaks")
        }
        func number(_ i: Int) -> Int {data.withUnsafeBytes {Int($0.loadUnaligned(fromByteOffset:i*4,as:UInt32.self))}}
        let kinds = number(0), points = number(1), corners = number(2), start = 16+kinds*24
        let size = MemoryLayout<OakVertex>.stride
        guard kinds == 8, data.count == start+points*size+corners*4 else {throw Renderer.Failure.missingAsset("FarOaks")}
        storeys = (0..<kinds).map { k in
            let at = (0..<6).map {number(4+k*6+$0)}
            return Storey(coarse:at[0]..<at[1],limbs:at[1]..<at[2],twigs:at[2]..<at[3],leaves:at[3]..<at[4],plain:at[4]..<at[5])
        }
        let made = data.withUnsafeBytes { bytes in
            (kit.device.makeBuffer(bytes:bytes.baseAddress!+start,length:points*size),
             kit.device.makeBuffer(bytes:bytes.baseAddress!+start+points*size,length:corners*4))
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
            }
        }
        // The full trunk, then the same corners with only every other one used.
        for step in [1,2] {
            for j in stride(from:step,through:Self.rings,by:step) {
                for k in stride(from:step,through:Self.sides,by:step) {
                    let here = UInt32(j*(Self.sides+1)+k), below = here-UInt32(step*(Self.sides+1)), s = UInt32(step)
                    order += [below-s,below,here-s,here-s,below,here]
                }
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

    /// `sky` draws the sky, which belongs between the solid wood and the soft.
    func draw(_ e: some ForestDrawing, pose: ViewPose, frame: ForestFrame, sky: () -> Void) {
        // On the start screen the wood is the blurred photograph of Sky.h.
        let veil = min(1,max(0,1-pose.menu*1.6))
        guard veil > 0 else {sky();return}
        let far = FarView(pose,frame), pieces = far.pieces(frame)
        func kind(_ p: FarView.Piece) -> Storey {
            p.crown ? storeys[3+p.oak.number%2] : storeys[(p.oak.number+(p.number&1))%3]
        }
        // The wood itself from the front to the back.
        func timber(_ p: FarView.Piece) {
            var at = place(p,far,pose,frame,veil)
            let k = kind(p)
            // Half way through a change the old and the new trunk are both whole, or it would end in the air.
            if p.shown < 1 {at.origin.w = min(1,p.shown*2.1)*veil}
            e.mesh(trunk,offset:0,place:at,wind:nil)
            // The spreading roots need all corners.
            let rooted = p.foot.y < frame.eyeTime.y-frame.floor.x+1
            let plain = p.distance > Self.plain && !rooted, whole = Self.sides*Self.rings*6
            e.indexed(trunkOrder,count:plain ? whole/4 : whole,type:.uint32,offset:plain ? whole*4 : 0,base:0)
            // The leaves of a tree that comes or goes are there before its limbs and after them, or bare
            // wood would stand against the sky.
            if p.shown < 1 {
                guard p.shown > 0.68 else {return}
                at.origin.w = (p.shown*3-2)*veil
            }
            e.mesh(vertices,offset:0,place:at,wind:nil)
            // Thin limbs far off are hidden in the leaves and finer than a pixel. While a tree comes or
            // goes they would only double what is drawn.
            let part = p.distance > Self.plain ? k.coarse : p.shown >= 1 ? k.limbs.lowerBound..<k.twigs.upperBound : k.limbs
            e.indexed(indices,count:part.count,type:.uint32,offset:part.lowerBound*4,base:0)
        }
        e.pipeline(wood)
        for p in pieces where p.shown*veil >= 1 {timber(p)}
        let plants = far.plants(frame)
        func bed(_ p: (plant: FarOaks.Plant, foot: FarView.V, distance: Float)) -> Placement {
            Placement(origin:F4(p.foot,veil*min(1,(28-p.distance)/6)),spin:F4(p.plant.turn,p.plant.size,0,1),
                      part:[UInt32(p.plant.own*64),0,1,0],tone:F4(p.plant.own,8,frame.weather.z,0))
        }
        for p in plants where p.plant.kind == 2 {
            e.mesh(vertices,offset:0,place:bed(p),wind:nil)
            e.indexed(indices,count:storeys[7].limbs.count,type:.uint32,offset:storeys[7].limbs.lowerBound*4,base:0)
        }
        // Then all that is soft, from the back to the front, each over what lies behind it.
        sky()
        e.depth(soft)
        e.pipeline(behind)
        let whole = Placement(origin:F4(far.shift,veil),spin:F4(far.top,far.next ?? far.top,far.change,0),
                              tone:F4(0,0,frame.weather.z,0))
        e.mesh(trunk,offset:0,place:whole,wind:nil)
        e.draw(.triangle,count:3,instances:1)
        e.pipeline(sprays)
        var low = plants
        func herbs(beyond distance: Float) {
            while let p = low.last, p.distance >= distance {
                low.removeLast()
                let k = storeys[5+p.plant.kind].leaves
                e.mesh(vertices,offset:0,place:bed(p),wind:nil)
                e.indexed(indices,count:k.count,type:.uint32,offset:k.lowerBound*4,base:0)
            }
        }
        for p in pieces.reversed() {
            herbs(beyond:p.distance)
            if p.shown*veil < 1 {
                e.pipeline(fading)
                timber(p)
                e.pipeline(sprays)
            }
            let k = kind(p)
            // The sprays are shuffled, so the first part of them is a thinner crown. A tree that comes or
            // goes does so spray by spray, for two whole crowns in one place would cost double.
            let blades = k.leaves.count/24, share = (p.crown ? 0.62 : 0.36)*(1-0.4*min(1,max(0,(p.distance-10)/24)))*min(1,p.shown*1.8)
            guard Int(Float(blades)*share) > 0 else {continue}
            var at = place(p,far,pose,frame,veil)
            at.origin.w = min(1,3*p.shown)*veil
            e.mesh(vertices,offset:0,place:at,wind:nil)
            // Further off a spray is a flat card. Close by it droops and folds.
            let flat = p.distance > Self.plain
            e.indexed(indices,count:Int(Float(blades)*share)*(flat ? 6 : 24),type:.uint32,
                      offset:(flat ? k.plain : k.leaves).lowerBound*4,base:0)
        }
        herbs(beyond:0)
        e.depth(solid)
    }
}
