import MetalKit
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Looks for things that appear. It runs a stretch of climb and one whole leap, from behind and through
/// the eyes, with the clock held still and the animal, the rain and the loose leaves left out. What is
/// left is a still wood and a moving camera. So every piece of wood in one picture can be carried back to
/// where it must have been in an earlier one. If that one saw straight through the place, it was not there.
///
/// It knows nothing of how anything fades, so it does not have to change when the fades do.
///
///   gone, new   solid things: the depth of both pictures and the camera say what must be there
///   soft        leaves and wood far off, which leave no depth: no place along their way looks like them
/// A thing counts by the points it covers and by how far it stands out from what was there before.
///
///   turned      wood that is there in both but in another colour or light
@main
struct Pops {
    /// Sixtieths between two pictures, and pictures between the two that are compared: a twentieth of a
    /// second, which the eye takes for at once, and a quarter, in which nothing may take shape either.
    static let step = 3, spans = [1,5]
    /// Points to the side of one cell. Kernels.cell is the same.
    static let cell = 8

    struct Stretch {let name: String, from, to: Double, behind: Bool}
    struct View {
        var eye, right, up, look: SIMD4<Float>
        /// The axes of the tree the eye is on and of the next one, as x and z.
        var axes: SIMD4<Float>
        init(_ f: ForestFrame, origin: SIMD3<Float>, axes: SIMD4<Float>) {
            self.axes = axes
            eye = F4(SIMD3(f.eyeTime.x,f.eyeTime.y,f.eyeTime.z)+origin,0)
            (right,up,look) = (f.rightX,f.upY,f.look)
        }
    }
    /// What the kernel says about one cell. Areas are in points of the picture, less where it hardly shows.
    struct Cell {var fresh, small, seen, soft, red, green, blue, spare: Float}
    struct Shot {
        let colour, depth, small: MTLTexture
        var view: View?, pose: ViewPose?, second = 0.0
    }
    struct Spot {var area: Float = 0, low = SIMD2<Int>(repeating:.max), high = SIMD2<Int>(repeating:-1)
        var before = SIMD2<Float>.zero
    }
    struct Moment {
        let stretch: String, second: Double, span: Int, kind: String
        /// Points of the picture that changed in all, and in the largest single thing.
        let total: Float, worst: Spot
        let now, then: ViewPose
        var text: String {
            let c = (worst.low &+ worst.high &+ 1) &* (Pops.cell/2)
            if kind == "turned" {return String(format:"%@  second %.2f  colour or light turned within %.2f s",stretch,second,Double(span*Pops.step)/60)}
            return String(format:"%@  second %.2f  %@ within %.2f s  %.0f points in all, largest %.0f at %d,%d",
                          stretch,second,kind,Double(span*Pops.step)/60,total,worst.area,c.x,c.y)
        }
    }

