import MetalKit

/// The leaves of one tree on the graphics card: a short record for each and the light that the
/// crown lets through to it. Records that grow together are drawn together.
struct LeafMesh {
    /// Records in one piece of the crown.
    static let batch = 64
    struct Piece {
        let first, count: Int
        let bounds: SectionBounds
    }
    let pieces: [Piece]
    let records, wind: MTLBuffer
    var buffers: [MTLBuffer] {[records,wind]}

    init(_ device: MTLDevice, _ grove: Grove) throws {
        let list = Self.lit(grove.leaves.vertices)
        // The longest blade, then branch and blade in the strongest gust, then the hang when wet.
        let allowance = OakBreeze.extent+0.19
        var pieces = [Piece](), first = 0
        for (limb,end) in (grove.limbRanges.map(\.leaves)+[list.count]).enumerated() {
            while first < end {
                let next = min(end,first+Self.batch)
                let points = OakMesh(vertices:Array(list[first..<next]),indices:(0..<UInt32(next-first)).map {$0})
                pieces.append(Piece(first:first,count:next-first,
                                    bounds:SectionBounds(points,0..<(next-first),allowance:allowance,
                                                         limb:limb<grove.limbRanges.count ? limb : -1)))
                first = next
            }
        }
        self.pieces = pieces
        // The outlines go in front, as one draw takes one buffer. Leaves.h skips them.
        let shapes = stride(from:0,to:LeafShape.table.count,by:3).map { i -> OakVertex in
            var v = OakVertex(.zero,.zero,.zero)
            (v.position,v.normal,v.uvAux) = (LeafShape.table[i],LeafShape.table[i+1],LeafShape.table[i+2])
            return v
        }
        let all = shapes+list
        guard let a = device.makeBuffer(bytes:all,length:all.count*MemoryLayout<OakVertex>.stride),
              let b = device.makeBuffer(bytes:grove.leafWind,length:grove.leafWind.count*MemoryLayout<OakBreeze.Weight>.stride)
        else {throw Renderer.Failure.noBuffer}
        a.label = "Leaves"
        b.label = "Leaf wind"
        (records,wind) = (a,b)
    }

    /// The sun stands still, so the way of its light through the crown is worked out once: how
    /// thick the leaves stand in each cube of a fifth of a metre, and how many cubes the ray to
    /// each leaf passes. The same goes for the sky, along a few rays.
    static func lit(_ vertices: [OakVertex]) -> [OakVertex] {
        typealias V = SIMD3<Float>
        let edge: Float = 0.2
        var low = V(repeating:.infinity), high = -low
        for v in vertices {
            let p = V(v.position.x,v.position.y,v.position.z)
            low = simd_min(low,p)
            high = simd_max(high,p)
        }
        low -= edge
        let span = (high-low)/edge, nx = Int(span.x)+2, ny = Int(span.y)+2, nz = Int(span.z)+2
        var thick = [Float](repeating:0,count:nx*ny*nz)
        func place(_ p: V) -> Int {
            let q = (p-low)/edge
            let x = Int(q.x), y = Int(q.y), z = Int(q.z)
            return q.x<0 || q.y<0 || q.z<0 || x>=nx || y>=ny || z>=nz ? -1 : (y*nz+z)*nx+x
        }
        var list = vertices.map {LeafRecord($0)}
        let middles = list.map {$0.anchor+$0.pose.act(V(0,$0.length*0.5,0))}
        for (leaf,middle) in zip(list,middles) where leaf.cell<LeafRecord.shoot {
            let i = place(middle)
            // Blades lie at all angles, so about half of the area stands in the way.
            if i>=0 {thick[i] += 0.21*leaf.length*leaf.length/(edge*edge)}
        }
        func through(_ from: V, _ way: V, _ steps: Int) -> Float {
            var sum: Float = 0
            for k in 0..<steps {
                let i = place(from+way*(0.13+edge*Float(k)))
                if i>=0 {sum += thick[i]}
            }
            return exp(-sum)
        }
        let sky = [V(0,1,0),V(0.8,0.6,0),V(-0.4,0.6,0.69),V(-0.4,0.6,-0.69)]
        for i in list.indices {
            list[i].sun = through(middles[i],OakSun.direction,16)
            list[i].sky = sky.reduce(0) {$0+through(middles[i],$1,7)}/Float(sky.count)
        }
        return list.map(\.vertex)
    }
}

