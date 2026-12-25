import Foundation
import simd

private typealias V = SIMD3<Float>
private let up = V(0, 1, 0)
private let turn = Float.pi * 2

/// The side of the light by which the trees have grown: leaves turn to it and moss keeps away from it. The sun
/// itself moves, see SunPath.
enum OakSun {
    static let direction = simd_normalize(SIMD3<Float>(-0.34,0.932,0.19))
    static let wind: Float = 1.13
}

/// The rows of the trunk grid of one tree. They are the same 21.7 mm apart on every tree.
struct TrunkGrid {
    static let perMetre = Float(Grove.trunkRows)/Grove.trunkHeight
    /// Below this the trunk of a tree reached by a leap is a plain tube, down to the ground.
    static let deepest: Float = -5
    let base: Float, rows: Int
    var height: Float {Float(rows)/Self.perMetre}
    init(_ course: Course) {
        guard course.top == .broken else {(base,rows) = (Grove.trunkBase,Grove.trunkRows);return}
        base = max(-course.ground,Self.deepest)
        rows = Int(((course.length+1-base)*Self.perMetre).rounded(.up))
    }
}

/// One big limb: its first corner in the mesh of the wood, and its rings. For the rough outline in
/// Rim.swift. It stands here because some tests build the trees without that file.
struct RimStem {let first, sides, rings, limb: Int}

/// What a player would call a tree by: the one with the scar, the mossy one, the silver one. It
/// comes from the seed alone and changes no rule of the climb.
struct Habit {
    enum Mark: Int, CaseIterable { case scarred, burred, spiral, fluted, mossy, silver, snagged, plain }
    var mark = Mark.plain
    /// How far the furrows lean, in metres round the trunk for each metre up it.
    var grain: Float = 0
    /// Tiles of close bark round the trunk. Three give narrower plates than two.
    var plates: Float = 2
    /// More or less moss than the colour of the tree asks for, and how much of it silver crusts cover.
    var moss: Float = 0, crust: Float = 0
    /// Half the width of bare wood in a lightning scar, and the depth of the flutes, both in metres.
    var scar: Float = 0, flutes: Float = 0
    /// Knobbly growths for every ten metres of trunk.
    var burrs: Float = 0
    /// The girth of the limbs beyond their shoulders, dead twigs on each and stubs of lost ones.
    var girth: Float = 1, twigs = 7, stubs = 0
    /// How much of the oak's furrows and of the figure of its trunk the wood itself has. See Pine.swift.
    var relief: Float = 1, figure: Float = 1
    /// The share of limbs that a storm has broken off beyond their shoulders.
    var torn: Float = 0
    /// Which way the crown leans, to the open side, and how far its limbs reach there and fall short behind.
    var open: Float = 0, lean: Float = 0

    /// Which kind of plates it wears, and a number of its own, 0 to 1, that moves all that changes up the trunk.
    var rind = Rind.old, own: Float = 0
    /// Hollows where a limb rotted away, for every hundred metres.
    var hollows: Float = 0

    /// What barkSurface in Bark.h needs to know. It travels in `Placement.spin`, which trees do not use. The
    /// second number holds three: tiles, eight times the kind of plates, and the number of its own, halved.
    var shown: SIMD4<Float> {SIMD4(grain,plates+Float(8*rind.rawValue)+0.498*own,moss,crust)}

    init(_ seed: UInt32) {
        // The old oak of the practice run stays as it is.
        guard seed != 0 else {return}
        var mixed = (seed ^ 0x6d2b79f5) &* 0x9e3779b1
        mixed = (mixed ^ (mixed >> 15)) &* 0x85ebca6b
        var random = CanopySeed(seed:mixed ^ (mixed >> 13))
        _ = random.next()
        func between(_ a: Float, _ b: Float) -> Float {a+(b-a)*random.next()}
        // The first tree is the same one in every wood. This start gives it the scar.
        mark = Mark.allCases[(min(7,Int(random.next()*8))+1)%8]
        grain = between(-0.07,0.07)
        moss = between(-0.10,0.10)
        crust = between(0,0.35)
        plates = random.next() < 0.3 ? 3 : 2
        girth = between(0.90,1.08)
        twigs = 4+Int(random.next()*6)
        switch mark {
        case .scarred: scar = between(0.026,0.034); plates = 2
        case .burred: burrs = between(5,7); plates = 2
        case .spiral: grain = (random.next() < 0.5 ? -1 : 1)*between(0.24,0.36)
        case .fluted: flutes = 0.0075; girth = 1.08
        case .mossy: moss = 0.80; girth = 1.14; twigs = 5
        case .silver: moss = -0.35; crust = 1; girth = 0.92
        case .snagged: stubs = 3; twigs = 15; girth = 0.88
        case .plain: break
        }
        // Now and then a second mark, smaller than the first.
        let more = random.next()
        if scar == 0 && more < 0.10 {scar = 0.020}
        if burrs == 0 && more > 0.86 {burrs = 1.2}
        rind = Rind.of(seed,mark)
        own = 0.02+0.97*Float((seed &* 0x9e3779b1)>>12)/1048576
    }
}
extension Course {
    var habit: Habit {
        if kind == .pine {return Habit(pine:self)}
        if kind == .birch {return BirchTree.habit(seed)}
        if kind == .cherry || kind == .beech {return Habit(smooth:self)}
        var own = Habit(seed)
        // The practice oak and the first tree of a run keep the crowns they have. One oak in five after them
        // has been through a storm, and one in five stands at an edge with its crown to one side.
        guard top == .broken, ground > 1 else {return own}
        switch (seed ^ (seed >> 11))%5 {
        case 1: (own.torn,own.hollows) = (0.42,7); own.twigs += 3
        case 2: own.hollows = 4
        case 3: (own.open,own.lean) = (Float(seed%628)*0.01,0.34)
        default: break
        }
        return own
    }
}

/// A vertex of the climbed trunk in 28 bytes instead of 48, for a tall tree has over a million. The
/// place keeps its full accuracy, since claws stand on it. `TrunkPoint` in Bark.h reads it back.
struct TrunkVertex {
    let x, y, z: Float
    let normal: SIMD2<Int16>
    /// Open sky, then how much of a burr stands here.
    let shade: SIMD2<UInt16>
    /// Rounds of the chart. Its height follows from `y`.
    let turn: Float
    /// The scar, in tenths of a metre.
    let scar: SIMD2<Int16>
    init(_ v: OakVertex) {
        (x,y,z,turn) = (v.position.x,v.position.y,v.position.z,v.uvAux.x)
        // The sphere folded out into a square.
        let n = SIMD3(v.normal.x,v.normal.y,v.normal.z), m = n/(abs(n.x)+abs(n.y)+abs(n.z))
        var q = SIMD2(m.x,m.z)
        if m.y < 0 {q = SIMD2((1-abs(m.z))*(m.x < 0 ? -1 : 1),(1-abs(m.x))*(m.z < 0 ? -1 : 1))}
        func whole(_ v: SIMD2<Float>) -> SIMD2<Int16> {
            SIMD2<Int16>((v*32767).clamped(lowerBound:.init(repeating:-32767),upperBound:.init(repeating:32767)),rounding:.toNearestOrEven)
        }
        normal = whole(q)
        scar = whole(SIMD2(v.uvAux.z,v.uvAux.w)*10)
        shade = SIMD2<UInt16>((SIMD2(v.normal.w,v.position.w*4)*65535).clamped(lowerBound:.zero,upperBound:.init(repeating:65535)),rounding:.toNearestOrEven)
    }
}

/// Low-frequency shape, sampled once here for the wood, paws and eye clearance.
struct Bark {
    private let heightField, organisms: [UInt8]
    var complete: Bool { !heightField.isEmpty && !organisms.isEmpty }
    let course: Course
    let grid: TrunkGrid
    private let boughs: [Limb]
    /// The limbs that anything at a height may ask for, a quarter of a metre at a time, so that a tall tree does not go
    /// through all of its limbs for every corner. In the order of `boughs`.
    private let about: [Limb], abouts: [Int32]
    private static let shelf: Float = 4, reach: Float = 1.2
    private static func shelves(_ boughs: [Limb], _ grid: TrunkGrid) -> ([Limb],[Int32]) {
        var list = [Limb](), starts = [Int32(0)]
        for k in 0...Int((grid.height+1)*shelf) {
            let low = grid.base+Float(k)/shelf
            list += boughs.filter {$0.height > low-reach && $0.height < low+1/shelf+reach}
            starts.append(Int32(list.count))
        }
        return (list,starts)
    }
    /// Where they stand in `about`.
    private func beside(_ height: Float) -> Range<Int> {
        let k = max(0,min(abouts.count-2,Int((height-grid.base)*Self.shelf)))
        return Int(abouts[k])..<Int(abouts[k+1])
    }
    /// The radius and the open sky at every vertex of the drawn trunk, worked out once on all
    /// cores. Between vertices the bark is read from here, so claws, moss and eye meet the wood
    /// that is drawn.
    private var sheet = [SIMD2<Float>]()
    private var figure = Figure()
    /// How the trunk grew, for the wood that it built to hold itself. Only the picture bends. See TrunkLine.swift.
    private let line: TrunkLine?

    /// What gives one trunk an outline of its own, drawn from the seed. Lengths are in metres.
    private struct Figure {
        /// Out of round: half the difference, where the long axis points and how fast it turns.
        var oval = SIMD3<Float>.zero
        /// Uneven girth: amplitude, lobes round the trunk, radians per metre of height, phase.
        var waves: [SIMD4<Float>] = []
        /// Ribs: amplitude, count, spiral in radians per metre, phase.
        var ribs = SIMD4<Float>.zero
        /// Folds from the foot: angle, height of the ridge, half width, drift in radians per metre.
        var folds: [SIMD4<Float>] = []
        /// Burls: angle, height, size of the swelling, which way the grain curls.
        var burls: [SIMD4<Float>] = []
        /// An old wound: angle, height, depth of the hollow, height of its healed lip.
        var wound = SIMD4<Float>.zero
        /// Flutes run up from the root: depth, count, lean in radians per metre, phase.
        var flutes = SIMD4<Float>.zero
        /// Where the lightning went down: height, angle and half the width of the bare wood.
        var scar: [SIMD3<Float>] = []
        /// Burrs: angle, height, radius. The shader gives them their knobs.
        var burrs: [SIMD3<Float>] = []
        /// Hollows: angle, height, radius.
        var hollows: [SIMD3<Float>] = []
    }
    let habit: Habit

    /// A third of the metres climbed in the run when the climb of this tree begins, so that every height has the sun
    /// of the hour at which the squirrel comes there.
    let began: Float
    func sun(at height: Float) -> SIMD3<Float> {
        course.top == .crown ? Daylight.noon.way : Daylight(hour:Daylight.hour(metres:max(0,began+height/3))).way
    }

    /// The same bark on another tree. The scans are shared, not copied.
    init(_ other: Bark, course: Course, began: Float = 0) {
        self.began = began
        heightField = other.heightField
        organisms = other.organisms
        self.course = course
        habit = course.habit
        line = TrunkLine.of(course)
        grid = TrunkGrid(course)
        boughs = course.boughs
        (about,abouts) = Self.shelves(boughs,grid)
        shape()
    }

    init(_ bundle: Bundle = .main) {
        course = .practice
        line = nil
        began = 0
        habit = Habit(0)
        grid = TrunkGrid(.practice)
        boughs = Course.practice.boughs
        (about,abouts) = Self.shelves(boughs,grid)
        func read(_ name: String) -> [UInt8] {
            guard let url = bundle.url(forResource: name, withExtension: "bin"),
                  let bytes = try? Data(contentsOf: url), bytes.count == 256 * 2304 else {return []}
            return Array(bytes)
        }
        heightField = read("Height")
        organisms = read("Growth")
        shape()
    }

