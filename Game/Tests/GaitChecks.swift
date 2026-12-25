import Foundation
import simd

/// The strides of the endless run: what the climb says about every paw and what the picture shows of
/// it. Built with the drawing sources, as FlightChecks is.
@main @MainActor
struct GaitChecks {
    static var checks = 0, failures = 0, told: [String:Int] = [:]
    static func expect(_ passed: Bool, _ what: String, _ detail: @autoclosure () -> String = "") {
        checks += 1
        if passed {return}
        failures += 1
        told[what,default:0] += 1
        if told[what]! <= 3 {print("FAIL",what,detail())}
    }

    /// Most of what was seen on the way, for the report.
    static var closest: Float = 9, quickest: Float = 0, farthest: Float = 0, deepest: Float = 0, busiest: Float = 0
    static var led = [0,0], flights: [Float] = []

    /// Towards the nearest opening of the next row in sight, with a sway on open bark.
    static func steer(_ climb: Climb, _ tick: Int) -> Float {
        let limbs = climb.course.limbs
        guard let row = limbs.firstIndex(where:{$0.height+0.19+Climb.Tuning.bodyHalfLength > climb.height}),
              climb.height > limbs[row].height-climb.course.sight(row) else {
            return tick/90%3 == 0 ? 1 : tick/90%3 == 1 ? -1 : 0
        }
        let row0 = climb.boughs.filter {$0.height == limbs[row].height}.map {(Climb.wrap($0.angle-climb.angle),$0.halfWidth+Forest.body+0.08)}
        for k in 0..<158 {
            let turn = Float(k/2)*0.04*(k%2 == 0 ? 1 : -1)
            if row0.allSatisfy({abs(Climb.wrap(turn-$0.0)) > $0.1}) {return max(-1,min(1,(turn-climb.angularVelocity*0.12)*3))}
        }
        return 1
    }

    /// The bark a palm covers must be bark, not wood.
    static func inside(_ grip: ViewPose.Grip, _ boughs: [Limb]) -> Float {
        var depth: Float = 0
        for limb in boughs where abs(limb.height-grip.height) < limb.radius {
            let x = abs(Climb.wrap(grip.angle-limb.angle)), y = (grip.height-limb.height)/limb.radius
            depth = max(depth,(limb.halfWidth*sqrtf(1-y*y)-x)*Course.radius)
        }
        return depth
    }

