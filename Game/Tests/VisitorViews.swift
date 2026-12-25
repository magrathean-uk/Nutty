import MetalKit
import simd

/// Close views and films of the visitors for Tests/Inspect.swift.
///
/// VISITOR="squirrel" or "marten", with a tree of the wood and the number of its place behind it if wanted.
/// MOMENTS="t,alarm,run;..." gives the clock, seconds since it took notice and seconds since it left, both
/// below zero for not yet. CAMERAS="far,round,below;..." puts the eye so many metres from it, turned round
/// from straight outside by so many radians and lower by as many; "play,D,x" is the player's own camera from
/// behind, D metres below it and x radians round. HOUR sets the light, FED=0 takes the nut away.
func visitorViews(_ gpu: MTLDevice, _ renderer: Renderer) throws -> [(pose: ViewPose, camera: MenuView?, moment: Visitor.Moment, place: Int)] {
    let env = ProcessInfo.processInfo.environment
    let asked = env["VISITOR"]!.split(separator:",").map(String.init), kind: Visitor.Kind = asked[0] == "marten" ? .marten : .squirrel
    let forest = Forest(seed:UInt32(env["SEED"] ?? "") ?? 7)
    var number = asked.count > 1 ? Int(asked[1])! : 1, places: [Visitor.Place] = []
    while true {
        let bark = Bark(renderer.bark,course:forest.tree(number))
        places = Visitor.places(Grove(bark:bark))
        if places.contains(where:{$0.kind == kind}) || asked.count > 1 {break}
        number += 1
    }
    // The same picture without anybody.
    if env["NOBODY"] == "1" {renderer.visitor.isOn = false}
    let course = forest.tree(number), all = places.indices.filter {places[$0].kind == kind}
    for i in places.indices {print("Tree",number,"place",i,places[i].kind,"at",places[i].middle,"limb",places[i].limb,"hand",places[i].hand)}
    let index = all[asked.count > 2 ? Int(asked[2])! : 0], place = places[index]
    renderer.keep([course],adding:try OakModel(gpu,bark:Bark(renderer.bark,course:course)))
    func numbers(_ text: String) -> [[String]] {text.split(separator:";").map {$0.split(separator:",").map(String.init)}}
    let beast: Visitor.Beast = kind == .marten ? .marten(1) : .squirrel(1), out = place.ground.out(.zero)
    var views: [(pose: ViewPose, camera: MenuView?, moment: Visitor.Moment, place: Int)] = []
    for eye in numbers(env["CAMERAS"] ?? "0.9,0.3,0.7") {
        for one in numbers(env["MOMENTS"] ?? "3,-1,-1").map({$0.map {Float($0)!}}) {
            var p = ViewPose(height:place.height-2,angle:place.angle-place.hand*0.85,stride:0,time:one[0])
            (p.course,p.boughs,p.tree,p.wood,p.climbed) = (course,course.boughs,number,forest.seed,Float(env["CLIMBED"] ?? "") ?? 20)
            p.light = Daylight(hour:Float(env["HOUR"] ?? "") ?? (kind == .marten ? 20.4 : 12))
            var camera: MenuView?
            if eye[0] == "play" {
                p.height = place.height-Float(eye[1])!
                p.stride = p.height/0.9
                p.speed = 4
                p.chase = 1
                if eye.count > 2 {p.angle += Float(eye[2])!}
            } else {
                let v = eye.map {Float($0)!}, up = SIMD3<Float>(0,1,0)
                let level = simd_normalize(SIMD3(out.x,0,out.z)), across = simd_normalize(simd_cross(up,level))
                var way = level*cos(v[1])+across*sin(v[1])
                way = simd_normalize(way-up*v[2])
                let target = place.middle+out*0.05-(kind == .marten ? up*0.05 : .zero), forward = -way, right = simd_normalize(simd_cross(forward,up))
                camera = MenuView(eye:target+way*v[0],forward:forward,up:simd_cross(right,forward),right:right,
                                  fov:(kind == .marten ? 0.42 : 0.20)*(v.count > 3 ? v[3] : 1)/v[0])
            }
            var moment = Visitor.Moment(time:one[0],player:Course.radial(p.angle)*(Course.radius+0.06)+SIMD3(0,p.height+0.1,0),still:env["STILL"] == "1",fed:env["FED"] != "0")
            if one[1] >= 0 {moment.alarm = one[1]}
            if one[2] >= 0 {
                let far = min(place.path.long,kind == .marten ? 2.1 : 0.85)
                moment.legs = [.init(start:one[0]-one[2],from:0,to:far)]
                if one[2] == 0 {print("Its way of",far,"m takes",moment.legs[0].time(beast.speed),"s")}
            }
            views.append((p,camera,moment,index))
        }
    }
    return views
}

/// Of a whole run only the pictures in which a visitor is close ahead, for RUN_VIEWS with NEAR_VISITOR=1, or
/// =marten for that one alone.
func visitorNear(_ views: [ViewPose], _ renderer: Renderer) -> [Int] {
    var watch = VisitorWatch(), known: [Int:[Visitor.Place]] = [:], told = Set<Int>()
    let wanted = ProcessInfo.processInfo.environment["NEAR_VISITOR"]
    return views.indices.filter {i in
        let p = views[i]
        guard p.tree > 0, p.crossing == nil else {return false}
        let places = known[p.tree] ?? Visitor.places(Grove(bark:Bark(renderer.bark,course:p.course)))
        known[p.tree] = places
        guard let k = watch.visit(places,tree:p.tree,pose:p,taken:[]).place else {return false}
        if told.insert(p.tree).inserted {print("Tree",p.tree,"has a",places[k].kind,"at",places[k].middle,"angle",places[k].angle)}
        guard wanted != "marten" || places[k].kind == .marten else {return false}
        return (-0.3...6.5).contains(places[k].height-p.height)
    }
}

/// What a close visitor costs: the same pictures with and without it, turn about, so that other work on the Mac
/// falls on both alike. The quickest go of each counts. VISITOR_COST is the number of goes.
func visitorCost(_ views: [(pose: ViewPose, camera: MenuView?, moment: Visitor.Moment, place: Int)], goes: Int,
                 _ renderer: Renderer, _ pass: MTLRenderPassDescriptor, aspect: Float) throws {
    for (i,view) in views.enumerated() {
        var best = [Double.infinity,.infinity]
        (renderer.closeUp,renderer.visitor.staged) = (view.camera,(view.place,view.moment))
        for go in 0..<goes*2+4 {
            try autoreleasepool {
                renderer.visitor.isOn = go%2 == 0
                let cmd = try renderer.encode(view.pose,into:pass,aspect:aspect)
                cmd.commit()
                cmd.waitUntilCompleted()
                if let error = cmd.error {throw error}
                if go >= 4 {best[go%2] = min(best[go%2],(cmd.gpuEndTime-cmd.gpuStartTime)*1000)}
            }
        }
        renderer.visitor.isOn = true
        print(String(format:"Visitor cost, view %d: with %.2f ms, without %.2f ms, itself %.2f ms",i,best[0],best[1],best[0]-best[1]))
    }
}