    /// Draws the figure of this tree, then lays out the radius of its whole trunk.
    private mutating func shape() {
        // Neighbouring trees have neighbouring seeds. Spread them before drawing from them.
        var mixed = course.seed &+ 0x9e3779b9
        mixed = (mixed ^ (mixed >> 16)) &* 0x85ebca6b
        mixed = (mixed ^ (mixed >> 13)) &* 0xc2b2ae35
        var random = CanopySeed(seed:mixed ^ (mixed >> 16))
        func between(_ a: Float, _ b: Float) -> Float {a+(b-a)*random.next()}
        func either() -> Float {random.next()<0.5 ? -1 : 1}
        // The old oak keeps a quieter figure.
        let share: Float = (course.seed == 0 ? 0.7 : 1)*habit.figure
        figure.oval = SIMD3(share*between(0.022,0.028),between(0,turn),either()*between(0.45,0.75))
        figure.waves = [SIMD4(share*between(0.022,0.028),1,between(3.6,4.4),between(0,turn)),
                        SIMD4(share*between(0.014,0.018),2,either()*between(6.8,8.2),between(0,turn)),
                        SIMD4(share*between(0.018,0.023),0,between(3.0,3.8),between(0,turn))]
        let spiral = random.next()<0.55 || course.seed == 0
        figure.ribs = SIMD4(share*between(0.005,0.009),Float(5+Int(random.next()*3)),
                            spiral ? either()*between(0.45,0.85) : between(-0.08,0.08),between(0,turn))
        let folds = course.seed == 0 ? 3 : 2+Int(random.next()*3)
        let first = between(0,turn)
        figure.folds = (0..<folds).map {
            SIMD4(first+turn*(Float($0)+between(-0.18,0.18))/Float(folds),share*between(0.028,0.042),
                  between(0.070,0.088),figure.ribs.z*0.25+between(-0.07,0.07))
        }
        // Burls and the wound sit on open bark, most of them where the climb can see them.
        let lay = course.figured
        func open(_ low: Float, _ high: Float) -> SIMD2<Float> {
            var best = SIMD2<Float>(0,low), room: Float = -1
            for _ in 0..<24 where room < 0.45 {
                let a = between(-1.5,1.5), y = between(low,high)
                var clear: Float = 1
                for limb in lay.boughs {clear = min(clear,gap(limb,a,y))}
                for other in figure.burls {clear = min(clear,hypot((a-other.x)*Course.radius,y-other.y)-0.3)}
                if clear > room {room = clear;best = SIMD2(a,y)}
            }
            return best
        }
        // A slow machine gives up on the types of this in one line.
        let more: Float = max(0,lay.length-18)/15
        let burls: Int = course.seed == 0 ? 1 : 1+Int(random.next()*2)+2*Int(more)
        for i in 0..<burls {
            let low = 9+7*Float(i-1)
            let at = i == 0 ? open(4.6,6.6) : open(low,min(low+6,lay.length-1.5))
            figure.burls.append(SIMD4(at.x,at.y,share*between(0.030,0.038),either()))
        }
        let at = open(1.2,2.8)
        let lipped = random.next()<0.6
        figure.wound = SIMD4(at.x,at.y,share*(lipped ? 0.020 : 0.032),share*(lipped ? 0.014 : 0.002))

        // The marks of the habit come last, so that the figure above is the same with and without them.
        if habit.flutes > 0 {
            figure.flutes = SIMD4(habit.flutes,Float(7+Int(random.next()*3)),habit.grain/Course.radius,between(0,turn))
        }
        if habit.scar > 0 {figure.scar = struck(between(-0.6,0.6))}
        if habit.burrs > 0 {
            for burl in figure.burls {figure.burrs.append(SIMD3(burl.x,burl.y,0.20))}
            for i in 0..<Int(habit.burrs*course.length/10) {
                let y = (Float(i)+random.next())*10/habit.burrs, a = between(-.pi,.pi), size = between(0.10,0.21)
                // Several in a row hang together, as they do where a trunk was once wounded.
                figure.burrs.append(SIMD3(a,y,size))
                if random.next() < 0.6 {figure.burrs.append(SIMD3(a+between(0.35,0.6),y+between(-0.2,0.25),size*0.7))}
            }
            figure.burrs.sort {$0.y < $1.y}
        }
        // Laid out by the limbs of another oak, one may have come under a limb of this one.
        if lay != course {
            let clear = figure.burls.filter {burl in boughs.allSatisfy {gap($0,burl.x,burl.y) >= 0.25}}
            figure.burls = clear
        }

        if habit.hollows > 0 {
            // From a chance of its own, so that all else stays where it was.
            var chance = CanopySeed(seed:(course.seed ^ 0x5bd1e995) &* 0x85ebca6b)
            _ = chance.next()
            for i in 0..<Int((habit.hollows*course.length/100).rounded(.up)) {
                let y = (Float(i)+0.15+0.7*chance.next())*100/habit.hollows, a = (chance.next()-0.5)*turn, size = 0.034+0.030*chance.next()
                let clear = boughs.allSatisfy {abs($0.height-y) > 0.75 || gap($0,a,y) > 0.42}
                    && !figure.scar.contains {abs($0.x-y) < 3} && y < course.length-1
                if clear && y > 0.6 {figure.hollows.append(SIMD3(a,y,size))}
            }
        }
        // A birch has an outline of its own. See Birch.swift.
        if course.birch {figure = Figure();figure.wound.y = -1000}
        let columns = Grove.trunkColumns, rows = grid.rows+1
        let bare = self
        sheet = [SIMD2<Float>](unsafeUninitializedCapacity:columns*rows) { buffer, filled in
            nonisolated(unsafe) let out = buffer
            DispatchQueue.concurrentPerform(iterations:rows) { j in
                let y = Float(j)/TrunkGrid.perMetre+bare.grid.base
                for k in 0..<columns {
                    let a = (Float(k)/Float(columns)-0.5)*turn
                    out.initializeElement(at:j*columns+k,to:SIMD2(bare.carved(a,y),bare.sheltered(a,y)))
                }
            }
            filled = columns*rows
        }
    }

    /// Lightning runs down the open bark between the limbs. The way goes from row to row of them,
    /// through the widest gap that is not far off the line so far.
    private func struck(_ start: Float) -> [SIMD3<Float>] {
        var at = start, way = [SIMD3(grid.base,start,habit.scar)]
        for height in Set(boughs.map(\.height)).sorted() {
            let near = boughs.filter {abs($0.height-height) < 0.8}
            func room(_ a: Float) -> Float {near.map {gap($0,a,height)}.min() ?? 1}
            let last = at
            func worth(_ a: Float) -> Float {min(0.30,room(a))-0.10*abs(a-last)}
            for k in -40...40 {
                let a = last+Float(k)*0.05
                if worth(a) > worth(at) {at = a}
            }
            way.append(SIMD3(height,at,habit.scar))
        }
        way.append(SIMD3(way.last!.x+9,at,habit.scar))
        return way
    }
    /// The middle of the scar at a height, and half the width of its bare wood there. It closes
    /// before it comes near a limb, whose foot wears the bark of the trunk.
    func scar(_ height: Float) -> SIMD2<Float> {
        let way = figure.scar
        guard let top = way.last, height < top.x else {return .zero}
        var low = 0, high = way.count-1
        while high-low > 1 {
            let mid = (low+high)/2
            if way[mid].x <= height {low = mid} else {high = mid}
        }
        let a = way[low], b = way[high], t = min(1,max(0,(height-a.x)/max(0.01,b.x-a.x)))
        let own = Float(course.seed%61)
        let angle = a.y+(b.y-a.y)*t*t*(3-2*t)+0.075*sin(1.3*height+own)+0.028*sin(4.3*height+1)
        var room: Float = 1
        for limb in boughs where abs(height-limb.height) < 0.7 {room = min(room,gap(limb,angle,height))}
        // Every few metres the bark has closed over it for a metre or two. Each stretch of bare wood
        // begins and ends in a long point.
        let along = height/5.6+0.37*own+0.11*sin(0.9*height+own), part = along-floor(along)
        let healed = ease(0,0.24,part)*(1-ease(0.54,0.80,part))*(0.84+0.16*sin(2.3*height+own))
        return SIMD2(angle,a.z*healed*ease(0.075,0.20,room))
    }
    /// How much of a burr stands there, 0 to 1. `near` are the ones that reach this height.
    fileprivate func burr(_ near: ArraySlice<SIMD3<Float>>, _ theta: Float, _ height: Float) -> Float {
        var most: Float = 0
        for b in near {
            let d = hypotf((theta-b.x).remainder(dividingBy:turn)*Course.radius,(height-b.y)*0.8)/b.z
            if d < 1.25 {most = max(most,1-d*0.8)}
        }
        return most <= 0 ? 0 : min(1,most*1.6)*open(theta,height)
    }
    /// What the shader is told of burrs and hollows in one number. Up to `lip` it is a burr. Round a hollow the bark
    /// has rolled in as over a burr, and from there to 1 lies the hole. `hollowed` in Bark.h has the same number.
    static let lip: Float = 0.62
    var holes: [SIMD3<Float>] {figure.hollows}
    func swollen(_ near: ArraySlice<SIMD3<Float>>, _ theta: Float, _ height: Float) -> Float {
        var most = near.isEmpty ? 0 : Self.lip*burr(near,theta,height)
        for h in figure.hollows where abs(height-h.y) < 0.36 {
            // Taller than wide, and pointed above, as a limb leaves it.
            let up = (height-h.y)/(h.z*(height > h.y ? 1.9 : 1.45)), x = (theta-h.x).remainder(dividingBy:turn)*Course.radius/h.z
            let d = hypotf(x*(1+0.12*sin(5*up+h.y)),up)
            if d < 1.9 {most = max(most,d < 1 ? Self.lip+(1-Self.lip)*min(1,(1-d)/0.5) : Self.lip*(1-(d-1)/0.9))}
        }
        return most
    }
    func burrs(near height: Float) -> ArraySlice<SIMD3<Float>> {
        guard let first = figure.burrs.firstIndex(where:{$0.y > height-0.35}) else {return []}
        let end = figure.burrs[first...].firstIndex {$0.y > height+0.35} ?? figure.burrs.endIndex
        return figure.burrs[first..<end]
    }

    /// The scan covers 18 m. Above and below it runs back and forth, so that no seam shows.
    static func scan(_ height: Float) -> Float {
        let h = abs(height).truncatingRemainder(dividingBy:36)
        return h > 18 ? 36-h : h
    }

    private func sample(_ data: [UInt8], _ theta: Float, _ height: Float) -> Float {
        guard !data.isEmpty else {return 127.5}
        let x = ((theta + course.barkTurn) / turn + 0.5) * 256 - 0.5
        let y = min(2303, max(0, (18 - Self.scan(height)) * 128 - 0.5))
        let a = Int(floor(x)), b = min(2302,Int(y))
        let f = x - floor(x), g = y - Float(b)
        let i = a & 255, k = (a + 1) & 255
        let lower = Float(data[b * 256 + i]) * (1 - f) + Float(data[b * 256 + k]) * f
        let upper = Float(data[(b + 1) * 256 + i]) * (1 - f) + Float(data[(b + 1) * 256 + k]) * f
        return lower * (1 - g) + upper * g
    }

    /// The scan stores lichen below 128 and moss above. Only moss cushions a grip.
    func growth(_ theta: Float, _ height: Float) -> Float {
        course.birch ? 0 : max(0,(sample(organisms,theta,height) - 128) / 127)
    }

    private func drawn(_ theta: Float, _ height: Float) -> SIMD2<Float> {
        let columns = Grove.trunkColumns
        var x = (theta/turn+0.5)*Float(columns)
        x -= floor(x/Float(columns))*Float(columns)
        let y = min(Float(grid.rows),max(0,(height-grid.base)*TrunkGrid.perMetre))
        let i = Int(x) % columns, k = (i+1) % columns, b = min(grid.rows-1,Int(y))
        let f = x-floor(x), g = y-Float(b)
        let lower = sheet[b*columns+i]*(1-f) + sheet[b*columns+k]*f
        let upper = sheet[(b+1)*columns+i]*(1-f) + sheet[(b+1)*columns+k]*f
        return lower*(1-g) + upper*g
    }

    func radius(_ theta: Float, _ height: Float) -> Float {drawn(theta,height).x}

    /// Where the eye may ride: the broad form without the plates, furrows and curled grain,
    /// averaged over a hand's width so that the view rises over a swelling and settles into a
    /// hollow without a jolt.
    func stance(_ theta: Float, _ height: Float) -> Float {
        var sum: Float = 0
        for across in -1...1 {
            for along in -2...2 {
                let weight = Float((2-abs(across))*(3-abs(along)))
                sum += weight * form(theta+Float(across)*0.2,height+Float(along)*0.07)
            }
        }
        return Course.radius + sum/36 + taper(height)
    }

    /// The radius worked out from the scan and the form of the tree.
    private func carved(_ theta: Float, _ height: Float) -> Float {
        let detail = (sample(heightField,theta,height) / 255 - 0.5) * (course.birch ? BirchTree.relief(course,height) : 0.036*habit.relief)
        let rib = course.birch ? 0 : sin(9 * theta + 0.58 * height) * 0.003 + cos(17 * theta - height * 1.3) * 0.0016
        return Course.radius + detail + rib*habit.relief + form(theta,height) + taper(height) + root(theta,height) + uneven(theta,height) + web(theta,height)
    }

    // MARK: The joint of a limb

