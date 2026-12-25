import MetalKit

/// What every kind of tree but the oak needs of its own: the pixels of its wood, and their pictures. Each
/// kind has slots of its own, so that two kinds can stand in one picture and nothing is bound again
/// between them. The oak has 13 to 15 and 12, the pine 22 to 25. 26 to 31 are free for the birch.
final class KindModel: ScenePart {
    /// The same pair as `main` and `whole` in the renderer: wood that may have holes, and whole wood.
    struct Look {
        let open, whole: MTLRenderPipelineState
    }
    private let looks: [TreeKind:Look]
    /// Whole wood on a dry day without snow, for every kind and the oak too: the trunk by itself, and the limbs. They
    /// look the same as `whole` and leave out what is not there. Kinds.h has them.
    struct Plain {
        let trunk, limbs: MTLRenderPipelineState
        /// For what is more than three metres off. A birch and a cherry leave out by themselves what is not seen there.
        var farTrunk, farLimbs: MTLRenderPipelineState?
        /// The trunk of an oak where neither a burr nor the scar of a limb is.
        var clean: MTLRenderPipelineState?
        /// Near by without relief, for a hot phone.
        var flatTrunk, flatLimbs: MTLRenderPipelineState?
    }
    private let plain: [TreeKind:Plain]
    func plain(_ kind: TreeKind, trunk: Bool, flat: Bool) -> MTLRenderPipelineState? {
        plain[kind].map {(flat ? trunk ? $0.flatTrunk : $0.flatLimbs : nil) ?? (trunk ? $0.trunk : $0.limbs)}
    }
    /// What there is of rain, snow, frost and moon: nothing, no wet, no snow, or anything.
    enum Day {
        case dry, white, bare, damp
        init(_ frame: ForestFrame) {
            let wet = frame.weather.y != 0, snow = frame.bark.y != 0 || frame.bark.z != 0
            self = wet && snow ? .damp : snow ? .white : wet || frame.skylight.w != 0 ? .bare : .dry
        }
    }
    /// The same for rain, snow, frost and night, of the oak and the pine. Near limbs have `whole`.
    private let damp: [TreeKind:Plain], white, bare: Plain
    private func set(_ kind: TreeKind, _ day: Day) -> Plain? {
        switch day {
        case .dry: plain[kind]
        case .white where kind == .oak: white
        case .bare where kind == .oak: bare
        default: damp[kind]
        }
    }
    func trunk(_ kind: TreeKind, _ day: Day) -> MTLRenderPipelineState? {set(kind,day)?.trunk}
    func clean(_ kind: TreeKind, _ day: Day) -> MTLRenderPipelineState? {set(kind,day)?.clean}
    func far(_ kind: TreeKind, trunk: Bool, _ day: Day) -> MTLRenderPipelineState? {set(kind,day).flatMap {trunk ? $0.farTrunk : $0.farLimbs}}
    let needles: NeedleModel
    let textures: [Int:MTLTexture]
    var pipelines: [MTLRenderPipelineState] {looks.values.flatMap {[$0.open,$0.whole]}+(Array(plain.values)+Array(damp.values)+[white,bare]).flatMap {[$0.trunk,$0.limbs]+[$0.clean,$0.farTrunk,$0.farLimbs,$0.flatTrunk,$0.flatLimbs].compactMap {$0}}+needles.pipelines}
    var buffers: [MTLBuffer] {needles.buffers}

