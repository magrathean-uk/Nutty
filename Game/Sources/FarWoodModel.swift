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
            min(1,max(0,(height-Crossing.highest)/(pose.course.length-Crossing.highest)))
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
                let reach: Float = 9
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

/// One limb with all that grows on it, as Tools/RingWood.cpp writes it.
struct RingChunk {
    var tree, part, kind, joints, tubes, twigs, leaves, count: UInt32
    var x, y, z, radius: Float
}
/// How the wood thins out with distance. The numbers come with the file, so that the tool, the shader and this
/// agree. What is left grows by as much as the rest leaves open. See FarWood.h.
struct RingThinning {
    let near, power, least, twigNear, twigPower, twigLeast, second, third: Float
    func leaves(_ far: Float) -> Float {max(least,min(1,powf(near/max(1,far),power)))}
    func twigs(_ far: Float) -> Float {max(twigLeast,min(1,powf(twigNear/max(1,far),twigPower)))}
    /// Needles on a shoot. FarWood.h has the same sum.
    static func needles(_ far: Float) -> Float {max(4,min(16,210/max(1,far)))}
}

/// The trees round about, drawn after everything near, so that what is hidden costs nothing. Every leaf and
/// every needle is a solid piece of its own, so the chip lights only what is seen and nothing is soft.
final class FarWoodModel: ScenePart {
    private struct Part {
        let chunk: RingChunk
        /// Where its limbs lie in the list of corners, then its twigs, the stoutest first.
        let tubes: Range<Int>
        let twigs: Int
        /// How many corners the first sixteenths of the twigs take.
        let steps: [Int]
    }
    private struct Herb {let limbs, leaves: Range<Int>}
    private static let sides = 14, rings = 16, round = 6
    /// A trunk is drawn with fewer corners beyond so many metres.
    private static let plain: Float = 15
    /// Corners and triangles of a leaf, close by, further off and far away.
    private static let corners = [12,6,4], faces = [10,4,2]
    /// The share of leaves that still hang, 1 in summer and 0 in winter, each tree in its own time.
    /// NUTTY_LEAF=0 shows a bare wood.
    private static let leafage = Float(ProcessInfo.processInfo.environment["NUTTY_LEAF"] ?? "")
    /// The same things out of the object and mesh stages, where the chip has them.
    private let clusters: (limbs: MTLRenderPipelineState, twigs: MTLRenderPipelineState, leaves: MTLRenderPipelineState, needles: MTLRenderPipelineState)?
    private let tasks: ClusterTasks?
    private let behind, wood, rims, sprays: MTLRenderPipelineState
    private let limbs, twigs, leaves, needles: MTLRenderPipelineState
    /// The same for a wood that comes out of the photograph of the start screen.
    private let paleWood, paleLimbs, paleTwigs, paleLeaves, paleNeedles: MTLRenderPipelineState
    private let vertices, indices, trunk, trunkOrder, joints, order, blades: MTLBuffer
    private let blade: [MTLBuffer]
    private let herbs: [Herb]
    private let parts: [[Part]]
    private let thin: RingThinning
    private let solid, soft: MTLDepthStencilState
    let textures: [Int:MTLTexture]
    var pipelines: [MTLRenderPipelineState] {[behind,wood,rims,sprays,limbs,twigs,leaves,needles,paleWood,paleLimbs,paleTwigs,paleLeaves,paleNeedles]+(clusters.map {[$0.limbs,$0.twigs,$0.leaves,$0.needles]} ?? [])}
    var buffers: [MTLBuffer] {[vertices,indices,trunk,trunkOrder,joints,order,blades]+blade}

