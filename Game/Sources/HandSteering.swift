import Foundation

/// A draw may need to catch up on several earlier physics ticks. Preserve
/// each control change until the first tick that could have seen it.
/// All calls are on the same queue, in order of delivery to the app.
struct HandSteering {
    struct Reading: Equatable {
        let demand: Float
        let source: RunRecord.Source
    }

    private struct State: Equatable {
        var keys: Float = 0
        var drag: Float?
        var pad: Float?
        var remote: Float = 0
        var remoteUntil = 0.0

        func input(at tick: Double) -> Reading {
            if let pad, pad != 0 { return Reading(demand:pad,source:.controller) }
            if let drag { return Reading(demand:drag,source:.drag) }
            if tick < remoteUntil { return Reading(demand:remote,source:.remote) }
            if keys != 0 { return Reading(demand:keys,source:.keys) }
            if pad != nil { return Reading(demand:0,source:.controller) }
            #if os(macOS)
            return Reading(demand:0,source:.keys)
            #elseif os(tvOS)
            return Reading(demand:0,source:.remote)
            #else
            return Reading(demand:0,source:.drag)
            #endif
        }
    }

    private var active = false
    private var held: Set<UInt16> = []
    private var latest = State(), current = State()
    private var pending: [(time:Double,state:State)] = []

    mutating func begin() {
        // A real key or stick may already be held at Start. A tap on the
        // previous screen and the previous run's drag must never carry over.
        latest = State(keys:latest.keys,pad:latest.pad)
        current = latest
        pending.removeAll(keepingCapacity:true)
        active = true
    }

    mutating func stop(keepKeys: Bool = false) {
        active = false
        pending.removeAll(keepingCapacity:true)
        if !keepKeys { held.removeAll() }
        latest = State(keys:keepKeys ? latest.keys : 0,pad:latest.pad)
        current = latest
    }

    private mutating func record(_ next: State, at time: Double) {
        guard next != latest else {return}
        latest = next
        guard active else {return}
        if pending.last?.time == time {
            pending[pending.count-1].state = next
        } else {
            pending.append((time,next))
        }
    }

    @discardableResult
    mutating func key(_ code: UInt16, down: Bool, at time: Double) -> Bool {
        guard code == 0 || code == 2 || code == 123 || code == 124 else {return false}
        if down {
            guard held.insert(code).inserted else {return true}
        } else if held.remove(code) == nil {return false}
        let left = held.contains(0) || held.contains(123)
        let right = held.contains(2) || held.contains(124)
        var next = latest
        next.keys = Float((right ? 1 : 0) - (left ? 1 : 0))
        record(next,at:time)
        return true
    }

    mutating func drag(_ value: Float?, at time: Double) {
        guard active else {return}
        var next = latest
        next.drag = value.flatMap { $0.isFinite ? min(1,max(-1,$0)) : nil }
        record(next,at:time)
    }

    /// If Apple TV reports one push both as a move command and as a stick
    /// value, the stick wins. It knows how far and for how long.
    mutating func pulse(_ value: Float, at time: Double) {
        guard active, value.isFinite, (latest.pad ?? 0) == 0 else {return}
        var next = latest
        next.remote = min(1,max(-1,value))
        next.remoteUntil = time + 0.26
        record(next,at:time)
    }

    /// A polled stick becomes available when read. The controller's D-pad
    /// takes precedence if both controls are deflected. Any deflection ends a
    /// pulse, so letting go cannot hand the turn back to it.
    mutating func pad(stick: Float, dpad: Float, at time: Double) {
        var next = latest
        let v = abs(dpad) > 0.1 ? dpad : stick
        let value: Float = v.isFinite && abs(v) > 0.1 ? min(1,max(-1,v)) : 0
        next.pad = value
        if value != 0 {next.remoteUntil = 0}
        record(next,at:time)
    }

    mutating func disconnect(at time: Double) {
        var next = latest
        next.pad = nil
        record(next,at:time)
    }

    mutating func reading(at tick: Double) -> Reading {
        while let sample = pending.first, sample.time <= tick {
            current = sample.state
            pending.removeFirst()
        }
        return current.input(at:tick)
    }
}
