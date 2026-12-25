import Foundation
import simd

// Sculpts a pine marten into Assets/Marten.bin with the shapes, nets and hair of SquirrelBake.swift.
// Run Tools/marten-bake.sh after any change here or in Sources/MartenRig.swift.
// All of it is at half size. One never comes closer to it than a metre, so its hairs are fewer and
// thicker than the squirrel's.

typealias MRig = MartenRig

enum Marten {
    // MARK: The head (millimetres)

    /// Across an ear, along it from the root, and out of its hollow.
    static func inEar(_ p: V, _ s: Float) -> V {
        let root = MRig.earRoot(s), way = unit(MRig.earTip(s)-root), lean = V(s*0.40,0,0.92)
        let front = unit(lean-way*simd_dot(lean,way)), q = p-root
        return V(simd_dot(q,simd_cross(way,front)),simd_dot(q,way),simd_dot(q,front))
    }
    static let earLong: Float = simd_distance(MRig.earRoot(1),MRig.earTip(1))
    /// Below one inside the outline: broad and round, wider than a cat's.
    static func earRound(_ q: V) -> Float {
        let y = (q.y-earLong*0.46)/(earLong*0.54), x = q.x/8.3
        return (x*x+y*y).squareRoot()
    }
    static func ear(_ p: V, _ s: Float) -> Float {
        let q = inEar(p,s)
        let sheet = abs(q.z-0.052*q.x*q.x+1.8)*0.85-mix(1.5,0.9,ramp(2,14,q.y))
        return smax(sheet,max((earRound(q)-1)*8.0,-3-q.y),1.0)
    }
    static func skull(_ p: V) -> Float {
        var d = ellipsoid(p,V(0,0.6,-11),V(12.2,9.6,14))
        d = smin(d,ellipsoid(p,V(0,-1.2,0),V(8.6,7.6,11)),6)
        // The muzzle is short and wedge-shaped, with a flat bridge.
        d = smin(d,cone(p,V(0,-2.6,4),V(0,-4.9,14.2),5.8,3.5),5)
        for s: Float in [-1,1] {
            d = smin(d,ellipsoid(p,V(s*7.8,-3.8,-6),V(6.2,6.6,9)),5)
            d = smin(d,ellipsoid(p,V(s*2.5,-6.5,11.8),V(3.1,2.7,4.6)),3)
        }
        return smin(d,cone(p,V(0,-8.4,-5),V(0,-9.3,10.2),5.0,2.3),4)
    }
    static func inEye(_ p: V, _ s: Float) -> V {
        let g = MRig.gaze(s), up = unit(V(0,1,0)-g*g.y), side = simd_cross(up,g), d = p-MRig.eye(s)
        return V(simd_dot(d,side),simd_dot(d,up),simd_dot(d,g))
    }
    static func opening(_ q: V) -> Float {((q.x/2.5)*(q.x/2.5)+(q.y/2.2)*(q.y/2.2)).squareRoot()}
    static func mouth(_ p: V) -> Float {
        let q = V(abs(p.x),p.y,p.z)
        return min(cone(q,V(0,-6.6,17.8),V(1.9,-8.5,14.8),0,0),cone(q,V(1.9,-8.5,14.8),V(5.2,-7.8,6.5),0,0))
    }
    static func head(_ p: V) -> Float {
        var d = skull(p)
        for s: Float in [-1,1] {
            d = smin(d,simd_distance(p,MRig.eye(s))-MRig.eyeRadius-0.5,3)
            d = smin(d,ear(p,s),2.6)
            let q = inEye(p,s)
            d = smax(d,-max((opening(q)-1)*2.2,0.2-q.z),0.4)
            d = max(d,-(simd_length(q)-MRig.eyeRadius*0.98))
        }
        return smax(d,-(mouth(p)-0.25),0.6)
    }
    static func nose(_ p: V) -> Float {
        let q = V(abs(p.x),p.y,p.z)
        var d = ellipsoid(p,V(0,-3.9,16.8),V(2.5,1.5,1.8))
        d = smin(d,ellipsoid(q,V(1.6,-4.7,16.7),V(1.3,1.2,1.7)),1.2)
        d = smin(d,cone(p,V(0,-5.0,17.4),V(0,-7.0,16.6),0.9,0.6),0.9)
        return smax(d,-cone(q,V(1.2,-4.8,19),V(2.2,-4.5,17),0.6,0.35),0.4)
    }

