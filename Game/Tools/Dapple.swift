import Foundation
import MetalKit
import simd

/// Bake only the light intercepted by real leaves in front of the
/// playing cylinder. Wood and paws stay in the live near shadow pass.
@main
struct Dapple {
    typealias V = SIMD2<Float>
    typealias P = SIMD3<Float>
    static let w = OakSun.width, h = OakSun.height
    static let sun = OakSun.direction, a = OakSun.across, b = OakSun.vertical
    static let step = OakSun.scale
    static let tau = Float.pi*2
    /// Which bands make one screen of leaves, and how far up the ray it stands, in metres.
    static let screens:[(bands:Range<Int>,depth:Float)] = [(0..<2,3),(2..<9,11)]
    /// Leaves that the shade goes without. Blades in a real crown lie closer over each other than these do,
    /// and leave more small holes.
    static let spared:Float = 0.42
    // Distance along the light ray from the point nearest the trunk axis.
    // The inner exclusion leaves every receiver up to 0.50 m in radius
    // in front of the baked shadow's rear boundary.
    static let bands:[Float] = [1.5,3,5,7,10,14,18,23,30,38]

    struct Alpha {
        let width, height: Int
        var pixels: [UInt8]

        init(_ file:URL) throws {
            // The leaves are packed in blocks that only the graphics card reads.
            let device = MTLCreateSystemDefaultDevice()!
            let image = try MTKTextureLoader(device:device).newTexture(URL:file,options:[.textureUsage:MTLTextureUsage.shaderRead.rawValue])
            let code = """
            #include <metal_stdlib>
            using namespace metal;
            kernel void cover(texture2d<float> scan [[texture(0)]],device uchar* out [[buffer(0)]],uint2 at [[thread_position_in_grid]]) {
                out[at.y*scan.get_width()+at.x]=uchar(scan.read(at).a*255.f+.5f);
            }
            """
            let library = try device.makeLibrary(source:code,options:nil)
            let state = try device.makeComputePipelineState(function:library.makeFunction(name:"cover")!)
            (width,height) = (image.width,image.height)
            let out = device.makeBuffer(length:width*height,options:.storageModeShared)!
            let command = device.makeCommandQueue()!.makeCommandBuffer()!, encoder = command.makeComputeCommandEncoder()!
            encoder.setComputePipelineState(state)
            encoder.setTexture(image,index:0)
            encoder.setBuffer(out,offset:0,index:0)
            encoder.dispatchThreads(MTLSize(width:width,height:height,depth:1),threadsPerThreadgroup:MTLSize(width:32,height:32,depth:1))
            encoder.endEncoding()
            command.commit()
            command.waitUntilCompleted()
            if let error = command.error {throw error}
            pixels = Array(UnsafeBufferPointer(start:out.contents().bindMemory(to:UInt8.self,capacity:width*height),count:width*height))
        }

        @inline(__always) func inside(_ uv:V) -> Float {
            let x = min(width-1,max(0,Int(uv.x*Float(width))))
            let y = min(height-1,max(0,Int(uv.y*Float(height))))
            return pixels[y*width+x]>117 ? 1 : 0
        }
    }

    /// The slices come in from all cores in any order.
    final class Parts: @unchecked Sendable {
        private let lock = NSLock()
        private(set) var list = [[UInt8]?](repeating:nil,count:OakSun.slices)
        func keep(_ part: [UInt8], at i: Int) {lock.withLock {list[i] = part}}
    }

    static func project(_ p:P) -> V {
        V(simd_dot(p,a),simd_dot(p,b))*step + V(repeating:Float(w)*0.5)
    }
    static func distance(_ p:P) -> Float {
        simd_dot(p,sun) - simd_dot(p,b)*sun.y/b.y
    }

    /// The sun is a disc, so each small gap throws a round picture of it. A blur that fades like a
    /// bell would lose that. Each row of the disc is one sliding sum. Above and below the strip there is nothing.
    static func disc(_ input:[Float],_ radius:Float,flat:Float = 1) -> [Float] {
        if radius<0.8 {return input}
        let r = Int((radius*flat).rounded(.up))
        var half = [Int](), area:Float = 0
        for dy in -r...r {
            let x = Int((max(0,radius*radius-Float(dy*dy)/(flat*flat)).squareRoot()).rounded())
            half.append(x)
            area += Float(2*x+1)
        }
        var data = [Float](repeating:0,count:w*h), sums = [Float](repeating:0,count:w+1)
        for y in 0..<h {
            for x in 0..<w {sums[x+1] = sums[x]+input[y*w+x]}
            if sums[w]==0 {continue}
            for dy in -r...r where y+dy>=0 && y+dy<h {
                let wide = half[dy+r], row = (y+dy)*w
                for x in 0..<w {
                    // Beyond the sides the strip goes on as its own mirror image, not as open sky.
                    let a = max(0,x-wide), b = min(w,x+wide+1)
                    data[row+x] += (sums[b]-sums[a])*Float(2*wide+1)/Float(b-a)
                }
            }
        }
        return data.map {min(1,$0/area)}
    }

