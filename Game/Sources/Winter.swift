import Metal
import simd

/// What the picture takes from `Season`: numbers for the shaders, the light of a snowy or a misty day, and what the
/// year does to one tree.
extension ForestFrame {
    mutating func dress(_ pose: ViewPose) {
        let now = pose.season
        (trees,falls,bark,blowing) = (now.trees,now.air,now.bark,now.blowing)
        guard now != .still else {return}
        let grey = skylight.x*0.3+skylight.y*0.5+skylight.z*0.2, night = skylight.w
        // A cloud that snows is high, white and thin. Mist takes the sun, and is itself lit by it.
        let veil = max(now.snowing*0.72,now.fog*0.60)
        let level = grey*(1+0.22*veil*(1-night))
        var above = SIMD3(skylight.x,skylight.y,skylight.z)
        above += (SIMD3(level*0.97,level*1.0,level*1.05)-above)*(0.75*veil)
        let sunward = 1-0.62*veil
        sun = F4(sun.x*sunward,sun.y*sunward,sun.z*sunward,sun.w*(1-0.85*veil))
        // Snow on the floor and in the crowns throws the light back up. It is the colour of the sky, and of the sun
        // where that falls on it. A bare wood without snow is brown below and no longer green.
        let bare = 1-now.leaf, white = now.snow
        var below = SIMD3(ground.x,ground.y,ground.z)
        let brown = (below.x*0.5+below.y*0.5)*SIMD3<Float>(1.10,0.98,0.80)
        below += (brown-below)*(0.8*bare)
        let lit = above*0.42+SIMD3(sun.x,sun.y,sun.z)*0.045
        below += (lit-below)*(0.80*white*(1-0.5*night))
        // With no leaves over it the wood is lighter in the shade.
        above *= 1+0.10*bare*(1-night)
        skylight = F4(above,night)
        ground = F4(below,ground.w*(1-0.24*white*(1-night)))
        // In a bare wood there is nothing left to come down.
        weather.w *= max(now.falling,now.leaf)
    }
}

extension ViewPose {
    /// How far one tree is in leaf, its buds, how young its leaves are, and how bare it is, each tree in its own time.
    func dress(_ number: Int) -> F4 {
        guard course.top == .broken else {return F4(1,0,0,0)}
        let year = season.year, own = (Float(number)*0.618034).truncatingRemainder(dividingBy:1)
        let (leaf,buds,_) = Season.dress(year,own:own)
        let young = year > 0.2 && year < 1.3 ? 1-Season.ease(0.75,1.25,year) : 0
        return F4(leaf,buds,young,1-leaf)
    }
}

/// The slippery places of one tree, ready to draw.
struct PatchBed {
    let patches: [Patch]
    /// What they were laid out for.
    let course: Course, wood: UInt32
}

/// Everything of winter that is not a part of the bark itself: drifts, moss, ice and wet leaves on their places,
/// icicles, and what falls through the air.
final class SnowModel: ScenePart {
    /// As flakes, powder, breaths and drips in Snow.h.
    private static let motes = 2600+150+7+70
    private struct Sheet {let wide, high: Int; let order: MTLBuffer; let count: Int}
    private let sheet, seep, stuck, ice, flake, twig: MTLRenderPipelineState
    /// Close by, further off and far away, and the few corners of a leaf.
    private let near, middle, far, leaf: Sheet
    private let twigOrder: MTLBuffer
    let textures: [Int:MTLTexture]
    var pipelines: [MTLRenderPipelineState] {[sheet,seep,stuck,ice,flake,twig]}
    var buffers: [MTLBuffer] {[near,middle,far,leaf].map(\.order)+[twigOrder]}
    private var beds: [PatchBed] = []