    /// One and the same oval, 1 on the outline that the rules know, more outside of it.
    private static func oval(_ limb: Limb, _ theta: Float, _ height: Float) -> (x: Float, y: Float, d: Float) {
        let x = (theta-limb.angle).remainder(dividingBy:turn)/limb.halfWidth, y = (height-limb.height)/limb.radius
        return (x,y,hypotf(x,y))
    }
    /// Wood that a trunk lays down round the foot of a limb, over the collar that is in `form`. The web is wider above
    /// than at the sides and widest below. On the outline it is `most` high, and nothing where a body may pass by.
    /// `form` does not know it, so the eye does not ride over it.
    static let most: Float = 0.012
    func web(_ theta: Float, _ height: Float) -> Float {
        var out: Float = 0
        for i in beside(height) where abs(height-about[i].height) < 0.62 {
            let limb = about[i], (_,y,d) = Self.oval(limb,theta,height)
            guard d > 0.55 && d < 2.3 else {continue}
            let up = y/d
            if d < 1 {out = max(out,Self.most*BirchTree.smooth(0.55,1,d));continue}
            let wide = 0.50+(up > 0 ? 0.40 : 0.80)*up*up, t = min(1,(d-1)/wide)
            out = max(out,Self.most*(1-t)*(1-t))
        }
        let seam = ridge(theta,height)
        return seam.there <= 0 ? out : out+Joint.of(course.kind).high*seam.there*exp(-seam.off*seam.off*Joint.steep)
    }
    /// The line of bark that is pushed up where trunk and limb grow against each other: over the limb, and down both
    /// sides of it like a moustache. How much of one is there, and how far off its crest this is, in units of
    /// `Joint.span`, above 0 over it.
    func ridge(_ theta: Float, _ height: Float) -> (there: Float, off: Float) {
        let kind = Joint.of(course.kind)
        var best = (there:Float(0),off:Float(1))
        for i in beside(height) where abs(height-about[i].height) < 0.62 {
            let limb = about[i], a = limb.halfWidth*Course.radius, own = limb.angle*5+limb.height
            let x = (theta-limb.angle).remainder(dividingBy:turn)*Course.radius, y = height-limb.height
            let reach = a*(kind.reach+0.12*sin(own)), along = abs(x)/reach
            guard along < 1 else {continue}
            // It keeps a finger's breadth off the outline over the limb and then falls away from it.
            let lean = 0.07*x*sin(own*1.7)/a
            let line = limb.radius+kind.lift+lean*limb.radius-kind.fall*limb.radius*powf(along,kind.bow)+kind.stray*(sin(x*37+own)+0.6*sin(x*83+2*own))
            let slope = kind.fall*limb.radius*kind.bow*powf(max(0.02,along),kind.bow-1)/reach
            let off = (y-line)/(1+slope*slope).squareRoot()/Joint.span
            guard abs(off) < 1 else {continue}
            let there = (1-ease(0.55,1,along))*(1-ease(0.70,1,abs(off)))
            if there > best.there {best = (there,off)}
        }
        return best
    }
    /// How far the furrows of the trunk give way to a limb, in radians round it: they part over it and run round its foot
    /// like water round a post. The chart of the bark is laid out by this, on the trunk and on the web alike.
    func flow(_ theta: Float, _ height: Float) -> Float {
        var out: Float = 0
        let much = Joint.of(course.kind).flow
        for i in beside(height) where abs(height-about[i].height) < 0.56 {
            let limb = about[i], (x,_,d) = Self.oval(limb,theta,height)
            guard d < 3 else {continue}
            // Inside the oval they keep the way that they have on its rim, or the chart would fold over.
            let near = max(1,d)
            out -= much*x*limb.halfWidth/(near*near)*(1-BirchTree.smooth(1.5,3,d))
        }
        return out
    }

    /// Swellings and hollows from a hand to a forearm long, which no trunk is without. Paws and claws feel them, for they
    /// are in the radius. The eye does not ride over them, so they are no part of `form`. Near a limb there are none.
    private func uneven(_ theta: Float, _ height: Float) -> Float {
        let much: Float = switch course.kind {
        case .oak: course.seed == 0 ? 0.7 : 1
        case .pine, .birch: 0.6
        case .cherry, .beech: 1.15
        }
        let own = Float(course.seed%89)*0.37
        let long = 0.0075*sin(11.3*height+2*theta+own+1.1*sin(3.1*height+theta))
        let short = 0.0055*sin(19.7*height-3*theta+2*own+0.9*sin(2*theta+5.1*height))+0.0035*sin(33*height+5*theta+3*own+sin(7.3*height))
        let some = 0.6+0.4*sin(0.9*height+theta+own)
        guard abs(long+short) > 0.0004 else {return 0}
        return much*some*(long+short)*open(theta,height)
    }

    /// A crown thins out above the finish. A broken trunk is as thick at the top as it was climbed.
    private func taper(_ height: Float) -> Float {course.top == .crown ? -max(0,height-18)*0.024 : 0}

    /// Below the start the trunk spreads into roots, down to the forest floor.
    private func root(_ theta: Float, _ height: Float) -> Float {
        guard height < 0, course.ground < 1 else {return 0}
        let t = min(1,-height/course.ground)
        let toes = 0.5+0.5*cos(5*theta+0.8*sin(2*theta)+Float(course.seed%7))
        return t*t*(0.07+0.17*toes*toes)
    }

    /// Everything that is broader than the bark: the collars and buttresses of the limbs, and
    /// away from them the figure of the trunk, held to 44 mm either way.
    private func form(_ theta: Float, _ height: Float) -> Float {
        var collar: Float = 0
        for i in beside(height) where abs(height - about[i].height) < 0.65 {
            let limb = about[i]
            let dy = (height - limb.height) / (limb.radius * 1.46)
            let t = 2 * sin((theta - limb.angle) * 0.5) / limb.halfWidth
            let d = t * t + dy * dy
            collar += limb.radius * 0.46 * exp(-d * 1.32)
        }
        let joint = collar + buttress(theta, height)
        let free = open(theta,height)
        if free == 0 {return joint}
        let limit: Float = 0.044
        return joint + free*(limit*tanh((joint + figured(theta,height))/limit) - joint)
    }

    private func ease(_ a: Float, _ b: Float, _ x: Float) -> Float {
        let t = min(1,max(0,(x-a)/(b-a)))
        return t*t*t*(t*(t*6-15)+10)
    }

    /// A lower bound on the distance to the collision ellipse of a limb, so that holds err wide.
    private func gap(_ limb: Limb, _ theta: Float, _ height: Float) -> Float {
        let x = (theta - limb.angle).remainder(dividingBy: turn) * Course.radius
        let a = limb.halfWidth * Course.radius
        return (hypot(x / a, (height - limb.height) / limb.radius) - 1) * min(a, limb.radius)
    }

    /// Where resin has run down from a wound of a pine, 0 to 1. It starts at the old wound and at the burls,
    /// and goes down in a few narrow tongues.
    func resin(_ theta: Float, _ height: Float) -> Float {
        var most: Float = 0
        for (i,at) in ([figure.wound]+figure.burls).enumerated() where height < at.y+0.10 && height > at.y-1.0 {
            let x = (theta-at.x).remainder(dividingBy:turn)*Course.radius, down = at.y-height
            let own = simd_fract(at.y*7.31+Float(i)*0.37)
            for k in 0..<3 {
                let shift = 0.030*(Float(k)-1)+0.012*sin(own*40+Float(k)*3), long = 0.25+0.6*simd_fract(own*(3.7+Float(k)*2.9))
                let off = (x-shift-0.010*sin(height*17+own*20+Float(k)*2))/(0.011+0.010*max(0,1-down/0.10))
                most = max(most,exp(-off*off)*(1-ease(long*0.55,long,down))*ease(-0.05,0.02,down))
            }
        }
        return most*open(theta,height)
    }

    /// 0 within 12 cm of a limb's outline, where the shape that was tested stays, and 1 well away.
    private func open(_ theta: Float, _ height: Float) -> Float {
        var free: Float = 1
        for i in beside(height) where abs(height - about[i].height) < 0.75 {
            let limb = about[i]
            free *= ease(0.12, 0.46, gap(limb,theta,height))
        }
        return free
    }

    /// Distance from the middle of a burl or wound, 1 at its edge.
    private func reach(_ at: SIMD4<Float>, _ theta: Float, _ height: Float, _ wide: Float, _ tall: Float) -> (Float, Float) {
        let x = (theta - at.x).remainder(dividingBy: turn) * Course.radius / wide, y = (height - at.y) / tall
        return (hypot(x,y), atan2(y,x))
    }

    private func fold(_ fold: SIMD4<Float>, _ theta: Float, _ height: Float) -> Float {
        let x = (theta - fold.x - fold.w*height).remainder(dividingBy: turn) * Course.radius / fold.z
        // A ridge with a shallow gutter on either side of it.
        return fold.y * (1 - 0.34*x*x) * exp(-0.62*x*x) * (1 - ease(0.7, 5, height))
    }

    /// How far the outline of this tree stands out from, or in from, a round trunk.
    private func figured(_ theta: Float, _ height: Float) -> Float {
        let grown = line?.swelling(course,theta,height) ?? 0
        if course.birch {return BirchTree.figured(course,theta,height)+0.6*grown}
        let oval = figure.oval
        var out = grown + oval.x * cos(2*(theta - oval.y - oval.z*height - 0.5*sin(0.9*height + oval.y)))
        for wave in figure.waves {
            out += wave.x * cos(wave.y*theta + 2*wave.w) * sin(wave.z*height + wave.w + 0.6*sin(1.3*height + wave.w))
        }
        out += figure.ribs.x * cos(figure.ribs.y*(theta - figure.ribs.z*height) + figure.ribs.w)
        let flutes = figure.flutes
        if flutes.x > 0 {
            // Broad backs with narrow gutters between them, shallower the higher they go.
            let back = abs(cos(0.5*(flutes.y*(theta-flutes.z*height)+flutes.w)))
            out += flutes.x*(2*back.squareRoot()-1)*(0.45+0.55*exp(-0.09*max(0,height)))
        }
        for ridge in figure.folds where height < 5 {out += fold(ridge,theta,height)}
        for burl in figure.burls where abs(height - burl.y) < 0.34 {
            let (d,_) = reach(burl,theta,height,0.21,0.31)
            if d < 1 {out += burl.z * (1-d*d)*(1-d*d)*(1-d*d)}
        }
        let wound = figure.wound
        if abs(height - wound.y) < 0.6 {
            let (d,_) = reach(wound,theta,height,0.12,0.29)
            if d < 1 {out -= wound.z * (1-d*d)*(1-d*d)*(1-d*d)}
            let lip = (d - 0.95)/0.4
            out += wound.w * exp(-lip*lip)
        }
        return out
    }

    /// The curled grain of a burl, -1 to 1 and nothing outside it. Too fine for the eye to ride,
    /// so it only turns the normal and darkens the creases.
    private func curl(_ theta: Float, _ height: Float) -> Float {
        var grain: Float = 0
        for burl in figure.burls where abs(height - burl.y) < 0.3 {
            let (d,a) = reach(burl,theta,height,0.19,0.27)
            if d >= 1 {continue}
            grain += sin(17*d + burl.w*2*a + 1.3*sin(3*a + burl.y)) * (1-d*d) * min(1,4*d)
        }
        return grain
    }

    /// Wood laid down to carry each bough: a swelling below it with flutes running up into
    /// the collar, a flatter far side and a crease of bark over the top. Held to a few
    /// millimetres round every collision outline, so a graze still meets the drawn wood.
    private func buttress(_ theta: Float, _ height: Float) -> Float {
        func ease(_ a: Float, _ b: Float, _ x: Float) -> Float {
            let t = min(1,max(0,(x-a)/(b-a)))
            return t*t*(3-2*t)
        }
        var shape: Float = 0, limit: Float = 0.0176
        for i in beside(height) where abs(height - about[i].height) < 1.15 {
            let limb = about[i]
            let turned = (theta - limb.angle).remainder(dividingBy: turn)
            let x = turned * Course.radius, y = height - limb.height, below = -y
            let a = limb.halfWidth * Course.radius
            limit = min(limit, 0.0038 + 0.0138 * ease(0.12, 0.21, gap(limb,theta,height)))
            let width = a * (1.02 - 0.38 * ease(0.2, 0.9, below))
            let across = exp(-x*x / (width*width))
            shape += 0.022 * ease(0.08, 0.40, below) * (1 - ease(0.45, 0.98, below)) * across
            let flute = ease(-0.05, 0.2, below) * (1 - ease(0.5, 0.92, below))
            shape += 0.0065 * flute * exp(-x*x / (2.4*width*width)) * cos(x/0.0235 + 0.9*sin(y*7 + limb.height))
            let far = max(0,-cos(turned)), drop = (below - 0.3) / 0.32
            shape -= 0.010 * far * far * exp(-drop*drop)
            // The ridge arches over the root and runs a little way down both sides.
            let crest = (y - limb.radius - 0.022 + 1.5*x*x) / 0.019
            shape += 0.007 * exp(-crest*crest - x*x/(1.4*a*a))
        }
        return limit * tanh(shape / limit)
    }

