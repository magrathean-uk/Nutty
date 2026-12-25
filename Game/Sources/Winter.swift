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
        // In thick fog the sun is a pale brightness on one side and nothing throws a hard shade. A thin one lets it
        // through, and has the rays of Lens.h. Most of what the sun loses comes back from all round.
        let hidden = max(0.90*Season.ease(0.30,0.70,now.fog),0.62*now.snowing,0.30*now.fog)
        above += SIMD3(0.98,1,1.03)*((sun.x*0.25+sun.y*0.62+sun.z*0.13)*0.10*hidden*(1-night))
        let sunward = 1-hidden
        sun = F4(sun.x*sunward,sun.y*sunward,sun.z*sunward,sun.w*(1-min(1,1.08*hidden)))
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

/// Drifts and prints as the bark takes them. Snow.h unpacks them, and Common.h has the same room for them.
struct SnowMarks {
    typealias Row = SIMD4<UInt32>
    var own = Row.zero, other = Row.zero
    var a = Row.zero, b = Row.zero, c = Row.zero, d = Row.zero, e = Row.zero, f = Row.zero
    var g = Row.zero, h = Row.zero, i = Row.zero, j = Row.zero, k = Row.zero, l = Row.zero
    static let prints = 24

    private static func part(_ x: Float, _ low: Float, _ high: Float, _ bits: UInt32) -> UInt32 {
        let most = Float((UInt32(1)<<bits)-1)
        return UInt32((min(1,max(0,(x-low)/(high-low)))*most).rounded())
    }
    /// The four drifts nearest above the eye. One further up is lost in the air.
    static func drifts(_ patches: [Patch], above height: Float) -> Row {
        var row = Row.zero, n = 0
        for patch in patches where patch.kind == .drift && patch.height+patch.halfLength > height-3 {
            row[n] = part(patch.angle,-.pi,.pi,8)<<24 | part(patch.halfWidth,0.5,1.1,5)<<19 | part(patch.halfLength,0.3,2.2,5)<<14 | part(patch.height,0,200,14)
            n += 1
            if n == 4 {break}
        }
        return row
    }
    /// Angle and height, then which paw, how far the claws tore down and how it is turned.
    mutating func print(_ n: Int, _ p: SnowTrail.Print) {
        let first = Self.part(Climb.wrap(p.hold.angle),-.pi,.pi,16)<<16 | Self.part(p.hold.height-(p.hold.height/32).rounded(.down)*32,0,32,16)
        let second = UInt32(1)<<31 | UInt32(p.paw)<<24 | Self.part(p.torn,0,2.55,8)<<16 | Self.part(p.turn,-1,1,8)<<8
        withUnsafeMutablePointer(to:&self) {
            $0.withMemoryRebound(to:Row.self,capacity:14) {$0[2+n/2][n%2*2] = first; $0[2+n/2][n%2*2+1] = second}
        }
    }
}
/// Where the squirrel has trodden. Prints stay in the snow until they are out of sight. They follow from the steps of
/// the run, so a replay leaves the same ones.
final class SnowTrail {
    struct Print {var hold: Climb.Hold; let paw, beat: Int; var torn: Float; let turn: Float}
    private(set) var prints = [Print]()
    private var tree = -1, wood: UInt32 = 0, height: Float = 0, last = [Int](repeating:.min,count:4), slipping = false

