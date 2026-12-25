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
        let distance: Float
    }

    /// Where the wood is measured from. Add it to a place in the frame of the climb.
    let shift: V
    /// Where the tree of the climb stands on the floor of the wood.
    let stand: V
    /// The top of the ring in the measure of the wood. Only the practice oak stands among trees that end.
    let top: Float
    /// Higher than anyone can see. In the endless wood the oaks go on past the tree that is climbed, so that
    /// a leap changes nothing but the place of the eye.
    static let endless: Float = 10_000
    /// So far above the eye the wood begins, at the most. FarWood.h has the same number.
    static let sight: Float = 62

    /// The ground of the next tree is no whole number of periods up. What is missing is made up
    /// little by little over a whole climb, so that a leap arrives in the wood that it left.
    static func missing(_ course: Course) -> Float {
        guard course.top == .broken else {return 0}
        let rise = course.length-Crossing.drop-Crossing.landingHeight
        return (rise/FarOaks.period).rounded()*FarOaks.period-rise
    }

    /// How far the tree that is climbed stands from the middle of the ring. A leap moves the squirrel and not
    /// the wood, so it lands off the middle. The wood comes after it on the way up, by four centimetres in a
    /// metre: that looks no different from oaks that lean a little.
    static func aside(_ pose: ViewPose) -> V {
        if let air = pose.crossing {
            guard air.progress >= Flight.rebase else {return .zero}
            return -Course.radial(air.leap.landing.angle)*Crossing.distance
        }
        guard let from = pose.cameFrom else {return .zero}
        let low: Float = 12, high = max(low+1,pose.course.length-5), x = min(1,max(0,(pose.height-low)/(high-low)))
        return -Course.radial(from)*(Crossing.distance*(1-x*x*(3-2*x)))
    }

    init(_ pose: ViewPose, _ frame: ForestFrame) {
        let arrived = pose.crossing.map {$0.progress >= Flight.rebase} == true
        let made = Self.missing(pose.course)
        func climbed(_ height: Float) -> Float {
            min(1,max(0,(height-Crossing.landingHeight)/(pose.course.length-Crossing.landingHeight)))
        }
        let up = arrived ? 0 : pose.crossing == nil ? made*climbed(pose.height) : made
        shift = V(frame.skyShift.x,up,frame.skyShift.z)
        // The tree that rises from the floor in view, which in a leap is the next one.
        stand = pose.crossing.map {-Course.radial($0.leap.landing.angle)*Crossing.distance} ?? V(shift.x,0,shift.z)
        top = pose.course.top == .crown ? pose.course.length+14 : Self.endless
    }

    /// The storeys in view, nearest first.
    func pieces(_ frame: ForestFrame) -> [Piece] {
        func xyz(_ p: F4) -> V {V(p.x,p.y,p.z)}
        let eye = xyz(frame.eyeTime), look = xyz(frame.look), right = xyz(frame.rightX), up = xyz(frame.upY)
        let wide = frame.rightX.w, tall = frame.upY.w
        let across = 1/(1+wide*wide).squareRoot(), along = 1/(1+tall*tall).squareRoot()
        let floor = eye.y-frame.floor.x+shift.y
        var list = [Piece]()
        for oak in FarOaks.ring {
            let low = Int(((floor-oak.offset)/FarOaks.storey).rounded(.down))
            let high = Int(((eye.y+shift.y+Self.sight-oak.offset)/FarOaks.storey).rounded(.down))
            let last = Int(((top+oak.top-oak.offset)/FarOaks.storey).rounded())-1
            for n in low...max(low,min(high,last)) where n <= last {
                let foot = V(oak.x-shift.x,oak.offset+Float(n)*FarOaks.storey-shift.y,oak.z-shift.z)
                let middle = foot+V(0,FarOaks.storey*0.55,0)-eye
                let reach = 7.8*max(1,oak.size)
                let z = simd_dot(middle,look)
                guard z > -reach, z*wide+reach/across > abs(simd_dot(middle,right)),
                      z*tall+reach/along > abs(simd_dot(middle,up)) else {continue}
                list.append(Piece(oak:oak,foot:foot,above:Float(last+1-n)*FarOaks.storey,number:n,crown:n == last,
                                  distance:simd_length(middle)))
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
            // Nothing grows through the foot of the tree.
            guard hypotf(p.x-stand.x,p.z-stand.z) > (p.kind == 2 ? 3 : 1.1) else {return nil}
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
    /// Twigs are drawn up to here. FarWood.h thins each of them away before.
    private static let bare: Float = 22
    private let behind, wood, fading, sprays: MTLRenderPipelineState
    private let vertices, indices, shapes, trunk, trunkOrder: MTLBuffer
    private let storeys: [Storey]
    private let solid, soft: MTLDepthStencilState
    let textures: [Int:MTLTexture]
    var pipelines: [MTLRenderPipelineState] {[behind,wood,fading,sprays]}
    var buffers: [MTLBuffer] {[vertices,indices,shapes,trunk,trunkOrder]}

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
        let parts = storeys
        shapes = try kit.buffer(data.withUnsafeBytes { bytes in
            Self.shapes((0..<points).map {bytes.loadUnaligned(fromByteOffset:start+$0*size,as:OakVertex.self)},
                        (0..<corners).map {Int(bytes.loadUnaligned(fromByteOffset:start+points*size+$0*4,as:UInt32.self))},parts)
        },"Far oak shapes")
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

    /// What a corner becomes further off, so that no shape is exchanged for another in view.
    private struct Shape {
        /// Where the corner lies in the plain mesh that takes over. W is 1 on twigs, which have none.
        var plain: F4
        /// The foot of a spray or the middle of a limb, to which it shrinks, and its rank among its kind, 0..<1.
        var root: F4
    }
    private static func shapes(_ v: [OakVertex], _ order: [Int], _ storeys: [Storey]) -> [Shape] {
        typealias V = SIMD3<Float>
        func at(_ i: Int) -> V {V(v[i].position.x,v[i].position.y,v[i].position.z)}
        func normal(_ i: Int) -> V {V(v[i].normal.x,v[i].normal.y,v[i].normal.z)}
        var list = v.map {Shape(plain:F4($0.position.x,$0.position.y,$0.position.z,0),root:F4($0.position.x,$0.position.y,$0.position.z,0))}
        struct Ring {var first: Int, centre: V, radius: Float}
        /// The tubes of one part, each as its rings of so many sides.
        func tubes(_ part: Range<Int>, _ sides: Int) -> [[Ring]] {
            var made = [[Ring]](), next = -1
            func ring(_ first: Int) -> Ring {
                let c = (0..<sides).reduce(V.zero) {$0+at(first+$1)}/Float(sides)
                return Ring(first:first,centre:c,radius:simd_distance(c,at(first)))
            }
            for i in stride(from:part.lowerBound,to:part.upperBound,by:sides*6) {
                let first = order[i]
                if first != next {made.append([ring(first)])}
                next = first+sides+1
                made[made.count-1].append(ring(next))
            }
            return made
        }
        for storey in storeys {
            let coarse = tubes(storey.coarse,4), full = tubes(storey.limbs,storey.coarse.isEmpty ? 9 : 7), twigs = tubes(storey.twigs,4)
            for (group,sides) in [(coarse,4),(full,storey.coarse.isEmpty ? 9 : 7),(twigs,4)] {
                for (n,tube) in group.enumerated() {
                    for ring in tube {
                        for i in ring.first...ring.first+sides {list[i].root = F4(ring.centre,Float((n*7)%group.count)/Float(group.count))}
                    }
                }
            }
            for i in twigs.flatMap({$0}).flatMap({$0.first...$0.first+4}) {list[i].plain.w = 1}
            // A round limb goes over into the square one with half as many joints.
            if coarse.count == full.count {
                for (tube,plain) in zip(full,coarse) {
                    for (j,ring) in tube.enumerated() {
                        // The first two joints are kept, then every other one, and the last.
                        let kept = [0,1]+Array(stride(from:2,to:tube.count,by:2))
                        let joints = kept.last == tube.count-1 ? kept : kept+[tube.count-1]
                        guard joints.count == plain.count, let k = joints.firstIndex(where:{$0 >= j}) else {continue}
                        let low = max(0,k-1), span = Float(joints[k]-joints[low])
                        let t = span > 0 ? Float(j-joints[low])/span : 1
                        let centre = simd_mix(plain[low].centre,plain[k].centre,V(repeating:t))
                        let radius = plain[low].radius+(plain[k].radius-plain[low].radius)*t
                        for i in ring.first...ring.first+7 {
                            let c = abs(simd_dot(normal(i),normal(plain[k].first)))
                            let a = acos(min(1,c)), corner = cos(Float.pi/4)/cos(a-Float.pi/4)
                            list[i].plain = F4(centre+normal(i)*(radius*corner),0)
                        }
                    }
                }
            }
            guard !storey.plain.isEmpty else {continue}
            // A folded spray lies down on its flat card. Both show the same picture at the same place.
            let count = storey.leaves.count/24
            for n in 0..<count {
                let a = order[storey.leaves.lowerBound+n*24], b = order[storey.plain.lowerBound+n*6]
                let c0 = v[b].uvAux, c3 = v[b+3].uvAux, own = Float(n)/Float(count)
                func card(_ x: Float, _ y: Float) -> V {
                    let s = (x-c0.x)/(c3.x-c0.x), t = (y-c0.y)/(c3.y-c0.y)
                    let low = simd_mix(at(b),at(b+1),V(repeating:s)), high = simd_mix(at(b+2),at(b+3),V(repeating:s))
                    return simd_mix(low,high,V(repeating:t))
                }
                let root = F4(card(0.5,1),own)
                for i in a..<a+9 {list[i] = Shape(plain:F4(card(v[i].uvAux.x,v[i].uvAux.y),0),root:root)}
                for i in b..<b+4 {list[i].root = root}
            }
        }
        return list
    }

    private func place(_ p: FarView.Piece, _ far: FarView, _ pose: ViewPose, _ frame: ForestFrame, _ veil: Float,
                       share: Float = 0, rooted: Bool = false) -> Placement {
        // Every oak turns in its own time, some early and some late, and a few never lose all their green.
        let own = Float((p.oak.number*37+11)%17)/17
        let turned = p.oak.kind == .pine ? 0 : Weather.turned(frame.weather.z,own:own)
        return Placement(origin:F4(p.foot,veil),
                         spin:F4(p.oak.turn+Float(p.number&1)*2.1,p.oak.size,p.foot.y+far.shift.y,p.oak.girth),
                         part:[UInt32(p.oak.number),(rooted ? 1 : 0) | p.oak.kind.rawValue<<4,0,share.bitPattern],tone:F4(own,p.above,turned,p.distance))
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
            // The spreading roots need all corners.
            let rooted = p.foot.y < frame.eyeTime.y-frame.floor.x+1
            let at = place(p,far,pose,frame,veil,rooted:rooted), k = kind(p)
            e.mesh(trunk,offset:0,place:at,wind:shapes)
            let plain = p.distance > Self.plain, whole = Self.sides*Self.rings*6, half = plain && !rooted
            e.indexed(trunkOrder,count:half ? whole/4 : whole,type:.uint32,offset:half ? whole*4 : 0,base:0)
            e.mesh(vertices,offset:0,place:at,wind:shapes)
            func send(_ part: Range<Int>) {e.indexed(indices,count:part.count,type:.uint32,offset:part.lowerBound*4,base:0)}
            if !plain {
                send(k.limbs.lowerBound..<k.twigs.upperBound)
            } else {
                send(k.coarse)
                if p.distance < Self.bare {send(k.twigs)}
            }
        }
        if veil >= 1 {
            e.pipeline(wood)
            for p in pieces {timber(p)}
        }
        let plants = far.plants(frame)
        func bed(_ p: (plant: FarOaks.Plant, foot: FarView.V, distance: Float)) -> Placement {
            Placement(origin:F4(p.foot,veil*min(1,(28-p.distance)/6)),spin:F4(p.plant.turn,p.plant.size,0,1),
                      part:[UInt32(p.plant.own*64),0,1,0],tone:F4(p.plant.own,8,frame.weather.z,0))
        }
        if veil < 1 {e.pipeline(wood)}
        for p in plants where p.plant.kind == 2 {
            e.mesh(vertices,offset:0,place:bed(p),wind:shapes)
            e.indexed(indices,count:storeys[7].limbs.count,type:.uint32,offset:storeys[7].limbs.lowerBound*4,base:0)
        }
        // Then all that is soft, from the back to the front, each over what lies behind it.
        sky()
        e.depth(soft)
        e.pipeline(behind)
        let whole = Placement(origin:F4(far.shift,veil),spin:F4(far.top,0,0,0),
                              tone:F4(0,0,frame.weather.z,0))
        e.mesh(trunk,offset:0,place:whole,wind:nil)
        e.draw(.triangle,count:3,instances:1)
        e.pipeline(sprays)
        var low = plants
        func herbs(beyond distance: Float) {
            while let p = low.last, p.distance >= distance {
                low.removeLast()
                let k = storeys[5+p.plant.kind].leaves
                e.mesh(vertices,offset:0,place:bed(p),wind:shapes)
                e.indexed(indices,count:k.count,type:.uint32,offset:k.lowerBound*4,base:0)
            }
        }
        for p in pieces.reversed() {
            herbs(beyond:p.distance)
            if veil < 1 {
                e.pipeline(fading)
                timber(p)
                e.pipeline(sprays)
            }
            let k = kind(p)
            // The sprays are shuffled, so the first part of them is a thinner crown. Each one shrinks away by
            // itself as the share goes down with the distance.
            let blades = k.leaves.count/24, share = (p.crown ? 0.65 : p.oak.young ? 0.20 : 0.46)*(1-0.28*min(1,max(0,(p.distance-10)/24)))
            let count = Int((Float(blades)*share).rounded(.up))
            e.mesh(vertices,offset:0,place:place(p,far,pose,frame,veil,share:share),wind:shapes)
            // Further off a spray is a flat card. Close by it droops and folds.
            let flat = p.distance > Self.plain
            e.indexed(indices,count:count*(flat ? 6 : 24),type:.uint32,offset:(flat ? k.plain : k.leaves).lowerBound*4,base:0)
        }
        herbs(beyond:0)
        e.depth(solid)
    }
}
