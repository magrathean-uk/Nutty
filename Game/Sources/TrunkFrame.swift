import Foundation
import simd

// The bent trunks as one frame needs them. How they grow is in TrunkLine.swift.

// MARK: In a frame

/// What the shaders are given of one line: 32 knots, two to a word.
struct KnotTable {
    var a = SIMD8<Int16>.zero, b = SIMD8<Int16>.zero, c = SIMD8<Int16>.zero, d = SIMD8<Int16>.zero
    var e = SIMD8<Int16>.zero, f = SIMD8<Int16>.zero, g = SIMD8<Int16>.zero, h = SIMD8<Int16>.zero
}

/// One tree as it stands in a frame: where its foot is and the piece of its line about the eye. Everything is
/// worked out from what the shaders get, so both always agree.
struct TrunkStand {
    typealias V = SIMD3<Float>
    let foot: V
    private let first: Float
    /// The four knots about each place from 1 to 29, side by side. Thousands of boxes ask in every picture, so they
    /// are made ready once, and a stand that is handed on takes only the address of them along.
    private let fours: [SIMD8<Float>]
    init(_ stem: SIMD4<Float>, _ table: KnotTable) {
        foot = V(stem.x,stem.y,stem.z)
        first = stem.w
        fours = withUnsafeBytes(of:table) {bytes in
            (0..<29).map {SIMD8<Float>(bytes.loadUnaligned(fromByteOffset:$0*MemoryLayout<TrunkLine.Knot>.size,as:SIMD8<Int16>.self))/TrunkLine.grain}
        }
    }
    /// The same turn as TrunkLine.turn, with its two cross products written out.
    private static func turn(_ tilt: SIMD2<Float>) -> simd_float3x3 {
        let n = 1/(1+tilt.x*tilt.x+tilt.y*tilt.y).squareRoot(), a = tilt.y*n, c = -tilt.x*n, k = 1/(1+n)
        return simd_float3x3(V(1-k*c*c,c,k*a*c),V(-c,1-k*(a*a+c*c),a),V(k*a*c,-a,1-k*a*a))
    }
    /// The four knots about a place between 1 and 30.
    private func knots(_ i: Int) -> (a: SIMD2<Float>, b: SIMD2<Float>, c: SIMD2<Float>, d: SIMD2<Float>) {
        let v = fours[i-1]
        return (SIMD2(v[0],v[1]),SIMD2(v[2],v[3]),SIMD2(v[4],v[5]),SIMD2(v[6],v[7]))
    }
    /// The same for a height in the wood.
    func at(_ y: Float) -> (place: SIMD2<Float>, tilt: SIMD2<Float>) {
        let x = min(29.999,max(1,(y-foot.y)/TrunkLine.step-first)), i = Int(x)
        let k = knots(i)
        return TrunkLine.spline(k.a,k.b,k.c,k.d,x-Float(i))
    }
    /// How far the line bends away in a metre, as a slope.
    func bending(_ y: Float) -> SIMD2<Float> {
        let x = min(29.999,max(1,(y-foot.y)/TrunkLine.step-first)), i = Int(x), u = x-Float(i)
        let k = knots(i), a = k.a-2*k.b+k.c, b = k.b-2*k.c+k.d
        return (a+(b-a)*u)/(TrunkLine.step*TrunkLine.step)
    }
    /// The middle of the trunk at a height of the wood, and its turn there.
    func stand(_ y: Float) -> (middle: V, turn: simd_float3x3) {
        let (place,tilt) = at(y)
        return (V(foot.x+place.x,y,foot.z+place.y),Self.turn(tilt))
    }
    /// Where a place of the straight tree really is.
    func grown(_ p: V) -> V {
        let (middle,turn) = stand(p.y)
        return middle+turn*V(p.x-foot.x,0,p.z-foot.z)
    }
    /// The whole neighbourhood of a height as one stiff piece, for a thing that does not bend.
    func stiff(_ y: Float) -> simd_float4x4 {
        let (middle,turn) = stand(y), shift = middle-turn*V(foot.x,y,foot.z)
        return simd_float4x4(SIMD4(turn.columns.0,0),SIMD4(turn.columns.1,0),SIMD4(turn.columns.2,0),SIMD4(shift,1))
    }
    /// `p` as a thing at this height of the straight tree sees it.
    func home(_ p: V, at y: Float) -> V {
        let (middle,turn) = stand(y)
        return turn.transpose*(p-middle)+V(foot.x,y,foot.z)
    }
    /// A box of the straight tree about its place on the grown one, large enough for the bend within it.
    func box(_ centre: V, _ half: V) -> (centre: V, half: V) {
        let (place,tilt) = at(centre.y), turn = Self.turn(tilt), arm = V(centre.x-foot.x,0,centre.z-foot.z)
        let (x,z) = (turn.columns.0,turn.columns.2)
        var wide = abs(x)*half.x+abs(z)*half.z
        wide += V(abs(tilt.x),1,abs(tilt.y))*half.y
        // No line bends further than this. What is far out goes up and down with it.
        let reach = simd_length(arm)+hypotf(half.x,half.z)
        let more = TrunkLine.kink*1.05*half.y*(0.5*half.y+reach)
        return (V(foot.x+place.x,centre.y,foot.z+place.y)+turn*arm,wide+V(repeating:more))
    }
}

