import Foundation

/// What a late or warm phone goes without, one thing after another, for the whole game. The order is that of what the
/// eye loses for a millisecond. Only the first thing that is still there hears of late frames, and only the one that
/// went last hears that all is calm again. Each has a policy of its own in Presentation.swift, that says how it goes
/// without being seen and that it cannot swing to and fro.
struct Thrift {
    enum Step: Int, CaseIterable {
        /// Fewer rays under the animal. They go and come one at a time, and none changes a point by more than a shade.
        case rays
        /// The relief of the bark near by, a tenth of the whole picture. It is drawn in towards the eye for four seconds.
        /// Only when none is left does a quicker pixel take over, and then the two look the same.
        case relief
        /// The rays of the sun in the air, what is soft near the lens and the breath of movement at the rim. They fade
        /// for four seconds.
        case finery
        /// Two samples for four. They come back only behind a leap or the start screen.
        case samples

        /// From which state of the phone on it goes without waiting for a late frame: 1 is warm, 2 is hot. What could be
        /// seen by one who looks for it is never taken from a phone that is only warm.
        var heat: Int {self == .rays ? 1 : 2}
    }
    private(set) var rays = RayPolicy(), finery = LensPolicy(), relief = LensPolicy(), sampling = SamplePolicy()

    func gone(_ step: Step) -> Bool {
        switch step {
        case .rays: rays.goal < RayPolicy.most
        case .finery: finery.goal < 1
        case .relief: relief.goal < 1
        case .samples: sampling.samples < SamplePolicy.full
        }
    }

    /// One second of play. `heat` is ProcessInfo.ThermalState as a number, from 0 to 3.
    mutating func second(frames: Int, late: Int, load: Double, heat: Int) {
        let next = Step.allCases.first {!gone($0)}, last = Step.allCases.last {gone($0)}
        for step in Step.allCases {
            let hot = heat >= step.heat
            // Whoever is not in turn hears of a second that is neither late nor calm. That changes nothing.
            let told = step == next ? late : 0, much = step == last && heat == 0 ? load : 1
            // Late frames also tell the one that went last that it was not calm.
            let heard = step == last ? late : told
            switch step {
            case .rays: rays.second(frames:frames,late:heard,load:much,hot:hot)
            case .finery: finery.second(frames:frames,late:heard,load:much,hot:hot)
            case .relief: relief.second(frames:frames,late:heard,load:much,hot:hot)
            case .samples: sampling.second(frames:frames,late:heard,load:much,hot:hot)
            }
        }
    }
    /// Another rate has other late frames.
    mutating func startAgain() {sampling.startAgain()}
    /// Asked for each frame, with the seconds since the last one. `covered` when a leap or the start screen hides a change.
    mutating func move(_ seconds: Double, covered: Bool) {
        finery.move(seconds)
        relief.move(seconds)
        since += seconds
        if since > 0.25 {
            since = 0
            rays.move()
        }
        sampling.rise(covered:covered)
    }
    private var since = 0.0
}
