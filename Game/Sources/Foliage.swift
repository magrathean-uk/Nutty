import Foundation
import simd

private typealias V = SIMD3<Float>
private let up = V(0, 1, 0)
private let turn = Float.pi * 2

/// How a leaf turns about its stalk in the wind. Leaves.h repeats these sums. Change both together.
extension OakBreeze {
    /// What makes one blade differ from the next, out of numbers it has.
    private static func own(_ vertex:OakVertex,_ x:Float,_ y:Float) -> Float {
        let v = (vertex.position.w-6)*2*x+vertex.uvAux.z*y
        return v-floor(v)
    }
    private static func stiffness(_ vertex:OakVertex) -> Float {0.7+0.7*own(vertex,7.31,3.7)}
    /// The blade's own movement about its stalk, which is zero there. Each
    /// leaf has its own stiffness, pace and delay, and a dry one rattles late.
    static func tip(_ vertex:OakVertex, weight:Weight, phase:Float) -> V {
        guard weight.x>0 else {return .zero}
        let time = phase/OakSun.wind
        let stiff = stiffness(vertex)
        let t = time*(0.78+0.5*own(vertex,13.73,5.3))
        let shift = 2*Float.pi*own(vertex,3.17,11.9)
        let lag = 0.45*weight.x+0.35*own(vertex,5.9,8.7)+(vertex.uvAux.y>0.5 ? 0.5 : 0)
        let g = gust(time:time-lag,at:place(weight))
        let force = (0.2+0.8*g)*(0.45+0.55*min(1,4*weight.x))/stiff
        let swing = sin(2.17*t+shift)+0.45*sin(3.53*t+2*shift)
        let flutter = sin(8.9*t+3*shift)*g
        let n = V(vertex.normal.x,vertex.normal.y,vertex.normal.z)
        var move = n*(force*(0.008*swing+0.0035*flutter))
        move += V(-n.z,0,n.x)*(force*0.005*sin(1.31*t+1.7*shift))
        move += bearing*(0.006*g/stiff)
        // Turn about the midrib. The lever is nothing along the midrib itself.
        let lever = (vertex.normal.w-0.5)*0.25
        move += n*(lever*force*(0.18*sin(2.83*t+1.7*shift)+0.05*flutter))
        return move*vertex.uvAux.w
    }
    /// The furthest `tip` can ever carry this vertex, on each axis.
    static func flutterReach(_ vertex:OakVertex, weight:Weight) -> V {
        guard weight.x>0 else {return .zero}
        let stiff = stiffness(vertex)
        let force = (0.45+0.55*min(1,4*weight.x))/stiff
        let n = V(vertex.normal.x,vertex.normal.y,vertex.normal.z)
        let lever = (vertex.normal.w-0.5)*0.25
        var move = abs(n)*(force*(0.008*1.45+0.0035+abs(lever)*0.23))
        move += abs(V(n.z,0,n.x))*(force*0.005)
        move += bearing*(0.006/stiff)
        return move*abs(vertex.uvAux.w)
    }
}

/// The leaves on the twigs.
extension Grove {
    // Petioles measured on the two opacity scans. The old leaves are
    // sideways in the scan. Rotate the UV chart rather than the texture.
    static let petioles:[SIMD2<Float>] = [
        [0.522,0.906], [0.412,0.843], [0.355,0.842],
        [0.610,0.880], [0.610,0.861], [0.414,0.881],
        [0.5176,0.8193],[0.5293,0.8057],[0.5273,0.7998],[0.5156,0.7803],
        [0.5430,0.8779],[0.4629,0.8838],[0.6504,0.7881],[0.4043,0.8115]
    ]

    static func atlas(_ cell:Int,_ v:SIMD2<Float>) -> SIMD2<Float> {
        if cell<6 {
            return (v+SIMD2(Float(cell%3),Float(cell/3)))/SIMD2(3,4)
        }
        let i = cell-6
        return SIMD2((Float(i%2)+v.y)*0.5,0.5+(Float(i/2)+1-v.x)*0.125)
    }

    mutating func cluster(_ start:V,_ end:V,_ axis:V,_ side:V,_ count:Int,_ family:Float) {
        let early = OakBreeze.stalk(start), late = OakBreeze.stalk(end)
        let phase0 = random.next()*turn
        for i in 0..<count {
            let a = phase0+Float(i)*2.39996+0.39*random.next()
            let dry = random.next() < (family>0.91 ? 0.34 : 0.036)
            let cell = (dry ? 6 : 0)+Int(random.next()*(dry ? 8 : 6))
            let stretch = 0.047+random.next()*0.111
            let span = min(stretch*(dry ? 0.91 : 1),hypotf(start.x,start.z)<0.72 ? 0.093 : 0.16)
            let width = span*(dry ? 0.42+random.next()*0.23 : 0.54+random.next()*0.28)
            let down:Float = dry ? 1.06 : 0.39
            let along = simd_normalize(axis+side*(2*cos(a))+up*(sin(a)-down))
            let edge = simd_normalize(simd_cross(along,up+side*(random.next()-0.5)))
            let face = simd_normalize(simd_cross(edge,along))
            let twist = (random.next()-0.5)*1.87
            let cross = edge*cos(twist)+face*sin(twist)
            let n = simd_normalize(simd_cross(cross,along))
            let t = random.next()
            let anchor = start+(end-start)*t
            let weight = early+(late-early)*t
            #if CHECK_COLLARS
            leafAnchors.append(anchor)
            leafCells.append(cell)
            #endif
            let phase = anchor.x*4+anchor.z*2.8+anchor.y*0.43+random.next()*1.6
            let wave = phase/turn-floor(phase/turn)
            let colour = family*0.56+random.next()*0.44
            let stem = Self.petioles[cell]
            // Two halves folded up from a straight midrib, with the corners
            // curled unevenly. Its own shape comes from numbers it already has,
            // so the rest of the crown stays where it was.
            func own(_ x:Float,_ y:Float) -> Float {
                let v = wave*x+colour*y
                return v-floor(v)
            }
            let fold = (dry ? 0.34 : 0.18)+0.3*own(17.3,2.9)
            let curl = (dry ? 0.3 : 0.16)*(2*own(29.1,6.1)-1)
            let b = UInt32(leaves.vertices.count)
            for v in [SIMD2<Float>(0,0),[stem.x,0],[1,0],[0,1],[stem.x,1],[1,1]] {
                let lever = (v.x-stem.x)*width
                let lift = abs(lever)*(fold+(v.y==0 ? curl : -0.5*curl)*(lever<0 ? 1 : 0.4))
                let pos = anchor+along*((stem.y-v.y)*span)+cross*lever+n*lift
                // Both ends of the midrib share one normal, so they move as one.
                var normal = n
                if lever != 0 {
                    normal = simd_normalize(n-cross*(lever<0 ? -fold : fold)+along*((v.y-stem.y)*0.34))
                }
                leaves.vertices.append(OakVertex(pos,normal,Self.atlas(cell,v),material:6+0.5*wave,
                                                 occlusion:0.5+4*lever,aux:[colour,stem.y-v.y]))
                leafWind.append(weight)
            }
            leaves.indices += [b,b+1,b+3,b+3,b+1,b+4,b+1,b+2,b+4,b+4,b+2,b+5]
        }
    }
}