    func normal(_ a: Float, _ y: Float) -> SIMD3<Float> {
        let t = point(a+0.024,y) - point(a-0.024,y)
        let v = point(a,y+0.009) - point(a,y-0.009)
        let n = simd_normalize(simd_cross(t,v))
        let grain = curl(a,y)
        if grain == 0 {return n}
        let free = open(a,y)
        let across = (curl(a+0.03,y) - curl(a-0.03,y)) / (0.06*Course.radius)
        let along = (curl(a,y+0.009) - curl(a,y-0.009)) / 0.018
        return simd_normalize(n - 0.0045*free*(across*Course.tangent(a) + along*SIMD3<Float>(0,1,0)))
    }

    func shade(_ a: Float, _ y: Float) -> Float {
        var occlusion: Float = 1
        for i in beside(y) where abs(y - about[i].height) < 0.7 {
            let limb = about[i]
            let x = 2 * sin((a-limb.angle)/2)/limb.halfWidth
            let h = (y - limb.height + 0.055) / limb.radius
            occlusion *= 1 - 0.46 * exp(-0.65 * (x*x + h*h))
            // Little light finds its way into the upper angle.
            let above = (y-limb.height)/limb.radius-0.98
            occlusion *= 1 - 0.42 * exp(-above*above*9 - 0.9*x*x)
        }
        return occlusion * drawn(a,y).y
    }

    /// Whether a limb is near enough to change anything there.
    func jointed(_ height: Float) -> Bool {beside(height).contains {abs(height-about[$0].height) < 0.62}}

    /// The share of the sky that the figure of the trunk leaves open. Less reaches into the
    /// hollows, the gutters beside the folds, the curled grain and the old wound.
    private func sheltered(_ a: Float, _ y: Float) -> Float {
        let free = open(a,y)
        if free == 0 {return 1}
        var shut = 3.2 * max(0, -figured(a,y)) + 0.2 * max(0, -curl(a,y))
        for ridge in figure.folds where y < 5 {shut += 5 * max(0, -fold(ridge,a,y))}
        if abs(y - figure.wound.y) < 0.4 {
            let (d,_) = reach(figure.wound,a,y,0.12,0.29)
            shut += 0.42 * (1 - ease(0.25, 0.85, d))
        }
        return 1 - free*min(0.55,shut)
    }

    func point(_ theta: Float, _ y: Float) -> SIMD3<Float> {
        Course.radial(theta) * radius(theta, y) + SIMD3(0, y, 0)
    }
}

/// How trunk and limb grow together in each kind of tree. Bark.h draws the ridge, and `crotch` there has the same span.
struct Joint {
    /// How far the furrows give way, how high the ridge stands, how far it reaches to each side in shares of the limb's
    /// half width, how far over the limb it lies, how far its ends fall and how suddenly, and how much it strays.
    let flow, high, reach, lift, fall, bow, stray: Float
    /// The number on a corner runs from -1 to 1 over twice so many metres.
    static let span: Float = 0.055, steep: Float = 9
    /// The girth of a limb beyond its foot, in shares of the one that the rules have there. The difference is the web.
    static let slim: Float = 0.80
    static func of(_ kind: TreeKind) -> Joint {
        switch kind {
        case .oak: Joint(flow:0.55,high:0.007,reach:1.35,lift:0.020,fall:0.75,bow:2.2,stray:0.0028)
        case .pine: Joint(flow:0.50,high:0.005,reach:1.15,lift:0.018,fall:0.50,bow:2.2,stray:0.0026)
        case .birch: Joint(flow:0.35,high:0.005,reach:1.60,lift:0.022,fall:1.30,bow:1.7,stray:0.0018)
        case .cherry: Joint(flow:0.40,high:0.006,reach:1.40,lift:0.018,fall:0.85,bow:1.9,stray:0.0018)
        case .beech: Joint(flow:0.35,high:0.004,reach:1.95,lift:0.018,fall:1.55,bow:1.45,stray:0.0012)
        }
    }
    static func girth(_ ring: Int) -> Float {slim+(1-slim)*BirchTree.smooth(7,16,Float(ring))}
}

struct CanopySeed {
    var seed: UInt32 = 0x95e72a11
    mutating func next() -> Float {
        seed = seed &* 1664525 &+ 1013904223
        return Float(seed >> 8) / 16777216
    }
}

/// In metres, one wind for the whole wood. Each ring carries how free it
/// is and where it stands, so a gust can cross the crown. Adjacent twigs use
/// the same value at a fork. A leaf inherits the exact interpolation of the
/// two rings it grows between. Only the free blade turns about its stalk.
/// Common.h repeats these sums. Change both together.
enum OakBreeze {
    typealias V = SIMD3<Float>
    typealias Weight = SIMD4<Float>
    static let extent:Float = 0.165
    /// The level direction the wind blows towards. The far side of the trunk is its lee.
    static let bearing = V(0.829,0,0.559)

    /// Freedom, then freedom times x, z and y. Linear blends keep the place.
    static func weight(_ point:V) -> Weight {
        let r = hypotf(point.x,point.z)
        let free = max(0,min(1,(r-0.74)/3.15))
        let bend = free*free*(3-2*free)
        return Weight(bend,bend*point.x,bend*point.z,bend*point.y)
    }
    /// A leaf stalk's share. Close in, the wood is still, but a blade there
    /// must still know where it is or it could not turn in the gust.
    static func stalk(_ point:V) -> Weight {
        let w = weight(point)
        return w.x>=0.0001 ? w : Weight(1,point.x,point.z,point.y)*0.0001
    }
    static func clock(_ phase:Float) -> Weight {
        Weight(phase,0,0,0)
    }
    static func place(_ weight:Weight) -> V {
        V(weight.y,weight.w,weight.z)/weight.x
    }
    private static func ease(_ low:Float,_ high:Float,_ value:Float) -> Float {
        let t = max(0,min(1,(value-low)/(high-low)))
        return t*t*(3-2*t)
    }
    /// Nothing for a lull, one for the full gust. It travels downwind at
    /// 3.2 m/s and barely reaches close behind the trunk. The three rates
    /// share no period, so the lulls come at uneven times.
    static func gust(time:Float,at p:V) -> Float {
        let along = p.x*bearing.x+p.z*bearing.z
        let r = hypotf(p.x,p.z)
        let open = 1-0.82*ease(-0.2,0.75,along/max(0.01,r))*(1-ease(1.4,3.8,r))
        let t = time-along/3.2
        let swell = sin(t*0.47+5.3)+0.7*sin(t*0.761+4.23)+0.45*sin(t*0.2113+0.23)
        return open*ease(-0.3,1.5,swell)
    }
    static func offset(_ weight:Weight, _ clock:Weight) -> V {
        guard weight.x>0 else {return .zero}
        let time = clock.x/OakSun.wind
        let p = place(weight)
        let lift = max(0,min(1,(p.y+2)/17))
        let a = 0.054+0.047*lift, b = 0.012+0.015*lift
        // Heavy wood answers first. The free ends follow.
        let g = gust(time:time-0.45*weight.x,at:p)
        let phase = -p.x*0.82-p.z*0.37+p.y*0.43
        let ripple = p.z*1.12-p.x*1.36+p.y*0.29
        let main = a*(0.4*g+(0.1+0.38*g)*sin(1.13*time+phase))
        let across = a*0.2*g*sin(1.87*time+1.3*phase)
        let fine = b*(0.15+0.85*g)*sin(2.74*time+ripple)
        return V(bearing.x*main-bearing.z*across+0.6*fine,
                 -0.13*main+0.8*fine,
                 bearing.z*main+bearing.x*across+0.5*fine)*weight.x
    }
    /// The furthest `offset` can ever carry a ring, on each axis.
    static func reach(_ weight:Weight) -> V {
        guard weight.x>0 else {return .zero}
        let lift = max(0,min(1,(place(weight).y+2)/17))
        let a = 0.054+0.047*lift, b = 0.012+0.015*lift
        let main = 0.88*a, across = 0.2*a
        return V(bearing.x*main+bearing.z*across+0.6*b,
                 0.13*main+0.8*b,
                 bearing.z*main+bearing.x*across+0.5*b)*weight.x
    }
    /// How loud the leaves are beside the squirrel. It follows the gust at
    /// that height and side, with a little more while the branch is swinging.
    static func rustle(time:Float,height:Float,angle:Float) -> Float {
        guard time.isFinite && height.isFinite && angle.isFinite else {return 0}
        let p = Course.radial(angle)*2.6+V(0,height+0.66,0)
        let w = weight(p)
        func at(_ t:Float) -> V {offset(w,clock(t*OakSun.wind))}
        let speed = simd_length(at(time+0.05)-at(time-0.05))/0.1
        return min(1,0.8*gust(time:time-0.45*w.x,at:p)+0.2*min(1,speed/0.1))
    }

}

/// The forest keeps moving on the start and result screens. Starting a
/// new run carries the wind on. Do not catch up after a suspension.
struct ForestClock {
    private var previous:Double?
    private(set) var elapsed:Double = 0
    mutating func sample(at stamp:Double, running:Bool) -> Float {
        defer {previous = stamp}
        if running, let previous {
            elapsed += min(0.1,max(0,stamp-previous))
        }
        return Float(elapsed)
    }
    /// The shaders get a 32-bit float, which moves in 4 ms steps after twelve hours.
    /// Start over after an hour. The view jumps back to the ground on a new run
    /// anyway, so the change in the wind does not show.
    mutating func beginRun() {
        if elapsed > 3600 {elapsed = 0}
    }
}

struct Grove {
    typealias V = SIMD3<Float>
    // A separate silhouette for each pass. The first six segments always
    // keep the physical shoulder. From there, specify the outward reach,
    // rise, sag, lateral sweep, elbow and positions of the larger forks.
    struct Leader {
        let reach, rise, sag, sweep, elbow:Float
        let forks:[Int]
        let shoot:Int
        init(_ reach:Float,_ rise:Float,_ sag:Float,_ sweep:Float,_ elbow:Float,_ forks:[Int],_ shoot:Int) {
            self.reach = reach; self.rise = rise; self.sag = sag
            self.sweep = sweep; self.elbow = elbow
            self.forks = forks; self.shoot = shoot
        }
    }

    static let leaders = [
        Leader(2.80, 1.10, 0.19, 0.78,-0.34,[32,24,13], 8),
        Leader(3.12,-0.08,-0.48,-0.96, 0.28,[32,18],   9),
        Leader(1.68, 1.93, 0.08,-0.76,-0.23,[32,26,17,11],7),
        Leader(2.12, 0.53,-0.36, 1.12, 0.44,[32,28,12],10),
        Leader(1.94, 1.17,-0.23,-0.78, 0.27,[32,20],  12),
        Leader(2.43, 0.28, 0.36, 0.92,-0.26,[32,19,13],0),
        Leader(1.75, 0.91, 0.27, 0.72, 0.39,[32,14],   9),
        Leader(2.85, 1.55,-0.26,-0.94,-0.32,[32,27,19],0),
        Leader(2.17,-0.14,-0.41, 0.64, 0.23,[32,22,15],10),
        Leader(1.49, 1.63, 0.19,-0.63, 0.29,[32,19],   8),
        Leader(2.53, 0.96, 0.23, 1.05,-0.48,[32,26,16],0),
        Leader(2.74, 0.38,-0.34,-1.11, 0.32,[32,13],  11)
    ]


    static let trunkColumns = 144, trunkRows = 1152
    static let trunkBase: Float = -0.5, trunkHeight: Float = 25
    static let collarSides = 64
    var trunk = OakMesh(), wood = OakMesh(), leaves = OakMesh()
    let bark: Bark
    var leafWind = [OakBreeze.Weight](), woodWind = [OakBreeze.Weight]()
    #if CHECK_COLLARS
    var leafCells = [Int]()
    private(set) var collars: [(limb: Limb, base: Int)] = []
    var leafAnchors: [SIMD3<Float>] = []
    #endif
    /// The needles of a pine, which has no leaves.
    var tufts = [Tuft](), tuftWind = [OakBreeze.Weight]()
    var random = CanopySeed()
    /// Rows of the trunk grid that are wood. Above a broken top there is nothing to draw.
    private(set) var trunkTop: Int
    /// Where each limb with its twigs and leaves ends in the index lists, for a limb that breaks.
    private(set) var limbRanges = [(wood:Int,leaves:Int)]()
    /// The rings of the big limbs: the first corner, the sides and how many. A limb wears its rim over them, see Rim.swift.
    private(set) var stems = [RimStem]()
    /// The limbs that a storm has broken off.
    private(set) var torn = [Limb]()
    /// Where the needles of each limb end in the list.
    private(set) var tuftEnds = [Int]()

    /// On another tree the same twelve growth patterns come in another order.
    private func profile(_ i: Int) -> Int {(i + Int(bark.course.seed % 12)) % Self.leaders.count}
    private func leader(_ i: Int) -> Leader {Self.leaders[profile(i)]}