    func follow(_ pose: ViewPose) {
        if pose.tree != tree || pose.wood != wood || pose.height < height-3 || pose.height > height+4 {
            (prints,slipping,tree,wood) = ([],false,pose.tree,pose.wood)
            last = [Int](repeating:.min,count:4)
        }
        height = pose.height
        guard pose.crossing == nil, pose.menu <= 0 else {return}
        if pose.slip > 0 && pose.slip < 1 {
            // All four claws drag down the bark.
            if !slipping {
                for (paw,side,up): (Int,Float,Float) in [(0,-0.10,0.07),(1,0.10,0.07),(2,-0.15,-0.05),(3,0.15,-0.05)] {
                    add(Print(hold:.init(height:pose.height+up,angle:pose.angle+side),paw:paw,beat:-1,torn:0,turn:0))
                }
                slipping = true
            }
            for i in max(0,prints.count-4)..<prints.count where prints[i].beat == -1 {
                let up: Float = prints[i].paw < 2 ? 0.07 : -0.05
                prints[i].torn = max(prints[i].torn,prints[i].hold.height-pose.height-up)
            }
            return
        }
        slipping = false
        guard let steps = pose.steps else {
            // A pose without a run behind it, as in the pictures, has only the hands that lie on the bark.
            let grips = pose.grips()
            for (paw,g) in [grips.0,grips.1].enumerated() where g.lift < 0.002 {
                let known = prints.contains {$0.paw == paw && abs($0.hold.height-g.height)+abs(Climb.wrap($0.hold.angle-g.angle))*Course.radius < 0.03}
                if !known {add(Print(hold:.init(height:g.height,angle:g.angle),paw:paw,beat:0,torn:0.008,turn:0))}
            }
            return
        }
        for (i,paw) in [Climb.Paw.leftHand,.rightHand,.leftFoot,.rightFoot].enumerated() {
            let step = steps[paw]
            guard step.beat != last[i], step.landed <= pose.stride else {continue}
            last[i] = step.beat
            // Now and then the claws tear a little before they hold.
            let luck = Float((step.beat*7+i*5)%11)/10
            add(Print(hold:step.hold,paw:i,beat:step.beat,torn:0.004+0.022*luck*luck,turn:min(1,max(-1,pose.turning))))
        }
    }
    private func add(_ p: Print) {
        prints.append(p)
        if prints.count > SnowMarks.prints {prints.removeFirst()}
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
    private static let motes = 9000+150+7+70, powder = 44, beds = 44, blooms = 36
    private struct Sheet {let wide, high: Int; let order: MTLBuffer; let count: Int}
    private let ice, flake, twig, puff, bloom, flower: MTLRenderPipelineState
    /// Moss where it is closed, its rim, and ice, each close by and further off, where fine shapes are left out. Then the
    /// shoots of moss, running water, the wet under leaves, ice that hangs, and leaves.
    private let core, mat, glaze: [MTLRenderPipelineState]
    private let tuft, water, film, drip, glued: MTLRenderPipelineState
    /// The corners of a leaf.
    private let blade: Sheet
    /// A slippery place is drawn in bands of a quarter of a metre, each as fine as its way from the eye asks for.
    private let bands: [Sheet]
    /// The shoots of a spray, fewer of them with the distance, and the same without the buds.
    private let twigOrder, budless: [MTLBuffer]
    /// The same sprays out of the object and mesh stages, where each is asked for by itself.
    private let sprays: MTLRenderPipelineState?
    private let tasks: ClusterTasks?
    private let trail = SnowTrail()
    let textures: [Int:MTLTexture]
    var pipelines: [MTLRenderPipelineState] {[ice,flake,twig,puff,bloom,flower,tuft,water,film,drip,glued]+core+mat+glaze+(sprays.map {[$0]} ?? [])}
    var buffers: [MTLBuffer] {([blade]+bands).map(\.order)+twigOrder+budless}
    private var beds: [PatchBed] = []

    init(_ kit: SceneKit) throws {
        ice = try kit.pipeline("iceVertex","icePixel",blended:true)
        // In the middle the mat hides the bark for good. Being solid it saves the chip the light on what lies under it.
        // At its rim it thins out by single shoots.
        core = try ["mossSolidPixel","mossFarSolidPixel"].map {try kit.pipeline("mossCoreVertex",$0)}
        mat = try ["mossMatPixel","mossFarMatPixel"].map {try kit.pipeline("mossRimVertex",$0,blended:true)}
        tuft = try kit.pipeline("tuftVertex","tuftPixel")
        glaze = try ["glazePixel","glazeFarPixel"].map {try kit.pipeline("slickVertex",$0,blended:true)}
        water = try kit.pipeline("slickVertex","waterPixel",blended:true)
        film = try kit.pipeline("slickVertex","filmPixel",blended:true)
        drip = try kit.pipeline("dripVertex","dripPixel",blended:true)
        glued = try kit.pipeline("gluedVertex","gluedPixel")
        twig = try kit.pipeline("twigVertex","twigPixel",blended:true)
        sprays = try kit.clusters("twigs","twigObject","twigMesh","twigPixel",blended:true)
        tasks = kit.tasks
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
        blade = try grid(5,7)
        bands = try [(29,17),(21,11),(13,6),(7,3)].map {try grid($0.0,$0.1)}
        func order(_ shoots: Int, _ rows: Int) throws -> MTLBuffer {
            try kit.buffer((0..<Twigs.most).flatMap { card in
                (0..<shoots).flatMap { shoot in
                    (0..<rows-1).flatMap { row -> [UInt32] in
                        let a = UInt32((card*Twigs.shoots[0]+shoot)*Twigs.rows*2+row*2)
                        return [a,a+1,a+2,a+2,a+1,a+3]
                    }
                }
            },"Twig corners")
        }
        twigOrder = try Twigs.shoots.map {try order($0,Twigs.rows)}
        budless = try Twigs.shoots.map {try order($0,Twigs.rows-2)}
        bloom = try kit.pipeline("bloomVertex","bloomPixel",blended:true)
        flower = try kit.pipeline("flowerVertex","flowerPixel")
        puff = try kit.pipeline("powderVertex","flakePixel",blended:true)
        textures = [35:try kit.texture("SnowForm"),43:try kit.texture("MossMat"),45:try kit.texture("IceForm")]
    }

    private func bed(_ course: Course, _ wood: UInt32) -> [Patch] {
        if let there = beds.first(where:{$0.wood == wood && $0.course == course}) {return there.patches}
        if beds.count > 3 {beds.removeFirst()}
        beds.append(PatchBed(patches:Patch.all(on:course,seed:wood),course:course,wood:wood))
        return beds.last!.patches
    }

    /// What the bark is to know of the snow in this picture.
    func marks(_ pose: ViewPose) -> SnowMarks {
        trail.follow(pose)
        var marks = SnowMarks()
        guard pose.season.snow > 0, pose.course.top == .broken, pose.menu <= 0 else {return marks}
        let arrived = pose.crossing.map {$0.progress >= Flight.rebase} == true
        let here = SnowMarks.drifts(bed(pose.course,pose.wood),above:pose.crossing == nil ? pose.height : pose.course.length-20)
        let there = pose.next.map {SnowMarks.drifts(bed($0.course,pose.wood),above:pose.crossing == nil ? pose.height-pose.course.length : 0)} ?? .zero
        (marks.own,marks.other) = arrived ? (there,here) : (here,there)
        for (i,p) in trail.prints.enumerated() {marks.print(i,p)}
        return marks
    }

    /// The patches of a tree on its bark, just where the rules have them. They are solid but for water and ice.
    /// `closed` is the closed middle of the moss alone. It goes before all bark, so that the chip never lights what lies
    /// under it, whatever is drawn in between.
    func lay(_ e: some ForestDrawing, _ tree: OakModel, foot: SIMD3<Float>, pose: ViewPose, frame: ForestFrame, volume: ClipVolume?,
             soft: MTLDepthStencilState, solid: MTLDepthStencilState, closed: Bool) {
        guard pose.course.top == .broken, pose.menu <= 0 else {return}
        // It is the first thing of a picture, when nothing has said yet how depth counts.
        if closed {e.depth(solid)}
        let now = pose.season, lens = SIMD3(frame.eyeTime.x,frame.eyeTime.y,frame.eyeTime.z), line = TrunkLine.on ? ForestFrame.line(foot) : 0
        for patch in bed(tree.course,pose.wood) {
            // Moss is there all the year. The weather only changes how it looks.
            // A drift is a part of the bark itself, for it fills the furrows. See snowOnBark.
            guard patch.kind != .drift, !closed || patch.kind == .moss else {continue}
            let shown = patch.kind == .moss ? 1 : patch.shown(now)
            guard shown > 0.004 else {continue}
            let middle = foot+Course.radial(patch.angle)*Course.radius+SIMD3(0,patch.height,0)
            if let volume, !volume.touches(middle,SIMD3(0.5,1.12*patch.halfLength+0.05,0.5),line:line) {continue}
            // The eye as the straight tree would have it, on which the patches lie.
            let eye = volume?.home(lens,line,at:middle.y) ?? lens
            // On the far side of the trunk nothing of it can be seen.
            let out = SIMD2(eye.x-foot.x,eye.z-foot.z), away = simd_length(out)
            let turned = abs(Climb.wrap(patch.angle-atan2(out.x,out.y)))-1.12*patch.halfWidth
            guard turned < acos(min(1,0.30/max(0.31,away)))+0.15 else {continue}
            spread(e,patch,shown,tree,foot:foot,line:line,lens:lens,volume:volume,soft:soft,solid:solid,closed:closed,icy:now.frost > 0)
        }
        if closed {return}
        // Bluebells and wood anemones about the foot, while the light still falls to the floor. floorLook has the same sum.
        let spring = now.buds*(1-Season.ease(0.55,1,now.leaf))*(1-min(1,4*now.snow))
        if foot == .zero, spring > 0.08, frame.floor.x < 20, frame.look.y < 0.72 {
            let shift = FarView(pose,frame).shift
            e.pipeline(flower)
            e.mesh(blade.order,offset:0,place:Placement(origin:F4(shift,1),spin:F4(spring,0,0,0)),wind:nil)
            e.draw(.triangleStrip,count:8,instances:Self.beds*Self.beds*12)
        }
    }

    /// Bands of a slippery place next to each other that are drawn alike.
    private struct Run {let step, first: Int; var count: Int}
    /// How far from the eye the bands of each fineness go. From the third on no fine shape is left, see `slickClose`.
    private static let reach: [Float] = [0.75,2.0,5.5,.infinity], band: Float = 0.25
    /// How many shoots of moss can be seen in a band so far away. tuftVertex has the same sum.
    private static func tufts(_ away: Float) -> Int {away > 3.1 ? 0 : Int((1500*powf(0.42/max(0.42,away),1.85)).rounded(.up))}

    /// One slippery place on its bark, just where the rules have it. Slick.h has the shapes.
    private func spread(_ e: some ForestDrawing, _ patch: Patch, _ shown: Float, _ tree: OakModel, foot: SIMD3<Float>, line: UInt32,
                        lens: SIMD3<Float>, volume: ClipVolume?, soft: MTLDepthStencilState, solid: MTLDepthStencilState, closed: Bool, icy: Bool) {
        let bark = tree.bark, long = 1.12*patch.halfLength, count = Int((2*long/Self.band).rounded(.up)), around = Course.radial(patch.angle)
        var runs = [Run](), shoots = [(band: Int, many: Int)]()
        for k in 0..<count {
            let low = Float(k)*Self.band, high = min(low+Self.band,2*long), y = foot.y+patch.height-long+(low+high)/2
            // The way round it is as wide as the ellipse of the rules is there.
            let nearest = max(0,min(abs(low-long),abs(high-long))), over = (low-long)*(high-long) < 0
            let wide = 1.12*patch.halfWidth*(over ? 1 : max(0,1-nearest*nearest/(long*long)).squareRoot())
            let deep = Course.radius*(1-cos(min(wide,1.2)))/2+0.05, side = Course.radius*sin(min(wide,1.5))+0.04
            let half = SIMD3(abs(around.z)*side+abs(around.x)*deep,(high-low)/2+0.03,abs(around.x)*side+abs(around.z)*deep)
            let middle = SIMD3(foot.x,y,foot.z)+around*(Course.radius-deep+0.05)
            if let volume, !volume.touches(middle,half,line:line) {continue}
            let eye = volume?.home(lens,line,at:y) ?? lens
            let away = simd_length(SIMD3(max(0,abs(eye.x-middle.x)-half.x),max(0,abs(eye.y-y)-(high-low)/2),max(0,abs(eye.z-middle.z)-half.z)))
            let step = Self.reach.firstIndex {away < $0}!
            if patch.kind == .moss, !closed, Self.tufts(away) > 0 {shoots.append((k,Self.tufts(away)))}
            if let last = runs.last, last.step == step, last.first+last.count == k {runs[runs.count-1].count += 1}
            else {runs.append(Run(step:step,first:k,count:1))}
        }
        guard !runs.isEmpty else {return}
        var place = Placement(origin:F4(foot,1),spin:F4(patch.angle,patch.height,patch.halfWidth,patch.halfLength))
        place.grow.x = line
        place.tone = F4(shown,Float(patch.id)*1.37+Float(tree.course.seed%89)*0.11,bark.grid.base,Float(bark.grid.rows))
        place.dress = bark.course.habit.shown
        place.part = [UInt32(patch.kind.rawValue),UInt32(bark.course.kind.rawValue)<<4,0,0]
        // The rim has two sides, and each of them is an instance.
        // Fine shapes only cost something where they can be seen: `states` is close by, then further off.
        func sheets(_ states: [MTLRenderPipelineState], sides: Int = 1) {
            var last = -1
            for run in runs {
                let which = min(states.count-1,run.step/2)
                if which != last {e.pipeline(states[which]);last = which}
                let grid = bands[run.step]
                (place.part.z,place.part.w) = (UInt32(grid.wide),UInt32(grid.high))
                (place.grow.z,place.grow.w) = (UInt32(run.first),UInt32(run.step))
                e.mesh(grid.order,offset:0,place:place,wind:tree.radialSamples)
                e.indexed(grid.order,count:grid.count,type:.uint16,offset:0,base:0,instances:run.count*sides)
            }
        }
        func strewn(_ state: MTLRenderPipelineState, corners: Int, _ many: [Int]) {
            e.pipeline(state)
            for run in runs where run.step < many.count {
                (place.part.z,place.part.w) = (UInt32(many[run.step]),0)
                (place.grow.z,place.grow.w) = (UInt32(run.first),UInt32(run.step))
                e.mesh(blade.order,offset:0,place:place,wind:tree.radialSamples)
                e.draw(.triangleStrip,count:corners,instances:many[run.step]*run.count)
            }
        }
        switch patch.kind {
        case .moss:
            if closed {sheets(core);return}
            if !shoots.isEmpty {e.pipeline(tuft)}
            for (band,many) in shoots {
                (place.part.z,place.part.w) = (UInt32(many),0)
                (place.grow.z,place.grow.w) = (UInt32(band),0)
                e.mesh(blade.order,offset:0,place:place,wind:tree.radialSamples)
                e.draw(.triangleStrip,count:6,instances:many)
            }
            sheets(mat,sides:2)
        case .seep:
            e.depth(soft)
            sheets(icy ? glaze : [water])
            if icy {strewn(drip,corners:12,[12,12,8])}
            e.depth(solid)
        case .leaves:
            // The leaves first: what they hide of the wet under them is then never lit.
            e.pipeline(glued)
            (place.part.z,place.part.w) = (UInt32(blade.wide),UInt32(blade.high))
            e.mesh(blade.order,offset:0,place:place,wind:tree.radialSamples)
            e.indexed(blade.order,count:blade.count,type:.uint16,offset:0,base:0,instances:Int(210*patch.halfWidth*patch.halfLength)+16)
            e.depth(soft)
            sheets([film])
            e.depth(solid)
        case .drift: break
        }
    }

    /// The fine twigs of a crown and the ice under its limbs, over the finished sky.
    func crown(_ e: some ForestDrawing, _ twigs: Twigs, place: Placement, frame: ForestFrame, volume: ClipVolume?, without gone: [Int], post: TrunkPost) {
        let foot = SIMD3(place.origin.x,place.origin.y,place.origin.z), eye = SIMD3(frame.eyeTime.x,frame.eyeTime.y,frame.eyeTime.z)
        func far(_ piece: Twigs.Piece) -> Float {
            simd_distance(piece.centre+foot,volume?.home(eye,place.grow.x,at:piece.centre.y+foot.y) ?? eye)
        }
        func seen(_ piece: Twigs.Piece) -> Bool {
            !gone.contains(piece.limb) && (volume.map {$0.touches(piece.centre+foot,piece.half,line:place.grow.x)} ?? true)
        }
        if place.dress.w > 0, let cards = twigs.cards, let wind = twigs.cardWind {
            let list = twigs.pieces.filter(seen).map {($0,far($0))}.sorted {$0.1 > $1.1}
            if !list.isEmpty, let sprays, let tasks {
                tasks.add(post.within(place))
                for (piece,_) in list {tasks.add(first:piece.first,count:piece.count)}
                if let batch = tasks.batch() {
                    e.pipeline(sprays)
                    e.clusters(cards,batch,wind:wind,threads:72)
                }
            } else if !list.isEmpty {
                e.pipeline(twig)
                e.mesh(cards,offset:0,place:place,wind:wind)
                for (piece,away) in list {
                    let near = away-simd_length(piece.half), stage = near < Twigs.sight[0] ? 0 : near < Twigs.sight[1] ? 1 : 2
                    // From the second lot on every bud has gone, but for those that swell. budSeen in Crown.h.
                    let rows = stage > 0 && place.dress.y <= 0 ? Twigs.rows-2 : Twigs.rows
                    e.indexed(rows < Twigs.rows ? budless[stage] : twigOrder[stage],count:piece.count*Twigs.shoots[stage]*(rows-1)*6,type:.uint32,offset:0,
                              base:piece.first*Twigs.shoots[0]*Twigs.rows*2)
                }
            }
        }
        // A cherry flowers before it is in leaf.
        if place.part.y>>4 == TreeKind.cherry.rawValue, place.dress.y > 0.2, place.dress.z > 0, let cards = twigs.cards, let wind = twigs.cardWind {
            e.pipeline(bloom)
            for piece in twigs.pieces where seen(piece) && far(piece) < 40 {
                var place = place
                place.part.w = UInt32(piece.first)
                e.mesh(cards,offset:0,place:place,wind:wind)
                e.draw(.triangleStrip,count:4,instances:piece.count*Self.blooms)
            }
        }
        if frame.bark.y > 0.05, max(frame.bark.z,frame.bark.w) > 0.05, let seats = twigs.seats {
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
        // Powder flies up where a paw comes down in snow.
        guard let steps = pose.steps, pose.slip == 0, pose.crossing == nil, frame.bark.y > 0.05 else {return}
        e.pipeline(puff)
        for paw in Climb.Paw.allCases {
            let step = steps[paw], age = (pose.stride-step.landed)*pose.length/max(1,pose.speed)
            guard age > 0, age < 0.9 else {continue}
            let side = Season.weathered(step.hold.angle,from:pose.season.windFrom,lee:0)
            var deep = 0.22*side
            for patch in bed(pose.course,pose.wood) where patch.kind == .drift {deep = max(deep,patch.cover(step.hold.height,step.hold.angle))}
            deep *= frame.bark.y*(1-0.6*frame.bark.w)
            guard deep > 0.04 else {continue}
            let place = Course.radial(step.hold.angle)*(Course.radius+0.012)+SIMD3(0,step.hold.height,0)
            e.mesh(blade.order,offset:0,place:Placement(origin:F4(place,1),spin:F4(step.hold.angle,age,Float((step.beat*4+paw.rawValue)%997),deep),grow:Placement.on(1).grow),wind:nil)
            e.draw(.triangleStrip,count:4,instances:Self.powder)
        }
    }
}

/// The fine twigs of one tree and the seats of its icicles, on the graphics card.
struct Twigs {
    typealias V = SIMD3<Float>
    /// Sprays in one draw, the rows of corners along a shoot, and how many shoots a spray has close by, further off
    /// and far away. Crown.h has the same numbers. `sight` is where the next lot of them has faded.
    static let most = 24, rows = 6, shoots = [28,20,8], sight: [Float] = [7,15]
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
        for (i,v) in grove.wood.vertices.enumerated() where v.position.w == 1 && v.normal.y < -0.94 && v.uvAux.z > 0.028 && Self.hash(i,7) < 0.28 {
            guard hypotf(v.position.x,v.position.z) > 0.55 else {continue}
            let long = Self.hash(i,8), aside = Self.hash(i,9)-0.5
            drops.append(Seat(x:v.position.x+0.03*aside,y:v.position.y+0.006,z:v.position.z+0.03*(Self.hash(i,10)-0.5),length:0.05+0.40*long*long*long,wind:grove.woodWind[i]))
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