    static let dark = rgb(66,42,28), brown = rgb(112,72,46), root = rgb(128,104,82)
    static let bib = rgb(236,206,142), bibRoot = rgb(206,182,134), pale = rgb(222,200,160)

    /// Its coat is the brown of dark chocolate, where a squirrel's is russet.
    static func umber(_ c: V) -> V {c*V(0.86,0.98,1.10)}

    /// 1 on the bib. It runs from the chin between the forelegs, with a ragged edge that is each animal's own.
    static func bibbed(_ p: V, _ n: V) -> Float {
        let ragged = noise(p*70)*0.0050+noise(p*190)*0.0026+noise(p*1900)*0.0030
        let half = mix(0.0115,0.0205,ramp(0.034,0.074,p.y)), low = ramp(0.020,0.036,p.y+ragged*1.6)
        return ramp(0.0030,-0.0030,abs(p.x)-half+ragged)*ramp(0.42,-0.02,n.z+noise(p*130)*0.16+noise(p*1700)*0.14)*low
    }
    static func headCoat(_ p: V, _ n: V) -> Coat? {
        let s: Float = p.x < 0 ? -1 : 1, e = inEye(p,s), k = opening(e)
        if e.z > 0 && k < 1.12 {return nil}
        if mouth(p) < 0.32 && p.z > 5 {return nil}
        if nose(p) < 0.10 {return nil}
        let q = inEar(p,s)
        if q.y > 1 && ear(p,s) < 0.5 && skull(p) > 1.2 {
            let way = unit(MRig.earTip(s)-MRig.earRoot(s)), inside = simd_dot(n,V(s*0.40,0,0.92)) > 0.15
            // A broad pale rim, and pale hair inside.
            let edge = ramp(0.78,0.94,earRound(q)+noise(p*0.7)*0.05)
            let end = inside ? mix(rgb(128,102,78),pale,edge) : mix(rgb(84,58,42),pale,edge)
            return Coat(root:mix(rgb(86,64,48),rgb(190,168,132),edge),end:end,length:inside ? 0.0024 : 0.0019,flow:way+V(n.x,0,n.z)*0.3,lift:0.3,
                        width:0.00016,thick:2.0,lock:0.002,hold:0.4,stray:0.18,dark:0.05,pale:0.04,light:pale)
        }
        var flow = unit(unit(p-V(0,-4,22),V(0,0,-1))+V(0,0,-0.6))
        flow = unit(flow+V(noise(p*0.2),noise(p*0.2+V(3,1,2)),noise(p*0.2+V(5,9,4)))*0.2)
        let fore = ramp(1,14,p.z)
        // Darkest down the bridge and round the eyes, greyer on the cheeks.
        var end = mix(rgb(118,78,52),rgb(92,62,44),fore)
        end = mix(end,rgb(138,98,68),ramp(6,12,abs(p.x))*(1-fore)*0.7)
        if e.z > -1 {end = mix(end,rgb(62,42,32),ramp(2.2,1.2,k)*0.7)}
        var base = mix(root,rgb(84,62,48),fore)
        let ragged = noise(p*0.35)*1.4+noise(p*0.9)*0.8+noise(p*3)*1.2
        let under = ramp(-6.4,-10.5,p.y+ragged+ramp(5,11,abs(p.x))*0.6-0.10*(p.z-4)*ramp(4,14,p.z))
        end = mix(end,bib,under);base = mix(base,bibRoot,under)
        var length = mix(0.0074,0.0026,ramp(-4,15,p.z))
        length = mix(length,0.0080,under*(1-fore))
        if e.z > -1.5 {length = mix(length,0.0016,ramp(2.4,1.2,k))}
        end *= 1+(noise(p*0.33)*0.6+noise(p*0.8)*0.4)*0.14
        (base,end) = (mix(umber(base),base,under),mix(umber(end),end,under))
        return Coat(root:base,end:end,length:length,flow:flow,lift:0.26,width:mix(0.00020,0.00015,fore),thick:2.3,lock:0.0022,hold:0.42,stray:0.16,
                    dark:0.2*(1-under),pale:0.12*(1-under),light:rgb(150,122,94))
    }