    static func main() throws {
        let env = ProcessInfo.processInfo.environment
        func setting(_ name: String, _ other: Double) -> Double {Double(env[name] ?? "") ?? other}
        let began = CACurrentMediaTime()
        let folder = URL(fileURLWithPath:CommandLine.arguments[1])
        let w = Int(setting("FRAME_WIDTH",1206)), h = Int(setting("FRAME_HEIGHT",2622)), aspect = Float(w)/Float(h)
        guard let gpu = MTLCreateSystemDefaultDevice(), let queue = gpu.makeCommandQueue() else {throw Renderer.Failure.noDevice}
        let renderer = try Renderer(device:gpu,colourSamples:1)
        // Finds and the glow of the sun turn and shine by themselves.
        renderer.without = ["arms","squirrel","body shade","finds","glow","showers"]
        let library = try gpu.makeLibrary(source:Kernels.source,options:nil)
        let shrink = try gpu.makeComputePipelineState(function:library.makeFunction(name:"shrink")!)
        let compare = try gpu.makeComputePipelineState(function:library.makeFunction(name:"compare")!)

        // The run, as the pilot of the audits climbs it.
        let seed = UInt32(setting("SEED",7)), forest = Forest(seed:seed)
        var run = Ascent(.endless,seed:seed), last = run, frame = 0
        var poses = [(second: Double, pose: ViewPose, origin: SIMD3<Float>, axes: SIMD4<Float>)](), foot = SIMD3<Float>.zero, leap = 0.0, landed = 0.0
        run.start()
        // As the game does it. The next tree stands there long before the last limb is passed.
        for number in 1...2 {run.expect(forest.tree(number),number:number)}
        while run.phase == .climbing && (landed == 0 || Double(frame)/60 < landed+1.5) {
            for _ in 0..<2 {
                last = run
                let steer = AuditDriver.steer(run)
                if case .some = run.crossing, leap == 0 {leap = Double(frame)/60}
                // As in the app, the next tree is laid out before this one is reached.
                if run.next == nil {run.expect(Forest(seed:seed).tree(run.tree+1),number:run.tree+1)}
                let news = run.step(steer:steer)
                // Everything is measured from the foot of the tree the eye is on. That foot moves on.
                if news.contains(.landed), let angle = last.crossingAngle {
                    foot += Flight.offset(top:last.climb.course.length,angle:angle)
                    landed = Double(frame)/60
                }
            }
            if frame.isMultiple(of:step) {
                var p = ViewPose(from:last,to:run,blend:1)
                p.time = 30
                var origin = foot
                // A pose made on the very tick of the landing still says where it comes from.
                if let air = p.crossing, air.progress >= Flight.rebase, let next = p.next {
                    origin += Flight.offset(top:p.course.length,angle:next.angle)
                }
                let next = foot+(p.next.map {Flight.offset(top:p.course.length,angle:$0.angle)} ?? .zero)
                poses.append((Double(frame)/60,p,origin,SIMD4(foot.x,foot.z,next.x,next.z)))
            }
            frame += 1
        }
        precondition(landed > 0,"The pilot did not reach the second tree")
        let from = setting("POPS_FROM",24), to = setting("POPS_TO",28)
        let stretches = [true,false].flatMap { behind in
            [Stretch(name:behind ? "climb-behind" : "climb-eyes",from:from,to:to,behind:behind),
             Stretch(name:behind ? "leap-behind" : "leap-eyes",from:leap-1.6,to:landed+1,behind:behind)]
        }.filter {env["POPS_ONLY"].map($0.name.contains) ?? true}
        let trees = (0...2).map(forest.tree)
        for course in trees {renderer.keep(trees,adding:try OakModel(gpu,bark:Bark(renderer.bark,course:course)))}
        print(String(format:"The leap begins at second %.2f and ends at %.2f. Ready after %.0f s",leap,landed,CACurrentMediaTime()-began))

        func texture(_ format: MTLPixelFormat, _ w: Int, _ h: Int, _ usage: MTLTextureUsage) -> MTLTexture {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:format,width:w,height:h,mipmapped:false)
            d.usage = usage
            d.storageMode = format == .depth32Float ? .private : .shared
            return gpu.makeTexture(descriptor:d)!
        }
        let across = w/cell, down = h/cell
        func shot() -> Shot {
            Shot(colour:texture(Renderer.colourFormat,w,h,[.renderTarget,.shaderRead]),depth:texture(.depth32Float,w,h,[.renderTarget,.shaderRead]),
                 small:texture(.rgba16Float,across,down,[.shaderRead,.shaderWrite]))
        }
        var ring = (0...spans.max()!).map {_ in shot()}
        let answers = (0..<spans.count*2).map {_ in gpu.makeBuffer(length:across*down*MemoryLayout<Cell>.stride,options:.storageModeShared)!}
        func draw(_ pose: ViewPose, _ shot: Shot) throws -> ForestFrame {
            let pass = MTLRenderPassDescriptor()
            pass.colorAttachments[0].texture = shot.colour
            pass.colorAttachments[0].loadAction = .clear
            pass.colorAttachments[0].storeAction = .store
            pass.depthAttachment.texture = shot.depth
            pass.depthAttachment.loadAction = .clear
            pass.depthAttachment.storeAction = .store
            pass.depthAttachment.clearDepth = 1
            let command = try renderer.encode(pose,into:pass,aspect:aspect)
            command.commit()
            command.waitUntilCompleted()
            if let error = command.error {throw error}
            return renderer.uniforms(pose,aspect:aspect)
        }

