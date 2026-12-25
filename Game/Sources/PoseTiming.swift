import Foundation

/// Reduce changes in apparent climbing speed when a display-link callback
/// arrives a little early or late. Only the view interpolates. Input, contact
/// and sound keep their original 120 Hz deadlines.
struct PoseTiming {
    private var averageLead: Double?
    private var previousTarget: Double?
    private var previousStep = -1
    private var previousFraction = 0.0

    mutating func blend(step: Int, raw: Float, drawn: Double, target: Double?) -> Float {
        guard step>0 else {self = PoseTiming();return raw}
        let fraction = Double(raw)
        var position = fraction
        if let target, (0.0...0.1).contains(target-drawn) {
            let lead = target-drawn
            if let averageLead, let last = previousTarget,
               target>last && target-last<0.1 && step>=previousStep {
                // Only react to variation from the recent mean. A constant
                // queue depth must not add a fixed delay or advance.
                let shift = max(-0.002,min(0.002,lead-averageLead))
                self.averageLead = averageLead + shift/16
                position = min(1,max(0,fraction + shift*120))
            } else {
                averageLead = lead
            }
            previousTarget = target
        } else {
            averageLead = nil
            previousTarget = nil
        }
        // Keep a small part of the actual advance, even on successive
        // draws of one step where a correction reaches the boundary.
        if step == previousStep {position = max(previousFraction,position)}
        previousStep = step
        previousFraction = position
        return Float((15*position + fraction)/16)
    }
}

/// The moment a frame is drawn for, on a display link that names its slots. The work begins a little early
/// or late each time, and at 5 m/s every millisecond of that is half a centimetre. The slots themselves
/// come evenly, so the run is stepped from slot to slot. A frame that begins too late for its own slot
/// is shown in a later one, and is drawn for that.
struct FrameSlots {
    private var last = -Double.infinity
    /// `opened` and `closes` are the link's timestamp and target. The answer is a whole number of slots
    /// after `opened`, so it lags the picture by the same time in every frame.
    mutating func moment(opened: Double, closes: Double, now: Double) -> Double {
        let period = closes-opened
        guard opened.isFinite, closes.isFinite, period > 0.004, period < 0.11, now >= opened-period, now-opened < 1 else {
            last = now
            return now
        }
        let moment = opened+max(0,((now-opened)/period).rounded(.down))*period
        // Two callbacks can come close together after a hold-up. Each still gets a step of its own. What the
        // clock is then ahead by, it gives back a tenth at a time, and never with a jerk.
        let ahead = last+period-moment
        last = ahead > 0 ? (ahead < 2*period ? last+period-0.1*ahead : last) : moment
        return last
    }
}