    init(bark: Bark) {
        self.bark = bark
        trunkTop = bark.grid.rows
        let course = bark.course
        random.seed ^= course.seed
        growTrunk()
        for (i, limb) in course.boughs.enumerated() {
            let r = Course.radial(limb.angle), tangent = Course.tangent(limb.angle)
            let start = up * limb.height + r * (Course.radius - 0.095)
            let reach: Float = limb.angle >= 0 ? 1 : -1
            #if CHECK_COLLARS
            collars.append((limb, wood.vertices.count))
            #endif
            switch course.kind {
            case .pine: pineLimb(limb,i,first:i < course.limbs.count)
            case .birch: birchLimb(limb,long:i < course.limbs.count)
            case .oak, .cherry, .beech: bough(start, r + tangent * (0.15 * reach) + up * 0.18, limb.radius, 2.85, i < course.limbs.count ? 3 : 2, limb.height, reach, collar: limb, leader: leader(i))
            }
            tuftEnds.append(tufts.count)
            limbRanges.append((wood:wood.indices.count,leaves:leaves.indices.count))
        }
        // A crowned extension above the measured run keeps the finish inside the canopy.
        if course.top == .broken {breakTop()}
        for i in 0..<(course.top == .crown ? 9 : 0) {
            let angle = Float(i) * 2.4
            let axis = Course.radial(angle)
            let y = 18.9 + Float(i) * 0.59
            bough(up*y + axis*0.11, axis + up*0.63, 0.105, 2.6, 2, y, 1)
        }
        if bark.grid.base > -course.ground {
            // Far below the landing nobody comes near, so the trunk is a plain tube down there.
            let from = bark.grid.base+0.3, steps = 10
            let points = (0...steps).map {up*(from+(-course.ground-from)*Float($0)/Float(steps))}
            let widths = (0...steps).map {(k: Int) -> Float in
                let t = Float(k)/Float(steps)
                return 0.292+0.13*t+(k == steps ? 0.25 : 0)
            }
            tube(points:points,widths:widths,sides:40,elevation:from,shade:0.8)
        }
        precondition(wood.vertices.count == woodWind.count && leaves.vertices.count == leafWind.count)
    }

    private mutating func growTrunk() {
        let cols = Self.trunkColumns, rows = bark.grid.rows, bark = bark, course = bark.course
        // A tall tree has over a million of these, and it grows while the squirrel runs.
        trunk.vertices = [OakVertex](unsafeUninitializedCapacity:(cols+1)*(rows+1)) { buffer, filled in
            nonisolated(unsafe) let out = buffer
            DispatchQueue.concurrentPerform(iterations:rows+1) { j in
                let y = Float(j)/TrunkGrid.perMetre+bark.grid.base
                // The scar goes to the shader as a direction from the axis, as long as it is wide. Round the
                // trunk it is the same everywhere, so no seam can cut it.
                let wept = course.kind == .pine
                let scar = bark.scar(y), burrs = bark.burrs(near:y), jointed = bark.jointed(y)
                let limbs = bark.course.birch ? bark.course.boughs.filter {abs($0.height-y) < 0.8} : []
                for k in 0...cols {
                    // Keep two UV values at the join but give them identical
                    // geometry. Evaluating sin at opposite ends of Float.pi
                    // can separate the projected edges by a fraction of a pixel.
                    let u = Float(k)/Float(cols), a = k==cols ? -Float.pi : (u-0.5)*turn
                    // Like the blend of a limb, a burr has the first quarter above the whole number to itself.
                    var burr = burrs.isEmpty && bark.holes.isEmpty ? 0 : 0.25*bark.swollen(burrs,a,y)
                    // No further round than a scar can ever be seen. The rest of the trunk need not ask for it.
                    let far = abs((a-scar.x).remainder(dividingBy:turn)) > 0.9
                    var struck: SIMD2<Float> = far ? .zero : scar.y*SIMD2(sin(scar.x),cos(scar.x))
                    if wept {struck = SIMD2(0.1*bark.resin(a,y),0)}
                    // The ridge over a limb: how much of it there is, below 0, and how far off its crest. On an oak it
                    // points into the trunk and along it, for outwards is the way of a scar.
                    let seam = jointed ? bark.ridge(a,y) : (there:0,off:1)
                    if seam.there > 0 {
                        struck = course.kind == .oak ? -0.1*seam.there*SIMD2(sin(a),cos(a))+0.1*seam.off*SIMD2(cos(a),-sin(a))
                                                     : 0.1*SIMD2(-seam.there,seam.off)
                    }
                    let lies = jointed ? bark.flow(a,y)/turn : 0
                    // A birch has neither burrs nor scars. There the same places say how black it is and where a brow lies.
                    if bark.course.birch {(burr,struck) = (0.25*BirchTree.black(bark.course,a,y),SIMD2(0.1*BirchTree.brow(limbs,a,y),0))}
                    out.initializeElement(at:j*(cols+1)+k,to:OakVertex(bark.point(a,y),bark.normal(a,y),
                        [u+lies+bark.course.barkTurn/turn,(18-Bark.scan(y))/18],material:burr,occlusion:bark.shade(a,y),
                                                                          aux:struck))
                }
            }
            filled = (cols+1)*(rows+1)
        }
        #if CHECK_CULLING
        for j in 0..<rows {
            for k in 0..<cols {
                let m = UInt32(j*(cols+1)+k), b = m + UInt32(cols+1)
                trunk.indices += [m,m+1,b,b,m+1,b+1]
            }
        }
        #endif
    }

    /// The trunk ends in torn wood a hand above the last grip. The rows above fold away inside,
    /// and a splintered face with the rings of the heartwood closes the hole.
    private mutating func breakTop() {
        let span = Self.trunkColumns+1
        let rim = Int(((bark.course.length+0.10-bark.grid.base)*TrunkGrid.perMetre).rounded())
        trunkTop = rim
        let seed = random.next()*turn
        func tear(_ a: Float) -> Float {
            0.034*sin(a*3+seed)+0.022*sin(a*7-seed*2)+0.014*abs(sin(a*23+seed*3))
        }
        // Bark breaks plate by plate: a step here, a notch there, no two alike.
        var chips = CanopySeed(seed:random.seed ^ 0x7c3b51d9), rough = [Float](), step: Float = 0
        for k in 0..<span-1 {
            if k == 0 || chips.next() < 0.28 {step = 0.030*(chips.next()-0.5)}
            rough.append(step+0.013*(chips.next()-0.5))
        }
        rough.append(rough[0])
        // Pull the last rows up into the splinters, so that the outside runs into the break.
        for back in 0...6 {
            let share = 1-Float(back)/7
            for k in 0..<span {
                let a = k==span-1 ? -Float.pi : (Float(k)/Float(span-1)-0.5)*turn
                let i = (rim-back)*span+k
                let lift = (tear(a)+rough[k]*share*share)*share*share
                trunk.vertices[i].position.y += lift
                trunk.vertices[i].uvAux.y -= lift/18
            }
        }
        for i in ((rim+1)*span)..<trunk.vertices.count {
            trunk.vertices[i].position = SIMD4(0,bark.course.length-0.4,0,0)
        }
        let edge = (0..<span).map {trunk.vertices[rim*span+$0].position}
        let level = bark.course.length-0.05, bands = 9
        // One side gave way first. There the wood lies low, and on the other it tore out long.
        func held(_ p: SIMD2<Float>) -> Float {0.5+0.5*tanh(5*(p.x*cos(seed)+p.y*sin(seed)-0.1+0.16*sin(5*(p.y*cos(seed)-p.x*sin(seed))+seed)))}
        func floor(_ p: SIMD2<Float>) -> Float {
            let c = p.x*cos(seed)-p.y*sin(seed), s = p.x*sin(seed)+p.y*cos(seed)
            return level-0.030+0.065*held(p)+0.016*sin(s*49+3*sin(c*23))+0.011*cos(s*91+seed)+0.012*sin(c*67)
        }
        // The shell of bark has a back of its own, and inside it lies the broken floor.
        for j in 0...(bands+2) {
            let onShell = j > bands, t = onShell ? Float(1)-0.075*Float(bands+2-j) : 0.925*Float(j)/Float(bands)
            for k in 0..<span {
                let a = turn*Float(k%(span-1))/Float(span-1), uv = SIMD2<Float>(cos(a),sin(a))*t
                let outer = edge[k]
                var p = V(outer.x*t,floor(SIMD2(outer.x,outer.z)*(t/Course.radius)),outer.z*t)
                if j == bands+2 {p.y = outer.y}
                let inward = V(-outer.x,0.12,-outer.z)
                wood.vertices.append(OakVertex(p,onShell ? simd_normalize(inward) : up,
                                               onShell ? [a*Course.radius,p.y] : [uv.x*Course.radius+0.3*uv.y*Course.radius,p.y*2+uv.y*0.05],
                                               material:7,occlusion:onShell ? (j == bands+2 ? 0.62 : 0.22) : 0.40,
                                               aux:[onShell ? 0.6 : 1-t,j == bands+2 ? 0.45 : 0]))
                woodWind.append(.zero)
                if j == 0 || k == 0 {continue}
                let id = UInt32(wood.vertices.count-1), below = id-UInt32(span)
                wood.indices += [below-1,id,id-1,below-1,below,id]
            }
        }
        // Fibres part one from another when wood tears. Long ones stand on the side that held.
        var own = CanopySeed(seed:random.seed ^ 0x2f9be6cc)
        for n in 0..<520 {
            // Most line the shell, and end near its rim, some above and some far below it.
            let lines = n%5 < 3, a = turn*own.next(), t = lines ? 0.76+0.165*own.next() : 0.78*own.next().squareRoot()
            let p = SIMD2(sin(a),cos(a))*t, share = held(p), luck = own.next()
            let foot = V(p.x*Course.radius,floor(p)-0.015,p.y*Course.radius)
            let k = Int((a/turn+0.5)*Float(span-1)) % (span-1)
            let tall = lines ? max(0.03,edge[k].y-foot.y+0.018-0.135*own.next()*(1.35-share))
                             : 0.030+0.085*share*luck*luck+0.040*own.next()
            let lean = V(p.x,0,p.y)*((lines ? 0.02 : 0.05)+0.10*own.next())+Course.tangent(a)*(0.22*(own.next()-0.5))
            // Those by the shell stand flat against it.
            let wide = lines ? 0.008+0.042*luck*luck : 0.0055+0.020*own.next()*(0.5+luck)
            splinter(foot,simd_normalize(up+lean),tall,wide,lines ? .pi/2-a+0.7*(own.next()-0.5) : turn*own.next(),
                     max(0,1-t+0.55*(own.next()-0.35)),own.next(),.zero,0.42+0.42*t)
        }
    }

    /// One torn sliver of wood: flat, split along its fibres and drawn out to a ragged point.
    private mutating func splinter(_ foot: V, _ way: V, _ length: Float, _ width: Float, _ spin: Float,
                                   _ heart: Float, _ luck: Float, _ wind: OakBreeze.Weight, _ light: Float) {
        let e = simd_normalize(simd_cross(way,abs(way.y) < 0.9 ? up : V(1,0,0))), f = simd_cross(e,way)
        let flat = e*cos(spin)+f*sin(spin), thin = simd_cross(way,flat)
        // Some end in a point, others in a slanted, torn edge.
        let blunt = simd_fract(luck*7.31)
        // Breadth and thickness at four heights. The corner that lasted longest carries the point.
        let steps: [(at: Float, wide: Float, deep: Float, shift: Float)] = [
            (0,1,0.55,0),(0.45+0.15*luck,0.86,0.44,0.05),(0.74+0.10*luck,0.50,0.30,0.20-0.4*luck),(1,0.16+0.42*blunt,0.12+0.16*blunt,0.36-0.72*luck)]
        let slant = (0.10+0.30*blunt)*(luck < 0.5 ? -1 : 1)
        let corners: [SIMD2<Float>] = [[-1,-0.35],[0.15,-1],[1,0.1],[-0.1,1]]
        let first = UInt32(wood.vertices.count)
        for (j,step) in steps.enumerated() {
            let middle = foot+way*(length*step.at)+flat*(width*step.shift)+thin*(length*0.05*step.at*step.at)
            for k in 0...4 {
                let c = corners[k%4]
                let ragged = j == 3 ? min(length,3*width)*(c.x*slant+0.22*c.y*simd_fract(luck*23.7)) : 0
                let p = middle+flat*(c.x*step.wide*width*0.5)+thin*(c.y*step.deep*width*0.5)+way*ragged
                let n = simd_normalize(flat*c.x*0.6+thin*c.y+way*0.12)
                wood.vertices.append(OakVertex(p,n,[luck*3+Float(k)*width*0.7,foot.y+luck*9+length*step.at],material:7,
                                               occlusion:min(1,light*(0.55+0.75*step.at)),aux:[heart,step.at*min(1,length/0.09)]))
                woodWind.append(wind)
                if j == 0 || k == 0 {continue}
                let id = UInt32(wood.vertices.count-1), below = id-5
                wood.indices += [below-1,below,id,below-1,id,id-1]
            }
        }
        precondition(first+20 == UInt32(wood.vertices.count))
    }