/// Draws the leaves of a tree.
final class FoliageModel: ScenePart {
    /// Three ways to unfold a record: folded and curled along its outline, folded only, and flat.
    /// Each lets go of what can no longer be seen before the next takes over.
    private struct Level {
        let pipeline: MTLRenderPipelineState
        let corners: Int
        let order: MTLBuffer
        let each: Int
    }
    private static let most = 1024
    private let levels: [Level]
    let textures: [Int:MTLTexture]
    var pipelines: [MTLRenderPipelineState] {levels.map(\.pipeline)}
    var buffers: [MTLBuffer] {levels.map(\.order)}

    init(_ kit: SceneKit) throws {
        func order(_ corners: Int, _ triangles: [UInt16]) throws -> MTLBuffer {
            try kit.buffer((0..<Self.most).flatMap {leaf in triangles.map {UInt16(leaf*corners)+$0}},"Leaf corners")
        }
        let strip = (0..<4).flatMap { row -> [UInt16] in
            let a = UInt16(row*3)
            return [a,a+1,a+3,a+3,a+1,a+4,a+1,a+2,a+4,a+4,a+2,a+5]
        }
        let near = try order(16,strip), middle = try order(6,Array(strip[0..<12])), far = try order(4,[0,1,2,2,1,3])
        levels = [Level(pipeline:try kit.pipeline("leafNearVertex","leafNearPixel"),corners:16,order:near,each:48),
                  Level(pipeline:try kit.pipeline("leafMiddleVertex","leafFarPixel"),corners:6,order:middle,each:12),
                  Level(pipeline:try kit.pipeline("leafFarVertex","leafFarPixel"),corners:4,order:far,each:6)]
        textures = [10:try kit.texture("LeafColour"),11:try kit.texture("LeafRelief")]
    }

    /// `colour` is the pipeline of the solid things. It is set before this and expected after it.
    func draw(_ e: some ForestDrawing, _ leaves: LeafMesh, place: Placement, volume: ClipVolume?, without gone: [Int],
              eye: SIMD3<Float>, colour: MTLRenderPipelineState) {
        let foot = SIMD3(place.origin.x,place.origin.y,place.origin.z)
        var groups: [[(first: Int, count: Int, far: Float)]] = [[],[],[]]
        for piece in leaves.pieces {
            let box = piece.bounds
            if let volume, !volume.touches(box,at:foot) || (box.limb>=0 && gone.contains(box.limb)) {continue}
            // From the nearest that a leaf of this piece can be.
            let gap = simd_length(simd_max(abs(box.centre+foot-eye)-box.half+0.2,.zero))
            let level = gap<LeafLevels.near ? 0 : gap<LeafLevels.middle ? 1 : 2
            groups[level].append((piece.first,piece.count,gap))
        }
        // Near leaves hide the most, so the nearest go first.
        groups[0].sort {$0.far<$1.far}
        for (level,list) in zip(levels,groups) where !list.isEmpty {
            e.pipeline(level.pipeline)
            e.mesh(leaves.records,offset:0,place:place,wind:leaves.wind)
            var i = 0
            while i<list.count {
                let first = list[i].first
                var count = list[i].count
                i += 1
                while i<list.count && list[i].first==first+count && count+list[i].count<=Self.most {
                    count += list[i].count
                    i += 1
                }
                e.indexed(level.order,count:count*level.each,type:.uint16,offset:0,base:first*level.corners)
            }
        }
        e.pipeline(colour)
    }
}

/// Where one level of detail gives way to the next, in metres. Leaves.h fades by the same numbers.
enum LeafLevels {
    static let near: Float = 2.6, middle: Float = 6
}