    init(_ kit: SceneKit) throws {
        let smooth = Look(open:try kit.pipeline("sceneVertex","cherryPixel"),whole:try kit.pipeline("sceneVertex","cherrySolidPixel"))
        looks = [.pine:Look(open:try kit.pipeline("sceneVertex","pinePixel"),whole:try kit.pipeline("sceneVertex","pineSolidPixel")),
                 .birch:Look(open:try kit.pipeline("sceneVertex","birchPixel"),whole:try kit.pipeline("sceneVertex","birchSolidPixel")),
                 .cherry:smooth,.beech:smooth]
        func dry(_ name: String, far: Bool = false) throws -> Plain {
            var one = Plain(trunk:try kit.pipeline("sceneVertex",name+"DryTrunkSolidPixel"),limbs:try kit.pipeline("sceneVertex",name+"DrySolidPixel"))
            if far {
                (one.farTrunk,one.farLimbs) = (try kit.pipeline("sceneVertex",name+"FarTrunkSolidPixel"),try kit.pipeline("sceneVertex",name+"FarSolidPixel"))
                (one.flatTrunk,one.flatLimbs) = (try kit.pipeline("sceneVertex",name+"FlatTrunkSolidPixel"),try kit.pipeline("sceneVertex",name+"FlatSolidPixel"))
            }
            if name == "oak" {one.clean = try kit.pipeline("sceneVertex","oakCleanTrunkSolidPixel")}
            return one
        }
        let limbs = try kit.pipeline("sceneVertex","solidPixel")
        func wet(_ name: String, _ limbs: MTLRenderPipelineState, _ far: MTLRenderPipelineState, clean: Bool = true) throws -> Plain {
            try Plain(trunk:kit.pipeline("sceneVertex",name+"TrunkSolidPixel"),limbs:limbs,farTrunk:kit.pipeline("sceneVertex",name+"FarTrunkSolidPixel"),
                      farLimbs:far,clean:clean ? kit.pipeline("sceneVertex",name+"CleanTrunkSolidPixel") : nil)
        }
        let far = try kit.pipeline("sceneVertex","oakDampFarSolidPixel")
        damp = try [.oak:wet("oakDamp",limbs,far),
                    .pine:wet("pineDamp",looks[.pine]!.whole,kit.pipeline("sceneVertex","pineDampFarSolidPixel"),clean:false)]
        (white,bare) = (try wet("oakWhite",limbs,far),try wet("oakBare",limbs,far))
        let skin = try dry("cherry")
        plain = [.oak:try dry("oak",far:true),.pine:try dry("pine",far:true),.birch:try dry("birch"),.cherry:skin,.beech:skin]
        textures = try [22:kit.texture("PinePlates"),23:kit.texture("PineForm"),
                        24:kit.texture("PinePaper"),25:kit.texture("PinePaperForm")]
        needles = try NeedleModel(kit)
    }
    /// Nothing for an oak: the renderer has its own.
    subscript(_ kind: TreeKind) -> Look? {looks[kind]}
}

/// The needles of one pine on the graphics card.
struct NeedleMesh {
    /// Shoots in one piece of the crown, drawn or left out together.
    static let batch = 40
    struct Piece {
        let first, count, limb: Int
        let centre, half: SIMD3<Float>
    }
    let pieces: [Piece]
    let records, wind: MTLBuffer
    var buffers: [MTLBuffer] {[records,wind]}

    init?(_ device: MTLDevice, _ grove: Grove) throws {
        guard !grove.tufts.isEmpty else {return nil}
        let list = Self.lit(grove.tufts,sun:grove.bark.sun)
        var pieces = [Piece](), first = 0
        for (limb,end) in grove.tuftEnds.enumerated() {
            while first < end {
                let next = min(end,first+Self.batch)
                var low = SIMD3<Float>(repeating:.infinity), high = -low
                for one in list[first..<next] {
                    low = simd_min(low,one.middle-one.reach)
                    high = simd_max(high,one.middle+one.reach)
                }
                // The branch in the strongest gust, then the shoot upon it.
                pieces.append(Piece(first:first,count:next-first,limb:limb,centre:(low+high)*0.5,half:(high-low)*0.5+OakBreeze.extent+0.03))
                first = next
            }
        }
        self.pieces = pieces
        guard let a = device.makeBuffer(bytes:list,length:list.count*MemoryLayout<Tuft>.stride),
              let b = device.makeBuffer(bytes:grove.tuftWind,length:list.count*MemoryLayout<OakBreeze.Weight>.stride)
        else {throw Renderer.Failure.noBuffer}
        a.label = "Needles"
        b.label = "Needle wind"
        (records,wind) = (a,b)
    }

