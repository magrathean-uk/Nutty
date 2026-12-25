import MetalKit
import simd

/// A common carder bee at bramble blossom, low on the way. Like the robin it is a picture only: where the
/// blossom grows follows from the tree, and where the bee is from the clock.
enum Bee {
    typealias V = SIMD3<Float>
    private static let up = V(0,1,0)
    private static func ease(_ a: Float, _ b: Float, _ x: Float) -> Float {RobinBody.ease(a,b,x)}

    struct Blossom {
        /// The middle of the flower, the way it looks and the way its shoot runs.
        var place, face: V
        var size: Float
    }
    /// One bramble shoot on the bark. Points of the stem have the radius in w.
    struct Spray {
        var stem: [SIMD4<Float>] = []
        var blossoms: [Blossom] = []
        var leaves: [(foot: V, along: V, face: V, long: Float)] = []
        var height: Float = 0, angle: Float = 0
        var seed: UInt32 = 0
    }

    /// Where on this tree a shoot has room: beside the way, clear of limbs and finds.
    static func spray(_ grove: Grove) -> Spray? {
        let bark = grove.bark, course = bark.course
        guard course.top == .broken, course.ground < 1 || Robin.draw(course.seed,801) < 0.5 else {return nil}
        for k in 0..<60 {
            let first = course.ground < 1, hand: Float = Robin.draw(course.seed,810+k) < 0.5 ? -1 : 1
            // On the first tree the squirrel starts at the angle 0 and is still slow here.
            let angle = first ? hand*(0.46+0.16*Robin.draw(course.seed,900+k)) : (Robin.draw(course.seed,900+k)-0.5)*2 * .pi
            let height = first ? 1.7+1.5*Robin.draw(course.seed,1000+k) : 4+2.5*Robin.draw(course.seed,1000+k)
            let free = course.boughs.allSatisfy {Life.gap($0,angle,height+0.15) > 0.42}
                && course.finds.allSatisfy {hypotf(Climb.wrap($0.angle-angle)*Course.radius,$0.height-height-0.15) > 0.20}
            if free {return grow(bark,angle,height,course.seed &+ 77)}
        }
        return nil
    }

    private static func grow(_ bark: Bark, _ angle: Float, _ height: Float, _ seed: UInt32) -> Spray {
        var spray = Spray(height:height+0.16,angle:angle,seed:seed)
        func draw(_ k: Int) -> Float {Robin.draw(seed,k)}
        func on(_ a: Float, _ y: Float, _ off: Float) -> V {Course.radial(a)*(bark.radius(a,y)+off)+V(0,y,0)}
        // It scrambles up a furrow and stands off a little where it flowers.
        let steps = 34, long: Float = 0.38
        for i in 0...steps {
            let t = Float(i)/Float(steps), y = height+long*t
            let a = angle+(0.035*sin(t*7+draw(1)*6)+0.018*sin(t*17))/Course.radius
            spray.stem.append(SIMD4(on(a,y,0.003+0.016*ease(0.05,0.9,t)+0.006*sin(t*9)),0.0021*(1-0.6*t)))
        }
        func stem(_ t: Float) -> V {let p = spray.stem[min(steps,Int(t*Float(steps)))];return V(p.x,p.y,p.z)}
        for k in 0..<5 {
            let t = 0.52+0.12*Float(k)+0.03*draw(20+k), side: Float = k%2 == 0 ? 1 : -1, from = stem(min(1,t))
            let radial = Course.radial(angle), across = Course.tangent(angle)
            let reach: Float = 0.020+0.014*draw(30+k)
            let out: V = across*side+radial*0.75+up*0.35, place: V = from+out*reach
            let aside: Float = side*(0.20+0.3*draw(40+k)), high: Float = 0.55*draw(50+k)-0.10
            let face: V = simd_normalize(radial*0.75+across*aside+up*high)
            spray.blossoms.append(Blossom(place:place,face:face,size:0.0125+0.0025*draw(60+k)))
        }
        for k in 0..<6 {
            let t = 0.06+0.15*Float(k), side: Float = k%2 == 0 ? -1 : 1, foot = stem(t), radial = Course.radial(angle), across = Course.tangent(angle)
            let high: Float = 0.15+0.5*draw(70+k), off: Float = 0.18+0.35*draw(80+k)
            let along: V = simd_normalize(across*side+up*high+radial*off), lift: Float = 0.25*draw(90+k)
            spray.leaves.append((foot,along,simd_normalize(radial+up*lift-across*(side*0.25)),0.034+0.013*draw(100+k)))
        }
        return spray
    }

