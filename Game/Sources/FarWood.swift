import Foundation
import simd

private typealias V = SIMD3<Float>
private let up = V(0, 1, 0)
private let turn = Float.pi * 2

/// The trees round about.
extension Grove {
    mutating func growNeighbours() {
        let course = bark.course
        // Branches on the surrounding trees start on actual stem rings.
        // A bent trunk with six growth nodes replaces the old straight pole.
        for i in 0..<14 {
            let a = Float(i)*2.4 + 0.19*(random.next()-0.5)
            let r = Course.radial(a), lateral = Course.tangent(a)
            // Where the squirrel leaps on, leave the space around the trunk open.
            let base = r * ((course.top == .crown ? 4.6 : 8.4) + 6.5*random.next())
            // They stand on the same floor and grow as tall as the tree in the middle.
            let tall = max(1,course.length/18), count = Int((6*tall).rounded())
            let h = (14 + 11*random.next())*tall
            let width = 0.15 + random.next()*0.26
            let floor = base-up*course.ground
            var nodes = [floor,floor+up*0.16,floor+up*0.55], widths = [width*1.9,width*1.35,width*1.08]
            for j in 0..<count {
                let t = Float(j)/Float(count-1)
                let level = max(h*0.36/tall,h*(0.36/tall+(1-0.36/tall)*t))
                let lean = r*(0.28+0.79*t*t) + lateral*(sin(a+t*4)*0.41)
                nodes.append(base + up*level + lean)
                widths.append(width*(0.77-0.62*t))
            }
            tube(points:nodes,widths:widths,sides:12,elevation:-course.ground,shade:0.68)
            for j in 3..<nodes.count {
                let start = nodes[j]
                let direction = Course.radial(a+Float(j)*2.39+random.next()) + up*(0.25+random.next()*0.84)
                bough(start,direction,min(0.076,widths[j]*0.81),1.4+1.21*random.next(),1,start.y,j%2==0 ? 1 : -1)
            }
        }
    }
}
