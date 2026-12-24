import SwiftUI

/// An acorn for the tally, since the system has no symbol for one: a stalk, a domed cup and
/// the nut with its point, with a gap under the cup so that it reads at a small size.
struct AcornShape: Shape {
    func path(in rect: CGRect) -> Path {
        func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x:rect.minX+x*rect.width,y:rect.minY+y*rect.height)
        }
        var path = Path()
        path.addRect(CGRect(origin:at(0.43,0),size:CGSize(width:0.14*rect.width,height:0.14*rect.height)))
        path.move(to:at(0,0.45))
        path.addCurve(to:at(1,0.45),control1:at(0,0.02),control2:at(1,0.02))
        path.closeSubpath()
        path.move(to:at(0.08,0.53))
        path.addLine(to:at(0.92,0.53))
        path.addCurve(to:at(0.5,1),control1:at(0.92,0.8),control2:at(0.68,0.93))
        path.addCurve(to:at(0.08,0.53),control1:at(0.32,0.93),control2:at(0.08,0.8))
        path.closeSubpath()
        return path
    }
}