    /// The sun stands so high that on an upright trunk a round spot is drawn out to nearly three times
    /// its width. The bark leans and rolls enough to break that, but the pattern lies on a smooth
    /// tube. So what falls from further up is pressed together by this much, across and upwards, and the discs with it.
    static let pressed = V(0.72,0.55)
    /// Crowns further up the ray: this oak again, turned, one over the other until they fill the strip.
    /// Only the leaves in the first two bands are kept at their true place, where one can see them.
    static let crowns:[(shift:Float,turn:Float)] = (0..<16).map {(-4.7+0.6*Float($0),2.4*Float($0))}

    static func slice(_ index:Int, leaves:[OakVertex], weights:[OakBreeze.Weight], alpha:Alpha) -> [UInt8] {
        let phase = Float(index)*tau/Float(OakSun.slices)
        let time = OakBreeze.clock(phase)
        var layers = Array(repeating:[Float](repeating:0,count:w*h),count:bands.count-1)
        var cards = [Int](repeating:0,count:layers.count)
        let offsets = [V(0.25,0.25),V(0.75,0.25),V(0.25,0.75),V(0.75,0.75)]
        for crown in 0...crowns.count {
        let spin = simd_quatf(angle:crown>0 ? crowns[crown-1].turn : 0,axis:P(0,1,0))
        for (record,weight) in zip(leaves,weights) {
            var leaf = LeafRecord(record)
            let lot = leaf.own*13.7+leaf.chance*7.1
            guard leaf.cell<LeafRecord.shoot,lot-floor(lot)>=spared else {continue}
            // They all sway with the same twigs.
            let sway = OakBreeze.offset(weight,time)
            if crown>0 {
                leaf.anchor = spin.act(leaf.anchor)
                leaf.pose = spin*leaf.pose
            }
            let twig = leaf.anchor+sway
            let range = distance(twig+leaf.pose.act([0,leaf.length*0.5,0]))
            guard range>=bands[0],let next = bands.firstIndex(where: {$0>range}),(next<3) == (crown==0) else {continue}
            // The leaf as it is drawn close by: the same strip, folded and curled.
            let corners = (0..<LeafShape.corners).map { i -> (at: V, uv: V) in
                let (at,uv,lever) = LeafShape.corner(leaf,i)
                let p = twig+leaf.pose.act([at.x,at.y,at.z])+OakBreeze.tip(leaf,along:at.w,lever:lever,weight:weight,phase:phase)
                var spot = project(p)
                if crown>0 {spot = (spot-project(P(0,9,0)))*pressed+V(Float(w),Float(h))*0.5+V(0,crowns[crown-1].shift*step)}
                return (spot,uv)
            }
            guard corners.contains(where:{$0.at.x>=0 && $0.at.x<Float(w) && $0.at.y>=0 && $0.at.y<Float(h)}) else {continue}
            cards[next-1] += 1
            for row in 0..<4 {
                let a = row*3
                for (i,j,k) in [(a,a+1,a+3),(a+3,a+1,a+4),(a+1,a+2,a+4),(a+4,a+2,a+5)] {
                    let o = corners[i].at, u = corners[j].at-o, t = corners[k].at-o
                    let det = u.x*t.y-u.y*t.x
                    if abs(det)<0.004 {continue}
                    let lo = o+simd_min(simd_min(u,t),V.zero), hi = o+simd_max(simd_max(u,t),V.zero)
                    let x0 = max(0,Int(floor(lo.x))), x1 = min(w,Int(ceil(hi.x)))
                    let y0 = max(0,Int(floor(lo.y))), y1 = min(h,Int(ceil(hi.y)))
                    if x0>=x1 || y0>=y1 {continue}
                    let du = V(t.y,-t.x)/det, dv = V(-u.y,u.x)/det
                    let across = corners[j].uv-corners[i].uv, along = corners[k].uv-corners[i].uv
                    for y in y0..<y1 {
                        for x in x0..<x1 {
                            let d = V(Float(x),Float(y))-o
                            var cover:Float = 0
                            for offset in offsets {
                                let q = d+offset
                                let uv = V(simd_dot(du,q),simd_dot(dv,q))
                                if uv.x>=0 && uv.y>=0 && uv.x+uv.y<1 {
                                    cover += alpha.inside(corners[i].uv+across*uv.x+along*uv.y)
                                }
                            }
                            if cover>0 {
                                let k = y*w+x
                                let old = layers[next-1][k]
                                layers[next-1][k] = old+(1-old)*cover*0.25*0.85
                            }
                        }
                    }
                }
            }
        }
        }
        var result = [Float](repeating:1,count:w*h)
        // The layers of one group make one screen with holes in it. Only then does the sun shine through:
        // each hole, however ragged, throws a round picture of the sun, larger the further up it is.
        // A blur of each layer on its own would fill the small holes first.
        for (group,depth) in screens where group.contains(where:{cards[$0]>0}) {
            var screen = [Float](repeating:1,count:w*h)
            for z in group {for j in screen.indices {screen[j] *= 1-layers[z][j]}}
            // The disc of the sun is 0.0093 rad across.
            let soft = disc(disc(screen.map {1-$0},depth*step*0.0093*0.5*pressed.x,flat:pressed.y/pressed.x),1.6)
            for j in result.indices {result[j] *= 1-soft[j]}
        }
        // Light that leaves pass on fills the shade, and the eye judges a patch by what lies round it:
        // under a thick bough a small gap is bright, in a clearing a few leaves are dark. So each place
        // is set against the light within a span or so. Without this the trunk is all sun or all shade.
        let round = disc(result,34)
        for j in result.indices {
            let from = 0.02+0.42*round[j], x = max(0,min(1,(result[j]-from)/(0.10+0.50*round[j])))
            result[j] = 0.05+0.95*x*x*(3-2*x)
        }
        if index==0 {print("Projected leaves by depth",cards)}
        return result.map {UInt8(clamping:Int(($0*255).rounded()))}
    }