    /// Whether one is about. Not in the rain, the dusk or among turned leaves.
    static func flies(climbed: Float, wood: UInt32, autumn: Float) -> Bool {
        let air = Weather.at(metres:climbed,seed:wood)
        return autumn == 0 && air.rain == 0 && air.wet < 0.2 && Daylight(hour:Daylight.hour(metres:climbed)).skylight.w < 0.15
    }

    struct Pose {
        var body = simd_float4x4(1)
        /// Half the arc of the stroke of its wings, in radians. 0 lays them over its back.
        var stroke: Float = 0
    }
    /// It works at a flower for a few seconds, lifts clear, swings over and corrects itself before it lands.
    /// `near` is how close something heavy has come, 0...1: then it hangs in the air off the bark.
    static func pose(_ t: Float, _ spray: Spray, near: Float) -> Pose {
        let count = spray.blossoms.count, cycle: Float = 4.6, k = Int(t/cycle), u = t-Float(k)*cycle
        func number(_ k: Int) -> Int {(k*2+Int(Robin.draw(spray.seed,300+k/3)*Float(count)))%count}
        let a = spray.blossoms[number(k)], b = spray.blossoms[number(k+1)], stay: Float = 2.7+0.7*Robin.draw(spray.seed,500+k), fly = cycle-stay
        let radial = Course.radial(spray.angle)
        func seat(_ one: Blossom, _ k: Int, _ u: Float) -> (V,simd_quatf) {
            // Round the stamens it goes in short turns.
            var turn: Float = Robin.draw(spray.seed,700+k)*6+0.55*sin(u*1.7)
            turn += 0.4*(ease(0.9,1.2,u)+ease(2.0,2.25,u))
            var side = simd_normalize(simd_cross(one.face,up))
            side = simd_quatf(angle:turn,axis:one.face).act(side)
            let ahead = simd_cross(side,one.face)
            return (one.place+one.face*0.0068-ahead*0.0025,simd_quatf(simd_float3x3(side,one.face,ahead)))
        }
        var (place,frame) = seat(a,k,u)
        var out = Pose(), air = ease(stay-0.10,stay+0.10,u)*(1-ease(cycle-0.10,cycle,u))
        if u > stay-0.1 {
            let s = min(1,max(0,(u-stay)/fly)), (goal,landed) = seat(b,k+1,0), q = s*s*(3-2*s)
            var p = place+(goal-place)*q
            // Out from the bark in a bow, with small swings that die away as it comes in.
            let bow = sin(.pi*s), free = bow*(0.6+0.4*bow)
            p += radial*(0.075*free)+up*(0.030*free)
            let x: Float = sin(u*7.3)+0.5*sin(u*17.1), y: Float = 0.8*sin(u*9.7+1)+0.5*sin(u*21.3), z: Float = 0.6*sin(u*8.1+2)
            let wander = V(x,y,z)
            p += wander*(0.009*free)
            let way = goal-place, level = simd_normalize(V(way.x,0,way.z)-radial*0.02+Course.tangent(spray.angle)*0.0004)
            let right = simd_normalize(simd_cross(up,level))
            var flight = simd_quatf(simd_float3x3(right,simd_cross(level,right),level))
            flight = flight*simd_quatf(angle:-0.35-0.12*y,axis:V(1,0,0))
            flight = flight*simd_quatf(angle:-0.22*x*free,axis:V(0,0,1))
            frame = simd_slerp(simd_slerp(frame,flight,ease(0,0.22,s)),landed,ease(0.78,1,s))
            place = p
        }
        if near > 0 {
            let bob: Float = 0.02*near*sin(t*6.1), sway: Float = 0.012*near*sin(t*4.7)
            place += radial*(0.11*near)+up*bob+Course.tangent(spray.angle)*sway
            air = max(air,ease(0,0.15,near))
        }
        out.body = simd_float4x4(frame)
        out.body.columns.3 = SIMD4(place,1)
        out.stroke = air*1.05
        return out
    }