        var moments = [Moment](), sheet = "stretch,second,span_s,kind,points,largest,x,y\n"
        var shifts = [String:[(second: Double, value: Float, now: ViewPose, then: ViewPose)]]()
        for stretch in stretches {
            for i in ring.indices {ring[i].view = nil}
            var count = 0
            for (second,place,origin,axes) in poses where second >= stretch.from && second < stretch.to {
                try autoreleasepool {
                    var pose = place
                    pose.chase = stretch.behind ? 1 : 0
                    let at = count%ring.count
                    count += 1
                    ring[at].view = View(try draw(pose,ring[at]),origin:origin,axes:axes)
                    (ring[at].pose,ring[at].second) = (pose,second)
                    let command = queue.makeCommandBuffer()!, e = command.makeComputeCommandEncoder()!
                    let grid = MTLSize(width:across,height:down,depth:1), group = MTLSize(width:8,height:8,depth:1)
                    e.setComputePipelineState(shrink)
                    e.setTexture(ring[at].colour,index:0)
                    e.setTexture(ring[at].depth,index:1)
                    e.setTexture(ring[at].small,index:2)
                    var own = ring[at].view!
                    e.setBytes(&own,length:MemoryLayout<View>.stride,index:0)
                    e.dispatchThreads(grid,threadsPerThreadgroup:group)
                    e.setComputePipelineState(compare)
                    var asked = [(span: Int, then: Shot, kind: String, answer: MTLBuffer)]()
                    for (k,span) in spans.enumerated() where count > span {
                        let then = ring[(at+ring.count-span)%ring.count]
                        for (j,(a,b)) in [(then,ring[at]),(ring[at],then)].enumerated() {
                            // What is in `b` and must have been in `a`.
                            var views = [a.view!,b.view!]
                            for (i,t) in [a.colour,a.depth,a.small,b.colour,b.depth,b.small].enumerated() {e.setTexture(t,index:i)}
                            e.setBytes(&views,length:2*MemoryLayout<View>.stride,index:0)
                            e.setBuffer(answers[k*2+j],offset:0,index:1)
                            e.dispatchThreads(grid,threadsPerThreadgroup:group)
                            asked.append((span,then,j == 0 ? "new" : "gone",answers[k*2+j]))
                        }
                    }
                    e.endEncoding()
                    command.commit()
                    command.waitUntilCompleted()
                    if let error = command.error {throw error}
                    for (span,then,kind,answer) in asked {
                        let cells = UnsafeBufferPointer(start:answer.contents().bindMemory(to:Cell.self,capacity:across*down),count:across*down)
                        for (name,part) in [(kind,\Cell.fresh),(kind+" soft",\Cell.soft)] {
                            let (total,worst) = gather(cells,part,across,down)
                            let m = Moment(stretch:stretch.name,second:second,span:span,kind:name,total:total,worst:worst,now:pose,then:then.pose!)
                            moments.append(m)
                            let c = worst.area > 0 ? (worst.low &+ worst.high &+ 1) &* (cell/2) : .zero
                            sheet += String(format:"%@,%.3f,%.3f,%@,%.0f,%.0f,%d,%d\n",stretch.name,second,Double(span*step)/60,name,total,worst.area,c.x,c.y)
                        }
                        if kind == "new" && span == spans.max()! {
                            let seen = cells.reduce(0) {$0+$1.seen}
                            // The mean of the whole wood that is in both. Shadows and grain cancel out.
                            let sum = cells.reduce(SIMD3<Float>.zero) {$0+SIMD3($1.red,$1.green,$1.blue)}/max(1,seen)
                            let shift = simd_reduce_max(abs(sum))
                            shifts[stretch.name,default:[]].append((second,shift,pose,then.pose!))
                            sheet += String(format:"%@,%.3f,%.3f,turned,%.4f,,,\n",stretch.name,second,Double(span*step)/60,shift)
                        }
                    }
                }
            }
        }
        try Data(sheet.utf8).write(to:folder.appendingPathComponent("pops.csv"))