    /// How much of the sun and the sky reaches each shoot through the others, as LeafMesh has it for leaves.
    static func lit(_ tufts: [Tuft], sun: (Float) -> SIMD3<Float> = {_ in OakSun.direction}) -> [Tuft] {
        typealias V = SIMD3<Float>
        let edge: Float = 0.12
        var cells = [SIMD3<Int32>:Float](minimumCapacity:tufts.count)
        func cell(_ p: V) -> SIMD3<Int32> {SIMD3<Int32>((p/edge).rounded(.down))}
        for one in tufts {cells[cell(one.middle),default:0] += 0.34}
        func through(_ from: V, _ way: V, _ steps: Int, _ dim: Float) -> Float {
            var sum: Float = 0
            for k in 1...steps {sum += cells[cell(from+way*(edge*(Float(k)+0.2)))] ?? 0}
            return exp(-dim*sum)
        }
        let sky = [V(0,1,0),V(0.8,0.6,0),V(-0.4,0.6,0.69),V(-0.4,0.6,-0.69)]
        return tufts.map { one in
            var one = one
            let old = Tuft.open(one.light), at = one.middle
            one.light = Tuft.pack(through(at,sun(at.y),14,0.8),
                                  sky.reduce(0) {$0+through(at,$1,6,0.7)}/Float(sky.count),old.z,old.w)
            return one
        }
    }
}

/// Draws the needles of a tree. Each is a leaf-shaped sliver that turns to the eye. Further off there are
/// fewer of them and each is wider, one by one and without a step, so that no level is seen to change.
final class NeedleModel {
    private struct Level {
        let pipeline: MTLRenderPipelineState
        /// Nearer than this the next finer level is drawn.
        let from: Float
        let slots, corners, each, most: Int
        let order: MTLBuffer
    }
    private let levels: [Level]
    private let shadow, layer: Level
    /// Out of the object and mesh stages, where each shoot finds its own level.
    private let clusters: MTLRenderPipelineState?
    private let tasks: ClusterTasks?
    var pipelines: [MTLRenderPipelineState] {[levels[0],levels[1],shadow].map(\.pipeline)+(clusters.map {[$0]} ?? [])}
    var buffers: [MTLBuffer] {(levels+[shadow,layer]).map(\.order)}
    /// The furthest shoot that throws a shadow of its own.
    private static let throwing: Float = 2.6

    init(_ kit: SceneKit) throws {
        func level(_ pipeline: MTLRenderPipelineState, _ from: Float, _ slots: Int, _ shape: [UInt16]) throws -> Level {
            let corners = Int(shape.max()!)+1, each = slots*corners, most = min(256,65535/each)
            let list = (0..<most*slots).flatMap {slot in shape.map {UInt16(slot*corners)+$0}}
            return Level(pipeline:pipeline,from:from,slots:slots,corners:each,each:slots*shape.count,most:most,order:try kit.buffer(list,"Needle corners"))
        }
        let bent: [UInt16] = [0,1,2,1,3,2,2,3,4,3,5,4], plain: [UInt16] = [0,1,2,1,3,2]
        let near = try kit.pipeline("needleNearVertex","needlePixel"), far = try kit.pipeline("needleFarVertex","needlePixel")
        tasks = kit.tasks
        clusters = try kit.clusters("needles","needleObject","needleMesh","needlePixel")
        // The slots are the needles that needlesAt in Pine.h asks for at the near end of each level, and the shoot.
        levels = [try level(near,0,113,bent),try level(far,2.2,106,plain),try level(far,3.6,65,plain),
                  try level(far,6,39,plain),try level(far,10,21,plain),try level(far,17,11,plain)]
        shadow = try level(try kit.pipeline("needleShadowVertex"),0,34,plain)
        layer = try level(shadow.pipeline,0,10,plain)
    }