    init(_ kit: SceneKit) throws {
        sheet = try kit.pipeline("sheetVertex","sheetPixel")
        seep = try kit.pipeline("sheetVertex","seepPixel",blended:true)
        stuck = try kit.pipeline("stuckVertex","stuckPixel")
        ice = try kit.pipeline("iceVertex","icePixel",blended:true)
        twig = try kit.pipeline("twigVertex","twigPixel",blended:true)
        flake = try kit.pipeline("flakeVertex","flakePixel",blended:true)
        func grid(_ wide: Int, _ high: Int) throws -> Sheet {
            var list = [UInt16]()
            for j in 1..<high {
                for i in 1..<wide {
                    let a = UInt16((j-1)*wide+i-1), b = a+1, c = UInt16(j*wide+i-1), d = c+1
                    list += [a,b,c,c,b,d]
                }
            }
            return Sheet(wide:wide,high:high,order:try kit.buffer(list,"Sheet on the bark"),count:list.count)
        }
        (near,middle,far,leaf) = (try grid(41,81),try grid(21,41),try grid(11,17),try grid(4,4))
        twigOrder = try kit.buffer((0..<Twigs.most).flatMap {card in
            (1..<7).flatMap {[UInt16(card*8),UInt16(card*8+$0),UInt16(card*8+$0+1)]}
        },"Twig corners")
        textures = [33:try kit.texture("Twigs"),34:try kit.texture("TwigForm"),35:try kit.texture("SnowForm")]
    }

    private func bed(_ course: Course, _ wood: UInt32) -> [Patch] {
        if let there = beds.first(where:{$0.wood == wood && $0.course == course}) {return there.patches}
        if beds.count > 3 {beds.removeFirst()}
        beds.append(PatchBed(patches:Patch.all(on:course,seed:wood),course:course,wood:wood))
        return beds.last!.patches
    }

    /// The patches of a tree on its bark, just where the rules have them. They are solid but for water and ice.
    func lay(_ e: some ForestDrawing, _ tree: OakModel, foot: SIMD3<Float>, pose: ViewPose, frame: ForestFrame, volume: ClipVolume?,
             soft: MTLDepthStencilState, solid: MTLDepthStencilState) {
        guard pose.course.top == .broken, pose.menu <= 0 else {return}
        let now = pose.season, lens = SIMD3(frame.eyeTime.x,frame.eyeTime.y,frame.eyeTime.z), line = TrunkLine.on ? ForestFrame.line(foot) : 0
        var list: [(patch: Patch, far: Float, place: Placement)] = []
        for patch in bed(tree.course,pose.wood) {
            // Moss is there all the year. The weather only changes how it looks.
            let shown = patch.kind == .moss ? 1 : patch.shown(now)
            guard shown > 0.004 else {continue}
            let middle = foot+Course.radial(patch.angle)*Course.radius+SIMD3(0,patch.height,0)
            if let volume, !volume.touches(middle,SIMD3(0.5,patch.halfLength+0.05,0.5),line:line) {continue}
            // The eye as the straight tree would have it, on which the patches lie.
            let eye = volume?.home(lens,line,at:middle.y) ?? lens
            // On the far side of the trunk nothing of it can be seen.
            let out = SIMD2(eye.x-foot.x,eye.z-foot.z), away = simd_length(out)
            let turned = abs(Climb.wrap(patch.angle-atan2(out.x,out.y)))-patch.halfWidth
            guard turned < acos(min(1,0.30/max(0.31,away)))+0.15 else {continue}
            var place = Placement(origin:F4(foot,1),spin:F4(patch.angle,patch.height,patch.halfWidth,patch.halfLength))
            place.grow.x = line
            place.tone = F4(shown,Float(patch.id)*1.37+Float(tree.course.seed%89)*0.11,tree.bark.grid.base,Float(tree.bark.grid.rows))
            list.append((patch,max(0,abs(middle.y-eye.y)-patch.halfLength),place))
        }
        func send(_ kinds: [Patch.Kind]) {
            for one in list where kinds.contains(one.patch.kind) {
                let grid = one.far < 4 ? near : one.far < 12 ? middle : far
                var place = one.place
                place.part = [UInt32(one.patch.kind.rawValue),0,UInt32(grid.wide),UInt32(grid.high)]
                e.mesh(grid.order,offset:0,place:place,wind:tree.radialSamples)
                e.indexed(grid.order,count:grid.count,type:.uint16,offset:0,base:0)
            }
        }
        if list.contains(where:{$0.patch.kind == .drift || $0.patch.kind == .moss}) {e.pipeline(sheet);send([.moss,.drift])}
        if list.contains(where:{$0.patch.kind == .leaves}) {
            e.pipeline(stuck)
            for one in list where one.patch.kind == .leaves {
                e.mesh(leaf.order,offset:0,place:one.place,wind:tree.radialSamples)
                e.indexed(leaf.order,count:leaf.count,type:.uint16,offset:0,base:0,
                          instances:Int(34*one.patch.halfWidth*one.patch.halfLength+8))
            }
        }
        if list.contains(where:{$0.patch.kind == .seep}) {
            e.depth(soft)
            e.pipeline(seep)
            send([.seep])
            e.depth(solid)
        }
    }