    mutating func tube(points: [V], widths: [Float], sides: Int, elevation: Float, shade: Float, collar: Limb? = nil) {
        var distance: Float = 0
        // One tile of bark closes round the stem, however thin. Its length along the stem shrinks
        // in step, so that plates keep their shape and young wood has the finer pattern.
        var chart: Float = 0
        let direction = simd_normalize(points[1]-points[0])
        var e = simd_normalize(simd_cross(direction,abs(direction.y) < 0.9 ? up : V(1,0,0)))
        let u0 = random.next()
        let start = wood.vertices.count
        var widths = widths
        if collar != nil {for j in widths.indices {widths[j] *= Joint.girth(j)}}
        let count = collar != nil ? Self.extraRings : 0
        if count > 0 {
            woodWind.append(contentsOf:repeatElement(.zero,count:count*(sides+1)))
            let placeholder = OakVertex(.zero,up,.zero)
            wood.vertices.append(contentsOf: repeatElement(placeholder,count:count*(sides+1)))
        }
        for j in points.indices {
            let p = points[j]
            let weight = OakBreeze.weight(p)
            woodWind.append(contentsOf:repeatElement(weight,count:sides+1))
            let t = simd_normalize(points[min(j+1,points.count-1)] - points[max(0,j-1)])
            let f = simd_normalize(simd_cross(t,e))
            e = simd_normalize(simd_cross(f,t))
            if j>0 {
                let pace = simd_distance(points[j-1],p)
                distance += pace
                chart += pace*Self.tileRadius/max(0.012,0.5*(widths[j-1]+widths[j]))
            }
            for k in 0...sides {
                let u = Float(k)/Float(sides)
                let angle = k == sides ? 0 : u * turn
                let n = e*cos(angle) + f*sin(angle)
                var variation = 1 + 0.047*sin(angle*7+distance*1.5) + 0.018*cos(angle*13-distance*1.9)
                if collar != nil && j>5 {
                    // Keep the contact outline and its tangent untouched.
                    let weight = min(1,Float(j-5)*0.33)
                    let growth = sin(angle*4+u0*turn+distance*5.7)
                    let furrow = sin(angle*19+distance*3.3)+0.73*sin(angle*27-distance*2)
                    variation += weight*(0.047*growth+0.019*furrow)
                    // Deeper underneath near the fork, where a bough lays down most wood.
                    let under = max(0,-n.y), near = max(0,1-Float(j-5)/13)
                    variation += weight*near*under*(0.13*under + 0.04*cos(angle*11+u0*turn))
                }
                let v = p + n * (variation * widths[j])
                let uv = SIMD2<Float>(u0 + u, (18 - elevation - chart)/18)
                let edgeAO: Float = j == 0 ? 0.52 : j == 1 ? 0.81 : 1
                wood.vertices.append(OakVertex(v,n,uv,material:1,occlusion:shade*edgeAO,aux:[widths[j],0]))
            }
        }
        if let collar = collar { join(collar,at:start) }
        if collar != nil {stems.append(RimStem(first:start,sides:sides,rings:points.count+count,limb:limbRanges.count))}
        for j in 0..<(points.count+count-1) {
            for k in 0..<sides {
                let m = UInt32(start+j*(sides+1)+k), b = m + UInt32(sides+1)
                wood.indices += [m,m+1,b,b,m+1,b+1]
            }
        }
    }

    /// Each root starts on the collision ellipse. For the first few millimetres
    /// the material wraps flat against the trunk, then turns into a round bough.
    /// The extra rings only occur on the 12 solid, climbable-height shoulders.
    static let bendEnd = 6, shoulderEnd = 11
    /// A stem of this radius carries one tile of the close bark at its true size.
    static let tileRadius: Float = 0.15
    private static let extraRings = shoulderEnd - 4
    /// How far the skin of a limb lies on the bark at its foot, and how far out the trunk's bark is mixed in, in metres.
    private static let lap: Float = 0.0015, webWide: Float = 0.13

    private mutating func join(_ limb: Limb, at base: Int) {
        let sides = Self.collarSides, row = sides + 1
        let bend = Self.bendEnd, end = Self.shoulderEnd
        func index(_ j: Int, _ k: Int) -> Int { base + j * row + k }
        func point(_ j: Int, _ k: Int) -> V {
            let vertex = wood.vertices[index(j,k)].position
            return V(vertex.x,vertex.y,vertex.z)
        }

        // The first ring lies in the trunk and the second on it, both on the oval of the rules. So the line where
        // the two meshes cross stays there, whatever ridge or furrow the trunk has. From there on one skin goes on over
        // the web: it leaves the bark as steeply as the bark comes up to it, and bends over into the limb.
        for k in 0...sides {
            let angle = Float(k % sides) * turn / Float(sides)
            let c = cos(angle), s = sin(angle)
            let da = -c * limb.halfWidth, dy = -s * limb.radius
            func on(_ share: Float, _ off: Float) -> V {
                let theta = limb.angle+da*share, y = limb.height+dy*share
                return Course.radial(theta)*(bark.radius(theta,y)+off)+up*y
            }
            let theta = limb.angle + da, y = limb.height + dy
            let length = hypot(da*Course.radius,dy)
            var path = [on(1,-0.026),on(1,Self.lap)]
            // How the bark rises to the foot, taken over a finger's breadth, or a single plate would tip the web over.
            let rise = simd_normalize(on(1.02,0)-on(1.30,0))
            let p0 = path[1], p3 = point(end,k), span = simd_distance(p0,p3)
            let along = simd_normalize(point(end+1,k)-p3)
            let under = max(0,s), over = max(0,-s)
            // The bend lies close to the trunk at the sides. Below, where a limb is carried, it reaches further out.
            let p1 = p0+rise*(0.040+0.012*over+0.016*under), p2 = p3-along*(span*(0.62-0.10*under))
            let outward = Course.tangent(limb.angle) * -c - up*s
            for j in 2...end {
                // Rings lie close where the skin bends.
                let x = Float(j-1)/Float(end-1), t = x*(0.62+0.38*x), u = 1-t
                var p = p0*(u*u*u)
                p += p1*(3*t*u*u)
                p += p2*(3*t*t*u)
                p += p3*(t*t*t)
                if j < end {
                    // Strands of wood run out along the lower side, and it is never quite even.
                    let swell = sin(Float.pi*min(1,t*1.1))*(1-t)
                    let strand = 0.007*cos(angle*7+limb.height)*(0.3+0.7*under)+0.004*sin(angle*3+limb.angle*9)
                    p += outward*(swell*(strand+0.012*under*under))
                    // A limb goes up and aside, but as high as an animal is over the bark it stays over its foot.
                    let theta = atan2(p.x,p.z), out = hypotf(p.x,p.z)
                    let x = (theta-limb.angle).remainder(dividingBy:turn), h = p.y-limb.height, d = hypotf(x/limb.halfWidth,h/limb.radius)
                    let low = 1-BirchTree.smooth(0.085,0.16,out-bark.radius(theta,p.y))
                    let most = 1-0.03*min(1,Float(j-1)/4)
                    if d > most && low > 0 {
                        let share = 1+(most/d-1)*low
                        p = Course.radial(limb.angle+x*share)*out+up*(limb.height+h*share)
                    }
                    // Never back into the trunk.
                    let r = hypotf(p.x,p.z), floor = bark.radius(atan2(p.x,p.z),p.y)+Self.lap+0.0012*Float(j-1)
                    if r < floor && j <= bend {p += V(p.x,0,p.z)*((floor-r)/r)}
                }
                path.append(p)
            }
            var arc = [Float](repeating:0,count:path.count)
            for j in 2...end {arc[j] = arc[j-1] + simd_distance(path[j-1],path[j])}
            // The wall starts behind the first row. With one coordinate for both, the
            // few millimetres of it above the bark drew a band of stripes.
            arc[0] = -simd_distance(path[0],path[1])
            let last = wood.vertices[index(end,k)].uvAux
            let n = bark.normal(theta,y)
            let occlusion = bark.shade(theta,y)
            for j in 0..<end {
                // The bark of the trunk goes on over the web and gives way to that of the limb plate by plate. It is
                // drawn in as evenly along the skin as round it, so nothing is pulled into streaks.
                let weight = 1-min(1,max(0,(arc[j]-0.012)/Self.webWide))
                let q = exp(-max(arc[j],-0.026)/length), a = limb.angle+da*q, h = limb.height+dy*q
                let rootUV = SIMD2<Float>(0.5+(a+bark.flow(a,h)+bark.course.barkTurn)/turn,1-Bark.scan(h)/18)
                let tubeUV = SIMD2<Float>(last.x,last.y + (arc[end]-arc[j])*Self.tileRadius/(limb.radius*Joint.slim*18))
                let deep = weight*weight*(3-2*weight)
                wood.vertices[index(j,k)] = OakVertex(path[j],n,tubeUV,material:1+0.25*weight,
                                                      occlusion:1-(1-occlusion)*deep,aux:weight > 0 ? rootUV : SIMD2(last.z,0))
            }
        }
        // The two seam vertices share a normal. Preserve the trunk shading at
        // the contact then recover the true surface normal around the bend.
        for j in 2..<end {
            for k in 0...sides {
                let du = point(j,(k+1)%sides) - point(j,(k+sides-1)%sides)
                let dv = point(j+1,k) - point(j-1,k)
                let surface = simd_normalize(simd_cross(du,dv))
                let a = wood.vertices[index(1,k)].normal
                let root = V(a.x,a.y,a.z)
                let mix = min(1,Float(j-1)*0.30)
                let normal = simd_normalize(root+(surface-root)*mix)
                let id = index(j,k)
                wood.vertices[id].normal = SIMD4(normal,wood.vertices[id].normal.w)
            }
        }
        // The light goes round the bend in even steps from ring to ring.
        for k in 0...sides {
            let steep = (1...end).map {j -> V in let n = wood.vertices[index(j,k)].normal;return V(n.x,n.y,n.z)}
            for j in 2..<end {
                let normal = simd_normalize(steep[j-2]+steep[j-1]+steep[j])
                wood.vertices[index(j,k)].normal = SIMD4(normal,wood.vertices[index(j,k)].normal.w)
            }
        }
    }

    /// The rays give trunk and limbs their light apart, the trunk only at every few corners, and some of those lie inside
    /// a limb. Here the two are made one: round each limb the trunk takes on what the foot of the limb was given, and the
    /// foot what other limbs keep from the trunk. Both lists are packed as in Tracing.h.
    func weldLight(trunk: UnsafeMutablePointer<UInt32>, limbs: UnsafeMutablePointer<UInt32>) {
        let columns = Self.trunkColumns, course = bark.course
        func mixed(_ a: UInt32, _ b: UInt32, _ t: Float) -> UInt32 {
            var out: UInt32 = 0
            for shift in stride(from:UInt32(0),to:32,by:8) {
                let x = Float(a>>shift & 255), y = Float(b>>shift & 255)
                out |= UInt32((x+(y-x)*t).rounded())<<shift
            }
            return out
        }
        let sun: UInt32 = 0xff00_0000
        for stem in stems {
            let limb = course.boughs[stem.limb], row = stem.sides+1, foot = stem.first+row
            func corner(_ theta: Float, _ height: Float) -> Int {
                let j = max(0,min(trunkTop,Int(((height-bark.grid.base)*TrunkGrid.perMetre).rounded())))
                let k = Int(((theta/turn+0.5)*Float(columns)).rounded())
                return j*(columns+1)+((k%columns)+columns)%columns
            }
            for k in 0..<row {
                // Rays that set out from the trunk right at the foot start in the limb itself and find no sun.
                let p = wood.vertices[foot+k].position, aside = (atan2(p.x,p.z)-limb.angle).remainder(dividingBy:turn)*1.5
                let far = trunk[corner(limb.angle+aside,limb.height+(p.y-limb.height)*1.5)] & sun
                for j in 0..<Self.shoulderEnd {
                    let i = foot+(j-1)*row+k, share = (wood.vertices[i].position.w-1)*4
                    limbs[i] = limbs[i] & ~sun | mixed(limbs[i],far,share) & sun
                }
            }
            let low = Int((limb.height-2.1*limb.radius-bark.grid.base)*TrunkGrid.perMetre), high = Int((limb.height+2.1*limb.radius-bark.grid.base)*TrunkGrid.perMetre)+1
            for j in max(0,low)...max(0,min(trunkTop,high)) {
                let y = (Float(j)/TrunkGrid.perMetre+bark.grid.base-limb.height)/limb.radius
                for k in 0...columns {
                    let x = ((Float(k)/Float(columns)-0.5)*turn-limb.angle).remainder(dividingBy:turn)/limb.halfWidth, d = hypotf(x,y)
                    guard d < 2 else {continue}
                    // The foot goes round as `join` has it.
                    let round = (atan2(-y,-x)/turn+1)*Float(stem.sides), a = Int(round), i = j*(columns+1)+k
                    let edge = mixed(limbs[foot+a%stem.sides],limbs[foot+(a+1)%stem.sides],round-Float(a))
                    trunk[i] = trunk[i] & sun | mixed(trunk[i],edge,1-BirchTree.smooth(1.05,2,d)) & ~sun
                }
            }
        }
    }

