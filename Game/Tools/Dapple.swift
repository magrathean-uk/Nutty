import Foundation
import MetalKit
import simd

/// Bake only the light intercepted by real leaf cards in front of the
/// playing cylinder. Wood and paws stay in the live near shadow pass.
@main
struct Dapple {
    typealias V = SIMD2<Float>
    typealias P = SIMD3<Float>
    static let w = OakSun.width, h = OakSun.height
    static let sun = OakSun.direction, a = OakSun.across, b = OakSun.vertical
    static let step = OakSun.scale
    static let tau = Float.pi*2
    // Distance along the light ray from the point nearest the trunk axis.
    // The inner exclusion leaves every receiver up to 0.50 m in radius
    // in front of the baked shadow's rear boundary.
    static let bands:[Float] = [1.5,3,5,7,10,14,18,23,30,38]

    struct Alpha {
        let width, height: Int
        var pixels: [UInt8]

        init(_ file:URL) throws {
            let loader = MTKTextureLoader(device:MTLCreateSystemDefaultDevice()!)
            let options:[MTKTextureLoader.Option:Any] = [.SRGB:true,.origin:MTKTextureLoader.Origin.topLeft,
                                                          .textureStorageMode:MTLStorageMode.shared.rawValue]
            let image = try loader.newTexture(URL:file,options:options)
            precondition([MTLPixelFormat.rgba8Unorm_srgb,.bgra8Unorm_srgb].contains(image.pixelFormat))
            width = image.width
            height = image.height
            var data = [UInt8](repeating:0,count:width*height*4)
            data.withUnsafeMutableBytes { bytes in
                image.getBytes(bytes.baseAddress!,bytesPerRow:image.width*4,
                               from:MTLRegionMake2D(0,0,image.width,image.height),mipmapLevel:0)
            }
            pixels = stride(from:3,to:data.count,by:4).map {data[$0]}
        }

        @inline(__always) func inside(_ uv:V) -> Float {
            let x = min(width-1,max(0,Int(uv.x*Float(width))))
            let y = min(height-1,max(0,Int(uv.y*Float(height))))
            return pixels[y*width+x]>117 ? 1 : 0
        }
    }

    static func project(_ p:P) -> V {
        V(simd_dot(p,a),simd_dot(p,b))*step + V(repeating:Float(w)*0.5)
    }
    static func distance(_ p:P) -> Float {
        simd_dot(p,sun) - simd_dot(p,b)*sun.y/b.y
    }

    /// A separable sliding box with unclipped zero outside the strip.
    /// Three repetitions approximate the spread of an extended sun.
    static func blur(_ input:[Float],_ radius:Int) -> [Float] {
        if radius<1 {return input}
        var data = input, scratch = [Float](repeating:0,count:w*h)
        let inv = 1/Float(2*radius+1)
        for _ in 0..<3 {
            for y in 0..<h {
                var sum:Float = 0
                let row = y*w
                for x in -radius..<w {
                    if x+radius<w { sum += data[row+x+radius] }
                    if x>radius { sum -= data[row+x-radius-1] }
                    if x>=0 {scratch[row+x]=sum*inv}
                }
            }
            for x in 0..<w {
                var sum:Float = 0
                for y in -radius..<h {
                    if y+radius<h {sum += scratch[(y+radius)*w+x]}
                    if y>radius {sum -= scratch[(y-radius-1)*w+x]}
                    if y>=0 {data[y*w+x]=max(0,min(1,sum*inv))}
                }
            }
        }
        return data
    }

    static func slice(_ index:Int, leaves:[OakVertex], weights:[OakBreeze.Weight], alpha:Alpha) -> [UInt8] {
        let phase = Float(index)*tau/Float(OakSun.slices)
        let time = OakBreeze.clock(phase)
        var layers = Array(repeating:[Float](repeating:0,count:w*h),count:bands.count-1)
        var cards = [Int](repeating:0,count:layers.count)
        let offsets = [V(0.25,0.25),V(0.75,0.25),V(0.25,0.75),V(0.75,0.75)]
        for i in stride(from:0,to:leaves.count,by:6) {
            let v = leaves[i]
            let move = OakBreeze.offset(weights[i],time)
            // The four outer corners of a folded blade. The other two lie on its midrib.
            func point(_ corner:Int) -> P {
                let k = i+[0,2,3,5][corner], l = leaves[k]
                return P(l.position.x,l.position.y,l.position.z)+move+OakBreeze.tip(l,weight:weights[k],phase:phase)
            }
            let start = point(0)
            let range = distance((start+point(3))*0.5)
            guard range>=bands[0],let next = bands.firstIndex(where: {$0>range}) else {continue}
            let o = project(start)
            let u = project(point(1))-o, t = project(point(2))-o
            let lo = o+simd_min(u,V.zero)+simd_min(t,V.zero)
            let hi = o+simd_max(u,V.zero)+simd_max(t,V.zero)
            let x0 = max(0,Int(floor(lo.x))), x1 = min(w,Int(ceil(hi.x)))
            let y0 = max(0,Int(floor(lo.y))), y1 = min(h,Int(ceil(hi.y)))
            let det = u.x*t.y-u.y*t.x
            if x0>=x1 || y0>=y1 || abs(det)<0.025 {continue}
            let du = V(t.y,-u.y)/det, dv = V(-t.x,u.x)/det
            let origin = V(v.uvAux.x,v.uvAux.y)
            let right = leaves[i+2].uvAux, down = leaves[i+3].uvAux
            let across = V(right.x,right.y)-origin
            let along = V(down.x,down.y)-origin
            cards[next-1] += 1
            for y in y0..<y1 {
                for x in x0..<x1 {
                    let d = V(Float(x),Float(y))-o
                    var cover:Float = 0
                    for offset in offsets {
                        let q = d+offset
                        let uv = du*q.x+dv*q.y
                        if uv.x>=0 && uv.y>=0 && uv.x<1 && uv.y<1 {
                            cover += alpha.inside(origin+across*uv.x+along*uv.y)
                        }
                    }
                    if cover>0 {
                        let k = y*w+x
                        let old = layers[next-1][k]
                        layers[next-1][k] = old+(1-old)*cover*0.25*0.78
                    }
                }
            }
        }
        var result = [Float](repeating:1,count:w*h)
        for z in layers.indices where cards[z]>0 {
            // A circular source of angular diameter 0.0093 rad has a
            // projected standard deviation of diameter * range / 4.
            let depth = (bands[z]+bands[z+1])*0.5
            let sigma = depth*step*0.0093*0.25
            let r = Int((sqrt(sigma*sigma+0.25)-0.5).rounded())
            let soft = blur(layers[z],r)
            for j in result.indices {result[j] *= 1-soft[j]}
        }
        if index==0 {print("Projected leaf cards by depth",cards)}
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
        print("Cards",leaves.count/6,"motion samples",OakSun.slices)
        let alpha = try Alpha(folder.appendingPathComponent("Leaf.png"))
        precondition(leaves.count==grove.leafWind.count && leaves.count>=14000*6 && 0.50/b.y < bands[0])
        let p = P(0.26,8.3,-0.14)
        for d:Float in [-8,1,5,18] {
            precondition(simd_distance(project(p),project(p+d*sun))<0.001)
            precondition(abs(distance(p+d*sun)-distance(p)-d)<0.0001)
        }
        var bytes = Data()
        for i in 0..<OakSun.slices {
            let part = slice(i,leaves:leaves,weights:grove.leafWind,alpha:alpha)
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
