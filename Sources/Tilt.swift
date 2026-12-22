import Foundation

/// Attitude about gravity, independent of compass heading. A calibration reading
/// spans 0.4 seconds regardless of presentation rate.
struct Tilt {
    private var recent: [(time: Double, angle: Double)] = []
    private var zero = 0.0
    private var filtered = 0.0
    private var last: Double?
    private(set) var isUpright = false
    var ready: Bool {
        guard isUpright, let a = recent.first, let b = recent.last,
              b.time - a.time >= 0.38 else {return false}
        return recent.allSatisfy { abs(Self.wrap($0.angle-b.angle)) < .pi/36 }
    }
    /// Motion timestamps and CACurrentMediaTime share the boot clock. Allow a
    /// small query race but never keep steering with an old gravity sample.
    func fresh(at now: Double) -> Bool {
        guard let last, now.isFinite else { return false }
        return (-0.005...0.100).contains(now-last)
    }
    private static func wrap(_ x: Double) -> Double { atan2(sin(x),cos(x)) }
    mutating func read(x: Double, y: Double, at time: Double, idle: Bool) -> Float {
        guard time.isFinite, x.isFinite, y.isFinite, hypot(x,y)>0.28 else {
            self = Tilt()
            return 0
        }
        let dt = last.map {time-$0} ?? 0.01
        if dt > 0.10 || dt <= 0 { recent.removeAll(keepingCapacity:true) }
        last = time
        isUpright = true
        let a = atan2(x,-y)
        if idle {
            recent.removeAll {time-$0.time > 0.44}
            recent.append((time,a))
            return 0
        }
        let delta = Self.wrap(a-zero)*180/Double.pi
        let alpha = 1 - exp(-min(max(dt,0),0.1)/0.022)
        filtered += (delta-filtered)*alpha
        let t = max(0,min(1,(abs(filtered)-2)/13))
        return Float(filtered < 0 ? -t : t)
    }
    @discardableResult mutating func calibrate() -> Bool {
        guard ready, let last = recent.last else {return false}
        zero = last.angle + recent.reduce(0) { $0 + Self.wrap($1.angle-last.angle) } / Double(recent.count)
        filtered = 0
        recent.removeAll(keepingCapacity:true)
        return true
    }
}

