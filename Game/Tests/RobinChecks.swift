import CoreGraphics
import Foundation
import ImageIO
import MetalKit
import UniformTypeIdentifiers

/// Pictures and checks of the robin. ROBIN names what to do:
/// close: a portrait from several sides. film: what it does on its twig in twelve steps. fly: how it leaves.
/// play: as the squirrel really comes past, from behind. shade: with and without, for the shade it throws.
/// light: shower, low sun, dusk. crawl: the same moment from places 5 mm and half a degree apart.
/// check: what must hold, without a picture. cost: what it takes on this Mac.
@main
struct RobinChecks {
    typealias V = SIMD3<Float>
    static func setting(_ name: String, _ other: Float) -> Float {Float(ProcessInfo.processInfo.environment[name] ?? "") ?? other}

    static func main() throws {
        guard let gpu = MTLCreateSystemDefaultDevice() else {throw Renderer.Failure.noDevice}
        let folder = URL(fileURLWithPath:CommandLine.arguments[1]), what = ProcessInfo.processInfo.environment["ROBIN"] ?? "close film fly play cost bee light shade crawl"
        if what == "check" {try check(gpu);return}
        let began = CACurrentMediaTime()
        let body = RobinBody()
        print("Sculpted in",CACurrentMediaTime()-began,"s,",body.mesh.vertices.count,"corners,",body.mesh.indices.count/3,"triangles,",body.strands.count/7,"barbs,",body.clumps.count,"clumps")
        let renderer = try Renderer(device:gpu)
        var width = 0, height = 0, target: MTLTexture! = nil
        let pass = MTLRenderPassDescriptor()
        /// Square for portraits, the shape of the phone for play.
        func size(_ w: Int, _ h: Int) {
            (width,height) = (Int(setting("FRAME_WIDTH",Float(w))),Int(setting("FRAME_HEIGHT",Float(h))))
            let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:Renderer.colourFormat,width:width,height:height,mipmapped:false)
            desc.storageMode = .shared
            desc.usage = [.renderTarget,.shaderRead]
            target = gpu.makeTexture(descriptor:desc)!
            desc.pixelFormat = .depth32Float
            desc.storageMode = .private
            pass.colorAttachments[0].texture = target
            pass.colorAttachments[0].loadAction = .clear
            pass.colorAttachments[0].storeAction = .store
            pass.depthAttachment.texture = gpu.makeTexture(descriptor:desc)!
            pass.depthAttachment.loadAction = .clear
            pass.depthAttachment.storeAction = .dontCare
            pass.depthAttachment.clearDepth = 1
        }

        let number = Int(setting("TREE",1)), seed = UInt32(setting("SEED",7)), forest = Forest(seed:seed), course = forest.tree(number)
        let model = try OakModel(gpu,bark:Bark(renderer.bark,course:course))
        renderer.keep([course],adding:model)
        let list = model.robins.list
        let started = CACurrentMediaTime(), again = Robin.perches(Grove(bark:Bark(renderer.bark,course:course)))
        print("Tree with its perches grown in",CACurrentMediaTime()-started,"s,",again.count)
        print("Tree",number,"has room for",list.count,"at",list.map(\.height))
        // The one that this wood really has, or any other.
        let own = Robin.resident(list,tree:number,wood:seed) {60*Float(number)+$0.height/3} ?? 0
        let index = min(list.count-1,Int(setting("PERCH",Float(own)))), perch = list[index]
        print("Seen from",list.map(\.seen))
        print("Perch",index,"at",perch.place,"on limb",perch.limb,"sheltered",perch.sheltered)