    // MARK: Shape

    /// Its body, 12 mm from brow to tail: z ahead, y up. Hair is packed as the robin's barbs are.
    struct Body {
        var mesh = OakMesh(), strands: [UInt32] = [], clumps: [RobinBody.Clump] = []
        private var random = CanopySeed(seed:4_417)
        private static let balls: [(c: V, r: V)] = [([0,0.1,4.5],[1.95,1.75,1.35]),([0,0.5,1.0],[2.75,2.55,2.75]),([0,-0.1,-4.3],[3.05,2.75,4.1])]

        init() {
            func add(_ p: V, _ n: V, _ kind: Float, _ c: V, _ u: Float = 0, _ v: Float = 0) {
                var one = OakVertex(p*0.001,n,SIMD2(0,Float(RobinBody.colour(c))),occlusion:0.85,aux:SIMD2(u,v))
                one.position.w = kind
                mesh.vertices.append(one)
            }
            func ball(_ c: V, _ r: V, kind: Float, _ colour: (V) -> V) {
                let base = UInt32(mesh.vertices.count), rings = 12, sides = 18
                for j in 0...rings {for k in 0...sides {
                    let a = Float.pi*Float(j)/Float(rings), b = 2 * .pi*Float(k)/Float(sides), q = V(sin(a)*cos(b),sin(a)*sin(b),cos(a)), n = simd_normalize(q/r)
                    add(c+q*r,n,kind,colour(q))
                }}
                for j in 0..<rings {for k in 0..<sides {
                    let a = base+UInt32(j*(sides+1)+k), b = a+1, c = a+UInt32(sides+1), d = c+1
                    mesh.indices += [a,b,d,a,d,c]
                }}
            }
            for (i,one) in Self.balls.enumerated() {ball(one.c,one.r*0.92,kind:20) {q in i == 2 ? V(38,30,24) : V(46,34,24)}}
            for side: Float in [-1,1] {ball(V(1.55*side,0.25,4.7),V(0.55,1.15,0.75),kind:23) {_ in V(16,12,11)}}
            func rod(_ line: [V], _ from: Float, _ to: Float) {
                let base = UInt32(mesh.vertices.count), sides = 6
                for (i,p) in line.enumerated() {
                    let t = simd_normalize(line[min(line.count-1,i+1)]-line[max(0,i-1)]), s = simd_normalize(simd_cross(t,V(0.2,1,0.1))), o = simd_cross(t,s)
                    let r = from+(to-from)*Float(i)/Float(line.count-1)
                    for k in 0...sides {let a = 2 * .pi*Float(k)/Float(sides), n = s*cos(a)+o*sin(a);add(p+n*r,n,25,V(26,20,17),Float(k)/Float(sides),Float(i))}
                }
                for i in 0..<line.count-1 {for k in 0..<sides {
                    let a = base+UInt32(i*(sides+1)+k), b = a+1, c = a+UInt32(sides+1), d = c+1
                    mesh.indices += [a,b,d,a,d,c]
                }}
            }
            for side: Float in [-1,1] {
                for (z,reach) in [(Float(2.4),Float(2.6)),(0.8,0.4),(-0.8,-3.0)] {
                    rod([V(1.0*side,-1.4,z),V(3.0*side,-1.7,z+reach*0.35),V(4.0*side,-3.3,z+reach*0.7),V(4.4*side,-5.2,z+reach),V(4.7*side,-5.8,z+reach*1.25)],reach < 0 ? 0.42 : 0.30,0.11)
                }
                rod([V(0.55*side,0.7,5.6),V(1.0*side,1.7,6.8),V(1.7*side,1.3,8.2),V(2.1*side,0.7,9.3)],0.15,0.13)
            }
            hair()
        }