    // MARK: The body (metres)

    static func trunk(_ p: V) -> Float {
        let path: [(V,Float)] = [(V(0,-0.086,0.029),0.0120),(V(0,-0.062,0.0305),0.0185),(V(0,-0.022,0.0325),0.0172),(V(0,0.016,0.0320),0.0170),
                                 (V(0,0.044,0.0305),0.0178),(V(0,0.070,0.0330),0.0142),(V(0,0.098,0.0385),0.0126)]
        let q = V(p.x*1.05,p.y,p.z)
        var d = Float.infinity
        for i in 1..<path.count {d = smin(d,cone(q,path[i-1].0,path[i].0,path[i-1].1,path[i].1),0.010)}
        for s: Float in [-1,1] {
            d = smin(d,ellipsoid(p,V(s*0.0135,0.041,0.031),V(0.0100,0.0170,0.0140)),0.008)
            d = smin(d,ellipsoid(p,V(s*0.0135,-0.064,0.031),V(0.0110,0.0200,0.0145)),0.009)
        }
        return d
    }
    static func armJoints(_ s: Float) -> [V] {[MRig.shoulder(s),MRig.elbow(s),MRig.wrist(s)]}
    static func legJoints(_ s: Float) -> [V] {[MRig.hip(s),MRig.knee(s),MRig.ankle(s),MRig.ball(s)]}
    static func arm(_ p: V, _ s: Float) -> Float {
        let j = armJoints(s), fore = unit(j[2]-j[1])
        var d = cone(p,j[0],j[1],0.0098,0.0080)
        d = smin(d,cone(p,j[1],j[1]+fore*0.014,0.0080,0.0072),0.004)
        return smin(d,cone(p,j[1]+fore*0.012,j[2],0.0072,0.0054),0.004)
    }
    static func leg(_ p: V, _ s: Float) -> Float {
        let j = legJoints(s), shin = unit(j[2]-j[1])
        var d = cone(p,j[0],j[1],0.0140,0.0100)
        d = smin(d,ellipsoid(p,mix(j[0],j[1],0.5)+V(0,-0.006,0),V(0.0120,0.0165,0.0120)),0.009)
        d = smin(d,cone(p,j[1],j[1]+shin*0.018,0.0098,0.0086),0.007)
        d = smin(d,cone(p,j[1]+shin*0.014,j[2],0.0084,0.0058),0.005)
        return smin(d,cone(p,j[2],j[3],0.0058,0.0058),0.003)
    }
    static func body(_ p: V) -> Float {
        let s: Float = p.x < 0 ? -1 : 1
        return smin(smin(trunk(p),arm(p,s),0.016),leg(p,s),0.015)
    }
    static func limb(_ p: V) -> (front: Bool, at: Float, share: Float, near: Float) {
        let s: Float = p.x < 0 ? -1 : 1, front = arm(p,s) < leg(p,s), near = front ? arm(p,s) : leg(p,s)
        let at = along(p,front ? armJoints(s) : legJoints(s)).at
        return (front,at,ramp(0.004,-0.004,near-trunk(p))*ramp(0.10,0.60,at),near)
    }
    static func trunkSkin(_ p: V) -> Skin {share(p.y,[-0.065,-0.0215,0.026,0.068,0.104],Rig.pelvis)}
    static func wristSkin(_ p: V, _ s: Float, _ first: Int) -> Skin {
        Skin(a:first+1,b:first+2,w:ramp(1.80,2.42,along(p,armJoints(s)+[MRig.palm(s)]).at))
    }
    static func skin(_ p: V) -> Skin {
        let l = limb(p), i = p.x < 0 ? 0 : 1, first = (l.front ? Rig.arms : Rig.legs)+i*3, s: Float = p.x < 0 ? -1 : 1
        let own = ramp(-0.018,0.009,trunk(p)-l.near)*ramp(-0.10,0.75,l.at), from = l.front ? Rig.chest : Rig.pelvis
        if own < 0.02 {
            var trunk = trunkSkin(p)
            let close = ramp(-0.042,-0.018,Marten.trunk(p)-l.near)*ramp(-0.10,0,l.at+0.05)*(l.front ? ramp(0.074,0.054,p.y) : 1)
            if trunk.a == from {trunk.w *= 1-close} else if trunk.b == from {trunk.w = mix(trunk.w,1,close)}
            return trunk
        }
        if own < 0.98 {return Skin(a:from,b:first,w:own)}
        return l.front && l.at > 1.5 ? wristSkin(p,s,first) : share(l.at,l.front ? [0.74,1.26] : [0.74,1.26,2.0],first)
    }
    static func coat(_ p: V, _ n: V) -> Coat? {
        let l = limb(p), s: Float = p.x < 0 ? -1 : 1, back = ramp(-0.3,0.8,n.z)
        let mottle = noise(p*80)*0.6+noise(p*210)*0.4
        var end = mix(rgb(126,88,60),brown,back)*(1+mottle*0.16)
        end = mix(end,rgb(84,54,36),ramp(0.012,0.001,abs(p.x)+noise(p*110)*0.004)*back*0.5)
        let light = bibbed(p,n)*(1-ramp(0.25,0.55,l.share))
        end = mix(end,bib,light)
        var length = mix(0.0135,0.0150,ramp(0.03,-0.06,p.y))
        length = mix(length,0.0080,ramp(0.066,0.094,p.y))
        length = mix(length,0.0092,light)
        var flow = V(p.x*8,-1,-0.22*(1-back))+V(noise(p*50),0,noise(p*50+V(4,2,7)))*0.3
        var base = mix(root,bibRoot,light), lift = mix(0.15,0.24,back)
        if l.share > 0 {
            // Legs and feet are the darkest part of it.
            let j = l.front ? armJoints(s) : legJoints(s), i = min(j.count-2,max(0,Int(l.at))), k = l.share, low = ramp(0.35,1.25,l.at)
            end = mix(end,mix(rgb(96,62,41),rgb(58,38,28),low)*(1+mottle*0.12),k)
            base = mix(base,mix(rgb(104,80,60),rgb(54,37,28),low),k)
            length = mix(length,mix(0.0105,0.0046,ramp(0.5,1.8,l.at)),k)
            flow = mix(unit(flow),unit(unit(j[i+1]-j[i])+V(0,-0.35,0)*(1-low)),k)
            lift = mix(lift,0.22,k)
        }
        let own = ramp(-0.018,0.009,trunk(p)-l.near)*ramp(-0.10,0.75,l.at), fold = ramp(0,0.25,own)*ramp(1,0.75,own)
        (base,end) = (mix(umber(base),base,light),mix(umber(end),end,light))
        return Coat(root:base,end:end,length:length*(1+0.3*fold),flow:unit(flow),lift:lift*(1+0.4*noise(p*60))+0.15*fold,width:0.00021,thick:2.5*(1+0.9*fold),
                    lock:0.0042,hold:0.5,stray:0.08,dark:0.16*(1-light),pale:0.12*(1-light),light:rgb(150,122,94))
    }
    static func paw(_ s: Float, front: Bool) -> Paw {
        let ahead = front ? V(0,1,0) : MRig.toes(s)
        let toes = (0..<5).map {k -> (V,V,V,V,Float) in
            let f = Float(k)-2, long: Float = (front ? 0.0115 : 0.0125)*(1-0.10*abs(f)), way = unit(V(f*0.17+(front ? 0 : s*0.05),1,0))
            let a = V(f*0.0029,0.0036,0.0012)
            return (a,a+way*long*0.42+V(0,0,0.0026),a+way*long*0.80+V(0,0,0.0014),a+way*long+V(0,0,-0.0010),0.0019)
        }
        return Paw(palm:front ? MRig.palm(s) : MRig.ball(s),toes:toes,half:front ? V(0.0070,0.0075,0.0042) : V(0.0072,0.0100,0.0044),
                   ahead:ahead,across:simd_cross(ahead,V(0,0,1)))
    }