        func pose(_ height: Float, _ time: Float) -> ViewPose {
            var p = ViewPose(height:height,angle:perch.passing+setting("ROUND",0),stride:height/0.42,time:time)
            (p.course,p.boughs,p.finds,p.tree,p.wood) = (course,course.boughs,[],number,seed)
            p.climbed = setting("CLIMBED",20)
            p.light = Daylight(hour:Daylight.hour(metres:p.climbed)).under(rain:p.sky.x)
            return p
        }
        func camera(_ round: Float, _ rise: Float, half: Float, at middle: V, far: Float = 0.7) -> MenuView {
            let side = simd_normalize(simd_cross(V(0,1,0),perch.ahead)), level = perch.ahead*cos(round)+side*sin(round)
            let forward = -(level*cos(rise)+V(0,1,0)*sin(rise)), right = simd_normalize(simd_cross(forward,V(0,1,0)))
            return MenuView(eye:middle-forward*far,forward:forward,up:simd_cross(right,forward),right:right,fov:half/far)
        }
        func take(_ p: ViewPose, _ name: String) throws {
            let cmd = try renderer.encode(p,into:pass,aspect:Float(width)/Float(height))
            cmd.commit()
            cmd.waitUntilCompleted()
            if let error = cmd.error {throw error}
            print(name,"GPU ms",(cmd.gpuEndTime-cmd.gpuStartTime)*1000)
            var bytes = Data(count:width*height*4)
            bytes.withUnsafeMutableBytes {target.getBytes($0.baseAddress!,bytesPerRow:width*4,from:MTLRegionMake2D(0,0,width,height),mipmapLevel:0)}
            let info = CGBitmapInfo(rawValue:CGImageAlphaInfo.premultipliedFirst.rawValue).union(.byteOrder32Little)
            let image = CGImage(width:width,height:height,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:width*4,space:CGColorSpace(name:CGColorSpace.sRGB)!,
                                bitmapInfo:info,provider:CGDataProvider(data:bytes as CFData)!,decode:nil,shouldInterpolate:false,intent:.defaultIntent)!
            let out = CGImageDestinationCreateWithURL(folder.appendingPathComponent(name+".png") as CFURL,UTType.png.identifier as CFString,1,nil)!
            CGImageDestinationAddImage(out,image,nil)
            precondition(CGImageDestinationFinalize(out))
        }
        let time = setting("TIME",12), middle = perch.place+V(0,0.043,0)
        func stage(_ t: Float, alarm: Float? = nil, flight: Float? = nil) -> ViewPose {
            let p = pose(perch.height-1.3,t)
            renderer.robin.staged = (index,Robin.Moment(time:t,squirrel:Course.radial(p.angle)*0.36+V(0,p.height,0),alarm:alarm,flight:flight))
            return p
        }
        // Several in one go, with spaces between them.
        for what in what.split(separator:" ") {
        renderer.closeUp = nil
        if what == "play" || what == "final" {size(603,1311)} else if what == "cost" {size(1206,2622)} else {size(700,700)}
        switch what {
        case "close":
            // From the front, both sides, behind, and from below as the squirrel sees it.
            let views: [(Float,Float)] = [(0.5,0.05),(1.45,0.05),(-1.2,0.1),(2.6,0.35),(0.3,-0.9),(-0.7,-0.5)]
            for (k,v) in views.enumerated() where setting("ONLY",-1) < 0 || Int(setting("ONLY",-1)) == k {
                renderer.closeUp = camera(v.0,v.1,half:setting("HALF",0.078),at:middle-V(0,0.008,0))
                try take(stage(time+Float(k)*setting("STEP",0)),"close-\(k)")
            }
        case "film":
            // From just before it nods.
            let shape = Robin.Shape()
            func drop(_ t: Float) -> Float {
                let now = Robin.pose(.init(time:t,squirrel:perch.place-V(0,3,0)),on:perch,model:shape)
                return now.bones[0].columns.3.y-now.twig.y
            }
            let moments = (0..<1200).map {time+Float($0)*0.02}, nod = moments.min {drop($0) < drop($1)}!
            print("It nods at",nod)
            for k in 0..<12 {
                renderer.closeUp = camera(setting("SIDE",0.9),setting("RISE",0),half:setting("HALF",0.085),at:middle-V(0,0.008,0))
                try take(stage(nod-0.24+Float(k)*setting("STEP",0.06)),String(format:"film-%02d",k))
            }
        case "fly":
            for k in 0..<Int(setting("COUNT",12)) {
                let t = setting("FROM",0.02)+Float(k)*setting("STEP",0.03), now = Robin.pose(.init(time:time+t,squirrel:.zero,alarm:t+0.5,flight:t),on:perch,model:Robin.Shape())
                renderer.closeUp = camera(setting("SIDE",1.0),setting("RISE",0.1),half:setting("HALF",0.13),at:now.middle)
                try take(stage(time+t,alarm:t+0.5,flight:t),String(format:"fly-%02d",k))
            }
        case "play":
            // A run past it at a steady pace, pictures a tenth of a second or so apart.
            let speed = setting("SPEED",5), step = setting("STEP",0.075), from = setting("FROM",-5)
            for k in 0..<Int(setting("COUNT",12)) {
                let h = perch.height+from+Float(k)*step*speed
                var p = pose(h,time+Float(k)*step)
                (p.speed,p.chase,p.climbed) = (speed,setting("CHASE",1),setting("CLIMBED",20)+Float(k)*step*speed/3)
                let since = {(reach: Float) -> Float? in h > perch.height-reach ? (h-perch.height+reach)/speed : nil}
                let reach = RobinWatch.reach(speed:speed,across:Climb.wrap(perch.angle-p.angle))
                renderer.robin.staged = (index,Robin.Moment(time:p.time,squirrel:Course.radial(p.angle)*0.36+V(0,h,0),alarm:since(reach.alarm),flight:since(reach.flight)))
                try take(p,String(format:"play-%02d",k))
            }
        case "cost":
            defer {renderer.robin.isOn = true}
            renderer.closeUp = nil
            var p = pose(perch.height-setting("NEAR",1.2),time)
            p.chase = 1
            for (name,half) in [("play",Float(0)),("close",Float(0.085))] {
                if half > 0 {renderer.closeUp = camera(0.5,-0.3,half:half,at:middle)}
                var times: [[Double]] = [[],[]]
                for i in 0..<600 {
                    renderer.robin.isOn = i%2 == 0
                    let t = time+Float(i)/60
                    p.time = t
                    renderer.robin.staged = (index,Robin.Moment(time:t,squirrel:.zero))
                    let cmd = try renderer.encode(p,into:pass,aspect:Float(width)/Float(height))
                    cmd.commit()
                    cmd.waitUntilCompleted()
                    if i > 60 {times[i%2].append((cmd.gpuEndTime-cmd.gpuStartTime)*1000)}
                }
                let s = times.map {$0.sorted()}
                func at(_ k: Int, _ q: Double) -> Double {s[k][Int(Double(s[k].count-1)*q)]}
                print(name,"with p50",at(0,0.5),"p95",at(0,0.95),"without p50",at(1,0.5),"p95",at(1,0.95),"more p50",at(0,0.5)-at(1,0.5))
            }
        case "light":
            // A shower by day, the low sun, and the dusk in which it still sings.
            let shower = (120...600).map {Float($0)/2}.first {
                Weather.at(metres:$0,seed:seed).rain > 0.6 && Daylight(hour:Daylight.hour(metres:$0)).skylight.w < 0.1
            } ?? 60
            print("Shower at",shower)
            for (k,climbed) in [shower,100,138,142].enumerated() {
                renderer.closeUp = camera(0.5,0.05,half:0.085,at:middle-V(0,0.008,0))
                var p = stage(time)
                p.climbed = climbed
                p.light = Daylight(hour:Daylight.hour(metres:climbed)).under(rain:p.sky.x)
                try take(p,"light-\(k)")
            }
        case "shade":
            // Seen from near the sun: the shade it throws lies just past it. The second is of the bird off and on
            // from the way up, where it is asked for in play.
            let L = OakSun.direction, grove = Grove(bark:Bark(renderer.bark,course:course))
            // The perch whose shade falls on the nearest wood.
            func drop(_ p: Robin.Perch) -> Float {
                let stem = Life.stem(grove,p.limb)
                return (4...90).map {Float($0)*0.01}.first {s in
                    let q = p.place+V(0,0.043,0)-L*s
                    return stem.middle.indices.contains {simd_distance(stem.middle[$0],q) < simd_distance(stem.ring[$0][0],stem.middle[$0])}
                } ?? 9
            }
            let drops = list.map(drop), index = list.indices.min {drops[$0] < drops[$1]}!, perch = list[index], middle = perch.place+V(0,0.043,0)
            print("Shade falls on its limb after",drops,"m; perch",index)
            let side = simd_normalize(simd_cross(V(0,1,0),L)), to = simd_normalize(L+side*0.75)
            for k in 0..<4 {
                renderer.robin.isOn = k%2 == 0
                let right = simd_normalize(simd_cross(-to,V(0,1,0))), aim = middle-L*min(0.4,drops[index]*0.6)
                renderer.closeUp = k < 2 ? MenuView(eye:aim+to*0.8,forward:-to,up:simd_cross(right,-to),right:right,fov:0.40/0.8) : nil
                if k == 2 {size(603,1311)}
                var p = pose(perch.height-(k < 2 ? 0.5 : 2.4),time)
                p.angle = perch.passing
                renderer.robin.staged = (index,Robin.Moment(time:time,squirrel:.zero))
                try take(p,"shade-\(k)")
            }
            renderer.robin.isOn = true
            // The shade alone: the bird stands there both times. On its twig and on whatever is about it.
            size(700,700)
            let level = simd_normalize(perch.ahead+perch.across*0.5), down = -simd_normalize(level+V(0,0.7,0)), beside = simd_normalize(simd_cross(down,V(0,1,0)))
            renderer.closeUp = MenuView(eye:middle-V(0,0.03,0)-down*0.7,forward:down,up:simd_cross(beside,down),right:beside,fov:0.10/0.7)
            for k in 0..<2 {
                renderer.robin.shades = k == 0
                var p = pose(perch.height-0.5,time)
                p.angle = perch.passing
                try take(p,"cast-\(k)")
            }
            renderer.robin.shades = true
        case "crawl":
            size(603,1311)
            for (k,v) in [(Float(0),Float(0)),(0.005,0),(0,0.00873)].enumerated() {
                var p = pose(perch.height-2.4+v.0,time)
                p.angle += v.1
                p.chase = 1
                renderer.robin.staged = (index,Robin.Moment(time:time,squirrel:perch.place-V(0,2.4,0)))
                try take(p,"crawl-\(k)")
            }
        case "final":
            // For the report, as large as the phone shows them. Each place without and with.
            size(1206,2622)
            for on in [true,false] {
                (renderer.robin.isOn,renderer.bee.isOn) = (on,on)
                let name = on ? "after" : "before"
                renderer.closeUp = camera(0.5,0.05,half:0.17,at:middle-V(0,0.008,0))
                try take(stage(time),"close-\(name)")
                renderer.closeUp = nil
                for (k,gap) in [Float(3.1),2.0,1.3].enumerated() {
                    let speed: Float = 5, h = perch.height-gap, since = {(r: Float) -> Float? in gap < r ? (r-gap)/speed : nil}
                    var p = pose(h,time)
                    (p.speed,p.chase) = (speed,1)
                    let reach = RobinWatch.reach(speed:speed,across:Climb.wrap(perch.angle-p.angle))
                    renderer.robin.staged = (index,Robin.Moment(time:time,squirrel:perch.place-V(0,gap,0),alarm:since(reach.alarm),flight:since(reach.flight)))
                    try take(p,"play-\(k)-\(name)")
                }
                let first = Forest.opening, oak = try OakModel(gpu,bark:Bark(renderer.bark,course:first))
                renderer.keep([course,first],adding:oak)
                renderer.robin.staged = nil
                let spray = oak.bramble.spray!, radial = Course.radial(spray.angle)
                let to = simd_normalize(radial+V(0,-0.35,0)+Course.tangent(spray.angle)*0.5), right = simd_normalize(simd_cross(-to,V(0,1,0)))
                for k in 0..<2 {
                    var p = ViewPose(height:spray.height-(k == 0 ? 1.2 : 0.75),angle:0,stride:3,time:11)
                    (p.course,p.boughs,p.finds,p.tree,p.wood,p.light) = (first,first.boughs,first.finds,0,seed,Daylight(hour:9.6))
                    p.climbed = p.height/3
                    p.chase = 1
                    let now = Bee.pose(p.time,spray,near:0).body.columns.3, centre = V(now.x,now.y,now.z)
                    renderer.closeUp = k == 0 ? MenuView(eye:centre+to*0.5,forward:-to,up:simd_cross(right,-to),right:right,fov:0.09) : nil
                    try take(p,"bee-\(k)-\(name)")
                }
                renderer.closeUp = nil
            }
        case "bee":
            // On the first tree, where every run begins.
            let first = Forest.opening, oak = try OakModel(gpu,bark:Bark(renderer.bark,course:first))
            renderer.keep([course,first],adding:oak)
            renderer.robin.staged = nil
            guard let spray = oak.bramble.spray else {fatalError("No bramble")}
            print("Bramble at",spray.height,"m, angle",spray.angle)
            let radial = Course.radial(spray.angle), centre = radial*(Course.radius+0.05)+V(0,spray.height+0.08,0)
            func low(_ height: Float, _ angle: Float, _ t: Float) -> ViewPose {
                var p = ViewPose(height:height,angle:angle,stride:height/0.42,time:t)
                (p.course,p.boughs,p.finds,p.tree,p.wood,p.light) = (first,first.boughs,first.finds,0,seed,Daylight(hour:9.6))
                p.climbed = height/3
                return p
            }
            for k in 0..<8 {
                let t = 9.6+Float(k)*0.42, now = Bee.pose(t,spray,near:0).body.columns.3, wide = k < 2
                let to = simd_normalize(radial+V(0,-0.35,0)+Course.tangent(spray.angle)*0.5), right = simd_normalize(simd_cross(-to,V(0,1,0)))
                let middle = wide ? centre : V(now.x,now.y,now.z), far: Float = 0.5
                renderer.closeUp = MenuView(eye:middle+to*far,forward:-to,up:simd_cross(right,-to),right:right,fov:(wide ? 0.13 : 0.022)/far)
                try take(low(spray.height-1.2,0,t),"bee-\(k)")
            }
            // What both take where one is nearest to them in play.
            size(1206,2622)
            renderer.closeUp = nil
            var times: [[Double]] = [[],[]]
            for i in 0..<400 {
                renderer.bee.isOn = i%2 == 0
                var p = low(spray.height-0.5,0.1,9.6+Float(i)/60)
                p.chase = 1
                let cmd = try renderer.encode(p,into:pass,aspect:Float(width)/Float(height))
                cmd.commit()
                cmd.waitUntilCompleted()
                if i > 60 {times[i%2].append((cmd.gpuEndTime-cmd.gpuStartTime)*1000)}
            }
            renderer.bee.isOn = true
            let medians = times.map {$0.sorted()[$0.count/2]}
            print("Bee and bramble with p50",medians[0],"without",medians[1],"more",medians[0]-medians[1])
            size(603,1311)
            for k in 0..<4 {
                var p = low(spray.height-1.3+0.3*Float(k),0,9.6+Float(k)*0.3)
                p.chase = 1
                try take(p,"low-\(k)")
            }
        case "check": break
        default: fatalError("Unknown ROBIN")
        }
        }
    }

    /// Four parts that know nothing of each other, so that Tools/robin.sh can run them side by side.
    static func check(_ gpu: MTLDevice) throws {
        let part = ProcessInfo.processInfo.environment["CHECK"] ?? "places", scans = Bark()
        func grown(_ wood: UInt32, _ number: Int) -> (course: Course, list: [Robin.Perch]) {
            let course = Forest(seed:wood).tree(number)
            return (course,Robin.perches(Grove(bark:Bark(scans,course:course))))
        }
        switch part {
        case "places": places([grown(7,0),grown(7,1),grown(14,1),grown(21,2)],again:grown(7,1).list)
        case "residents": residents([grown(7,0).list,grown(7,1).list,grown(7,2).list])
        case "flight": for tree in [grown(7,0),grown(7,1),grown(14,2)] {flight(tree.course,tree.list)}
        case "watch": try watch(RobinPerches(gpu,Grove(bark:Bark(scans,course:Forest(seed:7).tree(2)))),Forest(seed:7).tree(2))
        default: fatalError("Unknown CHECK")
        }
        print("Robin",part,"passed")
    }

    static func places(_ trees: [(course: Course, list: [Robin.Perch])], again: [Robin.Perch]) {
        for (course,list) in trees {
            for p in list {
                // Beside the way: no part of twig or bird within the reach of the body or of the camera behind it.
                precondition(p.line.allSatisfy {hypotf($0.x,$0.z) > Life.clearing})
                precondition(hypotf(p.place.x,p.place.z) > Life.clearing+0.05,"Too near the trunk")
                precondition(p.limb >= course.limbs.count,"On a limb that must be read")
            }
            print("Room for",list.count)
        }
        precondition(trees.map(\.list.count).reduce(0,+) > trees.count*2,"Hardly any room")
        // The same tree offers the same places.
        precondition(again.count == trees[1].list.count && zip(again,trees[1].list).allSatisfy {$0.place == $1.place && $0.line == $1.line})
        // Song keeps its pauses.
        let song = Robin.phrases(5,from:0,to:200)
        precondition(song.count > 12 && zip(song,song.dropFirst()).allSatisfy {$0.start+$0.length+0.5 < $1.start})
    }

    /// In the first two trees there is never more than one, in some woods none, and never one at night.
    static func residents(_ lists: [[Robin.Perch]]) {
        var none = 0, one = 0, later = 0, asked = 0
        func day(_ metres: Float) {precondition(Daylight(hour:Daylight.hour(metres:metres)).skylight.w < 0.6,"A robin at night")}
        for wood in UInt32(1)...400 {
            var count = 0
            for number in 0..<12 {
                let list = lists[min(2,number)], before = Float(number)*60
                let found = Robin.resident(list,tree:number,wood:wood) {before+$0.height/3}
                if let found {day(before+list[found].height/3)}
                if number < 2 {count += found == nil ? 0 : 1} else {asked += 1;later += found == nil ? 0 : 1}
            }
            precondition(count <= 1,"Two in the first minute")
            if count == 0 {none += 1} else {one += 1}
        }
        print("First two trees: none in",none,"woods, one in",one,"; later on",later,"of",asked,"trees")
        precondition(none > 40 && one > 100)
    }

    static func flight(_ course: Course, _ list: [Robin.Perch]) {
        let shape = Robin.Shape()
        var worst: Float = 9
        for p in list {
            for k in 0..<280 {
                let t = Float(k)*0.025, now = Robin.pose(.init(time:30+t,squirrel:.zero,alarm:t+0.3,flight:t),on:p,model:shape)
                precondition(now.bones.allSatisfy {m in (0..<4).allSatisfy {m[$0].x.isFinite && m[$0].y.isFinite && m[$0].z.isFinite}},"Not a number")
                if now.middle.y < course.length+0.3 {worst = min(worst,hypotf(now.middle.x,now.middle.z))}
            }
            let last = Robin.pose(.init(time:37,squirrel:.zero,alarm:7,flight:Robin.gone),on:p,model:shape)
            precondition(simd_distance(last.middle,p.place) > 34,"Still in sight when it goes: \(simd_distance(last.middle,p.place)) m")
            // Nothing jumps between one sixtieth and the next while it sits, and the feet hold on.
            let below = p.place-V(0,3,0)
            var before = Robin.pose(.init(time:40,squirrel:below),on:p,model:shape)
            for k in 1..<600 {
                let now = Robin.pose(.init(time:40+Float(k)/60,squirrel:below),on:p,model:shape)
                precondition(simd_distance(now.middle,before.middle) < 0.004,"The body jumps")
                for foot in [RobinBody.Bone.leftFoot,.rightFoot] {
                    let a = now.bones[foot.rawValue].columns.3, slip = simd_distance(V(a.x,a.y,a.z),p.place+now.twig)
                    precondition(slip < 0.009,"A foot lets go by \(slip) m")
                }
                before = now
            }
        }
        print("Nearest to the axis of the trunk in flight:",worst,"m")
        precondition(worst > 0.60,"It crosses the way")
    }

    /// Two rates of pictures see the same start.
    static func watch(_ perches: RobinPerches, _ course: Course) {
        var starts: [Float?] = []
        for rate: Float in [30,60,120] {
            var flight: Float?
            for wood in UInt32(1)...60 where flight == nil {
                var watch = RobinWatch()
                for k in 0..<Int(45*rate) {
                    var p = ViewPose(height:2+4*Float(k)/rate,angle:0.3,stride:0,time:Float(k)/rate)
                    (p.course,p.tree,p.wood,p.climbed,p.speed) = (course,2,wood,20+4*Float(k)/rate/3,4)
                    if let start = watch.visit(perches,tree:2,pose:p).flight {flight = start;break}
                }
            }
            starts.append(flight)
        }
        print("It leaves at",starts)
        precondition(starts[0] != nil && starts.allSatisfy {abs($0!-starts[0]!) < 0.002})
    }
}