    /// Small, torn-off secondary limb. The dark bark rim and broken core
    /// share the same irregular contour. Face the fracture towards the base.
    /// With `slant` it has torn from below: the upper side reaches that many radii further, and the face
    /// of the break looks down at whoever climbs there.
    private mutating func snag(_ root:V,_ dir:V,_ length:Float,_ r:Float,slant:Float = 0) {
        let n = simd_normalize(dir)
        let rim = root+n*length
        let middle = root+n*(length*0.74)+up*0.010
        let count = 56, bands = 10
        // The living wood swells round the foot of a dead limb.
        tube(points:[root,root+n*(length*0.36),root+n*(length*0.48),root+n*(length*0.60)+up*0.006,root+n*(length*0.74)+up*0.010,rim],
             widths:[r*1.2,r*1.62,r*1.40,r*1.10,r*0.94,r*0.80],sides:count,elevation:root.y,shade:0.86)
        let base = wood.vertices.count-count-1
        let grain = simd_normalize(rim-middle)
        let over = up-grain*grain.y, high = over/max(0.2,simd_length(over)), face = simd_normalize(grain-high*(0.5*slant))
        let wind = OakBreeze.weight(rim)
        let seed = turn*random.next()
        let centre = UInt32(wood.vertices.count)
        let cut = SIMD2<Float>(cos(seed),sin(seed))
        // A short step across the middle, with short fibres at its lip.
        // Carry several rings through the break instead of a planar disc.
        func split(_ uv:SIMD2<Float>) -> Float {
            let v = simd_dot(uv,cut)
            let u = uv.x*cut.y-uv.y*cut.x
            let edge = u - 0.23 + 0.12*sin(v*6+seed)
            let lip = 0.23*exp(-abs(edge)*13)
            let fibre = sin(v*53+3*sin(v*31))+0.42*cos(v*97+seed)
            return 0.15*u+0.073*v+0.14*tanh(15*edge)+fibre*(0.017+lip)
        }
        // The bark tears off in tongues, further out on the side that held longest.
        func tongue(_ theta: Float) -> Float {
            let held = 0.5+0.5*cos(theta-seed)
            let teeth = abs(sin(theta*2.5+seed))*0.5+abs(sin(theta*5.5-seed*2))*0.3+abs(sin(theta*12+seed*3))*0.2
            return held*held*1.5+teeth*0.85-0.75
        }
        wood.vertices.append(OakVertex(rim+grain*(r*(split(.zero)+0.5*slant)),face,.zero,material:7,occlusion:0.8,aux:[1,0]))
        woodWind.append(wind)
        for j in 1...bands {
            let t = Float(j)/Float(bands)
            for i in 0...count {
                let theta = turn*Float(i%count)/Float(count)
                let uv = SIMD2<Float>(cos(theta),sin(theta))*t
                let scar = split(uv)
                let point = wood.vertices[base+i].position
                let p = rim+(V(point.x,point.y,point.z)-rim)*t + grain*(r*(scar+tongue(theta)*t*t*t+0.5*slant*(1+t*simd_dot(simd_normalize(V(point.x,point.y,point.z)-rim),high))))
                if j==bands {wood.vertices[base+i].position = SIMD4(p,1)}
                let id = UInt32(wood.vertices.count)
                wood.vertices.append(OakVertex(p,face,[(uv.x+0.4*uv.y)*r,r*scar*2+uv.y*r*0.3],material:7,occlusion:0.8-0.24*t*t,aux:[1-t,0.25+0.6*t*t]))
                woodWind.append(wind)
                if i==0 {continue}
                if j==1 {
                    wood.indices.append(contentsOf:[centre,id-1,id])
                } else {
                    let inner = id-UInt32(count+1)
                    wood.indices.append(contentsOf:[inner-1,id-1,id,inner-1,id,inner])
                }
            }
        }
        var own = CanopySeed(seed:random.seed ^ 0x51ab07d3)
        let e = simd_normalize(simd_cross(grain,abs(grain.y) < 0.9 ? up : V(1,0,0))), f = simd_cross(e,grain)
        for _ in 0..<26 {
            let a = turn*own.next(), t = 0.72*own.next().squareRoot(), luck = own.next()
            let out = e*cos(a)+f*sin(a), side = 0.5+0.5*cos(a-seed)
            splinter(rim+out*(r*0.8*t)+grain*(r*(0.5*slant*(1+t*simd_dot(out,high))-0.10)),simd_normalize(grain+out*(0.22*own.next())),r*(0.35+1.15*side*luck+0.3*own.next()),
                     r*(0.09+0.16*own.next()),turn*own.next(),1-t,own.next(),wind,0.8)
        }
    }

    /// A tuft of new growth just above a bud scar. Its short stem follows
    /// the side of the branch. Keep the leaf blades outside the claw line.
    private mutating func spray(_ start:V,_ r:V,_ a:V,_ age:Float) {
        let points = [start, start+a*0.124+r*0.051-up*0.005,
                      start+a*0.225+r*0.086+up*0.023,
                      start+a*0.297+r*0.107+up*0.089,
                      start+a*0.383+r*0.114+up*0.107]
        tube(points:points,widths:[0.019,0.014,0.009,0.006,0.002],sides:10,elevation:start.y,shade:1)
        for j in 2...4 {
            cluster(points[j-1],points[j],simd_normalize(a+up*0.58),r,2+j,age)
        }
    }

    /// Local landmarks visible before the long tips leave the top of the
    /// phone. They start in the branch, well past the shoulder ellipse.
    private mutating func landmarks(_ limb:Limb, _ knots:[V]) {
        guard let place = bark.course.boughs.firstIndex(of:limb) else {return}
        let id = profile(place)
        let previous = random
        random.seed = 0x38c7ec2 &+ UInt32(id) &* 72869 ^ bark.course.seed
        defer {random = previous}
        let r = Course.radial(limb.angle), a = Course.tangent(limb.angle)
        switch id {
        case 0:
            // A low, leafy spur on the underside of the first branch.
            spray(knots[4],r,-a,0.79)
            bough(knots[7],r*0.34-a*0.86-up*0.52,0.025,0.48,1,limb.height,-1)
        case 1:
            // A storm break on the outer edge, with a smaller older scar.
            snag(knots[4],r*0.21+a*0.84-up,0.26,0.065)
            snag(knots[11],r*0.29-a-up*0.71,0.205,0.043)
        case 2:
            // A wide, asymmetric low Y instead of another single leader.
            bough(knots[4],r*0.32+a+up*0.18,0.072,1.68,2,limb.height,1)
        case 3:
            spray(knots[4],r,a,0.98)
            snag(knots[5],r*0.2-a-up*0.36,0.30,0.048)
            bough(knots[6],r*0.69+a*0.97-up*0.44,0.046,0.78,1,limb.height,-1)
        case 5,7,10:
            snag(knots[7],r*0.47+a*(id==7 ? -0.63 : 0.76)-up*0.56,0.27,0.054)
        default: break
        }
    }

    /// How far below the edge the path of a leap runs, so many metres out. The camera comes after the squirrel
    /// and lower than it, so nothing may grow in its way either.
    static func dip(_ out: Float) -> Float {
        let far = max(0,out-3.4), near = max(0,out-2.6)
        return 0.12*out+max(0.9*far*far,1.2*near*near/(near+0.25))
    }

    /// The squirrel leaps off a broken top in any direction. Boughs that grow this high level off
    /// below its path instead of crossing it.
    func underLeap(_ p: V) -> V {
        guard bark.course.top == .broken else {return p}
        // The trees around stand well clear of it and may grow on.
        let out = hypotf(p.x,p.z)
        guard out < 6.5 else {return p}
        let bend: Float = 0.3, roof = bark.course.length-0.45-Self.dip(out)
        let over = p.y-(roof-bend)
        return over > 0 ? V(p.x,roof-bend*exp(-over/bend),p.z) : p
    }

    /// A bend that goes straight from corner to corner, -1 to 1, with the corners slightly eased.
    private static func crook(_ x: Float) -> Float {asin(0.96*sin(x))*(2/Float.pi)+0.35*asin(0.94*sin(x*2.3+1))*(2/Float.pi)}

    /// Dead twigs and the stubs that they leave, along the shaded side of a limb.
    private mutating func deadwood(_ points:[V],_ widths:[Float],_ side:V) {
        let own = simd_fract(abs(points[9].x*37.1+points[9].z*19.7))
        let kept = random
        defer {random = kept}
        for n in 0..<bark.habit.twigs {
            let at = 9+(n*3+Int(own*3))%21, spin = own*turn+Float(n)*2.4
            guard at < points.count-1 else {continue}
            let along = simd_normalize(points[at+1]-points[at])
            let across = simd_normalize(simd_cross(along,side)), out = side*cos(spin)+across*sin(spin)
            // Never towards the trunk, where the squirrel passes.
            guard simd_dot(out,simd_normalize(V(points[at].x,0,points[at].z))) > -0.1 else {continue}
            let r = widths[at]*(0.13+0.06*sin(spin)), long = n%3 == 0 ? r*4 : (0.10+0.13*simd_fract(own*Float(n+3)*5.3))*(bark.habit.stubs > 0 ? 1.7 : 1)
            let start = points[at]+out*(widths[at]*0.80)
            let mid = start+(out+along*0.45)*(long*0.5), end = mid+(out*0.6+along*0.7-up*0.35)*(long*0.5)
            tube(points:[start,start+out*(widths[at]*0.22),mid,end],widths:[r*1.9,r*1.15,r*0.8,n%3 == 0 ? r*0.55 : 0.0015],
                 sides:7,elevation:start.y,shade:0.9)
        }
    }

    /// Limbs on the open side reach further and those behind stay short. The shoulder stays as it is.
    private func lopsided(_ points: inout [V], _ angle: Float) {
        let reach = 1+bark.habit.lean*cos(angle-bark.habit.open), foot = points[8], heavy = max(0,reach-1)
        for j in 9..<points.count {
            let out = points[j]-foot, share = min(1,Float(j-8)/7)
            points[j] = underLeap(foot+out*(1+(reach-1)*share)-up*(0.9*heavy*share*share))
        }
    }

    /// The rest of a limb beyond a break. The rings that are not needed fold away inside the stump, since
    /// all that grows on limbs counts on finding them.
    private mutating func stormed(_ points: inout [V], _ widths: inout [Float], _ limb: Limb, _ cut: Int, _ side: V, _ phase: Float) {
        let along = simd_normalize(points[cut]-points[cut-1]), end = points[cut]
        for j in (cut+1)..<points.count {
            points[j] = end-along*(0.004*Float(j-cut))
            widths[j] = widths[cut]*max(0.02,0.80-0.16*Float(j-cut))
        }
        tube(points:points,widths:widths,sides:Self.collarSides,elevation:limb.height,shade:1,collar:limb)
        landmarks(limb,Array(points[0...cut])+[V](repeating:points[cut-2],count:max(0,12-cut)))
        let first = wood.vertices.count
        // Drawn over the end, so that new bark has rolled up round the old break as a lip.
        snag(end-along*0.05,along,0.17,widths[cut]*0.92,slant:2.2)
        for i in first..<wood.vertices.count where wood.vertices[i].position.w == 7 {
            // It has stood in the weather for years: grey to the bottom.
            wood.vertices[i].uvAux.w = 0.72+0.28*wood.vertices[i].uvAux.w
        }
        let out = simd_normalize(V(end.x,0,end.z))
        for n in 0..<3 {
            let at = cut-1-n*2, hand: Float = n%2 == 0 ? 1 : -1
            guard hypotf(points[at].x,points[at].z) > 0.95 else {continue}
            bough(points[at],up*1.0+out*0.45+side*(hand*(0.25+0.2*sin(phase+Float(n)))),0.021-0.003*Float(n),0.95-0.16*Float(n),1,limb.height,hand)
        }
        deadwood(points,widths.enumerated().map {$0.offset > cut ? 0.012 : $0.element},side)
    }

