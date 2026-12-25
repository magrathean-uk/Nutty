import Foundation
import simd

/// The other squirrel and the marten keep their distance, hold on with every paw and never jump. Proved on
/// the first trees of four woods: where they sit, how often they come, that they are hidden when they have
/// left, and that their bodies hold together from one sixtieth of a second to the next.
@main
struct VisitorChecks {
    typealias V = SIMD3<Float>
    typealias Rig = SquirrelRig
    static func expect(_ good: Bool, _ why: @autoclosure () -> String) {if !good {fatalError(why())}}

    struct Tally {var trees = 0, squirrels = 0, martens = 0, slowest = 0.0, slip: Float = 0, jump: Float = 0, stretch: Float = 0, deep: Float = 0, crossed: Float = 0, posed = 0.0, poses = 0, worst = "", inside = ""}

    static func main() {
        setbuf(stdout,nil)
        guard CommandLine.arguments.count == 2, let bundle = Bundle(path:CommandLine.arguments[1]) else {fatalError("Need the folder with Height.bin")}
        let bark = Bark(bundle), lock = NSLock()
        expect(bark.complete,"No bark")
        nonisolated(unsafe) var all: [Tally] = []
        DispatchQueue.concurrentPerform(iterations:4) {i in
            let t = wood(UInt32(i+1),bark)
            lock.withLock {all.append(t)}
        }
        func most(_ k: KeyPath<Tally,Float>) -> Float {all.map {$0[keyPath:k]}.max()!}
        func sum(_ k: KeyPath<Tally,Int>) -> Int {all.reduce(0) {$0+$1[keyPath:k]}}
        print("Places on",sum(\.trees),"trees:",sum(\.squirrels),"for a squirrel,",sum(\.martens),"for a marten")
        print(String(format:"A standing paw slips %.2f mm, a joint moves %.1f m/s at most, a limb is stretched by %.0f %%, a joint lies %.1f mm in the wood",
                     most(\.slip)*1000,most(\.jump),(most(\.stretch)-1)*100,most(\.deep)*1000))
        print(String(format:"Finding places takes %.0f ms a tree at most, a pose %.2f ms",all.map(\.slowest).max()!*1000,all.reduce(0) {$0+$1.posed}/Double(sum(\.poses))*1000))
        print(String(format:"A hind foot of the squirrel is %.0f mm over to the other side at most",most(\.crossed)*1000))
        print("Most stretched:",all.map(\.worst),"deepest:",all.map(\.inside))
        expect(sum(\.squirrels) >= sum(\.trees),"Hardly anywhere to sit")
        expect(sum(\.martens) > 0,"No limb for a marten")
        expect(most(\.slip) < 0.0005,"A paw that bears weight slides")
        expect(most(\.jump) < 14,"Something jumps")
        expect(most(\.stretch) < 1.35,"A limb is pulled out")
        expect(most(\.crossed) < 0.020,"A hind foot crosses under the body")
        often(bark)
        print("Visitor checks passed")
    }

    static func wood(_ seed: UInt32, _ bark: Bark) -> Tally {
        var tally = Tally()
        for number in 1...4 {
            let course = Forest(seed:seed).tree(number), own = Bark(bark,course:course), grove = Grove(bark:own)
            let began = Date()
            let places = Visitor.places(grove)
            tally.slowest = max(tally.slowest,-began.timeIntervalSinceNow)
            tally.trees += 1
            for (k,place) in places.enumerated() {
                let marten = place.kind == .marten
                if marten {tally.martens += 1} else {tally.squirrels += 1}
                expect(place.height > 13 && place.height < course.length-5,"Too near an end of the tree")
                expect(course.finds.allSatisfy {find in
                    let there = Course.radial(find.angle)*Course.radius+V(0,find.height,0)
                    return simd_distance(there,place.middle) > 0.18
                },"It sits on a find")
                if !marten {
                    // Open bark all the way round, for the whole of its way.
                    for way in [place,place.otherWay] {
                        var s: Float = 0
                        while s < min(way.path.long,1.6) {
                            let p = way.ground.skin(way.path.at(s).place), a = atan2(p.x,p.z)
                            expect(course.boughs.allSatisfy {Life.gap($0,a,p.y) > 0.03},"Its way leads over a limb")
                            s += 0.05
                        }
                    }
                } else {
                    // Beyond the reach of the player's own body, wherever that is on the trunk.
                    expect(hypotf(place.middle.x,place.middle.z) > 0.7,"The marten sits in the way")
                }
                if k < 4 {film(place,own,&tally);if !marten {film(place.otherWay,own,&tally)}}
            }
        }
        return tally
    }