    /// The fine twigs of a crown and the ice under its limbs, over the finished sky.
    func crown(_ e: some ForestDrawing, _ twigs: Twigs, place: Placement, frame: ForestFrame, volume: ClipVolume?, without gone: [Int]) {
        let foot = SIMD3(place.origin.x,place.origin.y,place.origin.z), eye = SIMD3(frame.eyeTime.x,frame.eyeTime.y,frame.eyeTime.z)
        func far(_ piece: Twigs.Piece) -> Float {
            simd_distance(piece.centre+foot,volume?.home(eye,place.grow.x,at:piece.centre.y+foot.y) ?? eye)
        }
        func seen(_ piece: Twigs.Piece) -> Bool {
            !gone.contains(piece.limb) && (volume.map {$0.touches(piece.centre+foot,piece.half,line:place.grow.x)} ?? true)
        }
        if place.dress.w > 0, let cards = twigs.cards, let wind = twigs.cardWind {
            let list = twigs.pieces.filter(seen).map {($0,far($0))}.sorted {$0.1 > $1.1}
            if !list.isEmpty {
                e.pipeline(twig)
                e.mesh(cards,offset:0,place:place,wind:wind)
                for (piece,_) in list {
                    e.indexed(twigOrder,count:piece.count*18,type:.uint16,offset:0,base:piece.first*8)
                }
            }
        }
        if frame.bark.y > 0.05, frame.bark.z > 0.05, let seats = twigs.seats {
            let list = twigs.hanging.filter {seen($0) && far($0) < 28}
            if !list.isEmpty {
                e.pipeline(ice)
                for piece in list {
                    e.mesh(seats,offset:piece.first*Twigs.seat,place:place,wind:nil)
                    e.draw(.triangleStrip,count:12,instances:piece.count)
                }
            }
        }
    }

    /// Flakes, powder from the limbs and the squirrel's breath.
    func fall(_ e: some ForestDrawing, pose: ViewPose, frame: ForestFrame) {
        guard pose.menu <= 0, !pose.reduced, frame.falls.y > 0 || frame.bark.y > 0.05 || frame.bark.z > 0.05 || frame.bark.w > 0 else {return}
        e.pipeline(flake)
        e.draw(.triangleStrip,count:4,instances:Self.motes)
    }
}

/// The fine twigs of one tree and the seats of its icicles, on the graphics card.
struct Twigs {
    typealias V = SIMD3<Float>
    /// Cards in one draw.
    static let most = 256
    struct Card {
        var x, y, z, size, ax, ay, az: Float
        var look: UInt32
    }
    private struct Seat {var x, y, z, length: Float; var wind: OakBreeze.Weight}
    static let seat = 32
    struct Piece {let first, count, limb: Int; let centre, half: V}
    let pieces, hanging: [Piece]
    let cards, cardWind, seats: MTLBuffer?
    var buffers: [MTLBuffer] {[cards,cardWind,seats].compactMap {$0}}

    private static func hash(_ n: Int, _ salt: UInt32) -> Float {
        var x = UInt32(truncatingIfNeeded:n) &* 0x9e3779b9 &+ salt &* 0x85ebca6b
        x = (x ^ (x >> 16)) &* 0x7feb352d
        x = (x ^ (x >> 15)) &* 0x846ca68b
        return Float((x ^ (x >> 16)) >> 8)/16777216
    }