    mutating func bough(_ base:V,_ dir:V,_ radius:Float,_ length:Float,
                               _ depth:Int,_ y:Float,_ sign:Float,collar:Limb? = nil, leader:Leader? = nil) {
        var points = [V](), widths = [Float]()
        let axis = simd_normalize(dir)
        let side = simd_normalize(simd_cross(axis,abs(axis.y)<0.998 ? up : V(1,0,0)))
        let samples = collar != nil ? 32 : (depth >= 2 ? 16 : 5)
        let phase = random.next()*turn
        let taper = 0.80+0.13*random.next()
        let roll = (random.next()-0.44)*0.55
        let radial = simd_normalize(V(base.x,0,base.z))
        for j in 0...samples {
            let t = Float(j)/Float(samples)
            let k = length*t
            let bend = t*0.12*sign+0.016*sin(t*9+phase)
            var p = base+axis*k+up*(length*0.29*t*t)+side*(bend*k)
            var width = radius*(1-0.82*t+0.21*exp(-t*17))
            if let l = leader {
                if j>6 {
                    let f = Float(j-6)/26
                    let f2 = f*f*(3-2*f)
                    let bow = sin(Float.pi*f)
                    let catchUp = min(1,f*6)
                    let across = l.sweep*f2 + l.elbow*bow*catchUp
                    let rise = l.rise*f2 + l.sag*bow*catchUp
                    let advance = (l.reach-length*0.8125)*f2
                    p += axis*advance + side*across + up*(rise-length*0.29*(t*t-0.03515625))
                    let knob = exp(-pow((f-0.31-0.1*sin(phase))*15,2))
                    width *= 1+0.095*knob+0.05*sin(phase+t*22)
                    // An oak limb goes on at an angle where it once lost its leader. It swells at
                    // each fork and is thinner past it.
                    p += side*(0.052*catchUp*Self.crook(f*15+phase))+up*(0.044*catchUp*Self.crook(f*11+phase*2))
                    for site in l.forks where site < samples {
                        let past = Float(j-site)
                        width *= (1+0.17*exp(-past*past*0.55))*(past > 0 ? 0.91 : 1)
                    }
                    // The shoulder that a claw can graze is the same on every tree.
                    let beyond = min(1,max(0,Float(j-11)/6))
                    width *= 1+(bark.habit.girth-1)*beyond*beyond*(3-2*beyond)
                }
            } else {
                let arc = t*t*(3-2*t)
                let outward = 0.13*sin(phase)+0.057*sin(phase+9*t)
                let rise = roll+0.069*sin(phase*3+7*t)
                p += side*(arc*length*outward) + up*(arc*length*rise)
                // The foot flares into the wood that carries it, and the twig turns a little at each bud.
                width = radius*(1-taper*t+0.42*exp(-t*21))*(1+0.07*sin(phase+Float(j)*2.1))
                let step = length/Float(samples), hand:Float = j%2 == 0 ? 1 : -1
                if j>0 {p += side*(hand*step*(0.10+0.05*sin(phase+Float(j))))+up*(step*0.11*sin(phase*2+Float(j)*2.6))}
                // No new twig may cut back through the playable cylinder.
                let inner = hypotf(base.x,base.z)
                if inner>0.5 {
                    let offset = max(0,min(0.71,inner)-simd_dot(p,radial))
                    p += radial*offset
                }
            }
            points.append(underLeap(p))
            widths.append(width)
        }
        if collar != nil, bark.habit.lean > 0 {lopsided(&points,collar!.angle)}
        // A limb that the storm took: a stump as long as an arm, with a few upright shoots from below the break.
        if let collar, bark.habit.torn > 0, hypotf(points[20].x,points[20].z) > 1.45 {
            let luck = simd_fract(abs(sin(collar.height*12.99+collar.angle*78.2))*4375.85)
            if luck < bark.habit.torn {
                torn.append(collar)
                stormed(&points,&widths,collar,14+Int(luck/bark.habit.torn*5.99),side,phase)
                return
            }
        }
        let sides = collar != nil ? Self.collarSides : (depth>=2 ? 16 : 7)
        tube(points:points,widths:widths,sides:sides,elevation:y,shade:1,collar:collar)
        if let collar {
            landmarks(collar,points)
            // Limbs that died back long ago. They hang where no claw can come.
            for n in 0..<bark.habit.stubs {
                let at = 8+(n*7+Int(phase*5))%17, spin = phase*3+Float(n)*2.2
                let out = side*cos(spin)+up*sin(spin)+simd_normalize(points[at+1]-points[at])*0.5
                snag(points[at],simd_dot(out,radial) < 0 ? out-2*simd_dot(out,radial)*radial : out,widths[at]*2.1+0.05,widths[at]*(0.42-0.05*Float(n)))
            }
            deadwood(points,widths,side)
        }
        if depth <= 1 {
            let season = random.next()
            let density = depth == 0 ? 6+Int(random.next()*6) : 2+Int(random.next()*5)
            for j in 1...samples {
                // Leaves gather at the tip. Leave a little bare twig below.
                let count = max(1,density+j-3)
                cluster(points[j-1],points[j],axis,side,count,season)
            }
        }
        guard depth>0 else {return}
        // A short, close side spray identifies an opening before the whole
        // silhouette fits in view. Its heel stays on the solid main branch.
        if let l = leader, l.shoot>0 {
            let origin = points[l.shoot]
            let hand:Float = l.elbow<0 ? -1 : 1
            let bearing = radial*0.47+side*hand+up*(0.20+l.sag*1.6)
            let size = 0.46+abs(l.sweep)*0.23
            bough(origin,bearing,0.024,size,1,y+0.34,hand)
        }
        var sites = [samples]
        if let l = leader {sites = l.forks}
        else if depth==1 {
            sites.append(2+Int(random.next()*2))
            if random.next()<0.64 {sites.append(4)}
        } else {
            sites.append(9+Int(random.next()*5))
            if random.next()<0.86 {sites.append(5+Int(random.next()*4))}
        }
        for (j,at) in sites.enumerated() {
            let hand:Float = j%2==0 ? sign : -sign
            let along = simd_normalize(points[at]-points[at-1])
            let spread = j==0 ? 0.12+random.next()*0.49 : 0.77+random.next()*1.19
            let lift = random.next()*1.23-0.37
            var forward = along*0.81+side*(hand*spread)+up*lift
            // Keep the split clear of the trunk without straightening its curl.
            if leader != nil {forward += radial*max(0,0.43-simd_dot(forward,radial))}
            let scale:Float = j==0 ? 0.5+0.16*random.next() : 0.32+0.26*random.next()
            let child = min(radius*0.53,widths[at]*(j==0 ? 0.93 : 0.67))
            bough(points[at],forward,child,length*scale,depth-1,y+length,hand)
        }
    }

}

/// Each frond has a fixed root and growth direction in tree space. The
/// instance list is ordered by height so only the nearest bark is submitted.
struct MossBeds {
    /// 24 bytes, since a tall tree has over a million: the root in metres, then the blade and the side
    /// of the frond with ten bits for each axis, then its picture and its shade. `Sprig` in Moss.h
    /// reads them.
    struct Shoot {
        let x, y, z: Float
        let axis, across, kind: UInt32
        /// The longest side a frond can have, in metres.
        static let long: Float = 0.0125
        var root: SIMD3<Float> {SIMD3(x,y,z)}
        init(root: SIMD3<Float>, picture: Int, axis: SIMD3<Float>, across: SIMD3<Float>, shade: Float) {
            func packed(_ v: SIMD3<Float>) -> UInt32 {
                let n = SIMD3<Int32>((v*(511/Self.long)).clamped(lowerBound:.init(repeating:-511),upperBound:.init(repeating:511)),
                                     rounding:.toNearestOrEven)
                return UInt32(bitPattern:n.x) & 1023 | (UInt32(bitPattern:n.y) & 1023)<<10 | (UInt32(bitPattern:n.z) & 1023)<<20
            }
            (x,y,z) = (root.x,root.y,root.z)
            self.axis = packed(axis)
            self.across = packed(across)
            kind = UInt32(picture) | UInt32(max(0,min(1,shade))*255)<<8
        }
    }
    let shoots: [Shoot]
    let starts: [Int]
    /// Rows of 1/128 m from the foot to the last grip.
    let rows: Int

    /// How much moss a tree carries, 0 to 1. The pale dry oaks have almost none, the green ones
    /// most. `mossy` in Bark.h has the same sum. Change both together.
    private static func liking(_ course: Course) -> Float {
        let tone = course.tone
        return min(1.6,max(0,0.42+1.6*(tone.y-0.5*(tone.x+tone.z))-0.9*(tone.y-1)+course.habit.moss))
    }
    /// How closed the moss is there on a plate of bark, as the shader lays it: single shoots at
    /// the rim, all of them in the middle.
    private static func bed(_ growth: Float, _ liking: Float, _ side: Float) -> Float {
        func ease(_ a: Float, _ b: Float, _ x: Float) -> Float {
            let t = min(1,max(0,(x-a)/(b-a)))
            return t*t*(3-2*t)
        }
        let grown = ease(0.50,0.86,(128+127*growth)/255)
        return ease(-0.55,0.15,1.75*(grown+0.17*ease(-0.1,0.9,side)-0.13*ease(0.1,0.9,-side))-2.23+1.05*liking+0.9*max(0,liking-1)+0.35)
    }

    init(bark: Bark, radii: [Float]) {
        var plants: [Shoot] = []
        var indices: [Int] = []
        var rng = CanopySeed(seed:0x672A873F)
        let cols = Grove.trunkColumns, span = cols + 1
        let step = turn/Float(cols), sine = sin(step)
        // A radial ray intersects one of the two actual triangles. A
        // nearest-height sample would leave some of the stems floating.
        func radius(_ a: Float, _ h: Float) -> Float {
            let u = a/turn+0.5
            let x = (u-floor(u))*Float(cols)
            let y = (h-bark.grid.base)*TrunkGrid.perMetre
            let k = Int(y)*span+Int(x)
            let a = radii[k], b = radii[k+1], c = radii[k+span], d = radii[k+span+1]
            let f = x-floor(x), v = y-floor(y)
            let left = sin(f*step), right = sin((1-f)*step)
            if right*b*(1-v) >= left*c*v {
                return sine*(a+(c-a)*v)*b/(left*a+right*b)
            }
            return sine*(b+(d-b)*v)*c/(left*c+right*d)
        }
        let liking = Self.liking(bark.course)
        rows = Int(bark.course.length*128)
        // A pine has moss at its foot only. `barkSurface` in Bark.h has the same.
        let pine = bark.course.kind == .pine
        func foot(_ y: Float) -> Float {
            let t = min(1,max(0,(y-2)/12))
            return pine ? 1-t*t*(3-2*t) : 1
        }
        plants.reserveCapacity(56*rows)
        // Paper that peels carries no moss, and the smooth skin of a cherry or a beech next to none.
        for row in 0..<([.birch,.cherry,.beech].contains(bark.course.kind) ? 0 : rows) {
            indices.append(plants.count)
            let scar = bark.scar((Float(row)+0.5)/128), burrs = bark.burrs(near:(Float(row)+0.5)/128)
            for k in 0..<256 {
                let y = (Float(row)+rng.next())/128
                let theta = ((Float(k)+rng.next())/256-0.5)*turn
                let amount = bark.growth(theta,y)
                let chance = rng.next(), bed = foot(y)*Self.bed(amount,liking,sin(theta)*0.873-cos(theta)*0.488)
                guard amount > 0.20 && chance < bed*(0.19+amount*0.64) else {continue}
                // None on bare wood, on its lips or on the knobs of a burr.
                if scar.y > 0 && abs((theta-scar.x).remainder(dividingBy:turn))*Course.radius < scar.y+0.035 {continue}
                if !burrs.isEmpty && bark.burr(burrs,theta,y) > 0.2 {continue}
                let spin = turn*rng.next()
                for j in 0..<(amount>0.68 ? 3 : 2) {
                    let angle = theta+(rng.next()-0.5)*0.014
                    let h = min(bark.course.length,max(0,y+(rng.next()-0.5)*0.004))
                    guard bark.growth(angle,h) > 0.14 else {continue}
                    let radial = Course.radial(angle)
                    let root = radial*(radius(angle,h)-0.00038) + up*h
                    let yaw = spin+Float(j)*2.37+rng.next()*0.54
                    let t = Course.tangent(angle)
                    let lateral = t*cos(yaw)+up*sin(yaw)
                    let side = t*sin(yaw)-up*cos(yaw)
                    let blade = simd_normalize(radial*(0.52+0.48*rng.next())+lateral*(0.15+0.85*rng.next()))
                    let id = Int(rng.next()*9)
                    let long = id == 1 || id == 2
                    let length = (0.0023+0.0029*amount)*(0.62+0.64*rng.next())*(long ? 1.5 : 1)
                    plants.append(Shoot(root:root,picture:id,axis:blade*length,across:side*length,shade:rng.next()))
                }
            }
        }
        indices.append(plants.count)
        shoots = plants
        starts = indices
    }
}
