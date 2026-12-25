import MetalKit
import Foundation
import ImageIO
import UniformTypeIdentifiers

@main
struct Inspect {
    static func main() throws {
        guard let gpu = MTLCreateSystemDefaultDevice() else { throw Renderer.Failure.noDevice }
        let folder = URL(fileURLWithPath: CommandLine.arguments[1])
        let renderer = try Renderer(device:gpu)
        print("Colour samples",renderer.samples)
        let width = Int(ProcessInfo.processInfo.environment["FRAME_WIDTH"] ?? "") ?? 900
        let height = Int(ProcessInfo.processInfo.environment["FRAME_HEIGHT"] ?? "") ?? 1600
        let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: Renderer.colourFormat, width:width, height:height, mipmapped:false)
        desc.storageMode = .shared
        desc.usage = [.renderTarget,.shaderRead]
        let target = gpu.makeTexture(descriptor:desc)!
        desc.pixelFormat = .depth32Float
        desc.storageMode = .private
        let depth = gpu.makeTexture(descriptor:desc)!
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = target
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        pass.depthAttachment.texture = depth
        pass.depthAttachment.loadAction = .clear
        pass.depthAttachment.storeAction = .dontCare
        pass.depthAttachment.clearDepth = 1
        if let ffmpeg = ProcessInfo.processInfo.environment["NUTTY_FFMPEG"] {
            try Replay.export(renderer, pass, target, folder, encoder: ffmpeg)
            return
        }
        // All saved poses are real simulation states. The second pose uses a
        // smaller turn so the branch is visible over both paws.
        func climb(_ ticks: Int, late: Bool = false) -> ViewPose {
            var run = Climb()
            run.start()
            for i in 0..<ticks {
                _ = run.step(steer: late ? ((190..<238).contains(i) ? -0.36 : 0) : traceSteer(i))
            }
            precondition(run.phase != .impact)
            return ViewPose(run:run)
        }
        var views:[ViewPose] = [
            ViewPose(run:Climb()),
            climb(295, late:true), climb(371), climb(620), climb(1210), climb(1500)
        ]
        if ProcessInfo.processInfo.environment["LEADER_VIEWS"] == "1" {
            // Equal viewing distances and relative angle expose repetitions.
            // These geometry checks are independent of the winning path.
            views = []
            for limb in Course.limbs {
                for gap:Float in [2.45,1.08] {
                    let h = limb.height-gap
                    views.append(ViewPose(height:h,angle:limb.angle-0.13,
                                         stride:h/0.42,time:h/1.5))
                }
            }
        }
        if ProcessInfo.processInfo.environment["CONTACT_VIEWS"] == "1" {
            var hit = Climb(), graze = Climb()
            hit.start()
            graze.start()
            views = []
            for i in 0..<370 {
                _ = hit.step(steer:0)
                _ = graze.step(steer:grazeSteer(i))
                if [301,319,324,328].contains(i+1) {views.append(ViewPose(run:hit))}
                if i+1 == 328 {views.append(ViewPose(run:hit,tail:0.04))}
                if [330,336,344,352,360,370].contains(i+1) {views.append(ViewPose(run:graze))}
            }
        }
        if ProcessInfo.processInfo.environment["OFFLINE_VIEWS"] == "1" {
            // Samples 297, 1872 and 3443 of the offline replay packet, for a comparison with
            // Materials/AIRR-05/CPU-2026-12-24. Each path starts with its resting pose.
            views = [(297,traceSteer),(323,grazeSteer),(327,{ _ in 0 })].map { (ticks,steer:(Int) -> Float) in
                var run = Climb()
                run.start()
                for i in 0..<ticks {_ = run.step(steer:steer(i))}
                return ViewPose(run:run)
            }
        }
        if ProcessInfo.processInfo.environment["LEAP_VIEWS"] == "1" {
            // The end of one tree, twelve moments of the leap and the first grip on the next.
            // LEAP_FROM=1 is the leap from the second tree to the third.
            let start = Int(ProcessInfo.processInfo.environment["LEAP_FROM"] ?? "") ?? 0
            let forest = Forest(seed:7), old = forest.tree(start), new = forest.tree(start+1)
            let from = Climb.Hold(height:old.length,angle:0.5), to = Climb.Hold(height:Crossing.landingHeight,angle:0.2)
            let began = CACurrentMediaTime()
            let first = try OakModel(gpu,bark:Bark(renderer.bark,course:old))
            print("One tree built in",CACurrentMediaTime()-began,"s,",first.buffers.reduce(0) {$0+$1.length}/1_048_576,"MiB")
            if ProcessInfo.processInfo.environment["LEAP_FRAMES"] == nil {
                // The tallest of many trees, for the memory of the worst case.
                let tallest = (1...200).flatMap {seed in (1...3).map {Forest(seed:UInt32(seed)).tree($0)}}.max {$0.length < $1.length}!
                let again = CACurrentMediaTime(), most = try OakModel(gpu,bark:Bark(renderer.bark,course:tallest))
                print("The tallest of 600,",tallest.length,"m, built in",CACurrentMediaTime()-again,"s,",most.buffers.reduce(0) {$0+$1.length}/1_048_576,"MiB")
            }
            renderer.keep([old,new],adding:first)
            renderer.keep([old,new],adding:try OakModel(gpu,bark:Bark(renderer.bark,course:new)))
            func pose(_ height: Float, _ course: Course) -> ViewPose {
                var p = ViewPose(height:height,angle:from.angle,stride:height/0.42,time:height/1.5)
                p.course = course
                p.boughs = course.boughs
                p.finds = course.finds
                // CLIMBED=280, or LEAP_AT, is the leap at the season and the hour of so many metres.
                if let metres = Float(ProcessInfo.processInfo.environment["CLIMBED"] ?? ProcessInfo.processInfo.environment["LEAP_AT"] ?? "") {
                    (p.wood,p.tree,p.climbed) = (7,start,metres)
                    p.light = Daylight(hour:Daylight.hour(metres:metres)).under(rain:p.shaded)
                }
                return p
            }
            views = []
            for back:Float in [2.4,0.9,0.3] {
                var p = pose(old.length-back,old)
                p.next = (new,to.angle,back < 1 ? 1 : 0)
                views.append(p)
            }
            for i in 0...11 {
                var p = pose(old.length,old)
                p.next = (new,to.angle,1)
                p.crossing = (Crossing(launch:from,landing:to),Float(i)/11)
                views.append(p)
            }
            views.append(pose(2.3,new))
            if let list = ProcessInfo.processInfo.environment["LEAP_FRAMES"] {
                // Any frames of the leap as a film of sixtieths of a second, with commas between them.
                views = list.split(separator:",").compactMap {Int($0)}.map { frame in
                    var p = pose(old.length,old)
                    p.next = (new,to.angle,1)
                    p.time = 20+Float(frame)/60
                    p.crossing = (Crossing(launch:from,landing:to),Float(frame*2)/Float(Crossing.ticks))
                    return p
                }
            }
        }
        if ProcessInfo.processInfo.environment["WOOD_VIEWS"] == "1" {
            // Twelve stills from the first four trees of a wood, over one whole day.
            let forest = Forest(seed:7)
            views = []
            for i in 0..<12 {
                let number = i/3, course = forest.tree(number), height = Float(i%3)*20+6.2
                if i%3 == 0 {
                    renderer.keep([course]+views.map(\.course),adding:try OakModel(gpu,bark:Bark(renderer.bark,course:course,began:Float(i)*20-height/3)))
                }
                var p = ViewPose(height:height,angle:Float(i)*1.9,stride:height/0.42,time:Float(i)*3)
                p.course = course
                p.boughs = course.boughs
                p.finds = course.finds
                (p.tree,p.wood,p.climbed) = (number,forest.seed,Float(i)*20)
                p.light = Daylight(hour:Daylight.hour(metres:p.climbed))
                p.light = p.light.under(rain:p.shaded)
                print("Tree",number,"at",height,"m, rain, wet, autumn",p.sky)
                views.append(p)
            }
        }
        if ProcessInfo.processInfo.environment["MENU_VIEWS"] == "1" {
            // Four moments of waiting, then the way into the climb.
            func start(_ time: Float) -> ViewPose {
                var p = ViewPose(height:0,angle:0,stride:0,time:time)
                p.course = Forest.opening
                p.boughs = p.course.boughs
                p.light = Daylight(hour:9.5)
                (p.menu,p.perch,p.chase) = (1,1,1)
                return p
            }
            renderer.keep([Forest.opening],adding:try OakModel(gpu,bark:Bark(renderer.bark,course:Forest.opening)))
            views = [0,1.7,3.1,4.6].map(start)
            let set = ProcessInfo.processInfo.environment
            // MENU_AT="wood,metres,hour;..." is the start screen of other woods, seasons and hours instead. The metres
            // are those of `climbed`.
            if let places = set["MENU_AT"] {
                views = places.split(separator:";").map { place in
                    let v = place.split(separator:",").compactMap {Float($0)}
                    var p = start(3)
                    (p.wood,p.climbed) = (UInt32(v[0]),v[1])
                    p.light = Daylight(hour:v[2]).under(rain:p.shaded)
                    print("Start screen at",v[2],"h, year",p.season.year,"snow",p.season.snow)
                    return p
                }
            }
            // MENU_STEPS says in how many steps the way into the climb is shown, MENU_BEHIND=1 that it ends behind the
            // squirrel, MENU_TIMES="0,0.016" gives other moments of waiting.
            if let times = set["MENU_TIMES"] {views = times.split(separator:",").compactMap {Float($0)}.map(start)}
            let steps = Int(set["MENU_STEPS"] ?? "") ?? (set["MENU_AT"] == nil && set["MENU_TIMES"] == nil ? 8 : 0)
            for i in 0..<steps {
                // MENU_PART="0.18,0.25" shows only that part of the way.
                let part = (set["MENU_PART"] ?? "0,1").split(separator:",").compactMap {Float($0)}
                let along = part[0]+(part[1]-part[0])*Float(i+1)/Float(steps)
                var p = start(4.6+along*MenuView.glide)
                if let first = views.first {(p.wood,p.climbed,p.light) = (first.wood,first.climbed,first.light)}
                (p.menu,p.perch) = MenuView.moving(along)
                p.chase = set["MENU_BEHIND"] == "1" ? 1 : ChaseView.changing(1,towards:0,seconds:max(0,along-0.6)*MenuView.glide)
                views.append(p)
            }
        }
        if let places = ProcessInfo.processInfo.environment["AT"] {
            // Any places at all, as "tree,height,angle,metres climbed,behind" with a semicolon
            // between them. The metres set the hour and the weather. Behind is 0 or 1. TEMPO is easy, standard or hard.
            let forest = Forest(seed:UInt32(ProcessInfo.processInfo.environment["SEED"] ?? "") ?? 7,tempo:Tempo(rawValue:ProcessInfo.processInfo.environment["TEMPO"] ?? "") ?? .standard)
            views = try places.split(separator:";").map { place in
                let v = place.split(separator:",").compactMap {Float($0.trimmingCharacters(in:.whitespaces))}
                precondition(v.count == 5,"AT takes five numbers for each place")
                let course = forest.tree(Int(v[0]))
                if renderer.model(course) == nil {
                    renderer.keep([course]+renderer.trees.map(\.course),adding:try OakModel(gpu,bark:Bark(renderer.bark,course:course,began:v[3]-v[1]/3)))
                }
                var p = ViewPose(height:v[1],angle:v[2],stride:v[1]/0.42,time:v[3]/1.5)
                (p.course,p.boughs,p.finds,p.chase) = (course,course.boughs,course.finds,v[4])
                (p.tree,p.wood,p.climbed) = (Int(v[0]),forest.seed,v[3])
                p.light = Daylight(hour:Daylight.hour(metres:p.climbed))
                p.light = p.light.under(rain:p.shaded)
                // NEXT=1 has the next tree beside it.
                if ProcessInfo.processInfo.environment["NEXT"] == "1" {
                    let next = forest.tree(Int(v[0])+1)
                    if renderer.model(next) == nil {
                        renderer.keep([next]+renderer.trees.map(\.course),adding:try OakModel(gpu,bark:Bark(renderer.bark,course:next,began:v[3]+(course.length-v[1])/3)))
                    }
                    p.next = (next,0.2,1)
                }
                return p
            }
        }
        if let runs = ProcessInfo.processInfo.environment["RUNS"] {
            // Moments of real runs, steered by the audit driver, as "pace,seed,since,seconds,behind;...": so many seconds
            // since the start, since the first `fire`, or, as `row`, just when the next row after them comes into view.
            views = try runs.split(separator:";").map { moment in
                let v = moment.split(separator:",").map(String.init), tempo = Tempo(rawValue:v[0])!, wait = Float(v[3])!
                var seed = UInt32(v[1])!, run = Ascent(.endless,seed:seed,tempo:tempo,weather:true), last = run, fire: Int?
                run.start()
                while true {
                    if run.phase != .climbing {
                        // A run that ended before its fire: the next wood.
                        guard v[2] == "fire" && seed < UInt32(v[1])!+20 else {break}
                        seed += 1
                        (run,fire) = (Ascent(.endless,seed:seed,tempo:tempo,weather:true),nil)
                        run.start()
                    }
                    if run.next == nil {run.expect(Forest(seed:run.seed,tempo:tempo).tree(run.tree+1),number:run.tree+1)}
                    last = run
                    let events = run.step(steer:AuditDriver.steer(run,lapses:false)), climb = run.climb
                    if fire == nil && events.contains(.fire(true)) {fire = run.ticks}
                    guard Float(run.ticks-(v[2] == "fire" ? fire ?? 9_999_999 : 0))/120 >= wait else {continue}
                    if v[2] != "row" {break}
                    let row = climb.passed
                    if run.crossing == nil, row < climb.course.limbs.count, last.climb.height < climb.course.limbs[row].height-climb.course.sight(row),
                       climb.height >= climb.course.limbs[row].height-climb.course.sight(row) {break}
                }
                var p = ViewPose(from:last,to:run,blend:1)
                p.chase = Float(v[4])!
                let climb = run.climb, row = min(climb.passed,climb.course.limbs.count-1)
                print("run",moment,"seed",seed,"tree",run.tree,"height",climb.height,"speed",climb.speed,"row in",climb.course.limbs[row].height-climb.height,"m, blaze",p.blaze,"burnt",run.burnt,"acorns",run.acorns)
                for course in [p.course]+(p.next.map {[$0.course]} ?? []) where renderer.model(course) == nil {
                    renderer.keep([course]+renderer.trees.map(\.course),adding:try OakModel(gpu,bark:Bark(renderer.bark,course:course)))
                }
                return p
            }
        }
        if let places = ProcessInfo.processInfo.environment["PATCH_VIEWS"] {
            // The slippery places of a tree, "tree,metres climbed;...": each from two metres below it, from behind.
            // RIM lines give the outline that the rules have, in pixels, to lay over the picture.
            let forest = Forest(seed:UInt32(ProcessInfo.processInfo.environment["SEED"] ?? "") ?? 7)
            views = []
            for place in places.split(separator:";") {
                let v = place.split(separator:",").compactMap {Float($0)}, course = forest.tree(Int(v[0]))
                if renderer.model(course) == nil {
                    renderer.keep([course]+renderer.trees.map(\.course),adding:try OakModel(gpu,bark:Bark(renderer.bark,course:course)))
                }
                for patch in Patch.all(on:course,seed:forest.seed) {
                    let low = max(1,patch.height-patch.halfLength-1.2)
                    var p = ViewPose(height:low,angle:patch.angle-0.35,stride:low/0.42,time:v[1]/1.5)
                    (p.course,p.boughs,p.finds,p.chase) = (course,course.boughs,course.finds,1)
                    (p.tree,p.wood,p.climbed) = (Int(v[0]),forest.seed,v[1])
                    p.light = Daylight(hour:Daylight.hour(metres:p.climbed)).under(rain:p.sky.x)
                    let f = renderer.uniforms(p,aspect:Float(width)/Float(height))
                    print("PATCH",views.count,patch.kind,"tree",Int(v[0]),"height",patch.height,"angle",patch.angle,"half",patch.halfWidth,patch.halfLength,"shown",patch.shown(p.season),"wind",p.season.windFrom)
                    for share: Float in [1,0.86] {
                        let rim = (0...48).compactMap {i -> String? in
                            let turn = Float(i)/48*2 * .pi, angle = patch.angle+cosf(turn)*share*patch.halfWidth
                            let to = Course.radial(angle)*Course.radius+SIMD3(0,patch.height+sinf(turn)*share*patch.halfLength,0)
                            let d = to-SIMD3(f.eyeTime.x,f.eyeTime.y,f.eyeTime.z)
                            func along(_ a: SIMD4<Float>) -> Float {d.x*a.x+d.y*a.y+d.z*a.z}
                            let z = along(f.look)
                            guard z > 0.1 else {return nil}
                            let x = along(f.rightX)/z/f.rightX.w, y = along(f.upY)/z/f.upY.w
                            return "\(Int((x*0.5+0.5)*Float(width))),\(Int((0.5-y*0.5)*Float(height)))"
                        }
                        print("RIM",views.count,share,rim.joined(separator:" "))
                    }
                    views.append(p)
                }
            }
        }
        if let trees = ProcessInfo.processInfo.environment["LIFE_VIEWS"] {
            // What lives on the trees named here, as "0,2": for each kind of thing the first two, a
            // good metre below them, through its eyes and from behind. Then the thickest ivy.
            let forest = Forest(seed:UInt32(ProcessInfo.processInfo.environment["SEED"] ?? "") ?? 7)
            views = []
            for number in trees.split(separator:",").compactMap({Int($0)}) {
                let course = forest.tree(number), bark = Bark(renderer.bark,course:course), life = Life(Grove(bark:bark))
                renderer.keep([course]+renderer.trees.map(\.course),adding:try OakModel(gpu,bark:bark))
                var places = [(String,SIMD3<Float>)](), count = [String:Int]()
                let leaves = life.leaves.filter {$0.limb<0}, fronds = life.leaves.filter(\.isFrond)
                for mark in life.marks {
                    let name = "\(mark.kind) \(mark.limb)"
                    guard places.last?.0 != name, count["\(mark.kind)",default:0] < 2 else {continue}
                    count["\(mark.kind)",default:0] += 1
                    places.append((name,mark.place))
                }
                if let one = fronds.first {places.append(("fern \(one.limb)",one.anchor))}
                for share in [0.2,0.55] where !leaves.isEmpty {places.append(("ivy",leaves[Int(Double(leaves.count)*share)].anchor))}
                for (name,place) in places {
                    for behind: Float in [0,1] {
                        let height = max(0.3,place.y-(name.hasPrefix("ivy") || name.hasPrefix("seep") ? (behind > 0 ? 0.75 : 1.05) : behind > 0 ? 1.25 : 2.0)), angle = atan2(place.x,place.z)
                        let climbed = Float(ProcessInfo.processInfo.environment["CLIMBED"] ?? "") ?? Float(number)*4+3
                        var p = ViewPose(height:height,angle:angle+0.16,stride:height/0.42,time:climbed/1.5)
                        (p.course,p.boughs,p.finds,p.chase) = (course,course.boughs,course.finds,behind)
                        (p.tree,p.wood,p.climbed) = (number,forest.seed,climbed)
                        p.light = Daylight(hour:Daylight.hour(metres:climbed))
                        print("View",views.count,"tree",number,name,"at",place)
                        views.append(p)
                    }
                }
            }
            // STEPS=1 shows the last ivy again and again, 5 mm higher each time, to see what crawls.
            if ProcessInfo.processInfo.environment["STEPS"] == "1", let last = views.dropLast().last, let behind = views.last {
                views = [last,behind].flatMap { view in
                    (0..<6).map { k in
                        var p = ViewPose(height:view.height+0.005*Float(k),angle:view.angle,stride:view.stride,time:view.time)
                        (p.course,p.boughs,p.finds,p.chase) = (view.course,view.boughs,view.finds,view.chase)
                        (p.tree,p.wood,p.climbed,p.light) = (view.tree,view.wood,view.climbed,view.light)
                        return p
                    }
                }
            }
        }
        if ProcessInfo.processInfo.environment["GAIT_VIEWS"] == "1" {
            // One whole bound in twelve steps, through its eyes and then from behind, at 2, 3 and
            // 5 m/s. The squirrel really runs there, on a tree whose branches are left out of its way.
            // GAIT_SPEEDS="5", GAIT_BEHIND="1", GAIT_STEPS=4, GAIT_TREE=0 and CLIMBED=20 choose less of it, and the hour.
            let set = ProcessInfo.processInfo.environment
            func list(_ name: String, _ other: [Float]) -> [Float] {set[name].map {$0.split(separator:",").compactMap {Float($0)}} ?? other}
            let parts = Int(list("GAIT_STEPS",[12])[0]), climbed = list("CLIMBED",[20])[0], tree = Int(list("GAIT_TREE",[1])[0])
            let course = Forest(seed:7).tree(tree)
            renderer.keep([course],adding:try OakModel(gpu,bark:Bark(renderer.bark,course:course)))
            let lean = Float(ProcessInfo.processInfo.environment["LEAN"] ?? "") ?? 0
            views = []
            for speed in list("GAIT_SPEEDS",[2,3,5]) {
                var run = Climb(course:Course(length:400,limbs:[],sideLimbs:[]),legs:.quick), stills: [ViewPose] = []
                run.start()
                run.land(at:.init(height:2,angle:0.4),speed:speed,ticks:0)
                run.pace = speed/Climb.Pace.first
                run.warm = 0
                var last = run
                // Three seconds to settle, then one stride. Take the first gap between rows after that.
                while run.stride < 14 {last = run; run.warm = 0; _ = run.step(steer:run.stride > 11 ? lean : 0)}
                for i in 0..<parts {
                    let goal = 14+Float(i)/Float(parts)
                    while run.stride < goal {last = run; run.warm = 0; _ = run.step(steer:lean)}
                    var p = ViewPose(from:last,to:run,blend:(goal-last.stride)/(run.stride-last.stride))
                    p.rush = max(0,speed-1.5)/3.5
                    stills.append(p)
                }
                // Lay the stride into open bark, half way between two rows.
                let rows = course.limbs.map(\.height), low = stills[0].height
                let shift = (rows[1]+rows[2])/2-2.2-low
                for behind in list("GAIT_BEHIND",[0,1]) {
                    views += stills.map { still in
                        var p = still, steps = still.steps!
                        p.height += shift
                        for paw in Climb.Paw.allCases {steps[paw].hold.height += shift}
                        (p.steps,p.course,p.boughs,p.chase) = (steps,course,course.boughs,behind)
                        (p.tree,p.wood,p.climbed) = (tree,7,climbed)
                        if set["CLIMBED"] != nil {p.light = Daylight(hour:Daylight.hour(metres:climbed)).under(rain:p.shaded)}
                        p.time = 3+still.time
                        return p
                    }
                }
            }
        }
        // Close-ups of the waiting squirrel: "face" is the icon's own crop, "turn" eight ways
        // round the open side of the trunk, "idle" six moments of waiting with one of the lids
        // shut. "play" is the view from behind: a stride, a turn and a leap.
        let portrait = ProcessInfo.processInfo.environment["SQUIRREL_VIEWS"]
        var cameras: [MenuView] = []
        if portrait == "play" {
            let forest = Forest(seed:7), old = forest.tree(0), new = forest.tree(1)
            for course in [old,new] {
                renderer.keep([old,new],adding:try OakModel(gpu,bark:Bark(renderer.bark,course:course)))
            }
            func pose(_ height: Float, _ turning: Float = 0) -> ViewPose {
                var p = ViewPose(height:height,angle:0.5,stride:height/0.42,time:height/1.5)
                (p.course,p.boughs,p.chase,p.turning) = (old,old.boughs,1,turning)
                return p
            }
            views = (0..<6).map {pose(3+Float($0)*0.07)}
            views += [-1.4,-0.7,0.7,1.4].map {pose(3.2,$0)}
            for moment: Float in [0.08,0.25,0.42,0.6,0.78,0.95] {
                var p = pose(old.length)
                p.next = (new,0.2,1)
                p.crossing = (Crossing(launch:.init(height:old.length,angle:0.5),
                                       landing:.init(height:Crossing.landingHeight,angle:0.2)),moment)
                views.append(p)
            }
        } else if let portrait {
            var base = ViewPose(height:0,angle:0,stride:0,time:0)
            base.course = Forest.opening
            base.boughs = base.course.boughs
            base.light = Daylight(hour:9.5)
            (base.menu,base.perch,base.chase) = (1,1,1)
            let model = try OakModel(gpu,bark:Bark(renderer.bark,course:Forest.opening))
            renderer.keep([Forest.opening],adding:model)
            // The pictures are framed in eye distances.
            let unit: Float = 0.027
            let out = Course.radial(0), axis = SIMD3<Float>(0,1,0), along = Course.tangent(0)
            let head = MenuView.head(base,bark:model.bark)
            /// A camera `azimuth` round from the menu's and a little below, on a long lens.
            func camera(_ x: Float, _ y: Float, half: Float, azimuth: Float, rise: Float = -0.06) -> MenuView {
                let turn: Float = 0.16
                let ahead = along*cos(turn+azimuth)-out*sin(turn+azimuth)
                let forward = simd_normalize(ahead*cos(rise)-axis*sin(rise))
                let right = simd_normalize(simd_cross(forward,axis)), up = simd_cross(right,forward)
                let distance: Float = 0.62
                let target = head+out*(x*unit)+axis*(y*unit)
                if azimuth == 0 && rise == 0 {
                    // The start screen's own eye, turned and drawn in on one part of it.
                    let tall = MenuView(head:head,angle:0,aspect:603.0/1311)
                    let aim = simd_normalize(target-tall.eye)
                    let across = simd_normalize(simd_cross(aim,axis))
                    return MenuView(eye:tall.eye,forward:aim,up:simd_cross(across,aim),right:across,
                                    fov:half*unit/simd_distance(target,tall.eye))
                }
                return MenuView(eye:target-forward*distance,forward:forward,up:up,right:right,fov:half*unit/distance)
            }
            views = []
            if portrait == "turn" {
                for k in 0..<8 {
                    views.append(base)
                    let round: [Float] = [-1.55,-0.45,0.001,0.28,0.55,1.15,1.8,2.5]
                    cameras.append(camera(0.3,-1.4,half:3.3,azimuth:round[k],rise:0.05))
                }
            } else {
                // 1.9 s is a blink; 3.4 s a glance up.
                for time: Float in portrait == "idle" ? [0,0.9,1.89,3.3,4.6,6.6] : [0] {
                    var p = base
                    p.time = time
                    views.append(p)
                    cameras.append(camera(-0.18,-0.21,half:1.57,azimuth:0,rise:0))
                }
            }
        }
        if ProcessInfo.processInfo.environment["FIND_VIEWS"] == "1" {
            // Each kind of find from 1.2 m and from 0.35 m below, then a limb that has just burst.
            views = []
            let kinds = Find.Kind.allCases
            var course = Course(length:Course.length,limbs:Course.limbs,sideLimbs:Course.sideLimbs)
            course.seed = 5
            course.finds = kinds.enumerated().map {Find(id:$0.offset,kind:$0.element,height:9.2+Float($0.offset)*0.12,angle:-0.21+Float($0.offset)*0.14)}
            renderer.keep([course],adding:try OakModel(gpu,bark:Bark(renderer.bark,course:course)))
            for back:Float in [1.2,0.35] {
                var p = ViewPose(height:9.2-back,angle:0,stride:22,time:3)
                p.course = course
                p.boughs = course.boughs
                p.finds = course.finds
                views.append(p)
            }
            for age:Float in [0.05,0.25,0.6] {
                var p = ViewPose(height:3.1+age*1.5,angle:0.1,stride:7,time:3)
                p.course = course
                p.broken = [(0,age)]
                views.append(p)
            }
        }
        if let joints = ProcessInfo.processInfo.environment["JOINTS"] {
            // The feet of limbs, "tree,limb,metres below,radians aside,metres climbed,behind;...", as a run sees them. With
            // CLOSE=1 a camera of its own stands "tree,limb,metres off,radians round from it,radians below it,metres climbed".
            let forest = Forest(seed:UInt32(ProcessInfo.processInfo.environment["SEED"] ?? "") ?? 7), orbit = ProcessInfo.processInfo.environment["CLOSE"] == "1"
            if joints == "list" {
                for k in 0..<24 {
                    let c = forest.tree(k)
                    print("Tree",k,c.kind,"length",c.length,"limbs",c.boughs.count,k < 14 ? c.boughs.enumerated().prefix(9).map {"\($0.offset): \($0.element.height) \($0.element.angle) \($0.element.halfWidth) \($0.element.radius)"}.joined(separator:" | ") : "")
                }
                return
            }
            views = []
            for joint in joints.split(separator:";") {
                let v = joint.split(separator:",").compactMap {Float($0.trimmingCharacters(in:.whitespaces))}
                precondition(v.count == 6,"JOINTS takes six numbers for each place")
                let course = forest.tree(Int(v[0])), limb = course.boughs[Int(v[1])], metres = orbit ? v[5] : v[4]
                let height = max(0.3,limb.height-(orbit ? 3 : v[2])), angle = limb.angle+(orbit ? 0 : v[3])
                if renderer.model(course) == nil {
                    renderer.keep([course]+renderer.trees.map(\.course),adding:try OakModel(gpu,bark:Bark(renderer.bark,course:course,began:metres-limb.height/3)))
                }
                var p = ViewPose(height:height,angle:angle,stride:height/0.42,time:metres/1.5)
                (p.course,p.boughs,p.finds,p.chase) = (course,course.boughs,course.finds,orbit ? 1 : v[5])
                (p.tree,p.wood,p.climbed) = (Int(v[0]),forest.seed,metres)
                p.light = Daylight(hour:Daylight.hour(metres:metres)).under(rain:p.shaded)
                print("Joint",views.count,course.kind,limb,"season",p.sky)
                views.append(p)
                if orbit {
                    let look = Course.radial(limb.angle)*(Course.radius+0.04)+SIMD3(0,limb.height,0)
                    let from = Course.radial(limb.angle+v[3])*cos(v[4])-SIMD3(0,sin(v[4]),0), forward = -simd_normalize(from)
                    let right = simd_normalize(simd_cross(forward,SIMD3(0,1,0)))
                    cameras.append(MenuView(eye:look+from*v[2],forward:forward,up:simd_cross(right,forward),right:right,fov:0.62))
                }
            }
        }
        if let pass = ProcessInfo.processInfo.environment["PASS_VIEWS"] {
            // Close past a limb from behind at 5 m/s, as "tree,limb,side": 18 sixtieths of a second. The side is
            // -1 or 1 where the body just clears the wood.
            let v = pass.split(separator:",").compactMap {Float($0)}, course = Forest(seed:7).tree(Int(v[0])), limb = course.boughs[Int(v[1])]
            renderer.keep([course],adding:try OakModel(gpu,bark:Bark(renderer.bark,course:course)))
            views = (0..<18).map { i in
                let height = limb.height-0.35+Float(i)*5/60
                var p = ViewPose(height:height,angle:limb.angle+v[2]*(limb.halfWidth+Climb.Tuning.bodyHalfWidth),stride:height/0.9,time:20+Float(i)/60)
                (p.course,p.boughs,p.chase,p.tree,p.wood,p.climbed) = (course,course.boughs,1,Int(v[0]),7,20)
                return p
            }
        }
        // A whole run with the pilot of the audits at the controls, over so many trees, as a film of
        // sixtieths. RUN_STEP=6 takes every sixth picture, RUN_FROM and RUN_TO are seconds.
        var numbers: [Int]?
        if let count = Int(ProcessInfo.processInfo.environment["RUN_VIEWS"] ?? "") {
            func setting(_ name: String, _ other: Double) -> Double {Double(ProcessInfo.processInfo.environment[name] ?? "") ?? other}
            let seed = UInt32(setting("SEED",7)), step = Int(setting("RUN_STEP",6)), from = setting("RUN_FROM",0), to = setting("RUN_TO",1e9)
            // RUN_FIRE=1 counts the seconds from the first time that it catches fire, RUN_FIRE=2 from the second.
            let env = ProcessInfo.processInfo.environment, wanted = Int(env["RUN_FIRE"] ?? "") ?? 0
            let tempo = Tempo(rawValue:env["TEMPO"] ?? "") ?? .standard
            var run = Ascent(.endless,seed:seed,tempo:tempo), last = run, frame = 0, fires = 0, lit = 0, holes = 0, alight = false
            views = []
            numbers = []
            run.start()
            while run.tree < count && run.phase == .climbing {
                // As in the app, the next tree is laid out before this one is reached.
                if run.next == nil {run.expect(Forest(seed:seed,tempo:tempo).tree(run.tree+1),number:run.tree+1)}
                for _ in 0..<2 {last = run;_ = run.step(steer:AuditDriver.steer(run))}
                if run.blaze().heat > 0 && !alight {
                    (fires,lit) = (fires+1,frame)
                    print("FIRE",fires,"second",Double(frame)/60,"tree",run.tree,"height",run.climb.height)
                }
                alight = run.blaze().heat > 0
                if run.breaks.count > holes {print("BROKEN limb",run.breaks.last!.limb,"second",Double(frame)/60,"after",Double(frame-lit)/60)}
                holes = run.breaks.count
                if wanted > 0 && fires >= wanted && Double(frame-lit)/60 > to {break}
                let now = wanted > 0 ? fires == wanted ? Double(frame-lit)/60 : -1e9 : Double(frame)/60
                if frame.isMultiple(of:step), now >= from, now < to {
                    var p = ViewPose(from:last,to:run,blend:1)
                    p.chase = Float(setting("RUN_CHASE",1))
                    views.append(p)
                    numbers!.append(frame)
                }
                frame += 1
            }
            if ProcessInfo.processInfo.environment["NEAR_VISITOR"] != nil {
                let near = visitorNear(views,renderer)
                (views,numbers) = (near.map {views[$0]},near.map {numbers![$0]})
            }
            print("Run of",frame,"frames,",run.metres,"m, hearts left",run.hearts)
        }
        if let frames = ProcessInfo.processInfo.environment["JUMP_VIEWS"] {
            // The first bolder leap that the wood SEED offers, taken by the pilot: these sixtieths of a second from the
            // edge on, "-30,0,12". JUMP_LET=12 lets go after so many ticks in the air, and JUMP_NOT=1 never asks.
            let env = ProcessInfo.processInfo.environment, seed = UInt32(env["SEED"] ?? "") ?? 7, wanted = frames.split(separator:",").compactMap {Int($0)}
            let forest = Forest(seed:seed), let_ = Int(env["JUMP_LET"] ?? "") ?? 999, never = env["JUMP_NOT"] == "1"
            var run = Ascent(.endless,seed:seed), kept: [ViewPose] = [], edge: Int?
            run.start()
            while run.phase == .climbing && run.tree < 12 {
                if run.next == nil {run.expect(forest.tree(run.tree+1),number:run.tree+1)}
                var last = run
                for _ in 0..<2 {
                    last = run
                    let bold = never || (run.crossing?.tick ?? 0) > let_ ? nil : Dare.steer(run)
                    _ = run.step(steer:bold ?? AuditDriver.steer(run,lapses:false))
                }
                guard run.dare != nil || edge != nil else {continue}
                var p = ViewPose(from:last,to:run,blend:1)
                p.chase = Float(env["RUN_CHASE"] ?? "") ?? 1
                kept.append(p)
                if edge == nil && run.crossing != nil {edge = kept.count-1}
                if let edge, kept.count > edge+max(1,wanted.max()!)+1 {break}
            }
            guard let edge else {fatalError("No bolder leap in this wood")}
            print("Leap from tree",kept[edge].tree,"to",kept[edge].dare as Any,"acorns",run.acorns)
            views = wanted.map {kept[max(0,min(kept.count-1,edge+$0))]}
            numbers = Array(wanted.indices)
        }
        // Another squirrel or the marten, close to. See VisitorViews.swift.
        let staged = ProcessInfo.processInfo.environment["VISITOR"] == nil ? [] : try visitorViews(gpu,renderer)
        if !staged.isEmpty {views = staged.map(\.pose)}
        if let goes = Int(ProcessInfo.processInfo.environment["VISITOR_COST"] ?? "") {
            return try visitorCost(staged,goes:goes,renderer,pass,aspect:Float(width)/Float(height))
        }
        if let coats = ProcessInfo.processInfo.environment["COATS"] {
            // The first view once for each coat: body, brush and flank as ten numbers. Tools/coats.sh asks for it.
            views = coats.split(separator:";").map { coat in
                let v = coat.split(separator:",").compactMap {Float($0)}
                precondition(v.count == 10,"A coat takes ten numbers")
                var p = views[0]
                p.coat = CoatPaint(body:SIMD4(v[0],v[1],v[2],0),tail:SIMD4(v[3],v[4],v[5],0),flank:SIMD4(v[6],v[7],v[8],v[9]))
                return p
            }
        }
        // Moments of the fire, "0.2,2,7": each view at each of them, its clock going on with the fire.
        let blazes = (ProcessInfo.processInfo.environment["BLAZE"] ?? "").split(whereSeparator:{$0 == "," || $0 == " "}).compactMap {Float($0)}, places = views.count
        if blazes.count > 1 {
            views = blazes.flatMap {t in views.map {var p = $0;p.time += t;return p}}
            cameras = blazes.flatMap {_ in cameras}
        }
        var onTheWay = [[ViewPose]]()
        if let count = Int(ProcessInfo.processInfo.environment["FRAMES"] ?? "") {
            // A film of the first view: so many pictures, STEP seconds apart from TIME on, at SPEED metres in a second.
            let env = ProcessInfo.processInfo.environment, first = views[0]
            let step = Float(env["STEP"] ?? "") ?? 0.1, speed = Float(env["SPEED"] ?? "") ?? 0, start = Float(env["TIME"] ?? "") ?? first.time
            // Each is drawn after the pictures that a phone would have drawn on the way there.
            let between = speed > 0 ? max(1,Int((step*60).rounded())) : 1
            func at(_ k: Int) -> ViewPose {
                let t = Float(k)*step/Float(between)
                var p = first
                (p.time,p.height,p.climbed) = (start+t,first.height+speed*t,first.climbed+speed*t/3)
                p.stride = p.height/0.42
                p.light = Daylight(hour:Daylight.hour(metres:p.climbed)).under(rain:p.shaded)
                return p
            }
            views = (0..<count).map {at($0*between)}
            onTheWay = (0..<count).map {i in i == 0 || between == 1 ? [] : (1..<between).map {at((i-1)*between+$0)}}
        }
        let n=Int(ProcessInfo.processInfo.environment["SAMPLE_COUNT"] ?? "") ?? views.count
        var samples = [Double]()
        if let rounds = Int(ProcessInfo.processInfo.environment["BLAZE_COST"] ?? "") {
            // What the fire costs: each view at each moment of BLAZE in turn, so many rounds. The quickest one counts,
            // for the Mac has other work as well. Below zero nothing burns.
            var best = [Float](repeating:.infinity,count:views.count)
            for _ in 0..<rounds {
                for i in views.indices {
                    try autoreleasepool {
                        var p = views[i]
                        let t = blazes.isEmpty ? -1 : blazes[i/places]
                        p.blaze = t < 0 ? Blaze() : .at(since:t,left:Blaze.burns-t,out:t < Blaze.burns ? nil : t-Blaze.burns)
                        p.time = 3
                        if ProcessInfo.processInfo.environment["VIEW_BEHIND"] == "1" {p.chase = 1}
                        let cmd = try renderer.encode(p,into:pass,aspect:Float(width)/Float(height))
                        cmd.commit()
                        cmd.waitUntilCompleted()
                        best[i] = min(best[i],Float((cmd.gpuEndTime-cmd.gpuStartTime)*1000))
                    }
                }
            }
            for k in 0..<max(1,blazes.count) {
                print("Fire at",blazes.isEmpty ? -1 : blazes[k],"ms",best[k*places..<(k+1)*places].reduce(0,+)/Float(places))
            }
            return
        }
        // Any of the views from behind the squirrel.
        let behind = ProcessInfo.processInfo.environment["VIEW_BEHIND"] == "1"
        for i in 0..<n {
            try autoreleasepool {
                var pose = views[i % views.count]
                if i >= views.count {
                    // The practice oak from the foot to the crown, or the tree of the first view.
                    let first = views[0].course, rise = first.length/720
                    pose = ViewPose(height: Float(i % 720)*rise,angle:0,stride:0,time:0)
                    (pose.course,pose.boughs,pose.light) = (first,first.boughs,views[0].light)
                    pose.angle = 0.7*sin(Float(i)*0.024)
                    pose.stride = pose.height / 0.42
                    pose.time = Float(i)/60
                    // The start screen is timed as it stands, only the clock running.
                    if ProcessInfo.processInfo.environment["MENU_VIEWS"] == "1" {
                        pose = views[0]
                        pose.time = Float(i)/60
                    }
                }
                if behind {pose.chase = 1}
                // PACE=7 has the animal of a still run that fast.
                if let pace = Float(ProcessInfo.processInfo.environment["PACE"] ?? "") {(pose.speed,pose.bounding,pose.rush) = (pace,1,1)}
                // FIREBALL="metres ahead,radians aside" lays a clot of burning resin there. BURST="seconds,limb" has the fireball
                // go through a limb so long ago, the nearest one ahead or the one that many further on.
                if let v = ProcessInfo.processInfo.environment["FIREBALL"]?.split(separator:",").compactMap({Float($0)}), v.count == 2 {
                    pose.finds.append(Find(id:990,kind:.fireball,height:pose.height+v[0],angle:pose.angle+v[1]))
                }
                if let v = ProcessInfo.processInfo.environment["BURST"]?.split(separator:",").compactMap({Float($0)}), v.count == 2 {
                    // With -1 it is the limb that stands most in the way.
                    let front = pose.boughs.indices.filter {(0.1...2.5).contains(pose.boughs[$0].height-pose.height)}.min {
                        abs(Climb.wrap(pose.boughs[$0].angle-pose.angle)) < abs(Climb.wrap(pose.boughs[$1].angle-pose.angle))}
                    if v[1] < 0, let front {pose.broken = [(front,v[0])]}
                    let ahead = v[1] < 0 ? [] : pose.boughs.indices.filter {pose.boughs[$0].height > pose.height+0.1}.sorted {pose.boughs[$0].height < pose.boughs[$1].height}
                    if v[1] >= 0, ahead.count > Int(v[1]) {pose.broken = [(ahead[Int(v[1])],v[0])]}
                }
                // Seconds since a fireball caught, and past the end of the fire while the coat grows again.
                if !blazes.isEmpty {
                    let t = blazes[(i % views.count)/places]
                    pose.blaze = .at(since:t,left:Blaze.burns-t,out:t < Blaze.burns ? nil : t-Blaze.burns)
                    // SINGE: how burnt it still was when it caught again. RUSH: how fast it feels.
                    if let old = Float(ProcessInfo.processInfo.environment["SINGE"] ?? ""), t < Blaze.burns {pose.blaze.singe = max(old,pose.blaze.singe)}
                    if let rush = Float(ProcessInfo.processInfo.environment["RUSH"] ?? "") {pose.rush = rush}
                }
                if numbers != nil {
                    for course in [pose.course]+(pose.next.map {[$0.course]} ?? []) where renderer.model(course) == nil {
                        renderer.keep([pose.course]+(pose.next.map {[$0.course]} ?? []),adding:try OakModel(gpu,bark:Bark(renderer.bark,course:course)))
                    }
                }
                if !staged.isEmpty {(renderer.closeUp,renderer.visitor.staged) = (staged[i % staged.count].camera,(staged[i % staged.count].place,staged[i % staged.count].moment))}
                if let orbit = ProcessInfo.processInfo.environment["ORBIT"], pose.crossing == nil {
                    // Any side of the running squirrel, as "round,over,metres away,half the height seen": 0,0 is from
                    // below along the trunk, 0,1.57 straight down on its back, 1.57,0 from its right.
                    let v = orbit.split(separator:",").compactMap {Float($0)}, bark = renderer.model(pose.course)!.bark
                    let body = Squirrel.Body(pose,flight:nil,bark:bark), aim = body.origin+body.back*0.035+body.forward*0.02
                    let out = body.back*sin(v[1])+(body.right*sin(v[0])-body.forward*cos(v[0]))*cos(v[1])
                    let top = simd_normalize(v[1] > 0.7 ? body.forward : body.back)
                    let right = simd_normalize(simd_cross(-out,top))
                    renderer.closeUp = MenuView(eye:aim+out*v[2],forward:-out,up:simd_cross(right,-out),right:right,fov:v[3]/v[2])
                }
                if !cameras.isEmpty {renderer.closeUp = cameras[i % cameras.count]}
                for before in i < onTheWay.count ? onTheWay[i] : [] {
                    let cmd = try renderer.encode(before,into:pass,aspect:Float(width)/Float(height))
                    cmd.commit()
                    cmd.waitUntilCompleted()
                }
                let cmd = try renderer.encode(pose,into:pass,aspect:Float(width)/Float(height))
                cmd.commit()
                cmd.waitUntilCompleted()
                if let error = cmd.error {throw error}
                let ms = (cmd.gpuEndTime-cmd.gpuStartTime)*1000
                if i>=views.count { samples.append(ms); return }
                if let from = renderer.lens?.exposureNow, let one = gpu.makeBuffer(length:16,options:.storageModeShared),
                   let copy = from.device.makeCommandQueue()?.makeCommandBuffer(), let blit = copy.makeBlitCommandEncoder() {
                    blit.copy(from:from,sourceSlice:0,sourceLevel:0,sourceOrigin:MTLOrigin(),sourceSize:MTLSize(width:1,height:1,depth:1),
                              to:one,destinationOffset:0,destinationBytesPerRow:16,destinationBytesPerImage:16)
                    blit.endEncoding()
                    copy.commit()
                    copy.waitUntilCompleted()
                    print(String(format:"exposure %+.2f",one.contents().load(as:Float.self)),terminator:" ")
                }
                print(gpu.name, "pose",i,"height",pose.height,"angle",pose.angle,"GPU ms",ms)
                var bytes=Data(count:width*height*4)
                if WideLight.on {
                    // White and all above it is white here. How much goes above it, and where, is written beside it.
                    var wide=[Float16](repeating:0,count:width*height*4)
                    target.getBytes(&wide,bytesPerRow:width*8,from:MTLRegionMake2D(0,0,width,height),mipmapLevel:0)
                    for k in 0..<width*height {
                        for (to,from) in [(0,2),(1,1),(2,0)] {
                            let c=min(1,max(0,Float(wide[k*4+from])))
                            bytes[k*4+to]=UInt8((c<=0.0031308 ? 12.92*c : 1.055*pow(c,1/2.4)-0.055)*255)
                        }
                        bytes[k*4+3]=255
                    }
                    let most=(0..<width*height).map {k in max(Float(wide[k*4]),max(Float(wide[k*4+1]),Float(wide[k*4+2])))}, sorted=most.sorted()
                    print("Above white",Float(most.filter {$0>1.02}.count)/Float(most.count),"brightest",sorted.last!,"99 of 100 below",sorted[sorted.count*99/100])
                    try most.withUnsafeBytes {Data($0)}.write(to:folder.appendingPathComponent("bright-\(i).f32"))
                } else {bytes.withUnsafeMutableBytes { ptr in
                    target.getBytes(ptr.baseAddress!,bytesPerRow:width*4,from:MTLRegionMake2D(0,0,width,height),mipmapLevel:0)
                }}
                let info=CGBitmapInfo(rawValue:CGImageAlphaInfo.premultipliedFirst.rawValue).union(.byteOrder32Little)
                let image=CGImage(width:width,height:height,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:width*4,
                                  space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:info,provider:CGDataProvider(data:bytes as CFData)!,
                                  decode:nil,shouldInterpolate:false,intent:.defaultIntent)!
                let url=folder.appendingPathComponent(numbers.map {String(format:"run-%05d.png",$0[i])} ?? "pose-\(i).png")
                let dst=CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString,1,nil)!
                CGImageDestinationAddImage(dst,image,nil)
                precondition(CGImageDestinationFinalize(dst))
            }
        }
        if !samples.isEmpty {
            let s = samples.sorted()
            print("Mac offscreen",width,height,"frames",s.count,"GPU ms p50",s[s.count/2],"p95",s[(s.count*95+99)/100-1],"max",s.last!)
        }
    }
}