        // The verdict. The limits are for 1206 x 2622 and grow with the picture.
        let scale = Float(w*h)/(1206*2622)
        var failed = false, worst = [Moment](), turns = [Moment]()
        for stretch in stretches {
            print("\n"+stretch.name)
            for kind in ["new","gone","new soft","gone soft"] {
                for span in spans {
                    let list = moments.filter {$0.stretch == stretch.name && $0.kind == kind && $0.span == span}
                    guard !list.isEmpty else {continue}
                    let limit = Limits.of(kind,span)
                    let over = list.filter {$0.total > limit.total*scale || $0.worst.area > limit.one*scale}
                    let sorted = list.map(\.total).sorted(), top = list.max {$0.worst.area < $1.worst.area}!, most = list.max {$0.total < $1.total}!
                    print(String(format:"  %@ in %.2f s: points p50 %.0f, most %.0f at %.2f, largest one %.0f at %.2f, over the limit %d of %d",
                                 kind.padding(toLength:9,withPad:" ",startingAt:0),Double(span*step)/60,sorted[sorted.count/2],
                                 most.total,most.second,top.worst.area,top.second,over.count,list.count))
                    if !over.isEmpty {failed = true}
                    // The worst moments that lie apart.
                    var kept = [Moment]()
                    for m in over.sorted(by:{$0.worst.area > $1.worst.area}) where kept.allSatisfy({abs($0.second-m.second) > 0.4}) {kept.append(m)}
                    worst += kept.prefix(3)
                }
            }
            if let turn = shifts[stretch.name]?.max(by:{$0.value < $1.value}) {
                let bad = turn.value > Limits.turned
                print(String(format:"  turned    in %.2f s: colour or light by %.3f at %.2f%@",Double(spans.max()!*step)/60,turn.value,turn.second,bad ? ", over the limit" : ""))
                failed = failed || bad
                if bad {turns.append(Moment(stretch:stretch.name,second:turn.second,span:spans.max()!,kind:"turned",total:turn.value*Float(w*h),worst:Spot(),now:turn.now,then:turn.then))}
            }
        }
        if !worst.isEmpty {print("\nThe worst, with the picture before on the left and after on the right:")}
        // One of each stretch in turn, the largest first.
        worst.sort {$0.worst.area > $1.worst.area}
        var kept = [Moment]()
        for m in worst where kept.filter({$0.stretch == m.stretch}).count < Int(setting("POPS_PICTURES",4))
            && kept.allSatisfy({$0.stretch != m.stretch || abs($0.second-m.second) > 0.4}) {kept.append(m)}
        kept += turns
        for (i,m) in kept.enumerated() {
            print(String(format:"  %02d ",i+1)+m.text)
            _ = try draw(m.then,ring[0])
            _ = try draw(m.now,ring[1])
            // What is gone was found in the earlier picture, so its place is known there.
            let gone = m.kind.hasPrefix("gone")
            try save([ring[0].colour,ring[1].colour],m.worst,gone ? 0 : 1,folder.appendingPathComponent(String(format:"%02d-%@-%.2f-%@.png",i+1,m.stretch,m.second,m.kind.replacingOccurrences(of:" ",with:"-"))))
        }
        print(String(format:"\n%@ in %.0f s",failed ? "FAILED: things appear or go in the open," : "Passed: nothing appears that was not there,",CACurrentMediaTime()-began))
        if failed && env["POPS_REPORT"] != "1" {exit(1)}
    }

    /// The sum over the picture, and the largest patch of cells that touch.
    static func gather(_ cells: UnsafeBufferPointer<Cell>, _ part: KeyPath<Cell,Float>, _ across: Int, _ down: Int) -> (Float, Spot) {
        let values = cells.map {$0[keyPath:part]}
        var done = [Bool](repeating:false,count:values.count), total: Float = 0, best = Spot(), stack = [Int]()
        // One corner of a leaf in a cell is noise at the edges.
        let least: Float = 6
        for start in values.indices where values[start] > least && !done[start] {
            var spot = Spot(), small: Float = 0
            done[start] = true
            stack = [start]
            while let i = stack.popLast() {
                let x = i%across, y = i/across
                spot.area += values[i]
                small += values[i]*cells[i].small
                spot.low = pointwiseMin(spot.low,SIMD2(x,y))
                spot.high = pointwiseMax(spot.high,SIMD2(x,y))
                for dy in max(0,y-1)...min(down-1,y+1) {
                    for dx in max(0,x-1)...min(across-1,x+1) {
                        let j = dy*across+dx
                        if !done[j] && values[j] > least {done[j] = true;stack.append(j)}
                    }
                }
            }
            // In the other picture it would have been smaller than five points across.
            guard small > 25 else {continue}
            total += spot.area
            if spot.area > best.area {best = spot}
        }
        return (total,best)
    }

    static func save(_ pictures: [MTLTexture], _ spot: Spot, _ found: Int, _ url: URL) throws {
        let w = pictures[0].width, h = pictures[0].height
        let info = CGBitmapInfo(rawValue:CGImageAlphaInfo.premultipliedFirst.rawValue).union(.byteOrder32Little)
        let space = CGColorSpace(name:CGColorSpace.sRGB)!
        let context = CGContext(data:nil,width:2*w+8,height:h,bitsPerComponent:8,bytesPerRow:0,space:space,bitmapInfo:info.rawValue)!
        for (i,picture) in pictures.enumerated() {
            var bytes = Data(count:w*h*4)
            bytes.withUnsafeMutableBytes {picture.getBytes($0.baseAddress!,bytesPerRow:w*4,from:MTLRegionMake2D(0,0,w,h),mipmapLevel:0)}
            let image = CGImage(width:w,height:h,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:w*4,space:space,bitmapInfo:info,
                                provider:CGDataProvider(data:bytes as CFData)!,decode:nil,shouldInterpolate:false,intent:.defaultIntent)!
            context.draw(image,in:CGRect(x:i*(w+8),y:0,width:w,height:h))
        }
        if spot.area > 0 {
            let low = spot.low &* cell, high = (spot.high &+ 1) &* cell
            context.setStrokeColor(CGColor(red:1,green:0,blue:0.2,alpha:1))
            context.setLineWidth(5)
            context.stroke(CGRect(x:low.x+found*(w+8)-8,y:h-high.y-8,width:high.x-low.x+16,height:high.y-low.y+16))
        }
        let out = CGImageDestinationCreateWithURL(url as CFURL,UTType.png.identifier as CFString,1,nil)!
        CGImageDestinationAddImage(out,context.makeImage()!,nil)
        precondition(CGImageDestinationFinalize(out))
    }
}

