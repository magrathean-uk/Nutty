import MetalKit
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// What every place of a climb costs the graphics chip. The pilot runs up whole woods, hard and standard, through all
/// seasons, hours and weathers, and the real picture is drawn every few metres, all along each leap and in the fire.
///
///     CostMap map OUT                draws the map: map.csv, dearest.txt, map.png and a table
///     CostMap parts OUT PLACES       draws those places again and leaves out one part of the picture after the other
///     CostMap chart OUT.png A.csv [B.csv]   the picture alone, of one map or of two, before and after
///
/// The Mac has other work as well. Every place is met several times, at moments well apart, and its quickest time counts.
@main
struct CostMap {
    enum Failure: Error {case noCounters, noImage, invalid, noPlace(String)}
    static let env = ProcessInfo.processInfo.environment
    static func number(_ name: String, _ other: Int) -> Int {Int(env[name] ?? "") ?? other}
    static let stages = ["gpu","shadow_vertex","shadow_fragment","colour_vertex","colour_fragment","camera","ahead"]
    private static let parts = ["snow","twigs","shadow","sky","trunk","rim","boughs","arms","squirrel","leaves","next","next leaves","far",
                                "moss","life","robin","visitor","glow","contact","finds","fire","showers","damp"]

    /// One place of a run, found again by the pace, the seed and the tick.
    struct Place {
        var tempo: Tempo, seed: UInt32, tick: Int, tree: Int, height: Float, leap: Float?
        var fire: Bool, chase: Float, pose: ViewPose
        var name: String {"\(tempo.rawValue),\(seed),\(tick),\(fire ? "fire" : "-"),\(chase > 0 ? "behind" : "eyes")"}
        /// What the air is like, for the colour in the picture. The first that holds.
        var air: String {
            let s = pose.season
            if fire || pose.blaze.heat > 0.1 {return "fire"}
            if s.snowing > 0.15 {return "snowfall"}
            if s.rain > 0.15 {return "rain"}
            if s.fog > 0.25 {return "fog"}
            if s.snow > 0.25 || s.frost > 0.35 {return "winter"}
            if pose.light.skylight.w > 0.5 {return "night"}
            return s.wet > 0.25 ? "wet" : "dry"
        }
    }
    struct Run {
        let tempo: Tempo, seed: UInt32
        /// The trees and the metres at which the climb of each begins.
        var courses: [Course] = [], began: [Float] = [], places: [Place] = []
    }
    /// A run through so many trees. `wanted` keeps the places of these ticks and nothing else.
    static func run(_ tempo: Tempo, _ seed: UInt32, trees: Int, step: Float, wanted: Set<Int>? = nil, until: Int = .max) -> Run {
        let forest = Forest(seed:seed,tempo:tempo)
        var out = Run(tempo:tempo,seed:seed), run = Ascent(.endless,seed:seed,tempo:tempo,weather:true), last = run
        out.courses = [run.climb.course]
        out.began = [0]
        run.start()
        var next: Float = 0, flown = -1, number = 0
        while run.tree < trees && run.phase == .climbing && run.ticks < until {
            if run.next == nil {run.expect(forest.tree(run.tree+1),number:run.tree+1)}
            last = run
            // Every second wood is climbed by somebody who takes the bolder leaps.
            let bold = seed%2 == 0 ? Dare.steer(run) : nil
            _ = run.step(steer:bold ?? AuditDriver.steer(run,lapses:false))
            if run.tree >= out.began.count {
                out.courses.append(run.climb.course)
                out.began.append(Float(run.metres)/3)
                next = 0
            }
            if let next = run.next, run.crossing != nil, out.courses.count == run.tree+1, run.tree+1 == trees {
                // The last leap needs the tree that it leads to.
                out.courses.append(next)
                out.began.append(Float(run.metres)/3)
            }
            var here = false, air: Float?
            if let leap = run.crossing {
                let part = Int(leap.progress*10+0.001)
                (here,air) = (part != flown,leap.progress)
                flown = part
            } else {
                flown = -1
                if run.climb.height >= next {(here,next) = (true,(run.climb.height/step).rounded(.down)*step+step)}
            }
            if let wanted {here = wanted.contains(run.ticks)}
            guard here, run.tree < trees else {continue}
            var place = Place(tempo:tempo,seed:seed,tick:run.ticks,tree:run.tree,height:run.climb.height,leap:air,fire:false,chase:1,
                              pose:ViewPose(from:last,to:run,blend:1))
            place.pose.chase = 1
            out.places.append(place)
            guard wanted == nil else {continue}
            number += 1
            // Through the eyes, and in full fire, at some of them.
            if number%3 == 1 {out.places.append(eyes(place))}
            if number%6 == 2 {out.places.append(burning(place))}
        }
        if run.phase != .climbing {print("The run of",tempo.rawValue,seed,"ended on tree",run.tree)}
        // A run that ended still sees the tree that stands beside the last one.
        if let next = run.next ?? out.places.last?.pose.next?.course, !out.courses.contains(next) {
            out.courses.append(next)
            out.began.append(Float(run.metres)/3)
        }
        return out
    }
    static func eyes(_ place: Place) -> Place {
        var p = place
        (p.chase,p.pose.chase) = (0,0)
        return p
    }
    static func burning(_ place: Place) -> Place {
        var p = place
        (p.fire,p.pose.blaze) = (true,.at(since:2.5,left:Blaze.burns-2.5,out:nil))
        return p
    }
    /// The first woods whose runs begin in spring, summer, autumn, winter, spring and so on.
    static func seeds(_ count: Int) -> [UInt32] {
        var list = [UInt32](), seed: UInt32 = 1
        while list.count < count {
            if Int(Season.start(seed)) == list.count%4 {list.append(seed)}
            seed += 1
        }
        return list
    }