extension ForestFrame {
    /// 1 is the tree the eye is on and 2 the other one. As in `Place.grow` of Common.h.
    func trunk(_ line: UInt32) -> TrunkStand {line == 2 ? TrunkStand(stems.1,knots.1) : TrunkStand(stems.0,knots.0)}
    /// The tree with its foot there. The one the eye is on always stands at the middle of everything.
    static func line(_ foot: SIMD3<Float>) -> UInt32 {foot == .zero ? 1 : 2}
    func trunk(at foot: SIMD3<Float>) -> TrunkStand {trunk(Self.line(foot))}

    /// The same frame in the straight space of the tree at the height of the squirrel. Its arms, its body and what
    /// they do to the bark were made there and are drawn there. Both lie on top of each other in the picture.
    var near: ForestFrame {
        var f = self
        func way(_ d: F4) -> F4 {
            let v = SIMD3(d.x,d.y,d.z)
            return F4(simd_dot(SIMD3(home.0.x,home.0.y,home.0.z),v),simd_dot(SIMD3(home.1.x,home.1.y,home.1.z),v),simd_dot(SIMD3(home.2.x,home.2.y,home.2.z),v),d.w)
        }
        func place(_ p: F4) -> F4 {
            var q = way(p)
            (q.x,q.y,q.z) = (q.x+home.0.w,q.y+home.1.w,q.z+home.2.w)
            return q
        }
        (f.eyeTime,f.focus) = (place(eyeTime),place(focus))
        (f.rightX,f.upY,f.look,f.light,f.zenith) = (way(rightX),way(upY),way(look),way(light),way(zenith))
        f.flame = F4(SIMD3(place(flame).x,place(flame).y,place(flame).z),flame.w)
        f.home = Self.straight
        return f
    }
    static let straight = (F4(1,0,0,0),F4(0,1,0,0),F4(0,0,1,0))

    /// Puts the trees where they grew and the camera with them. `own` and `other` are the lines of the tree the eye
    /// is on and of the other one, with the foot of that.
    ///
    /// The body goes with the trunk. The head does not: it takes only a part of each lean, so the trees round about
    /// tilt slowly and the trunk itself is seen to lean. That part looks a little ahead, up the way the trunk will go.
    mutating func grow(own: TrunkLine?, other: (line: TrunkLine?, foot: SIMD3<Float>), at height: Float, length: Float, still: Bool, flying: Bool) {
        typealias V = SIMD3<Float>
        let bottom = height-44
        if let line = other.line {
            let part = line.around(bottom-other.foot.y,beside:other.foot.y > 0 ? own : nil,lift:other.foot.y)
            (stems.1,knots.1) = (F4(other.foot,Float(part.first)),part.knots.withUnsafeBytes {$0.loadUnaligned(as:KnotTable.self)})
        }
        guard let own else {return}
        let part = own.around(bottom,beside:other.foot.y < 0 ? other.line : nil,lift:-other.foot.y)
        (stems.0,knots.0) = (F4(0,0,0,Float(part.first)),part.knots.withUnsafeBytes {$0.loadUnaligned(as:KnotTable.self)})
        let (place,tilt) = own.at(height), turn = TrunkLine.turn(tilt), back = turn.transpose
        let middle = V(place.x,height,place.y), shift = V(0,height,0)-back*middle
        func body(_ p: V) -> V {middle+turn*(p-V(0,height,0))}
        home = (F4(back.columns.0.x,back.columns.1.x,back.columns.2.x,shift.x),F4(back.columns.0.y,back.columns.1.y,back.columns.2.y,shift.y),
                F4(back.columns.0.z,back.columns.1.z,back.columns.2.z,shift.z))
        func ease(_ x: Float) -> Float {let v = min(1,max(0,x));return v*v*(3-2*v)}
        let calm = ease((height-Crossing.highest)/5)*ease((length-height)/5)
        let way = (own.at(height+Self.ahead).place-own.at(height-Self.behind).place)/(Self.ahead+Self.behind)
        let head = TrunkLine.turn(way*((still ? Self.share/3 : Self.share)*calm))
        func xyz(_ p: F4) -> V {V(p.x,p.y,p.z)}
        let eye = xyz(eyeTime), pivot = eye+(xyz(clear)-eye)*clear.w
        eyeTime = F4(body(pivot)+head*(eye-pivot),eyeTime.w)
        (rightX,upY,look) = (F4(head*xyz(rightX),rightX.w),F4(head*xyz(upY),upY.w),F4(head*xyz(look),look.w))
        clear = F4(body(xyz(clear)),clear.w)
        guard !flying else {return}
        // The sun's map moves by whole points, now to both sides as well.
        let light = xyz(light), a = simd_normalize(simd_cross(V(0,1,0),light)), b = simd_cross(light,a)
        let point = 2*ClipVolume.sunReach*ClipVolume.sunPull/(1+ClipVolume.sunPull)/Renderer.shadowEdge
        let middleOfMap = body(V(0,height+1.17,0))
        func whole(_ x: Float) -> Float {(x/point).rounded()*point}
        focus = F4(a*whole(simd_dot(middleOfMap,a))+b*whole(simd_dot(middleOfMap,b))+light*simd_dot(middleOfMap,light),focus.w)
    }
    /// How much of the lean of the trunk the head takes, and the metres of trunk that it goes by.
    static let share: Float = 0.26, ahead: Float = 6, behind: Float = 2
}