/// How much may change before somebody who watches the film sees it. In points at 1206 x 2622, which has
/// three million. Set by looking at the pictures that this tool saves.
enum Limits {
    static func of(_ kind: String, _ span: Int) -> (total: Float, one: Float) {
        kind.hasSuffix("soft") ? (span == 1 ? (8000,4500) : (22000,9000)) : span == 1 ? (3000,900) : (9000,2500)
    }
    /// The sun and the shade of the crown move over the bark by up to a tenth. That looks right.
    static let turned: Float = 0.12
}

enum Kernels {
    static let source = """
    #include <metal_stdlib>
    using namespace metal;
    struct View { float4 eye,right,up,look,axes; };
    struct Cell { float fresh,small,seen,soft,red,green,blue,spare; };
    constant int cell=8;
    // As far as the eye tells colours apart. Linear light would hide what happens in the shade.
    inline float3 felt(float3 c) { return sqrt(max(c,0.f)); }
    inline float away(float d) { return d>=.99999f && d>=1.f ? 1e6f : .008f/max(1.0002f-d,1e-7f); }
    inline float apart(float3 a,float3 b) { return dot(abs(a-b),float3(.3f,.5f,.2f)); }

    // Where a point of a picture lies in the wood.
    inline float3 found(uint2 p,float z,View v,float2 size) {
        float2 n=((float2(p)+.5f)/size*2-1)*float2(1,-1);
        return v.eye.xyz+(v.look.xyz+v.right.xyz*(n.x*v.right.w)+v.up.xyz*(n.y*v.up.w))*z;
    }
    // Whether it grows on one of the two trees that are climbed. The wood round about moves a little with the
    // eye, so its depth says nothing exact about where it was.
    inline bool grown(float3 p,View v) {
        return min(distance(p.xz,v.axes.xy),distance(p.xz,v.axes.zw))<2.6f;
    }

    kernel void shrink(texture2d<float> colour [[texture(0)]],depth2d<float> depth [[texture(1)]],
                       texture2d<float,access::write> out [[texture(2)]],constant View& v [[buffer(0)]],uint2 at [[thread_position_in_grid]]) {
        float3 sum=0;
        float open=0;
        for(int y=0;y<cell;y++)for(int x=0;x<cell;x++) {
            uint2 p=at*cell+uint2(x,y);
            sum+=colour.read(p).rgb;
            float d=depth.read(p);
            open+=d>=1.f || !grown(found(p,away(d),v,float2(colour.get_width(),colour.get_height())),v);
        }
        out.write(float4(felt(sum/(cell*cell)),open/(cell*cell)),at);
    }
    // Where a point of the wood lies in a view: place in points, and how far ahead.
    inline float3 placed(float3 p,View v,float2 size) {
        float3 d=p-v.eye.xyz;
        float z=dot(d,v.look.xyz);
        float2 n=float2(dot(d,v.right.xyz)/v.right.w,dot(d,v.up.xyz)/v.up.w)/z;
        return float3((n*float2(.5f,-.5f)+.5f)*size,z);
    }
    kernel void compare(texture2d<float> colourA [[texture(0)]],depth2d<float> depthA [[texture(1)]],texture2d<float> smallA [[texture(2)]],
                        texture2d<float> colourB [[texture(3)]],depth2d<float> depthB [[texture(4)]],texture2d<float> smallB [[texture(5)]],
                        constant View* views [[buffer(0)]],device Cell* out [[buffer(1)]],uint2 at [[thread_position_in_grid]]) {
        View a=views[0], b=views[1];
        float2 size=float2(colourA.get_width(),colourA.get_height());
        constexpr sampler smooth(filter::linear,address::clamp_to_edge);
        Cell r={};
        float3 change=0;
        float open=0;
        for(int y=0;y<cell;y++)for(int x=0;x<cell;x++) {
            uint2 p=at*cell+uint2(x,y);
            float d=depthB.read(p);
            float zb=away(d);
            float3 where=found(p,zb,b,size);
            if(d>=1.f || !grown(where,b)) {open+=1;continue;}
            float3 q=placed(where,a,size);
            if(q.z<.15f || any(q.xy<4.f) || any(q.xy>size-4.f))continue;
            // One point aside is as good: edges move, and a leaf turns with its level of detail.
            bool there=false, hidden=false;
            float slack=.03f+.012f*q.z;
            for(int j=-3;j<=3 && !there;j++)for(int i=-3;i<=3;i++) {
                float z=away(depthA.read(uint2(int2(q.xy)+int2(i,j))));
                if(abs(z-q.z)<slack) {there=true;break;}
                hidden=hidden || z<q.z;
            }
            float3 mine=felt(colourB.read(p).rgb);
            if(there) {
                change+=mine-felt(colourA.sample(smooth,q.xy/size).rgb);
                r.seen+=1;
            } else if(!hidden) {
                float3 round=smallA.sample(smooth,q.xy/size).rgb;
                // Green on green shows less than a leaf on the sky.
                float plain=saturate(apart(mine,round)/.16f);
                r.fresh+=plain;
                r.small+=plain*(zb/q.z)*(zb/q.z);
            }
        }
        if(r.fresh>0)r.small/=r.fresh;
        r.red=change.r;
        r.green=change.g;
        r.blue=change.b;
        if(open>=cell*cell*.75f) {
            // Soft things leave no depth. Look for the same patch at every distance they may have.
            float2 mid=(float2(at)+.5f)*cell, n=(mid/size*2-1)*float2(1,-1);
            float3 way=b.look.xyz+b.right.xyz*(n.x*b.right.w)+b.up.xyz*(n.y*b.up.w);
            float best=1e3;
            int lost=0;
            const int tries=16, lifts=5;
            float climb=a.eye.y-b.eye.y;
            for(int k=0;k<tries;k++)for(int m=0;m<lifts;m++) {
                float z=4.f/(1.f-float(k)/float(tries-1)+.0005f);
                // The wood round about goes along with the eye for some of the way.
                float3 q=placed(b.eye.xyz+way*z+float3(0,climb*float(m)*.25f,0),a,size);
                if(q.z<.15f || any(q.xy<8.f) || any(q.xy>size-8.f)) {lost+=1;continue;}
                float4 mean=0, least=0;
                for(int j=-1;j<=1;j++)for(int i=-1;i<=1;i++) {
                    float4 there=smallA.sample(smooth,(q.xy+float2(i,j)*(z/q.z*cell))/size);
                    float4 here=smallB.read(uint2(clamp(int2(at)+int2(i,j),int2(0),int2(smallB.get_width(),smallB.get_height())-1)));
                    mean+=float4(there.rgb-here.rgb,0);
                    least.x+=apart(there.rgb,here.rgb);
                    least.y+=there.a;
                }
                if(least.y<6.f) {lost+=1;continue;}
                best=min(best,.5f*least.x/9+.5f*apart(mean.rgb/9,0));
            }
            // It may have come from behind something or from outside the picture.
            if(lost*20<tries*lifts)r.soft=saturate((best-.07f)/.12f)*cell*cell;
            if(r.fresh==0)r.small=1;
        }
        out[at.y*smallB.get_width()+at.x]=r;
    }
    """
}