    // MARK: Drawing

    final class Easel {
        let device: MTLDevice, renderer: Renderer, width: Int, height: Int
        private let counters: [MTLCounterSampleBuffer], pass = MTLRenderPassDescriptor(), target: MTLTexture
        private var tick = 1e-6
        private static let marks = 10
        init() throws {
            let wide = number("FRAME_WIDTH",1206), high = number("FRAME_HEIGHT",2622)
            (width,height) = (wide,high)
            guard let device = MTLCreateSystemDefaultDevice(), device.supportsCounterSampling(.atStageBoundary),
                  let clock = device.counterSets?.first(where:{$0.name == MTLCommonCounterSet.timestamp.rawValue}), Lens.on
            else {throw Failure.noCounters}
            self.device = device
            renderer = try Renderer(device:device)
            let d = MTLCounterSampleBufferDescriptor()
            (d.counterSet,d.storageMode,d.sampleCount) = (clock,.shared,Self.marks)
            counters = try (0..<2).map {_ in try device.makeCounterSampleBuffer(descriptor:d)}
            func surface(_ format: MTLPixelFormat, _ mode: MTLStorageMode) throws -> MTLTexture {
                let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:format,width:wide,height:high,mipmapped:false)
                (d.usage,d.storageMode) = (.renderTarget,mode)
                guard let made = device.makeTexture(descriptor:d) else {throw Failure.noImage}
                return made
            }
            target = try surface(Renderer.colourFormat,.shared)
            pass.colorAttachments[0].texture = target
            (pass.colorAttachments[0].loadAction,pass.colorAttachments[0].storeAction) = (.clear,.store)
            pass.depthAttachment.texture = try surface(.depth32Float,.private)
            (pass.depthAttachment.loadAction,pass.depthAttachment.storeAction,pass.depthAttachment.clearDepth) = (.clear,.dontCare,1)
            // The counter has units of its own.
            func anchor() -> (Double,UInt64) {
                (0..<9).map {_ in
                    let a = CACurrentMediaTime(), stamp = device.sampleTimestamps(), b = CACurrentMediaTime()
                    return (b-a,((a+b)/2,stamp.gpu))
                }.min {$0.0 < $1.0}!.1
            }
            let a = anchor()
            Thread.sleep(forTimeInterval:0.3)
            let b = anchor()
            tick = (b.0-a.0)*1000/Double(b.1-a.1)
        }
        private typealias Drawn = (command: MTLCommandBuffer, marks: MTLCounterSampleBuffer)
        private var turn = 0
        private func encode(_ pose: ViewPose) throws -> Drawn {
            turn = 1-turn
            renderer.stageCounters = counters[turn]
            return (try renderer.encode(pose,into:pass,aspect:Float(width)/Float(height)),counters[turn])
        }
        /// Milliseconds of the whole command and of its stages. What goes ahead of the passes has no mark: the rays, the
        /// shade of the crown and the embers.
        private func read(_ one: Drawn) throws -> [Double] {
            one.command.waitUntilCompleted()
            if let error = one.command.error {throw error}
            guard let data = try one.marks.resolveCounterRange(0..<Self.marks) else {throw Failure.invalid}
            let t = data.withUnsafeBytes {p in (0..<Self.marks).map {p.loadUnaligned(fromByteOffset:$0*8,as:UInt64.self)}}
            let ms = (one.command.gpuEndTime-one.command.gpuStartTime)*1000
            var list = [ms]
            // With a part left out a stage may have nothing to do and leaves no mark.
            for i in 0..<Self.marks/2 {list.append(t[2*i] == .max || t[2*i+1] == .max || t[2*i+1] < t[2*i] ? 0 : Double(t[2*i+1]-t[2*i])*tick)}
            let first = t.filter {$0 != .max && $0 > 0}.min() ?? 0, end = t.filter {$0 != .max}.max() ?? 0
            return list+[max(0,ms-Double(end-first)*tick)]
        }
        func draw(_ pose: ViewPose) throws -> [Double] {
            try autoreleasepool {
                let one = try encode(pose)
                one.command.commit()
                return try read(one)
            }
        }
        /// The quickest of some pictures in sixtieths of a second, after one that nobody counts. The next is put together
        /// while the chip draws, but it only starts once that one is done, so none has another beside it.
        func visit(_ pose: ViewPose, _ times: Int) throws -> [Double] {
            try autoreleasepool {
                var best = [Double](), pose = pose
                pose.time -= Float(times)/60
                var now = try encode(pose)
                now.command.commit()
                for i in 0...times {
                    pose.time += 1/60
                    let next = i < times ? try encode(pose) : nil
                    let ms = try read(now)
                    if i > 0, best.isEmpty || ms[0] < best[0] {best = ms}
                    if let next {now = next;now.command.commit()}
                }
                return best
            }
        }
        func save(_ file: URL) throws {
            var bytes = Data(count:width*height*4)
            bytes.withUnsafeMutableBytes {target.getBytes($0.baseAddress!,bytesPerRow:width*4,from:MTLRegionMake2D(0,0,width,height),mipmapLevel:0)}
            let info = CGBitmapInfo(rawValue:CGImageAlphaInfo.noneSkipFirst.rawValue).union(.byteOrder32Little)
            guard let from = CGDataProvider(data:bytes as CFData),
                  let image = CGImage(width:width,height:height,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:width*4,space:CGColorSpace(name:CGColorSpace.sRGB)!,
                                      bitmapInfo:info,provider:from,decode:nil,shouldInterpolate:false,intent:.defaultIntent) else {throw Failure.noImage}
            try CostMap.save(image,file)
        }
        /// Grows the trees of a run, four at a time, and hands them to the picture two by two as the game does.
        func grow(_ run: Run, only: Set<Int>? = nil) throws -> [Int:OakModel] {
            let bark = renderer.bark, device = device, numbers = run.courses.indices.filter {only?.contains($0) ?? true}
            let made = Shelf(), queue = OperationQueue()
            queue.maxConcurrentOperationCount = 4
            for i in numbers {
                queue.addOperation {
                    guard let model = try? OakModel(device,bark:Bark(bark,course:run.courses[i],began:run.began[i])) else {return}
                    made.put(i,model)
                }
            }
            queue.waitUntilAllOperationsAreFinished()
            guard made.models.count == numbers.count else {throw Failure.invalid}
            return made.models
        }
        func stand(_ models: [Int:OakModel], _ tree: Int, _ tempo: Tempo) throws {
            let home = Forest.opening(tempo)
            if renderer.model(home) == nil {renderer.keep(renderer.trees.map(\.course)+[home],adding:try OakModel(device,bark:Bark(renderer.bark,course:home)))}
            let here = [tree,tree+1].compactMap {models[$0]}, all = [.practice,home]+here.map(\.course)
            for model in here where renderer.model(model.course) !== model {
                // The first tree is also the one on which every run begins.
                if renderer.model(model.course) == nil {renderer.keep(renderer.trees.map(\.course)+[model.course],adding:model)}
            }
            renderer.keep(all)
        }
    }
    final class Laid: @unchecked Sendable {
        private let lock = NSLock()
        private(set) var runs = [String:Run]()
        func put(_ run: Run) {lock.withLock {runs["\(run.tempo.rawValue)\(run.seed)"] = run}}
    }
    final class Shelf: @unchecked Sendable {
        private let lock = NSLock()
        private(set) var models = [Int:OakModel]()
        func put(_ i: Int, _ model: OakModel) {lock.withLock {models[i] = model}}
    }
    static func save(_ image: CGImage, _ file: URL) throws {
        guard let to = CGImageDestinationCreateWithURL(file as CFURL,UTType.png.identifier as CFString,1,nil) else {throw Failure.noImage}
        CGImageDestinationAddImage(to,image,nil)
        guard CGImageDestinationFinalize(to) else {throw Failure.noImage}
    }

    // MARK: The map

    /// One line of map.csv.
    struct Row {
        var tempo: String, seed: Int, tree: Int, height: Float, leap: Float?, chase: Bool, fire: Bool, air: String, metres: Float, name: String, ms: [Double]
        var text: String {
            ([tempo,"\(seed)","\(tree)",String(format:"%.2f",height),leap.map {String(format:"%.2f",$0)} ?? "",chase ? "behind" : "eyes",fire ? "fire" : "-",air,
              String(format:"%.0f",metres)]+ms.map {String(format:"%.3f",$0)}+[name.replacingOccurrences(of:",",with:" ")]).joined(separator:",")
        }
        static let head = "tempo,seed,tree,height,leap,view,fire,air,metres,"+stages.map {$0+"_ms"}.joined(separator:",")+",place"
        init(_ p: Place, _ ms: [Double]) {
            (tempo,seed,tree,height,leap,chase,fire,air) = (p.tempo.rawValue,Int(p.seed),p.tree,p.height,p.leap,p.chase > 0,p.fire,p.air)
            (metres,name,self.ms) = (p.pose.climbed*3,p.name,ms)
        }
        init?(_ line: Substring) {
            let v = line.split(separator:",",omittingEmptySubsequences:false).map(String.init)
            guard v.count == 10+stages.count, let seed = Int(v[1]), let tree = Int(v[2]), let height = Float(v[3]), let metres = Float(v[8]) else {return nil}
            (tempo,self.seed,self.tree,self.height,leap,chase,fire,air,self.metres) = (v[0],seed,tree,height,Float(v[4]),v[5] == "behind",v[6] == "fire",v[7],metres)
            ms = v[9..<9+stages.count].compactMap(Double.init)
            name = v[9+stages.count].replacingOccurrences(of:" ",with:",")
        }
    }
    static func share(_ list: [Double], _ part: Double) -> Double {
        list.isEmpty ? .nan : list.sorted()[max(0,Int((part*Double(list.count)).rounded(.up))-1)]
    }
    static func line(_ name: String, _ rows: [Row], _ middle: Double) -> String {
        let all = rows.map {$0.ms[0]}
        return name.padding(toLength:24,withPad:" ",startingAt:0)+String(format:"%5d places  middle %.2f  p95 %.2f  most %.2f ms, %3.0f %% of the middle, %d above 125 %%",
            rows.count,share(all,0.5),share(all,0.95),all.max() ?? 0,100*(all.max() ?? 0)/middle,all.filter {$0 > 1.25*middle}.count)
    }
    static func table(_ rows: [Row]) -> String {
        var out = [String]()
        for (view,name) in [(true,"behind"),(false,"eyes")] {
            let some = rows.filter {$0.chase == view}
            guard !some.isEmpty else {continue}
            let middle = share(some.map {$0.ms[0]},0.5)
            out.append("== "+name)
            out.append(line("all",some,middle))
            for tempo in Tempo.allCases {let r = some.filter {$0.tempo == tempo.rawValue};if !r.isEmpty {out.append(line(tempo.rawValue,r,middle))}}
            for tree in 0..<20 {let r = some.filter {$0.tree == tree};if !r.isEmpty {out.append(line("tree \(tree)",r,middle))}}
            for (name,r) in [("climb",some.filter {$0.leap == nil}),("leap",some.filter {$0.leap != nil})] where !r.isEmpty {out.append(line(name,r,middle))}
            for air in airs.map(\.0) {let r = some.filter {$0.air == air};if !r.isEmpty {out.append(line(air,r,middle))}}
            out.append("stages, middle and p95: "+stages.indices.map {i in stages[i]+String(format:" %.2f/%.2f",share(some.map {$0.ms[i]},0.5),share(some.map {$0.ms[i]},0.95))}.joined(separator:"  "))
        }
        return out.joined(separator:"\n")
    }
    /// The dearest places, no two of them within six metres of one tree or in one leap.
    static func dearest(_ rows: [Row], _ count: Int) -> [Row] {
        var list = [Row]()
        for row in rows.sorted(by:{$0.ms[0] > $1.ms[0]}) where list.count < count {
            if list.contains(where:{$0.tempo == row.tempo && $0.seed == row.seed && $0.tree == row.tree && $0.chase == row.chase && ($0.leap == nil) == (row.leap == nil)
                && (row.leap != nil || abs($0.height-row.height) < 6)}) {continue}
            list.append(row)
        }
        return list
    }

    static func map(_ out: URL) throws {
        let start = CACurrentMediaTime(), easel = try Easel()
        let trees = number("MAP_TREES",6), step = Float(env["MAP_STEP"] ?? "") ?? 3, rounds = number("MAP_ROUNDS",1), times = number("MAP_TIMES",2)
        let tempos = (env["MAP_TEMPO"] ?? "hard,standard").split(separator:",").compactMap {Tempo(rawValue:String($0))}
        let woods = env["MAP_SEEDS"].map {$0.split(separator:",").compactMap {UInt32($0)}} ?? seeds(6)
        let drawn = easel.renderer.lens?.tall(easel.width,easel.height) ?? 0
        print(easel.device.name,easel.width,easel.height,"drawn",drawn,"high, samples",easel.renderer.samples,"woods",woods,"each place",rounds,"times",times,"pictures")
        var first = ViewPose(height:8,angle:0.4,stride:19,time:4)
        first.chase = 1
        for _ in 0..<40 {_ = try easel.draw(first)}
        var rows = [Row](), still = [Double](), grown = 0.0, drew = 0.0, met = 0, spoilt = 0
        // One picture that is always the same tells how busy the chip is with other things, and its camera stage as well.
        var best0 = [Double.infinity,.infinity]
        func busy() throws -> Bool {
            let now = try easel.visit(first,2)
            still.append(now[0])
            best0 = [min(best0[0],now[0]),min(best0[1],now[5])]
            return now[0] > best0[0]*1.1
        }
        for _ in 0..<8 {_ = try busy()}
        // The runs hang on nothing but their numbers, so they are worked out side by side.
        let ready = CACurrentMediaTime(), queue = OperationQueue(), laid = Laid()
        queue.maxConcurrentOperationCount = 4
        for tempo in tempos {for seed in woods {queue.addOperation {laid.put(run(tempo,seed,trees:trees,step:step))}}}
        queue.waitUntilAllOperationsAreFinished()
        let known = CACurrentMediaTime()
        for tempo in tempos {
            for seed in woods {
                guard let run = laid.runs["\(tempo.rawValue)\(seed)"] else {throw Failure.invalid}
                let began = CACurrentMediaTime()
                let models = try easel.grow(run)
                grown += CACurrentMediaTime()-began
                let from = CACurrentMediaTime()
                defer {drew += CACurrentMediaTime()-from}
                for tree in 0..<trees {
                    let places = run.places.filter {$0.tree == tree}
                    guard !places.isEmpty else {continue}
                    try easel.stand(models,tree,tempo)
                    var best = [[Double]](repeating:[],count:places.count), again = [Int](repeating:0,count:places.count)
                    // Twenty-five places between two of those pictures. Where one of the two took more than a tenth over its
                    // best, some other program had the chip, and the places between them do not count.
                    func meet(_ list: [Int]) throws -> [Int] {
                        var lost = [Int](), before = try busy()
                        for from in stride(from:0,to:list.count,by:25) {
                            let some = list[from..<min(list.count,from+25)]
                            let now = try some.map {try easel.visit(places[$0].pose,times)}, after = try busy()
                            for (i,ms) in zip(some,now) {
                                if best[i].isEmpty || ms[0] < best[i][0] {best[i] = ms}
                                if before || after || ms[5] > best0[1]*1.3 {lost.append(i)}
                            }
                            before = after
                        }
                        return lost
                    }
                    var lost = [Int]()
                    for _ in 0..<rounds {lost = try meet(Array(places.indices))}
                    // Those are met again, and so is every place that looks dear, before anybody believes it.
                    for _ in 0..<6 {
                        let usual = [true,false].map {behind in share(zip(places,best).filter {($0.0.chase > 0) == behind}.map {$0.1[0]},0.5)*1.15}
                        let dear = places.indices.filter {best[$0][0] > usual[places[$0].chase > 0 ? 0 : 1] && again[$0] < 3}
                        let list = Set(lost+dear).sorted()
                        guard !list.isEmpty else {break}
                        for i in list {again[i] += 1}
                        lost = try meet(list)
                    }
                    spoilt += lost.count
                    met += again.reduce(0,+)
                    FileHandle.standardError.write(Data("\(tempo.rawValue) \(seed) tree \(tree): \(rows.count+places.count) places, \(Int(CACurrentMediaTime()-start)) s\n".utf8))
                    rows += zip(places,best).map {Row($0,$1)}
                }
            }
        }
        try (Row.head+"\n"+rows.map(\.text).joined(separator:"\n")+"\n").write(to:out.appendingPathComponent("map.csv"),atomically:true,encoding:.utf8)
        let text = table(rows)
        print(text)
        print(String(format:"One picture that stays the same: %.2f at best, %.2f in the middle, %.2f at p95",still.min()!,share(still,0.5),share(still,0.95)))
        let top = dearest(rows,20)
        print("The dearest places:")
        for row in top {print(String(format:"%.2f ms",row.ms[0]),row.text)}
        try top.map(\.name).joined(separator:"\n").write(to:out.appendingPathComponent("dearest.txt"),atomically:true,encoding:.utf8)
        try chart([("",rows)],out.appendingPathComponent("map.png"))
        print(String(format:"%d places in %.0f s: %.0f s to come up, %.0f s for the runs, %.0f s for the trees, %.0f s of pictures, %d visits more, %d places that another program disturbed to the end",
                     rows.count,CACurrentMediaTime()-start,ready-start,known-ready,grown,drew,met,spoilt))
    }

    // MARK: What makes a place dear

    static func parts(_ out: URL, _ list: [String]) throws {
        let easel = try Easel(), rounds = number("MAP_ROUNDS",5), plain = env["MAP_PARTS"] == "0"
        let some = env["MAP_PARTS"].flatMap {$0 == "0" ? nil : $0.split(separator:",").map(String.init)} ?? Self.parts
        var kept: (String,Run,[Int:OakModel])?
        for (n,name) in list.enumerated() {
            let v = name.split(separator:",").map(String.init)
            guard v.count == 5, let tempo = Tempo(rawValue:v[0]), let seed = UInt32(v[1]), let tick = Int(v[2]) else {throw Failure.noPlace(name)}
            let run = run(tempo,seed,trees:20,step:3,wanted:[tick],until:tick)
            guard var place = run.places.first else {throw Failure.noPlace(name)}
            if v[3] == "fire" {place = burning(place)}
            if v[4] == "eyes" {place = eyes(place)}
            let key = "\(tempo)\(seed)"
            var models = kept?.0 == key ? kept!.2 : [:]
            for (i,model) in try easel.grow(run,only:Set([place.tree,place.tree+1].filter {models[$0] == nil && $0 < run.courses.count})) {models[i] = model}
            models = models.filter {[place.tree,place.tree+1].contains($0.key)}
            kept = (key,run,models)
            try easel.stand(models,place.tree,tempo)
            let r = easel.renderer
            _ = try easel.visit(place.pose,4)
            var best = [String:[Double]]()
            for _ in 0..<rounds {
                for part in [""]+(plain ? [] : some) {
                    r.without = part.isEmpty ? [] : [part]
                    let now = try easel.visit(place.pose,2)
                    if best[part] == nil || now[0] < best[part]![0] {best[part] = now}
                }
            }
            r.without = []
            let whole = best[""]!, s = place.pose.season
            print("\n#\(n)",name,"tree",place.tree,place.pose.course.kind,String(format:"height %.1f of %.1f",place.height,place.pose.course.length),place.leap.map {String(format:"leap %.2f",$0)} ?? "",
                  place.air,String(format:"hour %.1f leaf %.2f snow %.2f frost %.2f wet %.2f rain %.2f snowing %.2f fog %.2f night %.2f",Daylight.hour(metres:place.pose.climbed),s.leaf,s.snow,s.frost,s.wet,s.rain,s.snowing,s.fog,place.pose.light.skylight.w))
            print("  ",zip(stages,whole).map {$0+String(format:" %.2f",$1)}.joined(separator:"  "))
            if !plain {
                let saved = some.map {($0,whole[0]-best[$0]![0],whole[3]-best[$0]![3])}.sorted {$0.1 > $1.1}.filter {$0.1 > 0.04}
                print("   without:",saved.map {$0.0+String(format:" %.2f",$0.1)+($0.2 > 0.1 ? String(format:" (corners %.2f)",$0.2) : "")}.joined(separator:"  "))
                // What does not hang on how busy the Mac is: triangles in thousands, draws, and how often each covers the picture.
                let seen = SceneCount(easel.device), sun = SceneCount(easel.device)
                (r.count,r.shadowCount) = (seen,sun)
                _ = try easel.draw(place.pose)
                (r.count,r.shadowCount) = (nil,nil)
                let tall = Double(r.lens?.tall(easel.width,easel.height) ?? easel.height), points = tall*tall*Double(easel.width)/Double(easel.height)*Double(r.samples)
                for (title,tally,area) in [("sun",sun,1536.0*1536),("picture",seen,points)] {
                    var sums = [String:(Double,Double,Int)]()
                    for (i,name) in tally.names.enumerated() {
                        let old = sums[name] ?? (0,0,0)
                        sums[name] = (old.0+Double(tally.triangles[i]+tally.passed(i))/1000,old.1+Double(tally.samples(i))/area,old.2+tally.draws[i])
                    }
                    let all = sums.values.reduce((0,0,0)) {($0.0+$1.0,$0.1+$1.1,$0.2+$1.2)}
                    print("  ",title,String(format:"%.0fk triangles, %d draws, covered %.2f times:",all.0,all.2,all.1),
                          sums.filter {$0.value.0 >= 3 || $0.value.1 >= 0.02}.sorted {$0.value.1 > $1.value.1}.map {$0.key+String(format:" %.0fk/%.2f",$0.value.0,$0.value.1)}.joined(separator:"  "))
                }
            }
            if env["MAP_PICTURES"] != "0" {
                // Always after the same number of pictures, so that two states can be laid over each other.
                for i in 0..<12 {
                    var p = place.pose
                    p.time -= Float(11-i)/60
                    _ = try easel.draw(p)
                }
                try easel.save(out.appendingPathComponent(String(format:"place-%02d.png",n)))
            }
        }
    }

    // MARK: The picture of the map

    static let airs: [(String,(CGFloat,CGFloat,CGFloat))] = [
        ("dry",(0.35,0.60,0.25)),("wet",(0.10,0.55,0.55)),("rain",(0.10,0.35,0.85)),("fog",(0.60,0.60,0.60)),("winter",(0.35,0.75,1.0)),
        ("snowfall",(0.65,0.40,0.95)),("night",(0.10,0.10,0.35)),("fire",(0.95,0.40,0.05))]
    /// Height across, cost up. A row for each view and state, a column for each tree, a line for each run.
    static func chart(_ maps: [(String,[Row])], _ file: URL) throws {
        let cell = CGSize(width:460,height:300), edge: CGFloat = 60, columns = (maps.flatMap(\.1).map(\.tree).max() ?? 0)+1
        let views = [(true,"behind"),(false,"eyes")], rows = views.count*maps.count
        let size = CGSize(width:edge*2+cell.width*CGFloat(columns),height:edge*2+cell.height*CGFloat(rows))
        guard let c = CGContext(data:nil,width:Int(size.width),height:Int(size.height),bitsPerComponent:8,bytesPerRow:0,space:CGColorSpace(name:CGColorSpace.sRGB)!,
                                bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else {throw Failure.noImage}
        c.setFillColor(red:1,green:1,blue:1,alpha:1)
        c.fill(CGRect(origin:.zero,size:size))
        func write(_ text: String, _ x: CGFloat, _ y: CGFloat, _ high: CGFloat = 15, _ colour: (CGFloat,CGFloat,CGFloat) = (0,0,0)) {
            let font = CTFontCreateWithName("Helvetica" as CFString,high,nil), ink = CGColor(srgbRed:colour.0,green:colour.1,blue:colour.2,alpha:1)
            let line = CTLineCreateWithAttributedString(NSAttributedString(string:text,attributes:[.init(kCTFontAttributeName as String):font,.init(kCTForegroundColorAttributeName as String):ink]))
            c.textPosition = CGPoint(x:x,y:y)
            CTLineDraw(line,c)
        }
        // Without the few that some other program held up.
        let most = CGFloat(maps.flatMap(\.1).map {$0.ms[0]}.max() ?? 1)*1.05
        for (m,map) in maps.enumerated() {
            for (v,view) in views.enumerated() {
                let some = map.1.filter {$0.chase == view.0}, bottom = size.height-edge-cell.height*CGFloat(v*maps.count+m+1)
                guard !some.isEmpty else {continue}
                let middle = CGFloat(share(some.map {$0.ms[0]},0.5)), far = CGFloat(some.map(\.height).max()!)
                for tree in 0..<columns {
                    let box = CGRect(x:edge+cell.width*CGFloat(tree),y:bottom,width:cell.width-12,height:cell.height-30)
                    func at(_ row: Row) -> CGPoint {
                        // The leap stands to the right of the climb.
                        let x = row.leap.map {0.80+0.19*CGFloat($0)} ?? 0.78*CGFloat(row.height)/far
                        return CGPoint(x:box.minX+x*box.width,y:box.minY+CGFloat(row.ms[0])/most*box.height)
                    }
                    c.setStrokeColor(gray:0.75,alpha:1)
                    c.setLineWidth(1)
                    c.stroke(box)
                    c.stroke(CGRect(x:box.minX+0.79*box.width,y:box.minY,width:0,height:box.height))
                    for (value,dash) in [(middle,[CGFloat]()),(middle*1.25,[6,4])] {
                        c.setLineDash(phase:0,lengths:dash)
                        c.setStrokeColor(red:0.8,green:0,blue:0,alpha:0.7)
                        c.strokeLineSegments(between:[CGPoint(x:box.minX,y:box.minY+value/most*box.height),CGPoint(x:box.maxX,y:box.minY+value/most*box.height)])
                    }
                    c.setLineDash(phase:0,lengths:[])
                    let here = some.filter {$0.tree == tree}
                    for run in Set(here.map {"\($0.tempo)\($0.seed)"}) {
                        let list = here.filter {"\($0.tempo)\($0.seed)" == run && !$0.fire}
                        c.setStrokeColor(gray:0.55,alpha:0.6)
                        for part in [list.filter {$0.leap == nil},list.filter {$0.leap != nil}] {
                            for (a,b) in zip(part,part.dropFirst()) {c.strokeLineSegments(between:[at(a),at(b)])}
                        }
                    }
                    for row in here {
                        let k = airs.first {$0.0 == row.air}!.1, p = at(row), r: CGFloat = row.tempo == "hard" ? 3.2 : 2.2
                        c.setFillColor(red:k.0,green:k.1,blue:k.2,alpha:0.9)
                        c.fillEllipse(in:CGRect(x:p.x-r,y:p.y-r,width:2*r,height:2*r))
                    }
                    write("tree \(tree)"+(tree == 0 ? ", "+view.1+" "+map.0+String(format:", middle %.2f ms, dashed 125 %%",Double(middle)) : ""),box.minX+4,box.maxY+6)
                    if tree == 0 {for ms in stride(from:0,through:Int(most),by:2) {write("\(ms)",box.minX-22,box.minY+CGFloat(ms)/most*box.height-5,13)}}
                }
            }
        }
        for (i,air) in airs.enumerated() {
            c.setFillColor(red:air.1.0,green:air.1.1,blue:air.1.2,alpha:1)
            c.fillEllipse(in:CGRect(x:edge+CGFloat(i)*130,y:22,width:12,height:12))
            write(air.0,edge+CGFloat(i)*130+18,22)
        }
        write(String(format:"Metres up the tree, 0 to %.0f, then the leap. Up: ms of the graphics chip.",maps.flatMap(\.1).map(\.height).max() ?? 0),edge+CGFloat(airs.count)*130,22)
        guard let image = c.makeImage() else {throw Failure.noImage}
        try save(image,file)
    }

    static func main() throws {
        setvbuf(stdout,nil,_IOLBF,0)
        let words = CommandLine.arguments.dropFirst()
        func rows(_ file: String) throws -> [Row] {try String(contentsOfFile:file,encoding:.utf8).split(separator:"\n").dropFirst().compactMap {Row($0)}}
        guard words.count >= 2, let out = words.dropFirst().first.map({URL(fileURLWithPath:$0)}) else {print("map OUT | parts OUT PLACES | chart OUT.png A.csv [B.csv]");exit(2)}
        switch words.first! {
        case "map": try map(out)
        case "parts": try parts(out,String(contentsOfFile:words.last!,encoding:.utf8).split(separator:"\n").map(String.init))
        case "chart":
            let files = Array(words.dropFirst(2))
            try chart(try files.enumerated().map {(files.count == 1 ? "" : $0 == 0 ? "before" : "after",try rows($1))},out)
            for file in files {print(file+"\n"+table(try rows(file)))}
        default: exit(2)
        }
    }
}