    init(_ device: MTLDevice, _ grove: Grove) throws {
        let birch = grove.bark.course.birch, top = grove.bark.course.length
        func roof(_ p: V) -> Float {
            let out = hypotf(p.x,p.z), far = max(0,out-3.4)
            return out < 6.5 ? top-0.25-0.12*out-0.9*far*far : .infinity
        }
        // A card grows where a spray of leaves sets out, along its first shoot, so that nothing of the crown is new.
        var list = [(card: Card, wind: OakBreeze.Weight, limb: Int)]()
        var limb = 0
        let ends = grove.limbRanges.map(\.leaves)
        for (i,vertex) in grove.leaves.vertices.enumerated() {
            while limb < ends.count, i >= ends[limb] {limb += 1}
            guard Int(vertex.position.w)&63 == LeafRecord.shoot else {continue}
            let shoot = LeafRecord(vertex)
            // The first piece of a spray is the stoutest and tapers the least.
            let first = birch ? shoot.age < 0.004 : shoot.ripple > 0.47 && shoot.fold > 0.63*shoot.ripple
            guard first, Self.hash(i,3) < (birch ? 0.46 : 0.42) else {continue}
            let own = Self.hash(i,4), radius = hypotf(shoot.anchor.x,shoot.anchor.z)
            guard radius > 0.95 else {continue}
            let out = V(shoot.anchor.x,0,shoot.anchor.z)/radius
            var axis = shoot.pose.act(V(0,1,0))
            axis = birch ? simd_normalize(V(axis.x*0.25,-1,axis.z*0.25)+out*0.08)
                         : simd_normalize(axis+V(0,0.30,0)+out*max(0,0.35-simd_dot(axis,out)))
            // Never over the way of the climb, nor over the edge from which it leaps.
            var size = birch ? 0.62+0.45*own : 0.52+0.50*own
            size = min(size,(radius-0.72)*1.1)
            let tip = shoot.anchor+axis*size
            if tip.y > roof(tip) {continue}
            guard size > 0.28 else {continue}
            let cell = (birch ? 8 : 0)+Int(Self.hash(i,5)*7.99)
            let look = UInt32(cell) | UInt32(own*255)<<8 | UInt32(max(0,min(1,0.5+0.5*shoot.sky))*255)<<16
            list.append((Card(x:shoot.anchor.x,y:shoot.anchor.y,z:shoot.anchor.z,size:size,ax:axis.x,ay:axis.y,az:axis.z,look:look),
                         grove.leafWind[i],limb < ends.count ? limb : -1))
        }
        func pieces(_ limbs: [Int], _ most: Int, _ place: (Int) -> (V,Float)) -> [Piece] {
            var made = [Piece](), first = 0
            while first < limbs.count {
                var end = first+1
                while end < limbs.count, end-first < most, limbs[end] == limbs[first] {end += 1}
                var low = V(repeating:.infinity), high = -low
                for i in first..<end {
                    let (p,reach) = place(i)
                    low = simd_min(low,p-reach);high = simd_max(high,p+reach)
                }
                made.append(Piece(first:first,count:end-first,limb:limbs[first],centre:(low+high)/2,half:(high-low)/2+OakBreeze.extent+0.1))
                first = end
            }
            return made
        }
        self.pieces = pieces(list.map(\.limb),24) {i in (V(list[i].card.x,list[i].card.y,list[i].card.z),list[i].card.size)}
        // Ice hangs under limbs as thick as a wrist, where the water runs together.
        var drops = [Seat]()
        for (i,v) in grove.wood.vertices.enumerated() where v.position.w == 1 && v.normal.y < -0.94 && v.uvAux.z > 0.028 && Self.hash(i,7) < 0.34 {
            guard hypotf(v.position.x,v.position.z) > 0.55 else {continue}
            let long = Self.hash(i,8), aside = Self.hash(i,9)-0.5
            drops.append(Seat(x:v.position.x+0.03*aside,y:v.position.y+0.006,z:v.position.z+0.03*(Self.hash(i,10)-0.5),length:0.025+0.17*long*long*long,wind:grove.woodWind[i]))
        }
        // The furthest up last, and a piece for each metre and a half.
        drops.sort {$0.y < $1.y}
        hanging = pieces(drops.map {Int($0.y/1.5)},400) {i in (V(drops[i].x,drops[i].y,drops[i].z),0.2)}
            .map {Piece(first:$0.first,count:$0.count,limb:-1,centre:$0.centre,half:$0.half)}
        func buffer<T: BitwiseCopyable>(_ list: [T], _ name: String) throws -> MTLBuffer? {
            if list.isEmpty {return nil}
            guard let made = device.makeBuffer(bytes:list,length:list.count*MemoryLayout<T>.stride) else {throw Renderer.Failure.noBuffer}
            made.label = name
            return made
        }
        cards = try buffer(list.map(\.card),"Bare twigs")
        cardWind = try buffer(list.map(\.wind),"Twig wind")
        seats = try buffer(drops,"Icicles")
        #if PRINT_TWIGS
        print("Twigs",list.count,"icicles",drops.count,"leaves",grove.leaves.vertices.count)
        #endif
    }
}