    init(_ kit: SceneKit) throws {
        behind = try kit.pipeline("farLayersVertex","farLayersPixel",blended:true)
        wood = try kit.pipeline("farOakVertex","farBarkPixel")
        rims = try kit.pipeline("ringRimVertex","farBarkPixel")
        sprays = try kit.pipeline("farSprayVertex","farLeafPixel",blended:true)
        limbs = try kit.pipeline("ringLimbVertex","farBarkPixel")
        twigs = try kit.pipeline("ringTwigVertex","ringTwigPixel")
        leaves = try kit.pipeline("ringLeafVertex","ringSolidPixel")
        needles = try kit.pipeline("ringNeedleVertex","ringSolidPixel")
        paleWood = try kit.pipeline("farOakVertex","farFadingPixel",blended:true)
        paleLimbs = try kit.pipeline("ringLimbVertex","farFadingPixel",blended:true)
        paleTwigs = try kit.pipeline("ringTwigVertex","ringFadingPixel",blended:true)
        paleLeaves = try kit.pipeline("ringLeafVertex","ringFadingPixel",blended:true)
        paleNeedles = try kit.pipeline("ringNeedleVertex","ringFadingPixel",blended:true)
        if let a = try kit.clusters("ring","ringTwigObject","ringTwigMesh","ringTwigPixel"),
           let b = try kit.clusters("ring","ringLeafObject","ringLeafMesh","ringSolidPixel"),
           let c = try kit.clusters("ring","ringNeedleObject","ringNeedleMesh","ringSolidPixel"),
           let d = try kit.clusters("ring","ringLimbObject","ringLimbMesh","ringBarkPixel") {clusters = (d,a,b,c)} else {clusters = nil}
        tasks = kit.tasks
        textures = [16:try kit.texture("FarSprays"),17:try kit.texture("FarStrip"),18:try kit.texture("FarFloor")]

        // What grows on the floor. See Tools/farwood.py.
        func file(_ name: String) throws -> Data {
            guard let url = kit.bundle.url(forResource:name,withExtension:"bin"),
                  let data = try? Data(contentsOf:url,options:.mappedIfSafe), data.count > 64 else {throw Renderer.Failure.missingAsset(name)}
            return data
        }
        func buffer(_ data: Data, _ from: Int, _ length: Int, _ label: String) throws -> MTLBuffer {
            guard length > 0, from+length <= data.count,
                  let made = data.withUnsafeBytes({kit.device.makeBuffer(bytes:$0.baseAddress!+from,length:length)}) else {throw Renderer.Failure.noBuffer}
            made.label = label
            return made
        }
        func number(_ data: Data, _ i: Int) -> Int {data.withUnsafeBytes {Int($0.loadUnaligned(fromByteOffset:i*4,as:UInt32.self))}}
        let low = try file("FarOaks"), kinds = number(low,0), points = number(low,1), start = 16+kinds*24
        let size = MemoryLayout<OakVertex>.stride
        guard kinds >= 3, low.count == start+points*size+number(low,2)*4 else {throw Renderer.Failure.missingAsset("FarOaks")}
        herbs = (kinds-3..<kinds).map { k in
            let at = (0..<6).map {number(low,4+k*6+$0)}
            return Herb(limbs:at[1]..<at[2],leaves:at[3]..<at[4])
        }
        vertices = try buffer(low,start,points*size,"Undergrowth")
        indices = try buffer(low,start+points*size,number(low,2)*4,"Undergrowth indices")

        // The trees of the ring.
        let data = try file("RingWood"), count = number(data,1), bones = number(data,2), leafage = number(data,3)
        let at = 48+count*MemoryLayout<RingChunk>.stride, bone = 48, leaf = 24
        guard number(data,0) == 0x474e4952, data.count == at+bones*bone+leafage*leaf else {throw Renderer.Failure.missingAsset("RingWood")}
        let numbers = data.withUnsafeBytes { bytes in (0..<8).map {bytes.loadUnaligned(fromByteOffset:16+$0*4,as:Float.self)} }
        thin = RingThinning(near:numbers[0],power:numbers[1],least:numbers[2],twigNear:numbers[3],twigPower:numbers[4],twigLeast:numbers[5],
                            second:numbers[6],third:numbers[7])
        joints = try buffer(data,at,bones*bone,"Ring wood")
        blades = try buffer(data,at+bones*bone,leafage*leaf,"Ring leaves")
        var list = [UInt32](), made = [[Part]](repeating:[],count:FarOaks.ring.count*3), most = 1
        data.withUnsafeBytes { bytes in
            /// Whether a joint begins a new piece of wood.
            func begins(_ i: Int) -> Bool {bytes.loadUnaligned(fromByteOffset:at+i*bone+44,as:UInt32.self) & 1 == 1}
            for k in 0..<count {
                let c = bytes.loadUnaligned(fromByteOffset:48+k*MemoryLayout<RingChunk>.stride,as:RingChunk.self)
                let first = Int(c.joints), twig = first+Int(c.tubes), from = list.count, side = UInt32(Self.round)
                for j in first..<twig where !begins(j) {
                    let here = UInt32(j)*(side+1), below = here-(side+1)
                    for s in 0..<side {list += [below+s,here+s,below+s+1,here+s,here+s+1,below+s+1]}
                }
                let fine = list.count
                var steps = [0]
                for j in 0..<Int(c.twigs) {
                    let i = UInt32(twig+j)
                    if !begins(twig+j) {list += [i*2-2,i*2,i*2-1,i*2,i*2+1,i*2-1]}
                    while (j+1)*16 >= steps.count*Int(c.twigs) && steps.count <= 16 {steps.append(list.count-fine)}
                }
                while steps.count <= 16 {steps.append(list.count-fine)}
                made[Int(c.tree)*3+Int(c.part)].append(Part(chunk:c,tubes:from..<fine,twigs:fine,steps:steps))
                most = max(most,Int(c.count))
            }
        }
        parts = made
        order = try kit.buffer(list,"Ring wood indices")
        blade = try (0..<3).map { stage in
            // Rows from the stalk to the tip, two corners to a row. The last shape is a kite.
            var one: [UInt32] = [0,2,1,1,2,3]
            if stage < 2 {
                one = []
                for row in 0..<Self.corners[stage]/2-1 {
                    let a = UInt32(row*2)
                    one += [a,a+1,a+2,a+1,a+3,a+2]
                }
            }
            var all = [UInt32]()
            all.reserveCapacity(most*one.count)
            for k in 0..<UInt32(most) {for i in one {all.append(k*UInt32(Self.corners[stage])+i)}}
            return try kit.buffer(all,"Ring leaf indices")
        }

        // One storey of trunk with a radius of one. The shader gives it girth, bends and a foot.
        var ring = [OakVertex](), corners = [UInt32]()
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
                    corners += [below-s,below,here-s,here-s,below,here]
                }
            }
        }
        trunk = try kit.buffer(ring,"Far trunk")
        trunkOrder = try kit.buffer(corners,"Far trunk indices")
        func state(_ writes: Bool) throws -> MTLDepthStencilState {
            let d = MTLDepthStencilDescriptor()
            d.depthCompareFunction = .less
            d.isDepthWriteEnabled = writes
            guard let made = kit.device.makeDepthStencilState(descriptor:d) else {throw Renderer.Failure.noBuffer}
            return made
        }
        (solid,soft) = (try state(true),try state(false))
    }

    /// A chunk that is in view, with its nearest leaf at `near`.
    private struct Seen {let part: Part, place: Placement, near: Float}

    private func place(_ p: FarView.Piece, _ far: FarView, _ frame: ForestFrame, _ veil: Float, rooted: Bool = false) -> Placement {
        // Every tree turns in its own time, some early and some late, and a few never lose all their green.
        let own = Float((p.oak.number*37+11)%17)/17
        let turned = p.oak.kind == .pine ? 0 : Weather.turned(frame.weather.z,own:own)
        return Placement(origin:F4(p.foot,veil),spin:F4(thin.near,thin.power,p.foot.y+far.shift.y,p.oak.girth),
                         part:[UInt32(p.oak.number),p.oak.kind.rawValue<<4 | (rooted ? 1 : 0),0,0],tone:F4(own,p.above,turned,p.distance))
    }

    private func inView(_ pieces: [FarView.Piece], _ far: FarView, _ frame: ForestFrame, _ veil: Float, _ post: TrunkPost) -> [Seen] {
        let stand = PostStand(frame,post)
        func xyz(_ p: F4) -> SIMD3<Float> {SIMD3(p.x,p.y,p.z)}
        let eye = xyz(frame.eyeTime), look = xyz(frame.look), right = xyz(frame.rightX), up = xyz(frame.upY)
        let wide = frame.rightX.w, tall = frame.upY.w
        let across = 1/(1+wide*wide).squareRoot(), along = 1/(1+tall*tall).squareRoot(), floor = eye.y-frame.floor.x
        var list = [Seen]()
        for p in pieces {
            let place = post.within(place(p,far,frame,veil))
            for part in parts[p.oak.number*3+(p.crown ? 2 : p.number&1)] {
                let c = part.chunk, middle = p.foot+SIMD3(c.x,c.y,c.z)-eye, z = simd_dot(middle,look), reach = c.radius
                guard z > -reach, z*wide+reach/across > abs(simd_dot(middle,right)), z*tall+reach/along > abs(simd_dot(middle,up)),
                      p.foot.y+c.y+reach > floor, !stand.hides(middle,reach+0.3) else {continue}
                list.append(Seen(part:part,place:place,near:max(0.5,simd_length(middle)-reach)))
            }
        }
        return list.sorted {$0.near < $1.near}
    }

    /// `sky` draws the sky, which belongs between the solid wood and the soft.
    func draw(_ e: some ForestDrawing, pose: ViewPose, frame: ForestFrame, post: TrunkPost, sky: () -> Void) {
        // On the start screen the wood is the blurred photograph of Sky.h.
        let veil = min(1,max(0,1-pose.menu*1.6))
        guard veil > 0 else {sky();return}
        let far = FarView(pose,frame), pieces = far.pieces(frame), seen = inView(pieces,far,frame,veil,post)
        func stem(_ p: FarView.Piece) {
            // The spreading roots need all corners.
            let rooted = p.foot.y < frame.eyeTime.y-frame.floor.x+1
            e.mesh(trunk,offset:0,place:place(p,far,frame,veil,rooted:rooted),wind:nil)
            let whole = Self.sides*Self.rings*6, half = p.distance > Self.plain && !rooted
            e.indexed(trunkOrder,count:half ? whole/4 : whole,type:.uint32,offset:half ? whole*4 : 0,base:0)
        }
        func arms(_ s: Seen) {
            guard !s.part.tubes.isEmpty else {return}
            if clusters != nil && veil >= 1 {
                var place = s.place
                place.grow.x = s.part.chunk.joints
                tasks?.add(place)
                tasks?.add(first:0,count:Int(s.part.chunk.tubes))
                return
            }
            e.mesh(joints,offset:0,place:s.place,wind:nil)
            e.indexed(order,count:s.part.tubes.count,type:.uint32,offset:s.part.tubes.lowerBound*4,base:0)
        }
        func fingers(_ s: Seen) {
            let step = min(16,Int((thin.twigs(s.near)*16).rounded(.up))), count = s.part.steps[step]
            guard count > 0 else {return}
            var place = s.place
            (place.spin.x,place.spin.y) = (thin.twigNear,thin.twigPower)
            place.part.w = thin.twigLeast.bitPattern
            if clusters != nil && veil >= 1 {
                // The joints of the first so many sixteenths, as the steps count them.
                let c = s.part.chunk, joints = min(Int(c.twigs),(Int(c.twigs)*step+15)/16)
                place.part.z = UInt32(joints)
                place.grow.x = c.joints+c.tubes
                tasks?.add(place)
                tasks?.add(first:0,count:joints)
                return
            }
            e.mesh(joints,offset:0,place:place,wind:nil)
            e.indexed(order,count:count,type:.uint32,offset:s.part.twigs*4,base:0)
        }
        let year = pose.season.year, summer = pose.course.top != .broken
        func leaf(_ s: Seen) {
            let c = s.part.chunk, all = Int(c.count), share = min(1,thin.leaves(s.near)*1.06)
            let count = min(all,Int((Float(all)*share).rounded(.up)))
            guard count > 0 else {return}
            var place = s.place
            place.part.z = c.count
            place.spin.w = p(c) ? 1 : Self.leafage ?? (summer ? 1 : Season.dress(year,own:s.place.tone.x).leaf)
            place.part.w = thin.least.bitPattern
            if clusters != nil && veil >= 1 {
                place.grow.x = c.leaves
                tasks?.add(place)
                tasks?.add(first:0,count:count)
                return
            }
            if p(c) {
                let spikes = Int(RingThinning.needles(s.near).rounded(.up))
                place.part.y |= UInt32(spikes)<<8
                e.mesh(blades,offset:Int(c.leaves)*24,place:place,wind:nil)
                e.draw(.triangle,count:count*spikes*3,instances:1)
            } else {
                let stage = s.near < thin.second ? 0 : s.near < thin.third ? 1 : 2
                place.part.y |= UInt32(stage)<<8
                e.mesh(blades,offset:Int(c.leaves)*24,place:place,wind:nil)
                e.indexed(blade[stage],count:count*Self.faces[stage]*3,type:.uint32,offset:0,base:0)
            }
        }
        /// Sends what the three above have put down for the object stage.
        func flush(_ list: MTLBuffer, _ threads: Int) {
            if clusters != nil, let batch = tasks?.batch() {e.clusters(list,batch,wind:nil,threads:threads)}
        }
        func p(_ c: RingChunk) -> Bool {c.kind == TreeKind.pine.rawValue}
        let plants = far.plants(frame)
        func bed(_ p: (plant: FarOaks.Plant, foot: FarView.V, distance: Float)) -> Placement {
            Placement(origin:F4(p.foot,veil*min(1,(28-p.distance)/6)),spin:F4(p.plant.turn,p.plant.size,0,1),
                      part:[UInt32(p.plant.own*64),0,1,0],tone:F4(p.plant.own,8,frame.weather.z,0))
        }
        e.pipeline(wood)
        if veil >= 1 {
            for p in pieces {stem(p)}
            if Rim.on {
                // The rough outline of those near by. See Rim.h.
                e.pipeline(rims)
                for p in pieces where p.distance < 13.5 {
                    var place = place(p,far,frame,veil)
                    place.part.w = p.distance < 8 ? 256 : 128
                    e.mesh(trunk,offset:0,place:place,wind:nil)
                    e.draw(.triangleStrip,count:Int(place.part.w)*2+2,instances:6)
                }
            }
        }
        for p in plants where p.plant.kind == 2 {
            e.mesh(vertices,offset:0,place:bed(p),wind:nil)
            e.indexed(indices,count:herbs[2].limbs.count,type:.uint32,offset:herbs[2].limbs.lowerBound*4,base:0)
        }
        if veil >= 1 {
            e.pipeline(clusters?.limbs ?? limbs)
            for s in seen {arms(s)}
            flush(joints,32)
            e.pipeline(clusters?.leaves ?? leaves)
            for s in seen where !p(s.part.chunk) {leaf(s)}
            flush(blades,48)
            e.pipeline(clusters?.needles ?? needles)
            for s in seen where p(s.part.chunk) {leaf(s)}
            flush(blades,64)
            // They cover only a share of a pixel, so they come after all that is solid.
            e.pipeline(clusters?.twigs ?? twigs)
            for s in seen {fingers(s)}
            flush(joints,64)
        }
        // Then all that is soft, from the back to the front, each over what lies behind it.
        sky()
        e.depth(soft)
        e.pipeline(behind)
        let whole = Placement(origin:F4(far.shift,veil),spin:F4(far.top,0,0,0),
                              tone:F4(0,0,frame.weather.z,0))
        e.mesh(trunk,offset:0,place:whole,wind:nil)
        e.draw(.triangle,count:3,instances:1)
        if veil < 1 {
            // Each thing hides what is behind it, and all of them together let the photograph through.
            e.depth(solid)
            e.pipeline(paleWood)
            for p in pieces.reversed() {stem(p)}
            for s in seen.reversed() {
                e.pipeline(paleLimbs);arms(s)
                e.pipeline(paleTwigs);fingers(s)
                e.pipeline(p(s.part.chunk) ? paleNeedles : paleLeaves);leaf(s)
            }
            e.depth(soft)
        }
        e.pipeline(sprays)
        for p in plants.reversed() {
            let k = herbs[p.plant.kind].leaves
            e.mesh(vertices,offset:0,place:bed(p),wind:nil)
            e.indexed(indices,count:k.count,type:.uint32,offset:k.lowerBound*4,base:0)
        }
        e.depth(solid)
    }
}