        private mutating func hair() {
            func between(_ a: Float, _ b: Float) -> Float {a+(b-a)*random.next()}
            for (i,one) in Self.balls.enumerated() {
                let rows = [6,34,34][i]
                for clump in 0..<rows {
                    // Spread evenly over the ball, a bunch at a time.
                    let y = 1-2*(Float(clump)+0.5)/Float(rows), a = Float(clump)*2.39996, r = (1-y*y).squareRoot(), way = V(r*cos(a),y,r*sin(a))
                    var middle = V.zero, facing = V.zero
                    for _ in 0..<RobinBody.clump {
                        let wide: Float = i == 0 ? 0.8 : 0.36, stray = V(between(-1,1),between(-1,1),between(-1,1))
                        let q: V = simd_normalize(way+stray*wide), n = simd_normalize(q/one.r)
                        let root = one.c+q*one.r*0.9, back = V(0,0,-1), long: Float = i == 1 ? between(1.2,1.9) : i == 0 ? between(0.6,1.0) : between(0.7,1.3)
                        let lay: Float = i == 2 ? 0.95 : 0.35, loose = V(between(-1,1),between(-1,1),between(-1,1))*0.22
                        let tip: V = simd_normalize(n+back*lay+loose)*long
                        let own = random.next()
                        var c = V(188,112,44)
                        if i == 0 {c = V(170,132,84)}
                        if i == 1 && q.y < -0.25 {c = V(196,168,120)}
                        if i == 2 {
                            // Rings of black and straw colour, ginger again at the tail.
                            let band = sin((root.z+0.3)*3.6)
                            c = root.z < -7 ? V(172,108,52) : band > 0.05 ? V(176,142,92) : V(82,62,44)
                        }
                        let far = c*(0.86+0.28*own), near = c*0.55
                        func whole(_ v: V, _ reach: Float) -> SIMD3<Int16> {SIMD3<Int16>(simd_clamp(v*(0.001/reach*32767),V(repeating:-32767),V(repeating:32767)))}
                        let m = n/(abs(n.x)+abs(n.y)+abs(n.z))
                        var e = SIMD2(m.x,m.y)
                        if m.z < 0 {e = SIMD2((1-abs(m.y))*(m.x < 0 ? -1 : 1),(1-abs(m.x))*(m.y < 0 ? -1 : 1))}
                        let bones = UInt32(100) << 15 | UInt32((own*255).rounded()) << 22
                        strands += RobinBody.Strand(root:whole(root,RobinBody.rootReach),tip:whole(tip,RobinBody.tipReach),normal:SIMD2<Int8>(e*127),
                                                    width:UInt16(0.062/2*65535),bones:bones,near:RobinBody.colour(near),far:RobinBody.colour(far)).words
                        middle += root
                        facing += n
                    }
                    let count = Float(RobinBody.clump)
                    clumps.append(RobinBody.Clump(place:middle/count*0.001,way:facing/count,width:0.000062,bones:0))
                }
            }
        }
    }

