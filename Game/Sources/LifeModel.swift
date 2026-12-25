import MetalKit

/// What lives on one tree, on the graphics card.
struct LifeMesh {
    /// Leaves in one piece, drawn or left out together.
    static let batch = 64
    struct Piece {
        let first, count: Int
        let bounds: SectionBounds
        /// Where round the trunk its leaves are, and how far to both sides. Nothing on a limb.
        let angle, spread: Float
    }
    let pieces: [Piece]
    let records, wind: MTLBuffer?
    let solid, soft: GpuMesh?
    var buffers: [MTLBuffer] {[records,wind].compactMap {$0}+(solid?.buffers ?? [])+(soft?.buffers ?? [])}

    init(_ device: MTLDevice, _ grove: Grove) throws {
        #if PROFILE_SCENE || BARE_LIFE
        let life = Life(grove,bare:ProcessInfo.processInfo.environment["BARE"] == "1")
        #else
        let life = Life(grove)
        #endif
        // On the trunk a piece is a patch of bark, so that the far side of it can be left out.
        let limbs = life.leaves.filter {$0.limb >= 0}
        let trunk = life.leaves.filter {$0.limb < 0}.map {(leaf:$0,angle:atan2($0.anchor.x,$0.anchor.z))}
            .sorted {
                let a = (Int(($0.leaf.anchor.y*2).rounded(.down)),Int((($0.angle + .pi)*2).rounded(.down)),$0.leaf.anchor.y)
                let b = (Int(($1.leaf.anchor.y*2).rounded(.down)),Int((($1.angle + .pi)*2).rounded(.down)),$1.leaf.anchor.y)
                return a < b
            }
        let list = limbs+trunk.map(\.leaf)
        var pieces = [Piece](), first = 0
        while first < list.count {
            var next = first+1
            while next < list.count, next-first < Self.batch, list[next].limb == list[first].limb {next += 1}
            var points = OakMesh()
            for leaf in list[first..<next] {
                for i in 0..<18 {points.vertices.append(OakVertex(Life.corner(leaf,i),.zero,.zero))}
            }
            points.indices = (0..<UInt32(points.vertices.count)).map {$0}
            let limb = list[first].limb
            var angle: Float = 0, spread: Float = .pi
            if limb < 0 {
                let own = trunk[(first-limbs.count)..<(next-limbs.count)].map(\.angle), middle = own[own.startIndex]
                let turns = own.map {Climb.wrap($0-middle)}, low = turns.min()!, high = turns.max()!
                angle = middle+(low+high)*0.5
                spread = (high-low)*0.5+0.2
            }
            // Far away the leaves are up to a half larger. See ivyGain in Life.h.
            pieces.append(Piece(first:first,count:next-first,
                                bounds:SectionBounds(points,0..<points.indices.count,allowance:limb < 0 ? 0.045 : OakBreeze.extent+0.08,limb:limb),
                                angle:angle,spread:spread))
            first = next
        }
        self.pieces = pieces
        func buffer<T: BitwiseCopyable>(_ list: [T], _ label: String) throws -> MTLBuffer? {
            if list.isEmpty {return nil}
            guard let made = device.makeBuffer(bytes:list,length:list.count*MemoryLayout<T>.stride) else {throw Renderer.Failure.noBuffer}
            made.label = label
            return made
        }
        records = try buffer(list.map(\.vertex),"Ivy and ferns")
        wind = try buffer(list.map {$0.limb < 0 ? OakBreeze.Weight.zero : OakBreeze.stalk($0.anchor)},"Ivy wind")
        func mesh(_ growth: Life.Growth, _ label: String) throws -> GpuMesh? {
            growth.mesh.indices.isEmpty ? nil : try GpuMesh(device,growth.mesh,label:label,batchSize:256,wind:growth.wind,limbs:growth.limbEnds)
        }
        solid = try mesh(life.solid,"Stems and brackets")
        soft = try mesh(life.soft,"Skins on the bark")
    }
}

