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
