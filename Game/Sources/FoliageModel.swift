import MetalKit

/// The leaves of one tree on the graphics card: a short record for each and the light that the
/// crown lets through to it. Records that grow together are drawn together.
struct LeafMesh {
    /// Records in one piece of the crown.
    static let batch = 64
    struct Piece {
        /// Its records in each class: first those that are there as far as one sees, last those that go first.
        /// Each class lies in the list by itself, so pieces side by side are one draw at any distance.
        var parts: [(first: Int, count: Int)]
        let bounds: SectionBounds
    }
    let pieces: [Piece]
    /// Where the trunk ends, which hides what stands behind it.
    let top: Float
    let records, wind: MTLBuffer
    var buffers: [MTLBuffer] {[records,wind]}
    /// When each record goes in autumn, -1 for a shoot, which stays. In each part of a piece the ones that stay
    /// longest come first, so a thin crown is a short list. leafTurn in Leaves.h has the same sum.
    private let kept: [Float]
    static func turn(_ leaf: LeafRecord) -> Float {
        let v = leaf.own*5.31+leaf.chance*9.73
        return leaf.cell >= LeafRecord.shoot ? -1 : v-floor(v)
    }
    /// How many of a part there are to draw when so much of the crown is in leaf.
    func there(_ part: (first: Int, count: Int), dress: SIMD4<Float>) -> Int {
        let leaf = dress.x
        if leaf >= 1 || part.count == 0 {return part.count}
        // Those that hold on through the winter are the first of all.
        let most = max(0.04,leaf*(dress.z > 0 ? 1.41 : 1.08)+0.01)
        var low = 0, high = part.count
        while low < high {
            let middle = (low+high)/2
            if kept[part.first+middle] <= most {low = middle+1} else {high = middle}
        }
        return low
    }

    init(_ device: MTLDevice, _ grove: Grove) throws {
        var grown = Self.lit(grove.leaves.vertices,sun:grove.bark.sun)
        let total = grown.count
        top = grove.bark.course.length-0.3
        // The longest blade, grown as it is far away (leafGain in Leaves.h), then branch and blade in the strongest gust.
        let allowance = OakBreeze.extent+0.27
        var pieces = [Piece](), first = 0, stays = false, turn = 0
        for (limb,end) in (grove.limbRanges.map(\.leaves)+[total]).enumerated() {
            while first < end {
                let next = min(end,first+Self.batch)
                let points = OakMesh(vertices:Array(grown[first..<next]),indices:(0..<UInt32(next-first)).map {$0})
                // Every other leaf stays. The rest, and the shoots, get one slot after the other, so that
                // neighbours go at different distances.
                for i in first..<next {
                    let isLeaf = Int(grown[i].position.w) < LeafRecord.shoot
                    if isLeaf {stays.toggle()}
                    if isLeaf && stays {continue}
                    turn = (turn+3)%LeafRecord.slots
                    // A shoot is thinner than half a pixel at 16 m, so it takes one of the first slots.
                    grown[i].position.w += Float(LeafRecord.slot*(isLeaf ? turn+1 : turn/2+1))
                }
                pieces.append(Piece(parts:[(first,next-first)],
                                    bounds:SectionBounds(points,0..<(next-first),allowance:allowance,
                                                         limb:limb<grove.limbRanges.count ? limb : -1)))
                first = next
            }
        }
        var list = [OakVertex](), sway = [OakBreeze.Weight]()
        list.reserveCapacity(total)
        sway.reserveCapacity(total)
        let spans = pieces.map {$0.parts[0]}, turns = grown.map {vertex -> Float in
            var plain = vertex
            plain.position.w = Float(Int(vertex.position.w)%LeafRecord.slot)
            return Self.turn(LeafRecord(plain))
        }
        var goes = [Float]()
        goes.reserveCapacity(total)
        for k in pieces.indices {pieces[k].parts = []}
        for part in 0...LeafLevels.thinned.count {
            for (k,span) in spans.enumerated() {
                let from = list.count
                for i in (span.first..<(span.first+span.count)).sorted(by:{turns[$0] < turns[$1]}) {
                    let slot = Int(grown[i].position.w)/LeafRecord.slot
                    // The number of distances that it does not live to see, counted from the last.
                    let own = slot == 0 ? 0 : LeafLevels.thinned.filter {$0.slot >= slot}.count
                    if own == part {
                        list.append(grown[i])
                        sway.append(grove.leafWind[i])
                        goes.append(turns[i])
                    }
                }
                pieces[k].parts.append((from,list.count-from))
            }
        }
        self.pieces = pieces
        kept = goes
        // The outlines go in front, as one draw takes one buffer. Leaves.h skips them.
        let table = grove.bark.course.kind.rawValue >= TreeKind.birch.rawValue ? BirchLeaf.table+BirchLeaf.outlines : LeafShape.table+LeafShape.outlines
        let shapes = stride(from:0,to:table.count,by:3).map { i -> OakVertex in
            var v = OakVertex(.zero,.zero,.zero)
            (v.position,v.normal,v.uvAux) = (table[i],table[i+1],table[i+2])
            return v
        }
        let all = shapes+list
        guard let a = device.makeBuffer(bytes:all,length:all.count*MemoryLayout<OakVertex>.stride),
              let b = device.makeBuffer(bytes:sway,length:sway.count*MemoryLayout<OakBreeze.Weight>.stride)
        else {throw Renderer.Failure.noBuffer}
        a.label = "Leaves"
        b.label = "Leaf wind"
        (records,wind) = (a,b)
    }