/// Draws what lives on the trees and flies between them.
final class LifeModel: ScenePart {
    private struct Level {
        let pipeline: MTLRenderPipelineState
        let corners: Int
        let order: MTLBuffer
        let each: Int
    }
    /// From here on a leaf has fewer corners, and then it is a flat card. Further than the last number nothing
    /// is drawn. Life.h has the same numbers.
    private static let near: Float = 1.6, middle: Float = 6, far: Float = 40
    private static let frondNear: Float = 12, frondMiddle: Float = 26
    /// Leaves further off throw no shadow of their own.
    private static let shade: Float = 1.9
    private static let most = 1024
    private let near, middle, far, shadow: Level
    private let growth, growthShadow, skin: MTLRenderPipelineState
    let textures: [Int:MTLTexture]
    var pipelines: [MTLRenderPipelineState] {[near,middle,far,shadow].map(\.pipeline)+[growth,growthShadow,skin]}
    var buffers: [MTLBuffer] {[near.order,middle.order,far.order,shadow.order]}

    init(_ kit: SceneKit) throws {
        func order(_ corners: Int, _ triangles: [UInt16]) throws -> MTLBuffer {
            try kit.buffer((0..<Self.most).flatMap {leaf in triangles.map {UInt16(leaf*corners)+$0}},"Ivy corners")
        }
        let sheet = (0..<5).flatMap { row -> [UInt16] in
            let a = UInt16(row*3)
            return [a,a+1,a+3,a+3,a+1,a+4,a+1,a+2,a+4,a+4,a+2,a+5]
        }
        let full = try order(18,sheet)
        near = Level(pipeline:try kit.pipeline("lifeNearVertex","lifeNearPixel"),corners:18,order:full,each:60)
        middle = Level(pipeline:try kit.pipeline("lifeMiddleVertex","lifeNearPixel"),corners:9,order:try order(9,Array(sheet[0..<24])),each:24)
        far = Level(pipeline:try kit.pipeline("lifeFarVertex","lifeFarPixel"),corners:4,order:try order(4,[0,1,2,2,1,3]),each:6)
        shadow = Level(pipeline:try kit.pipeline("lifeShadowVertex"),corners:18,order:full,each:60)
        growth = try kit.pipeline("lifeGrowthVertex","lifeGrowthPixel")
        growthShadow = try kit.pipeline("lifeGrowthShadow")
        skin = try kit.pipeline("lifeGrowthVertex","lifeSkinPixel",blended:true)
        textures = [20:try kit.texture("LifeColour"),21:try kit.texture("LifeRelief")]
    }

