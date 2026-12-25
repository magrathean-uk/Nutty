import MetalKit
import simd

/// The outline of a trunk. The rough mesh of a trunk has a row every 21.7 mm, and its relief is as soft as a cushion.
/// Seen square that does not matter, for the pixels feign the cracks. Against the light it is a line cut with a
/// knife. So where the bark turns away from the eye a strip of fine mesh lies over it, with every plate and crack in
/// its true shape. Rim.h has the shape. Here it is said which rows are drawn and how finely.
enum Rim {
    /// NUTTY_RIM=0 leaves the strips out, to see what they do.
    static let on = ProcessInfo.processInfo.environment["NUTTY_RIM"] != "0"
    /// NUTTY_RIM=bare draws the strips without what stands off them.
    static let grows = ProcessInfo.processInfo.environment["NUTTY_RIM"] != "bare"
    /// How far the rough mesh sinks under the strip, in metres. rimRoom in Rim.h.
    static let room: Float = 0.032
    /// The finest strip goes so many metres from the eye, each further one twice as far, and none beyond the last.
    static let near: Float = 0.45, last: Float = 6, steps = 7
    static func end(_ step: Int) -> Float {step == steps-1 ? .infinity : near*Float(1<<step)}
    /// Rows of corners in one band. A band of the finest strip is as high as one row of the rough mesh.
    static let rows = 16
}

/// What the strips of one tree need: how free each corner of its rough mesh is. The numbers lie behind the corners.
struct RimStrip {
    let corners: UInt32
    let base: Float
    init(bark: Bark, top: Int, count: Int, into buffer: MTLBuffer) {
        base = bark.grid.base
        guard Rim.on else {corners = 0;return}
        corners = UInt32(count)
        let columns = Grove.trunkColumns+1, course = bark.course, boughs = course.boughs, low = base
        nonisolated(unsafe) let out = (buffer.contents()+count*MemoryLayout<TrunkVertex>.stride).bindMemory(to:UInt8.self,capacity:count)
        DispatchQueue.concurrentPerform(iterations:count/columns) { j in
            let y = Float(j)/TrunkGrid.perMetre+low
            // The last hand below a torn top is a thing of its own.
            func ease(_ a: Float, _ b: Float, _ x: Float) -> Float {let t = min(1,max(0,(x-a)/(b-a)));return t*t*(3-2*t)}
            let end = course.top == .broken ? 1-ease(Float(top)-16,Float(top)-8,Float(j)) : 1
            let near = boughs.filter {abs($0.height-y) < $0.radius*2.6+0.05}
            for k in 0..<columns {
                let a = (Float(k)/Float(columns-1)-0.5)*2*Float.pi
                var free = end
                for limb in near {
                    // The foot of a limb lies flat on the bark as it is, and is its own rim there.
                    let across = 2*sin((a-limb.angle)*0.5)/limb.halfWidth, up = (y-limb.height)/limb.radius
                    free *= ease(1.02,1.75,(across*across+up*up).squareRoot())
                }
                out[j*columns+k] = UInt8(free*255)
            }
        }
    }
}

/// The rings that one may look at from near by, each with the next one as a piece of the limb.
struct RimLimbs {
    private struct Piece {let centre, half: SIMD3<Float>, first, sides, limb: Int}
    private let pieces: [Piece]
    /// From limbNear and limbLast in Rim.h.
    private static let near: Float = 0.9, last: Float = 2.6
    init(_ grove: Grove) {
        guard Rim.on else {pieces = [];return}
        var list = [Piece]()
        for stem in grove.stems {
            for j in 0..<stem.rings-1 {
                let from = stem.first+j*(stem.sides+1), ring = grove.wood.vertices[from..<from+2*(stem.sides+1)]
                // What is no thicker than two fingers keeps its round rim.
                guard ring.first!.uvAux.z > 0.02, ring.first!.position.w < 1.05 else {continue}
                var low = SIMD3<Float>(repeating:.infinity), high = -low
                for v in ring {
                    let p = SIMD3(v.position.x,v.position.y,v.position.z)
                    (low,high) = (simd_min(low,p),simd_max(high,p))
                }
                guard simd_length(high-low) > 0.03 else {continue}
                list.append(Piece(centre:(low+high)*0.5,half:(high-low)*0.5+OakBreeze.extent+0.02,first:from,sides:stem.sides,limb:stem.limb))
            }
        }
        pieces = list
    }
    /// Runs of rings to draw, finer ones and others.
    func seen(_ volume: ClipVolume?, _ foot: SIMD3<Float>, _ line: UInt32, without gone: [Int]) -> [(first: Int, sides: Int, count: Int, fine: Bool)] {
        guard let volume else {return []}
        var runs = [(first: Int, sides: Int, count: Int, fine: Bool)]()
        for piece in pieces where !gone.contains(piece.limb) {
            let far = volume.distance(piece.centre+foot,piece.half,line:line)
            guard far < Self.last, volume.touches(piece.centre+foot,piece.half,line:line) else {continue}
            let fine = far < Self.near
            if let on = runs.last, on.fine == fine, on.sides == piece.sides, on.first+on.count*(on.sides+1) == piece.first {runs[runs.count-1].count += 1}
            else {runs.append((piece.first,piece.sides,1,fine))}
        }
        return runs
    }
}