    /// Four seconds of one visitor: at rest, listening and away.
    static func film(_ place: Visitor.Place, _ bark: Bark, _ tally: inout Tally) {
        let marten = place.kind == .marten, beast: Visitor.Beast = marten ? .marten(1) : .squirrel(1)
        let far = marten ? place.hidden : 0.85, leg = Visitor.Leg(start:2.0,from:0,to:far), alarm: Float = 1.4
        var before: Visitor.Pose?
        for frame in 0..<240 {
            let t = Float(frame)/60
            var m = Visitor.Moment(time:t,player:Course.radial(place.angle-place.hand*0.9)*0.36+V(0,place.height-3+t,0))
            if t > alarm {m.alarm = t-alarm}
            if t >= leg.start {m.legs = [leg]}
            let began = Date(), now = Visitor.pose(m,at:place,beast)
            tally.posed -= began.timeIntervalSinceNow
            tally.poses += 1
            expect(now.bones.count == Rig.bones,"A bone is missing")
            expect(now.bones.allSatisfy {$0.a.x.isFinite && $0.b.y.isFinite && simd_distance($0.a,$0.b) > 0.0005},"A bone is broken")
            for (i,bone) in now.bones.enumerated() where i < Rig.tail && i != 5 && i != 6 {
                let pull = simd_distance(bone.a,bone.b)/(simd_distance(beast.rest[i].a,beast.rest[i].b)*beast.size)
                if pull > tally.stretch {(tally.stretch,tally.worst) = (pull,"\(place.kind) bone \(i) at \(t-leg.start) s")}
                if !marten {
                    let p = bone.b, r = hypotf(p.x,p.z)
                    let deep = bark.radius(atan2(p.x,p.z),p.y)-r
                    if deep > tally.deep {(tally.deep,tally.inside) = (deep,"bone \(i) at \(t-leg.start) s")}
                }
            }
            // Each hind foot stays on its own side, or the skin of the flank is dragged along.
            if !marten {
                let hips = now.bones[Rig.pelvis], right = simd_normalize(simd_cross(hips.b-hips.a,hips.up))
                for (i,side) in [Float(-1),1].enumerated() {
                    tally.crossed = max(tally.crossed,-side*simd_dot(now.bones[Rig.legs+i*3+2].a-hips.a,right))
                }
            }
            if let before {
                for i in 0..<Rig.bones {
                    let step = simd_distance(now.bones[i].b,before.bones[i].b)
                    if step*60 > tally.jump {tally.jump = step*60}
                }
                // A paw that has not lifted from the wood stays on its place, but for the sway of a limb.
                if !marten {
                    for bone in [Rig.arms+2,Rig.arms+5,Rig.legs+2,Rig.legs+5] {
                        let p = now.bones[bone].b, q = before.bones[bone].b
                        func off(_ p: V) -> Float {hypotf(p.x,p.z)-bark.radius(atan2(p.x,p.z),p.y)}
                        if abs(off(p)-0.0035) < 0.0002 && abs(off(q)-0.0035) < 0.0002 && simd_distance(p,q) < 0.002 {
                            tally.slip = max(tally.slip,simd_distance(p,q))
                        }
                    }
                }
            }
            before = now
        }
    }

    /// How often one meets them on the way through many woods, at full speed.
    static func often(_ bark: Bark) {
        // Places without a tree under them are enough to ask who comes.
        let course = Forest(seed:1).tree(1), places = Visitor.places(Grove(bark:Bark(bark,course:course)))
        var squirrels = 0, martens = 0, trees = 0
        for wood: UInt32 in 1...300 {
            var metres: Float = 0
            for tree in 0..<12 {
                let here = metres
                if let i = Visitor.resident(places,tree:tree,wood:wood,climbed:{(here+$0.height)/3}) {
                    let light = Daylight(hour:Daylight.hour(metres:(here+places[i].height)/3)).skylight.w
                    expect(tree > 0,"Nobody comes in the first minute")
                    if places[i].kind == .marten {martens += 1;expect(light > 0.4,"A marten by day")}
                    else {squirrels += 1;expect(light < 0.35,"A squirrel by night")}
                }
                metres += course.length
                trees += 1
            }
        }
        print("In",trees,"trees:",squirrels,"squirrels and",martens,"martens")
        expect(squirrels > trees/20 && squirrels < trees/3,"Not rare enough, or never there")
        expect(martens > 0 && martens < squirrels/2 && martens < trees/12,"The marten is to be the rarer one, and seldom seen")
        // The player goes round after it, both ways: it is behind the trunk before it is reached.
        for place in places where place.kind == .squirrel {
            for turn: Float in [-2.3,-1,0,1,2.3] {for side: Float in [-0.9,-0.3,0.3,0.9] {
                var watch = VisitorWatch(), pose = ViewPose(height:place.height-7,angle:place.angle+place.hand*side,stride:0,time:0)
                (pose.tree,pose.wood,pose.speed,pose.course) = (1,wood(for:place,places),5,course)
                var seen: Float = 0
                for tick in 0..<260 {
                    pose.time = Float(tick)/60
                    pose.height = place.height-7+5*pose.time
                    if pose.height > place.height-3 {pose.angle += turn/60}
                    let visit = watch.visit([place],tree:1,pose:pose,taken:[])
                    let s = Visitor.travelled(visit.legs,pose.time,speed:2.7), p = place.ground.smooth((visit.other ? place.otherWay : place).path.at(s).place)
                    let apart = abs(Climb.wrap(atan2(p.x,p.z)-pose.angle)), gap = p.y-pose.height
                    if visit.place != nil, abs(gap) < 0.6 {seen = max(seen,Float.pi-apart)}
                }
                expect(seen < 1.75,"One meets it on the bark, \(Float.pi-seen) rad off at turn \(turn)")
            }}
        }
    }
    /// A wood in which this one place is taken.
    static func wood(for place: Visitor.Place, _ places: [Visitor.Place]) -> UInt32 {
        for wood: UInt32 in 1...4000 where Visitor.resident([place],tree:1,wood:wood,climbed:{_ in 10}) != nil {return wood}
        fatalError("No wood has it")
    }
}