    /// Stem, leaves and flowers in one mesh. Kinds: 30 stem, 31 leaf, 32 petal, 33 the heart of a flower.
    static func mesh(_ spray: Spray) -> OakMesh {
        var mesh = OakMesh()
        func add(_ p: V, _ n: V, _ kind: Float, _ u: Float, _ v: Float, _ own: Float, _ open: Float = 1) {
            var one = OakVertex(p,n,SIMD2(u,v),occlusion:open,aux:SIMD2(own,0))
            one.position.w = kind
            mesh.vertices.append(one)
        }
        func tube(_ line: [SIMD4<Float>], sides: Int = 7) {
            let base = UInt32(mesh.vertices.count)
            func at(_ i: Int) -> V {V(line[i].x,line[i].y,line[i].z)}
            for i in line.indices {
                let t = simd_normalize(at(min(line.count-1,i+1))-at(max(0,i-1))), s = simd_normalize(simd_cross(t,V(0.31,0.2,0.93))), o = simd_cross(t,s)
                for k in 0...sides {let a = 2 * .pi*Float(k)/Float(sides), n = s*cos(a)+o*sin(a);add(at(i)+n*line[i].w,n,30,Float(k)/Float(sides),Float(i)/Float(line.count-1),0.5)}
            }
            for i in 0..<line.count-1 {for k in 0..<sides {
                let a = base+UInt32(i*(sides+1)+k), b = a+1, c = a+UInt32(sides+1), d = c+1
                mesh.indices += [a,b,d,a,d,c]
            }}
        }
        /// A blade: `width(t)` is half of it, `bend` lifts and folds it.
        func blade(_ foot: V, _ along: V, _ face: V, long: Float, kind: Float, own: Float, rows: Int, wide: Int, width: (Float) -> Float, bend: (Float,Float) -> Float) {
            let base = UInt32(mesh.vertices.count), f = simd_normalize(face-along*simd_dot(face,along)), side = simd_cross(f,along)
            func point(_ t: Float, _ s: Float) -> V {
                let x: Float = s*width(t)*long, y: Float = bend(t,s)*long
                return foot+along*(long*t)+side*x+f*y
            }
            for j in 0...rows {for k in 0...wide {
                let t = Float(j)/Float(rows), s = Float(k)/Float(wide)*2-1, e: Float = 0.02
                let n = simd_normalize(simd_cross(point(t,s+e)-point(t,s-e)+side*1e-6,point(t+e,s)-point(t-e,s)))
                add(point(t,s),simd_dot(n,f) < 0 ? -n : n,kind,s,t,own)
            }}
            for j in 0..<rows {for k in 0..<wide {
                let a = base+UInt32(j*(wide+1)+k), b = a+1, c = a+UInt32(wide+1), d = c+1
                mesh.indices += [a,b,d,a,d,c]
            }}
        }
        tube(spray.stem)
        // Prickles, bent down the stem.
        for k in 0..<16 {
            let s = spray.stem[1+k*2], q = spray.stem[2+k*2], foot = V(s.x,s.y,s.z), way = simd_normalize(V(q.x,q.y,q.z)-foot)
            let a: Float = 2.4*Float(k)+Robin.draw(spray.seed,1300+k), x = simd_normalize(simd_cross(way,V(0.31,0.2,0.93))), out: V = x*cos(a)+simd_cross(way,x)*sin(a)
            let root: V = foot+out*(s.w*0.7), bent: V = out-way*0.55
            tube([SIMD4(root,0.0009),SIMD4(root+out*0.0014,0.00045),SIMD4(root+out*0.0018+bent*0.0014,0.00005)],sides:5)
        }
        for (i,leaf) in spray.leaves.enumerated() {
            // Three leaflets on a stalk, the middle one the largest.
            let f = simd_normalize(leaf.face-leaf.along*simd_dot(leaf.face,leaf.along)), side = simd_cross(f,leaf.along), joint = leaf.foot+leaf.along*(leaf.long*0.42)
            tube([SIMD4(leaf.foot,0.0009),SIMD4(leaf.foot+leaf.along*(leaf.long*0.2)+f*0.002,0.0007),SIMD4(joint,0.0006)],sides:5)
            for (turn,size) in [(Float(0),Float(1)),(1.05,0.78),(-1.05,0.74)] {
                let way = simd_normalize(leaf.along*cos(turn)+side*sin(turn)-f*0.12), own = Robin.draw(spray.seed,1200+i*3+Int(turn*2)+4)
                blade(joint+way*0.002,way,f,long:leaf.long*size,kind:31,own:own,rows:14,wide:8,width:{t in
                    // Egg-shaped with a point, and teeth along the rim.
                    // The shader cuts the teeth out of the rim.
                    let t = min(1,max(0,t)), egg: Float = pow(max(0,sin(.pi*pow(t,0.72))),0.85)
                    return 0.02+0.42*egg*(1-0.25*t)
                },bend:{t,s in
                    let fold: Float = 0.10*abs(s)-0.20*t*t, wave: Float = 0.018*sin(t*22)*abs(s)
                    return fold+wave+0.03*sin(own*9+t*5)*s
                })
            }
        }
        for (i,one) in spray.blossoms.enumerated() {
            let side = simd_normalize(simd_cross(one.face,up)), top = simd_cross(side,one.face), turn = Robin.draw(spray.seed,1400+i)
            // The stalk goes back to the stem.
            let near = spray.stem.min {simd_distance(V($0.x,$0.y,$0.z),one.place) < simd_distance(V($1.x,$1.y,$1.z),one.place)}!
            let from = V(near.x,near.y,near.z), mid = (from+one.place)*0.5-one.face*0.003
            tube([SIMD4(from,0.0010),SIMD4(mid,0.0008),SIMD4(one.place-one.face*0.002,0.0010)],sides:5)
            for k in 0..<5 {
                let a: Float = 2 * .pi*(Float(k)+turn)/5+0.12*(Robin.draw(spray.seed,1500+i*5+k)-0.5), own = Robin.draw(spray.seed,1600+i*5+k)
                let way: V = simd_normalize(side*cos(a)+top*sin(a)+one.face*(0.12+0.16*own))
                blade(one.place+way*0.0016,way,one.face,long:one.size*(0.92+0.16*own),kind:32,own:own,rows:16,wide:12,width:{t in
                    // Narrow at its foot, so that the green shows between them.
                    let t = min(1,max(0,t))
                    let round: Float = sin(.pi*pow(t*0.93+0.02,1.55))
                    return 0.05+(0.31+0.07*own)*pow(max(0,round),0.80)
                },bend:{t,s in
                    let cup: Float = 0.40*t*(1-t)-0.16*t*t*(own-0.2)+0.05*s*s
                    let crumple: Float = 0.050*sin(t*9+own*20)*s+0.030*sin(s*8+t*5+own*31)*t+0.016*sin(s*17-t*11+own*47)*t
                    return cup+crumple
                })
            }
            // Many stamens round a green heart.
            for k in 0..<90 {
                let r = 0.35+0.65*Robin.draw(spray.seed,1800+i*100+k), a = Float(k)*2.39996, ring: V = side*cos(a)+top*sin(a)
                let way: V = simd_normalize(one.face+ring*(1.05*r)), foot: V = one.place+ring*(0.0012*r), long: Float = 0.0066*(0.7+0.3*r), wide: Float = 0.00012
                let across = simd_normalize(simd_cross(way,V(0.3,0.8,0.5))), base = UInt32(mesh.vertices.count)
                for (t,w) in [(Float(0),Float(1)),(0.86,0.9),(0.86,3.4),(1,3.0)] {
                    add(foot+way*(long*t)-across*(wide*w),way,33,0,t,r)
                    add(foot+way*(long*t)+across*(wide*w),way,33,1,t,r)
                }
                for q: UInt32 in [0,4] {mesh.indices += [base+q,base+q+1,base+q+3,base+q,base+q+3,base+q+2]}
            }
        }
        return mesh
    }
}