final class RimModel: ScenePart {
    /// `dry` is for a day without rain, snow, frost and moon, and `damp` for the trunk in any other, as in KindModel.
    private struct Look {let open, whole, limb, dry, dryLimb: MTLRenderPipelineState, damp: MTLRenderPipelineState?}
    private let looks: [TreeKind:Look]
    /// Two triangles for each step across and up, for 32 and 16 steps across.
    private let grids: [(indices: MTLBuffer, count: Int)]
    /// Flakes, lichens, tufts and stubs that stand off the bark there.
    private let growth: MTLRenderPipelineState
    /// They reach so many metres from the eye.
    private static let growthEnd: Float = 2.6
    var pipelines: [MTLRenderPipelineState] {looks.values.flatMap {[$0.open,$0.whole,$0.limb,$0.dry,$0.dryLimb]+($0.damp.map {[$0]} ?? [])}+[growth]}
    /// 64 sides and 16 or 8 rows to a piece of limb.
    private let skins: [(indices: MTLBuffer, count: Int)]
    var buffers: [MTLBuffer] {(grids+skins).map(\.indices)}

    init(_ kit: SceneKit) throws {
        func look(_ open: String, _ whole: String, _ kind: String) throws -> Look {
            Look(open:try kit.pipeline("rimVertex",open),whole:try kit.pipeline("rimVertex",whole),limb:try kit.pipeline("rimLimbVertex",whole),
                 dry:try kit.pipeline("rimVertex",kind+"DryTrunkSolidPixel"),dryLimb:try kit.pipeline("rimLimbVertex",kind+"DrySolidPixel"),
                 damp:["oak","pine"].contains(kind) ? try kit.pipeline("rimVertex",kind+"DampTrunkSolidPixel") : nil)
        }
        let smooth = try look("cherryPixel","cherrySolidPixel","cherry")
        looks = try [.oak:look("scenePixel","solidPixel","oak"),.pine:look("pinePixel","pineSolidPixel","pine"),
                     .birch:look("birchPixel","birchSolidPixel","birch"),.cherry:smooth,.beech:smooth]
        growth = try kit.pipeline("rimGrowthVertex","rimGrowthPixel")
        func grid(_ across: Int, _ rows: Int) throws -> (indices: MTLBuffer, count: Int) {
            var list = [UInt16]()
            for r in 0..<rows {
                for c in 0..<across {
                    let a = UInt16(r*(across+1)+c), b = a+UInt16(across+1)
                    list += [a,a+1,b,b,a+1,b+1]
                }
            }
            return (try kit.buffer(list,"Grid of the rim"),list.count)
        }
        grids = try [32,16].map {try grid($0,Rim.rows)}
        skins = try [16,8].map {try grid(64,$0)}
    }

    /// The skins of the limbs near by. `light` is where the light of the corners begins behind their wind.
    func draw(_ e: some ForestDrawing, limbs: RimLimbs, vertices: MTLBuffer, wind: MTLBuffer?, light: Int, kind: TreeKind, place: Placement,
              volume: ClipVolume?, without gone: [Int], dry: Bool) {
        guard let look = looks[kind], let wind else {return}
        let runs = limbs.seen(volume,SIMD3(place.origin.x,place.origin.y,place.origin.z),place.grow.x,without:gone)
        guard !runs.isEmpty else {return}
        e.pipeline(dry ? look.dryLimb : look.limb)
        for run in runs {
            var one = place
            (one.part.z,one.part.w,one.grow.z,one.grow.w) = (UInt32(light),run.fine ? 0 : 1,UInt32(run.first),UInt32(run.sides))
            e.mesh(vertices,offset:0,place:one,wind:wind)
            let skin = skins[run.fine ? 0 : 1]
            e.indexed(skin.indices,count:skin.count,type:.uint16,offset:0,base:0,instances:run.count)
        }
    }