    static func build() -> Model {
        var model = Model()
        let still: @Sendable (V) -> V = {$0}
        let toBody: @Sendable (V) -> V = {MRig.body(fromHead:$0)}, wayOut: @Sendable (V) -> V = {Rig.body(headWay:$0)}
        func headSkin(_ p: V) -> Skin {
            for (i,s) in [Float(-1),1].enumerated() where inEar(p,s).y > -1 && ear(p,s) < 1.5 {
                return Skin(a:Rig.head,b:Rig.ears+i,w:ramp(0,8,inEar(p,s).y))
            }
            return .one(Rig.head)
        }
        for (step,seed) in [(Float(0.75),UInt64(0x3A27)),(1.3,nil)] as [(Float,UInt64?)] {
            model.grow(surfaceNet(V(-28,-17,-29),V(28,30,22),step,head),{_ in .head},field:head,scale:1000,reach:3.5,place:toBody,way:wayOut,
                       hidden:{trunk($0) < -0.0125},coat:headCoat,order:{$0.z},skin:headSkin,seed:seed)
        }
        model.add(surfaceNet(V(-5,-9.5,13),V(5,-1,21),0.28,nose),to:.bare,kind:23,place:toBody,way:wayOut,colour:{_,_ in rgb(46,34,30)},skin:{_ in .one(Rig.head)})
        // Nearly black and wet. Too small ever to be seen as more than a dark bead with a point of light.
        for s: Float in [-1,1] {
            model.shape(24,16,skin:.one(Rig.head),kind:27,colour:{_,_,_ in rgb(13,9,8)}) {u,v in
                let turn = u*2 * .pi, rise = (v-0.5) * .pi
                return MRig.body(fromHead:MRig.eye(s)+V(cos(rise)*sin(turn),sin(rise),cos(rise)*cos(turn))*MRig.eyeRadius)
            }
        }
        for (step,seed) in [(Float(0.0028),UInt64(0xB0D1)),(0.0040,nil)] as [(Float,UInt64?)] {
            model.grow(surfaceNet(V(-0.074,-0.128,-0.020),V(0.074,0.112,0.058),step,body),{p in
                let l = limb(p)
                guard l.share > 0.5 else {return .trunk}
                return l.front ? (p.x < 0 ? .leftArm : .rightArm) : (p.x < 0 ? .leftLeg : .rightLeg)
            },field:body,scale:1,reach:0.008,place:still,way:still,hidden:{p in
                skull(V(-p.x,p.z-MRig.headOrigin.z,p.y-MRig.headOrigin.y)/Rig.unit) < -8
            },coat:coat,order:{$0.y},skin:skin,seed:seed)
        }
        for (i,s) in [Float(-1),1].enumerated() {
            for front in [true,false] {
                let hand = paw(s,front:front), bone = (front ? Rig.arms : Rig.legs)+i*3+2
                let tuft: Rig.Tuft = front ? (i == 0 ? .leftArm : .rightArm) : (i == 0 ? .leftLeg : .rightLeg)
                let field: @Sendable (V) -> Float = {paw(s,front:front).distance($0)}
                for step: Float in [0.0011,0.0018] {
                    model.grow(surfaceNet(hand.palm-V(0.026,0.026,0.008),hand.palm+V(0.026,0.026,0.014),step,field),{_ in tuft},field:field,scale:1,reach:0.003,
                               place:still,way:still,hidden:{_ in false},coat:{p,n in
                        // The soles are furred as well, only shorter.
                        let out = hand.local(p).y
                        return Coat(root:rgb(52,36,28),end:rgb(60,40,30)*(1+noise(p*260)*0.12),length:(n.z < -0.4 ? 0.0020 : 0.0042)*(1-0.4*ramp(0,0.012,out)),flow:hand.ahead+V(0,0,0.1),
                                    lift:0.24,width:0.00016,thick:1.9,lock:0.0014,hold:0.35,stray:0.16)
                    },order:{-hand.local($0).y},skin:{front ? wristSkin($0,s,Rig.arms+i*3) : .one(bone)},seed:step > 0.0015 ? nil : 0xC00+UInt64(i*2)+(front ? 1 : 0))
                }
                for (_,_,c,e,r) in hand.toes {
                    let way = unit(V(e.x-c.x,e.y-c.y,0)), p0 = e+V(0,0,r*0.5), p1 = p0+way*0.0030+V(0,0,0.0010), p2 = p0+way*0.0044-V(0,0,0.0024)
                    model.shape(7,7,skin:.one(bone),kind:27,colour:{_,v,_ in mix(rgb(120,100,80),rgb(70,56,46),v)}) {u,v in
                        let t = min(1,max(0,v)), m = 1-t, centre = p0*(m*m)+p1*(2*m*t)+p2*(t*t), dir = unit((p1-p0)*m+(p2-p1)*t)
                        let side = unit(simd_cross(dir,V(0,0,1)),V(1,0,0)), top = simd_cross(side,dir), wide = r*0.5*pow(1-t,0.75)+0.00004, turn = u*2 * .pi
                        return hand.place(centre+side*cos(turn)*wide*0.7-top*sin(turn)*wide*1.2)
                    }
                }
            }
        }

        // MARK: Tail
        let long = MRig.tailStep*Float(Rig.tailBones), root = MRig.tailRoot
        func full(_ t: Float) -> Float {mix(0.62,1,ramp(0,0.35,t))*mix(1,0.62,ramp(0.80,1.05,t))}
        func tailSkin(_ t: Float) -> Skin {share(t*Float(Rig.tailBones)-0.5,(0..<Rig.tailBones).map {Float($0)},Rig.tail)}
        let wool: @Sendable (V) -> Float = {p in
            let t = min(1,max(0,(root.y-p.y)/long)), size: Float = mix(0.6,1,ramp(0,0.3,t))*mix(1,0.35,ramp(0.75,1,t)), half = V2(0.0092,0.0085)*size
            return max((simd_length(V2(p.x,p.z-root.z)/half)-1)*half.y,max(p.y-root.y-0.004,root.y-long-0.002-p.y))
        }
        let core = surfaceNet(root+V(-0.014,-long-0.010,-0.012),root+V(0.014,0.012,0.012),0.0025,wool)
        for part in [Rig.Part.coat,.far] {
            model.add(core,to:part,kind:20,open:{_,_ in 0.7},colour:{p,_ in mix(rgb(82,55,38),rgb(56,37,27),ramp(0,0.6,(root.y-p.y)/long))*(1+noise(p*150)*0.12)},
                      skin:{tailSkin((root.y-$0.y)/long)})
        }
        var random = Random(state:0x9A7E)
        let count = 21000
        for i in 0..<count {
            let t = min(1,pow((Float(i)+random.next())/Float(count),0.96)*1.02), turn = random.next()*2 * .pi, out = V(cos(turn),0,sin(turn)), under = random.next() < 0.35
            let lock = noise(V(t*40,cos(turn)*2.2,sin(turn)*2.2)), size = full(t)
            let open = (under ? 0.70 : 0.40+0.40*random.next())*mix(0.6,1,ramp(0,0.3,t))*mix(1,0.35,ramp(0.80,1,t))*(1+lock*0.25)
            let length = (under ? 0.0115 : mix(0.0165,0.0215,ramp(0.1,0.6,t)))*(0.65+0.45*random.next())
            let aside = V(random.signed(),random.signed(),random.signed())*0.10+V(-sin(turn),0,cos(turn))*(lock*0.30)
            let shade = 1+lock*0.14+random.signed()*0.10
            var end = mix(rgb(94,60,39),rgb(58,37,27),ramp(0.05,0.7,t))*shade
            if random.next() > 0.86 {end = mix(end,rgb(140,98,64),0.4)}
            model.hairs[Rig.Tuft.tail.rawValue].append(Hair(root:V(root.x+cos(turn)*0.0080*size,root.y-t*long,root.z+sin(turn)*0.0074*size),normal:out,
                tip:unit(V(0,-1,0)+out*open+aside)*length,skin:tailSkin(t),width:0.00022*(0.7+0.6*random.next()),arch:length*0.10,
                colour:mix(rgb(92,70,54),rgb(48,33,25),ramp(0,0.5,t)),end:tinted(umber(end)),open:mix(0.75,1,ramp(0,0.2,t))))
        }
        // MARK: Whiskers
        for s: Float in [-1,1] {
            for k in 0..<16 {
                let f = Float(k%4)/3, r = Float(k/4), at = V(s*(3.6+f*1.8),-5.2-r*0.95,14.5-f*4.0)
                var near = at
                for _ in 0..<12 {near -= unit(gradient(head,near,0.2))*head(near)*0.8}
                let lie = V(s*0.95,0.05-r*0.2+random.signed()*0.08,-0.2-0.4*(1-f)), length = mix(14,30,f)*(0.85+0.3*random.next())
                model.hairs[Rig.Tuft.whiskers.rawValue].append(Hair(root:toBody(near),normal:Rig.body(headWay:V(0,1,0.2)),tip:Rig.body(headWay:unit(lie))*length*Rig.unit,
                    skin:.one(Rig.head),width:0.00010,arch:length*Rig.unit*0.10,colour:rgb(40,30,25),end:rgb(84,68,56),lone:true,order:1000))
            }
        }

        // MARK: What casts the shadow
        let hull: @Sendable (V) -> Float = {p in
            let t = min(1,max(0,(root.y-p.y)/(long+0.01))), half = V2(0.0165,0.0150)*(mix(0.6,1,ramp(0,0.35,t))*mix(1,0.6,ramp(0.8,1.05,t)))
            return max((simd_length(V2(p.x,p.z-root.z)/half)-1)*half.y,max(p.y-root.y,root.y-long-0.012-p.y))
        }
        model.add(surfaceNet(root+V(-0.022,-long-0.02,-0.02),root+V(0.022,0.006,0.02),0.0055,hull),to:.shade,kind:20,skin:{tailSkin((root.y-$0.y)/long)})
        model.add(surfaceNet(V(-0.078,-0.130,-0.024),V(0.078,0.116,0.062),0.0055,{p in
            let l = limb(p)
            return body(p)-0.0045*(1-0.9*l.share)
        }),to:.shade,kind:20,skin:skin)
        model.add(surfaceNet(V(-30,-19,-32),V(30,32,24),2.4,{min(skull($0)-2.0,min(ear($0,-1),ear($0,1))-0.9)}),to:.shade,kind:20,place:toBody,way:wayOut,skin:headSkin)
        for (i,s) in [Float(-1),1].enumerated() {
            for front in [true,false] {
                let hand = paw(s,front:front), bone = (front ? Rig.arms : Rig.legs)+i*3+2
                model.add(surfaceNet(hand.palm-V(repeating:0.026),hand.palm+V(repeating:0.026),0.0036,{paw(s,front:front).distance($0)-0.0012}),to:.shade,kind:20,skin:{_ in .one(bone)})
            }
        }
        return model
    }
}

@main
struct MartenBake {
    static func main() throws {
        let began = Date()
        try Marten.build().write(to:URL(fileURLWithPath:CommandLine.arguments[1]))
        print("Sculpted in",-began.timeIntervalSinceNow,"s")
    }
}