    private func gap(_ piece: NeedleMesh.Piece, _ foot: SIMD3<Float>, _ eye: SIMD3<Float>) -> Float {
        simd_length(simd_max(abs(piece.centre+foot-eye)-piece.half,.zero))
    }
    private func send(_ e: some ForestDrawing, _ needles: NeedleMesh, _ level: Level, _ list: [NeedleMesh.Piece]) {
        var i = 0
        while i < list.count {
            let first = list[i].first
            var count = list[i].count
            i += 1
            while i < list.count && list[i].first == first+count && count+list[i].count <= level.most {
                count += list[i].count
                i += 1
            }
            e.indexed(level.order,count:count*level.each,type:.uint16,offset:0,base:first*level.corners)
        }
    }

    /// `then` is set again afterwards, as in FoliageModel.
    func draw(_ e: some ForestDrawing, _ needles: NeedleMesh, place: Placement, volume: ClipVolume?, without gone: [Int],
              eye: SIMD3<Float>, post: TrunkPost, then: MTLRenderPipelineState) {
        let foot = SIMD3(place.origin.x,place.origin.y,place.origin.z)
        var place = place
        if let clusters, let tasks {
            // Runs of pieces side by side, for the chip asks for each shoot by itself.
            let list = needles.pieces.filter {piece in (volume?.touches(piece.centre+foot,piece.half,line:place.grow.x) ?? true) && !gone.contains(piece.limb)}
            var i = 0
            tasks.add(post.within(place))
            while i < list.count {
                let first = list[i].first
                var count = 0
                while i < list.count && list[i].first == first+count {(count,i) = (count+list[i].count,i+1)}
                tasks.add(first:first,count:count)
            }
            if let batch = tasks.batch() {
                e.pipeline(clusters)
                e.clusters(needles.records,batch,wind:needles.wind,threads:48)
            }
            e.pipeline(then)
            return
        }
        var groups = [[NeedleMesh.Piece]](repeating:[],count:levels.count)
        for piece in needles.pieces {
            if let volume, !volume.touches(piece.centre+foot,piece.half,line:place.grow.x) || gone.contains(piece.limb) {continue}
            let far = gap(piece,foot,volume?.home(eye,place.grow.x,at:piece.centre.y+foot.y) ?? eye)
            groups[levels.lastIndex {far >= $0.from} ?? 0].append(piece)
        }
        for (level,list) in zip(levels,groups) where !list.isEmpty {
            e.pipeline(level.pipeline)
            place.part.w = UInt32(level.slots)
            e.mesh(needles.records,offset:0,place:place,wind:needles.wind)
            send(e,needles,level,list)
        }
        e.pipeline(then)
    }

    /// For one layer of the crown's shade, as FoliageModel has it.
    func veil(_ e: some ForestDrawing, _ needles: NeedleMesh, place: Placement, volume: ClipVolume, without gone: [Int],
              with pipeline: MTLRenderPipelineState) {
        let foot = SIMD3(place.origin.x,place.origin.y,place.origin.z)
        let list = needles.pieces.filter {volume.touches($0.centre+foot,$0.half) && !gone.contains($0.limb)}
        guard !list.isEmpty else {return}
        var place = place
        place.part.w = UInt32(layer.slots)
        e.pipeline(pipeline)
        e.mesh(needles.records,offset:0,place:place,wind:needles.wind)
        send(e,needles,layer,list)
    }

    func shade(_ e: some ForestDrawing, _ needles: NeedleMesh, place: Placement, volume: ClipVolume?, without gone: [Int],
               eye: SIMD3<Float>, then: MTLRenderPipelineState) {
        let foot = SIMD3(place.origin.x,place.origin.y,place.origin.z)
        let list = needles.pieces.filter { piece in
            if let volume, !volume.touches(piece.centre+foot,piece.half,line:place.grow.x) || gone.contains(piece.limb) {return false}
            return gap(piece,foot,volume?.home(eye,place.grow.x,at:piece.centre.y+foot.y) ?? eye) < Self.throwing
        }
        guard !list.isEmpty else {return}
        var place = place
        place.part.w = UInt32(shadow.slots)
        e.pipeline(shadow.pipeline)
        e.mesh(needles.records,offset:0,place:place,wind:needles.wind)
        send(e,needles,shadow,list)
        e.pipeline(then)
    }
}