    /// The way of the light through the crown is worked out once, for each leaf with the sun of the hour at which
    /// the squirrel comes by: how
    /// thick the leaves stand in each cube of a fifth of a metre, and how many cubes the ray to
    /// each leaf passes. The same goes for the sky, along a few rays.
    static func lit(_ vertices: [OakVertex], sun: (Float) -> SIMD3<Float> = {_ in OakSun.direction}) -> [OakVertex] {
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
        // Light also comes on from leaf to leaf, so it fades more slowly than the bare shade would.
        func through(_ from: V, _ way: V, _ steps: Int, _ dim: Float) -> Float {
            var sum: Float = 0
            for k in 0..<steps {
                let i = place(from+way*(0.13+edge*Float(k)))
                if i>=0 {sum += thick[i]}
            }
            return exp(-dim*sum)
        }
        let sky = [V(0,1,0),V(0.8,0.6,0),V(-0.4,0.6,0.69),V(-0.4,0.6,-0.69)]
        for i in list.indices {
            list[i].sun = through(middles[i],sun(middles[i].y),16,0.55)
            list[i].sky = sky.reduce(0) {$0+through(middles[i],$1,7,0.6)}/Float(sky.count)
        }
        return list.map(\.vertex)
    }
}

/// Draws the leaves of a tree.
final class FoliageModel: ScenePart {
    /// Ways to unfold a record: bent along its outline, folded only with the light of a near leaf, the same
    /// with less light, and flat. Each lets go of what can no longer be seen before the next takes over.
    private struct Level {
        let pipeline: MTLRenderPipelineState
        let corners: Int
        let order: MTLBuffer
        let each: Int
    }
    private static let most = 1024
    private let levels: [Level]
    /// Cut to the outline with triangles alone: 18 lines of two corners.
    private let shadow: Level
    /// The same with every other line left out, for leaves whose shadow is only a few points of the map.
    private let shadowFar, shadowLast: Level
    /// Out of the object and mesh stages, with the light of a near leaf and with less of it, then both with the maps of
    /// the birch. There each leaf finds its own shape.
    private let clusters: [MTLRenderPipelineState]
    private let tasks: ClusterTasks?
    let textures: [Int:MTLTexture]
    /// The same four ways with the maps of the birch.
    private let birch: [MTLRenderPipelineState]
    var pipelines: [MTLRenderPipelineState] {(levels+[shadow]).map(\.pipeline)+birch+clusters}
    var buffers: [MTLBuffer] {(levels+[shadow,shadowFar,shadowLast]).map(\.order)}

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
                  Level(pipeline:try kit.pipeline("leafMiddleVertex","leafNearPixel"),corners:6,order:middle,each:12),
                  Level(pipeline:try kit.pipeline("leafMiddleVertex","leafFarPixel"),corners:6,order:middle,each:12),
                  Level(pipeline:try kit.pipeline("leafFarVertex","leafFarPixel"),corners:4,order:far,each:6)]
        birch = try [kit.pipeline("leafNearVertex","birchNearPixel"),kit.pipeline("leafMiddleVertex","birchNearPixel"),
                     kit.pipeline("leafMiddleVertex","birchFarPixel"),
                     kit.pipeline("leafFarVertex","birchFarPixel")]
        tasks = kit.tasks
        clusters = try ["leafNearPixel","leafFarPixel","birchNearPixel","birchFarPixel"].compactMap {try kit.clusters("leaves","leafObject","leafMesh",$0)}
        let outline = (0..<17).flatMap {row -> [UInt16] in [0,1,2,2,1,3].map {UInt16(row*2)+$0}}
        shadow = Level(pipeline:try kit.pipeline("leafShadowVertex"),corners:36,order:try order(36,outline),each:102)
        let rows = [0,2,4,6,8,10,12,14,16,17]
        let rough = zip(rows,rows.dropFirst()).flatMap {a,b -> [UInt16] in [a*2,a*2+1,b*2,b*2,a*2+1,b*2+1].map {UInt16($0)}}
        shadowFar = Level(pipeline:shadow.pipeline,corners:36,order:try order(36,rough),each:rough.count)
        let kite = [0,5,11,17], last = zip(kite,kite.dropFirst()).flatMap {a,b -> [UInt16] in [a*2,a*2+1,b*2,b*2,a*2+1,b*2+1].map {UInt16($0)}}
        shadowLast = Level(pipeline:shadow.pipeline,corners:36,order:try order(36,last),each:last.count)
        textures = [10:try kit.texture("LeafColour"),11:try kit.texture("LeafRelief")]
    }

    /// `colour` is the pipeline of the solid things. It is set before this and expected after it.
    func draw(_ e: some ForestDrawing, _ leaves: LeafMesh, place: Placement, volume: ClipVolume?, without gone: [Int],
              eye: SIMD3<Float>, post: TrunkPost, colour: MTLRenderPipelineState) {
        let foot = SIMD3(place.origin.x,place.origin.y,place.origin.z)
        let classes = LeafLevels.thinned.count+1
        let shift = Float(place.part.z)*0.01
        // For each level the runs of each class, in the order of the list.
        var groups = Array(repeating:Array(repeating:[(first: Int, count: Int, far: Float)](),count:classes),count:levels.count)
        for piece in leaves.pieces {
            let box = piece.bounds
            if let volume, !volume.touches(box,at:foot,line:place.grow.x) || (box.limb>=0 && gone.contains(box.limb))
                || (place.origin.w>=1 && Self.hidden(box,from:eye,foot:foot,top:leaves.top,volume,place.grow.x)) {continue}
            let eye = volume?.home(eye,place.grow.x,at:box.centre.y+foot.y) ?? eye
            // From the nearest that a leaf of this piece can be.
            let gap = simd_length(simd_max(abs(box.centre+foot-eye)-box.half+0.2,.zero))+shift
            let level = gap<LeafLevels.near ? 0 : gap<LeafLevels.close ? 1 : gap<LeafLevels.middle ? 2 : 3
            let left = classes-LeafLevels.thinned.filter {gap >= $0.from}.count
            for part in 0..<left {
                let count = leaves.there(piece.parts[part],dress:place.dress)
                if count>0 {groups[level][part].append((piece.parts[part].first,count,gap))}
            }
        }
        if clusters.count == 4 {
            let own = place.part.y>>4 >= TreeKind.birch.rawValue ? 2 : 0
            for (i,near) in [groups[0]+groups[1],groups[2]+groups[3]].enumerated() {
                send(e,leaves,near.flatMap {$0}.sorted {$0.first < $1.first},post.within(place),clusters[own+i])
            }
            e.pipeline(colour)
            return
        }
        for (i,(level,parts)) in zip(levels,groups).enumerated() {
            send(e,leaves,level,parts.flatMap {$0},place,pipeline:place.part.y>>4 >= TreeKind.birch.rawValue ? birch[i] : level.pipeline)
        }
        e.pipeline(colour)
    }

    /// Whether the trunk stands before all of it. Seen from above, each corner lies beyond the axis and between
    /// the two lines that touch the trunk, which is never thinner than this. The way there keeps below its top.
    private static func hidden(_ box: SectionBounds, from eye: SIMD3<Float>, foot: SIMD3<Float>, top: Float, _ volume: ClipVolume, _ line: UInt32) -> Bool {
        if line > 0 {
            if volume.everywhere {return false}
            let there = volume.trunk(line).box(box.centre+foot,box.half)
            return there.centre.y-there.half.y > eye.y && volume.screened(there.centre,there.half,by:line,below:top+foot.y)
        }
        let eye = eye-foot
        let r = hypotf(eye.x,eye.z), thin: Float = 0.23
        guard r > thin+0.02, eye.y > 0, box.centre.y-box.half.y > eye.y, box.centre.y+box.half.y < top else {return false}
        let ahead = SIMD2(-eye.x,-eye.z)/r, slope = thin/sqrt(r*r-thin*thin)
        let to = SIMD2(box.centre.x-eye.x,box.centre.z-eye.z), half = SIMD2(box.half.x,box.half.z)
        // The nearest that a corner can come, and the furthest that it can stand to the side of the line.
        let near = simd_dot(to,ahead)-simd_dot(half,abs(ahead))
        guard near > r else {return false}
        let side = SIMD2(-ahead.y,ahead.x)
        return simd_dot(to,side-ahead*slope)+simd_dot(half,abs(side-ahead*slope)) < 0
            && simd_dot(to,-side-ahead*slope)+simd_dot(half,abs(-side-ahead*slope)) < 0
    }

    private func send(_ e: some ForestDrawing, _ leaves: LeafMesh, _ level: Level,
                      _ list: [(first: Int, count: Int, far: Float)], _ place: Placement,
                      pipeline: MTLRenderPipelineState? = nil) {
        guard !list.isEmpty else {return}
        e.pipeline(pipeline ?? level.pipeline)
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

    /// The same for the object stage, which takes a run of any length and asks for each leaf by itself.
    private func send(_ e: some ForestDrawing, _ leaves: LeafMesh, _ list: [(first: Int, count: Int, far: Float)], _ place: Placement,
                      _ pipeline: MTLRenderPipelineState) {
        guard !list.isEmpty, let tasks else {return}
        tasks.add(place)
        var i = 0
        while i < list.count {
            let first = list[i].first
            var count = list[i].count
            i += 1
            while i < list.count && list[i].first == first+count {
                count += list[i].count
                i += 1
            }
            tasks.add(first:first,count:count)
        }
        guard let batch = tasks.batch() else {return}
        e.pipeline(pipeline)
        e.clusters(leaves.records,batch,wind:leaves.wind,threads:48)
    }

    /// The leaves that hang between two distances up the light, for one layer of the crown's shade. As many of
    /// them as the picture shows from here, for a shadow belongs to what one sees. See Dapple.swift.
    func veil(_ e: some ForestDrawing, _ leaves: LeafMesh, place: Placement, volume: ClipVolume, without gone: [Int],
              eye: SIMD3<Float>, with pipeline: MTLRenderPipelineState) {
        let foot = SIMD3(place.origin.x,place.origin.y,place.origin.z)
        var list = [(first: Int, count: Int, far: Float)]()
        for piece in leaves.pieces where volume.touches(piece.bounds,at:foot,line:0) && !(piece.bounds.limb>=0 && gone.contains(piece.bounds.limb)) {
            let box = piece.bounds, gap = simd_length(simd_max(abs(box.centre+foot-eye)-box.half+0.2,.zero))
            let left = LeafLevels.thinned.count+1-LeafLevels.thinned.filter {gap >= $0.from}.count
            for part in piece.parts[0..<left] where part.count>0 {list.append((part.first,part.count,gap))}
        }
        list.sort {$0.first<$1.first}
        send(e,leaves,shadowLast,list,place,pipeline:pipeline)
    }

    /// The leaves about the eye, in the shadow map. Those that the layers of the crown's shade have are left out
    /// one by one in Leaves.h. `solid` is the pipeline of the solid things.
    func shade(_ e: some ForestDrawing, _ leaves: LeafMesh, place: Placement, volume: ClipVolume?, without gone: [Int],
               eye: SIMD3<Float>, solid: MTLRenderPipelineState) {
        let foot = SIMD3(place.origin.x,place.origin.y,place.origin.z)
        var list = [(first: Int, count: Int, far: Float)]()
        for piece in leaves.pieces {
            let box = piece.bounds
            if let volume, !volume.touches(box,at:foot,line:place.grow.x) || (box.limb>=0 && gone.contains(box.limb)) {continue}
            let eye = volume?.home(eye,place.grow.x,at:box.centre.y+foot.y) ?? eye
            let gap = simd_length(simd_max(abs(box.centre+foot-eye)-box.half+0.2,.zero))
            if gap<LeafLevels.shadow {list += piece.parts.map {($0.first,leaves.there($0,dress:place.dress),gap)}.filter {$0.1>0}}
        }
        list.sort {$0.first<$1.first}
        send(e,leaves,shadow,list.filter {$0.far < 0.7},place)
        send(e,leaves,shadowFar,list.filter {$0.far >= 0.7 && $0.far < 1.8},place)
        send(e,leaves,shadowLast,list.filter {$0.far >= 1.8},place)
        e.pipeline(solid)
    }
}

/// Where one level of detail gives way to the next, in metres. Leaves.h fades by the same numbers.
enum LeafLevels {
    /// The bent strip, then the light of a near leaf, then the fold.
    static let near: Float = 2.9, close: Float = 5, middle: Float = 10
    /// From each distance on the leaves up to that slot have gone. leaves0 in Leaves.h says when.
    static let thinned: [(from: Float, slot: Int)] = [(18,2),(22.5,5),(27,8)]
    /// The furthest leaf that throws a shadow of its own.
    static let shadow: Float = 3.6
}