    /// The strips of one trunk between two rows of its rough mesh. `whole` is for wood without holes.
    func draw(_ e: some ForestDrawing, _ strip: RimStrip, vertices: MTLBuffer, light: MTLBuffer, kind: TreeKind, whole: Bool,
              from bottom: Int, to top: Int, place: Placement, frame: ForestFrame, volume: ClipVolume?, dry: Bool) {
        guard strip.corners > 0, top > bottom, let look = looks[kind] else {return}
        let eye = SIMD3(frame.eyeTime.x,frame.eyeTime.y,frame.eyeTime.z), foot = SIMD3(place.origin.x,place.origin.y,place.origin.z)
        let stand = place.grow.x > 0 ? frame.trunk(place.grow.x) : nil
        /// The eye as the straight tree has it at a row, and how far off it is.
        func seen(_ row: Int) -> SIMD3<Float> {
            let y = foot.y+strip.base+Float(row)/TrunkGrid.perMetre
            guard let stand else {return eye-SIMD3(foot.x,y,foot.z)}
            return stand.home(eye,at:y)-SIMD3(foot.x,y,foot.z)
        }
        // Nobody stands below the trunk or over it for long, but then the nearest row is the last.
        let level = min(top,max(bottom,Int((eye.y-foot.y-strip.base)*TrunkGrid.perMetre)))
        guard simd_length(seen(level)) < Rim.last else {return}
        var ready = false, loose = [(side: Float, low: Int, high: Int)]()
        func put(_ step: Int, _ side: Float, _ first: Int) {
            var one = place
            one.part.y |= 1
            (one.part.z,one.part.w) = (UInt32(step) | (side > 0 ? 16 : 0),strip.corners)
            (one.grow.z,one.grow.w) = (UInt32(first),UInt32(bottom) | UInt32(top)<<16)
            one.dress.x = strip.base
            e.mesh(vertices,offset:0,place:one,wind:light)
        }
        func send(_ step: Int, _ low: Int, _ high: Int) {
            let band = 1<<step
            // About a third of a metre is asked for at a time.
            let piece = max(band,16)
            for side: Float in [-1,1] {
                var first = -1
                func flush(_ end: Int) {
                    guard first >= 0 else {return}
                    if !ready {e.pipeline(whole ? dry ? look.dry : look.damp ?? look.whole : look.open);ready = true}
                    put(step,side,first)
                    let grid = grids[min(step,1)]
                    e.indexed(grid.indices,count:grid.count,type:.uint16,offset:0,base:0,instances:(end-first+band-1)/band)
                    if step < 5 {loose.append((side,max(first,bottom),min(end,top)))}
                    first = -1
                }
                var row = low
                while row < high {
                    let next = min(high,row+piece), middle = (row+next)/2, to = seen(middle), far = max(0.305,hypotf(to.x,to.z))
                    let way = atan2(to.x,to.z)+side*acos(min(1,0.3/far))
                    let box = SIMD3(foot.x,foot.y+strip.base+Float(middle)/TrunkGrid.perMetre,foot.z)+Course.radial(way)*0.29
                    let half = SIMD3(0.14,Float(next-row)*0.5/TrunkGrid.perMetre+0.04,0.14)
                    if next > bottom && row < top && volume?.touches(box,half,line:place.grow.x) != false {
                        if first < 0 {first = row}
                    } else {flush(row)}
                    row = next
                }
                flush(high)
            }
        }
        // From the height of the eye outwards. Each step ends at a row where its strip has melted into the next one.
        var low = level, high = level
        for step in 0..<Rim.steps {
            let size = 1<<min(step+1,Rim.steps-1), end = Rim.end(step)
            func reach(_ row: Int, _ by: Int) -> Int {
                var row = by > 0 ? (row+size-1)/size*size : row/size*size
                while row < top && row > bottom {
                    // `rimSmall` in Rim.h.
                    let way = seen(row), far = simd_length_squared(way)
                    guard far < Rim.last*Rim.last, far/max(0.3,hypotf(way.x,way.z)) < end else {break}
                    row += by
                }
                return row
            }
            // Both ways lie on the wider grid already, so that no band is cut in two.
            let up = max(high,reach(high,size)), down = max(0,min(low,reach(low,-size)))
            if step == 0 {send(step,down,up)} else {
                send(step,down,low)
                send(step,high,up)
            }
            (low,high) = (down,up)
        }
        guard Rim.grows, !loose.isEmpty else {return}
        e.pipeline(growth)
        for piece in loose where piece.high > piece.low {
            // Only as far as one could tell them from the bark.
            var (low,high) = (piece.low,piece.high)
            while low < high && simd_length(seen(low)) > Self.growthEnd {low += 8}
            while high > low && simd_length(seen(high)) > Self.growthEnd {high -= 8}
            guard high > low else {continue}
            put(0,piece.side,low)
            e.draw(.triangleStrip,count:12,instances:(high-low)*10)
        }
    }
}