    static func check(_ data:Data, bark:Bark) {
        // Sample the same patch on a regular set of rings. The continuity
        // check also includes the transition from the last slice to zero.
        let pixels = [UInt8](data)
        var n = 0, total = 0, worst = 0, varied = 0
        var regions = [Int](repeating:0,count:9)
        for row in 0..<900 {
            let y = Float(row)*0.02+0.01
            for lane in 0..<120 {
                let a = Float(lane)*tau/120
                let xy = project(bark.point(a,y))
                let i = Int(xy.x), j = Int(xy.y)
                precondition(i>=0 && i<w && j>=0 && j<h)
                let k = j*w+i
                var minLight = 255, maxLight = 0
                for z in 0..<OakSun.slices {
                    let light = Int(pixels[k+z*w*h])
                    minLight = min(minLight,light)
                    maxLight = max(maxLight,light)
                    total += (255-light)
                    let next = (z+1)%OakSun.slices
                    worst = max(worst,abs(light-Int(pixels[k+next*w*h])))
                    n += 1
                }
                if maxLight-minLight>3 {varied+=1}
                if minLight<230 {regions[row/100]+=1}
            }
        }
        print("Bark",n,"samples. Mean interception",Double(total)/Double(n*255),
              "varying points / 108000",varied,"largest adjacent phase step",worst)
        print("Bark points with at least ten per cent shade per two metres",regions)
        precondition(total>n && varied>1000 && worst<128)
    }

    static func main() throws {
        setbuf(stdout,nil)
        let folder = URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
        let output = URL(fileURLWithPath:CommandLine.arguments[2])
        let bark = Bark(Bundle(url:folder)!)
        precondition(bark.complete)
        let grove = Grove(bark:bark)
        let leaves = grove.leaves.vertices
        print("Leaves and shoots",leaves.count,"motion samples",OakSun.slices)
        let alpha = try Alpha(folder.appendingPathComponent("LeafColour.ktx"))
        precondition(leaves.count==grove.leafWind.count && leaves.count>=14000 && 0.50/b.y < bands[0])
        let p = P(0.26,8.3,-0.14)
        for d:Float in [-8,1,5,18] {
            precondition(simd_distance(project(p),project(p+d*sun))<0.001)
            precondition(abs(distance(p+d*sun)-distance(p)-d)<0.0001)
        }
        let motion = grove.leafWind
        let parts = Parts()
        DispatchQueue.concurrentPerform(iterations:OakSun.slices) { i in
            parts.keep(slice(i,leaves:leaves,weights:motion,alpha:alpha),at:i)
        }
        var bytes = Data()
        for i in 0..<OakSun.slices {
            let part = parts.list[i]!
            let obstructed = part.reduce(0) {$0+Int(255-$1)}
            print("Phase",i,"interception",Double(obstructed)/Double(w*h*255),
                  "pixels below 90%",part.filter {$0<230}.count,"minimum",part.min()!)
            bytes.append(contentsOf:part)
        }
        // Integrate over a triangular shutter in phase space. The 16
        // layers cycle, so the two sides of zero are neighbours too.
        // Fast tips no longer flash from black to sunlight in one layer.
        var filtered = Data(count:bytes.count)
        let plane = w*h
        filtered.withUnsafeMutableBytes { target in
            bytes.withUnsafeBytes { source in
                let x = source.bindMemory(to:UInt8.self), out = target.bindMemory(to:UInt8.self)
                for z in 0..<OakSun.slices {
                    let before = (z+OakSun.slices-1)%OakSun.slices*plane
                    let after = (z+1)%OakSun.slices*plane
                    for i in 0..<plane {
                        let centre = z*plane+i
                        let sum = Int(x[before+i])+2*Int(x[centre])+Int(x[after+i])
                        out[centre] = UInt8((sum+2)/4)
                    }
                }
            }
        }
        check(filtered,bark:bark)
        try filtered.write(to:output,options:.withoutOverwriting)
    }
}
