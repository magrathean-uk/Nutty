import Foundation
import simd

/// Find the exact height slice of the two displaced triangles under a point.
/// Intersect its radial line with the appropriate half of that segment.
func meshRadius(_ p: SIMD3<Float>, _ grove: Grove) -> Float {
    let cols = Grove.trunkColumns, rows = Grove.trunkRows
    let theta = atan2(p.x,p.z)
    let x = (theta/(2*Float.pi)+0.5)*Float(cols)
    let u = min(cols-1,max(0,Int(floor(x))))
    let y = (p.y-Grove.trunkBase)/Grove.trunkHeight*Float(rows)
    let v = Int(floor(y)), beta = y-Float(v)
    let i = v*(cols+1)+u
    func point(_ id:Int) -> SIMD2<Float> {
        let pos = grove.trunk.vertices[id].position
        return SIMD2(pos.x,pos.z)
    }
    let a = point(i), b = point(i+1), c = point(i+cols+1), d = point(i+cols+2)
    let mid = b+(c-b)*beta
    let r = simd_normalize(SIMD2<Float>(p.x,p.z))
    let t = SIMD2<Float>(r.y,-r.x)
    let h = simd_dot(mid,t)
    let side = h>0 ? a+(c-a)*beta : b+(d-b)*beta
    let length = h-simd_dot(side,t)
    let q = abs(length) < 1e-7 ? mid : mid+(side-mid)*(h/length)
    return simd_dot(q,r)
}