    static func run(_ seed: UInt32, seconds: Int) {
        let forest = Forest(seed:seed)
        var run = Ascent(.endless,seed:seed), given = 0
        run.start()
        var last: (pose: ViewPose, grips: [ViewPose.Grip])?
        var landings: [(paw: Climb.Paw, at: Float, bound: Bool)] = [], strides: [Float] = [], settled = 0
        for tick in 0..<seconds*120 where run.phase == .climbing {
            if given == run.tree {given += 1; run.expect(forest.tree(given),number:given)}
            let before = run
            let events = run.step(steer:run.crossing == nil && run.slip == nil ? steer(run.climb,tick) : 0)
            strides.append(run.climb.stride)
            // The change from a walk takes a few strides.
            settled = run.climb.bounding >= 1 ? settled+1 : 0
            guard run.tree == before.tree, run.crossing == nil, run.slip == nil, before.slip == nil,
                  let old = before.climb.steps, let new = run.climb.steps else {
                last = nil; landings = []; strides = []
                continue
            }
            if strides.count > 120 {busiest = max(busiest,strides[strides.count-1]-strides[strides.count-121])}

            // The contacts told are the landings that happened.
            let landed = Climb.Paw.allCases.filter {new[$0].beat != old[$0].beat}
            func told(_ contact: Contact) -> Bool {events.contains {if case .contact(contact) = $0 {true} else {false}}}
            expect(told(.left) == landed.contains(.leftHand) && told(.right) == landed.contains(.rightHand),"a hand lands without its sound")
            expect(!told(.hind) || landed.contains(.leftFoot),"hind feet heard that did not land")
            for paw in landed {
                expect(old[paw].released < new[paw].landed,"a paw lands that never let go","\(paw)")
                expect(new[paw].landed-old[paw].landed > 0.8 && new[paw].landed-old[paw].landed < 1.2,"a stride out of time","\(paw) \(new[paw].landed-old[paw].landed)")
                landings.append((paw,new[paw].landed,settled > 120))
            }

            for blend: Float in [0.25,0.5,0.75,1] {
                let pose = ViewPose(from:before.climb,to:run.climb,blend:blend)
                guard let steps = pose.steps else {expect(false,"no steps"); return}
                let hands = pose.grips()
                let grips = [hands.0,hands.1,pose.paw(.leftFoot,steps),pose.paw(.rightFoot,steps)]
                let planted = Climb.Paw.allCases.map {pose.stride <= steps[$0].released}
                for paw in Climb.Paw.allCases {
                    let i = paw.rawValue, grip = grips[i]
                    if paw.isHand {
                        let wood = inside(grip,pose.boughs)
                        deepest = max(deepest,wood)
                        expect(wood < 0.002,"a hand in a branch","\(wood) m, seed \(seed) tick \(tick)")
                    }
                    if planted[i] {
                        expect(grip.lift == 0,"a planted paw off the bark")
                        // Never further than the arm and the shoulder blade can reach.
                        let away = simd_length(SIMD2(grip.height-pose.height,(grip.angle-pose.angle)*Course.radius))
                        if paw.isHand {farthest = max(farthest,away)}
                    }
                    if let last, last.pose.stride <= pose.stride, let earlier = last.pose.steps {
                        let from = last.grips[i]
                        let way = simd_length(SIMD2(grip.height-from.height,(grip.angle-from.angle)*Course.radius))
                        if planted[i] && last.pose.stride <= earlier[paw].released && earlier[paw].beat == steps[paw].beat {
                            expect(way < 0.0005,"a planted paw slides","\(paw) \(way) m, seed \(seed) tick \(tick)")
                        } else {
                            quickest = max(quickest,way*480)
                            expect(way*480 < 4.5*max(2,run.climb.speed),"a paw jumps","\(paw) \(way) m, seed \(seed) tick \(tick)")
                        }
                    }
                }
                if planted[0] && planted[1] {
                    let gap = (hands.1.angle-hands.0.angle)*Course.radius
                    if abs(hands.1.height-hands.0.height) < 0.05 {closest = min(closest,gap)}
                    expect(gap > 0.045 || abs(hands.1.height-hands.0.height) > 0.06,"hands on top of each other","\(gap) m, seed \(seed) tick \(tick)")
                }
                last = (pose,grips)
            }
        }

        // In a full bound: hands, then feet, then nothing at all on the bark for a while.
        let bounds = landings.filter(\.bound).sorted {$0.at < $1.at}, end = strides.last ?? 0
        for (i,right) in bounds.enumerated() where right.paw == .rightHand && i > 0 {
            let near = bounds[max(0,i-4)...min(bounds.count-1,i+6)]
            guard let left = near.filter({$0.paw == .leftHand}).min(by:{abs($0.at-right.at) < abs($1.at-right.at)}),
                  let foot = near.first(where:{$0.paw == .leftFoot && $0.at > right.at}),
                  let other = near.filter({$0.paw == .rightFoot}).min(by:{abs($0.at-foot.at) < abs($1.at-foot.at)}) else {continue}
            // The record may stop between two feet of one bound. Only a foot that has had the time to land can be missing.
            guard end-foot.at > 0.1 else {continue}
            let apart = left.at-right.at
            led[apart > 0 ? 1 : 0] += 1
            expect(abs(apart) < 0.13,"the hands do not land together","\(apart)")
            expect(foot.at-right.at > 0.2 && foot.at-right.at < 0.5,"the feet do not follow the hands","\(foot.at-right.at)")
            expect(abs(other.at-foot.at) < 0.1,"the feet do not land together","\(other.at-foot.at)")
        }
    }

    static func main() {
        for seed: UInt32 in 1...12 {run(seed,seconds:75)}
        // At a steady full speed part of every bound is flown.
        for speed: Float in [3,5,6.25] {
            let length = Climb.Gait.length(speed), push = Climb.Paw.leftFoot.load(1)/length
            let flown = 1-(0.345+0.055+push)
            flights.append(flown)
            expect(flown > 0.1 && flown < 0.5,"no flight in a bound at \(speed)","\(flown)")
            expect(speed/length <= 6,"too many bounds at \(speed)","\(speed/length)")
        }
        expect(busiest <= 6,"more than six bounds in a second","\(busiest)")
        expect(min(led[0],led[1])*4 > max(led[0],led[1]),"one hand always leads","\(led)")
        expect(farthest < 0.20,"an arm is overstretched","\(farthest)")
        print("hands at least",closest,"m apart, reach",farthest,"m, quickest paw",quickest,"m/s, deepest in wood",deepest)
        print("bounds in a second at most",busiest,", flown at 3, 5 and 6.25 m/s",flights,", led by left and right",led)
        for (what,count) in told {print(count,"times",what)}
        print("\(checks-failures)/\(checks) gait checks passed")
        exit(failures == 0 ? 0 : 1)
    }
}