    /// What stands on one tree, before its bark. `colour` is the pipeline of the solid things, set before and after.
    func draw(_ e: some ForestDrawing, _ life: LifeMesh, place: Placement, volume: ClipVolume?, without gone: [Int],
              eye: SIMD3<Float>, colour: MTLRenderPipelineState) {
        guard life.records != nil || life.solid != nil else {return}
        let foot = SIMD3(place.origin.x,place.origin.y,place.origin.z)
        /// The eye as a piece at that height sees it.
        func from(_ piece: LifeMesh.Piece) -> SIMD3<Float> {
            (volume?.home(eye,place.grow.x,at:piece.bounds.centre.y+foot.y) ?? eye)-foot
        }
        if let records = life.records {
            // Those in front hide the rest, so the nearest go first.
            var levels: [[(first: Int, count: Int, gap: Float)]] = [[],[],[]]
            for piece in life.pieces where visible(piece,volume,foot,gone,place.grow.x) && faces(piece,from(piece)) {
                let gap = distance(piece,from(piece))
                // On the limbs are ferns: few of them, but a frond is long and hangs in a bow.
                let (first,second) = piece.bounds.limb >= 0 ? (Self.frondNear,Self.frondMiddle) : (Self.near,Self.middle)
                if gap < Self.far {levels[gap < first ? 0 : gap < second ? 1 : 2].append((piece.first,piece.count,gap))}
            }
            for (level,list) in zip([near,middle,far],levels) {
                send(e,level,list.sorted {$0.gap < $1.gap}.map {(first:$0.first,count:$0.count)},records,life.wind,place)
            }
        }
        if let mesh = life.solid {
            e.pipeline(growth)
            mesh.draw(e,place:place,volume:volume,without:gone)
        }
        e.pipeline(colour)
    }
    /// Holes, seeps and the shade under the ivy, over the bark.
    func skins(_ e: some ForestDrawing, _ life: LifeMesh, place: Placement, volume: ClipVolume?, without gone: [Int],
               colour: MTLRenderPipelineState) {
        guard let mesh = life.soft else {return}
        e.pipeline(skin)
        mesh.draw(e,place:place,volume:volume,without:gone)
        e.pipeline(colour)
    }
    func shade(_ e: some ForestDrawing, _ life: LifeMesh, place: Placement, volume: ClipVolume?, without gone: [Int],
               eye: SIMD3<Float>, solid: MTLRenderPipelineState) {
        guard life.records != nil || life.solid != nil else {return}
        let foot = SIMD3(place.origin.x,place.origin.y,place.origin.z)
        /// The eye as a piece at that height sees it.
        func from(_ piece: LifeMesh.Piece) -> SIMD3<Float> {
            (volume?.home(eye,place.grow.x,at:piece.bounds.centre.y+foot.y) ?? eye)-foot
        }
        if let records = life.records {
            let list = life.pieces.filter {visible($0,volume,foot,gone,place.grow.x) && distance($0,from($0)) < Self.shade && faces($0,from($0))}.map {(first:$0.first,count:$0.count)}
            send(e,shadow,list,records,life.wind,place)
        }
        if let mesh = life.solid {
            e.pipeline(growthShadow)
            mesh.draw(e,place:place,volume:volume,without:gone)
        }
        e.pipeline(solid)
    }
    private func visible(_ piece: LifeMesh.Piece, _ volume: ClipVolume?, _ foot: SIMD3<Float>, _ gone: [Int], _ line: UInt32) -> Bool {
        if piece.bounds.limb >= 0 && gone.contains(piece.bounds.limb) {return false}
        return volume?.touches(piece.bounds,at:foot,line:line) ?? true
    }
    private func distance(_ piece: LifeMesh.Piece, _ from: SIMD3<Float>) -> Float {
        simd_length(simd_max(abs(piece.bounds.centre-from)-piece.bounds.half,.zero))
    }
    /// Beyond the edge of the trunk its own wood hides the leaves. The trunk is never thinner than this.
    private func faces(_ piece: LifeMesh.Piece, _ from: SIMD3<Float>) -> Bool {
        let r = hypotf(from.x,from.z)
        guard piece.spread < .pi else {return true}
        // Far up a trunk that bends away, what stands out from the bark shows a little further round.
        let turn = max(0,abs(Climb.wrap(piece.angle-atan2(from.x,from.z)))-piece.spread)
        if TrunkLine.on && (r*cos(turn)-0.23)/max(0.1,abs(piece.bounds.centre.y-from.y)) > -0.11 {return true}
        return abs(Climb.wrap(piece.angle-atan2(from.x,from.z))) < acos(min(1,0.23/max(0.23,r)))+acos(0.23/0.37)+piece.spread
    }
    private func send(_ e: some ForestDrawing, _ level: Level, _ list: [(first: Int, count: Int)],
                      _ records: MTLBuffer, _ wind: MTLBuffer?, _ place: Placement) {
        guard !list.isEmpty else {return}
        e.pipeline(level.pipeline)
        e.mesh(records,offset:0,place:place,wind:wind)
        var i = 0
        while i < list.count {
            let first = list[i].first
            var count = list[i].count
            i += 1
            while i < list.count && list[i].first == first+count && count+list[i].count <= Self.most {
                count += list[i].count
                i += 1
            }
            e.indexed(level.order,count:count*level.each,type:.uint16,offset:0,base:first*level.corners)
        }
    }
}
