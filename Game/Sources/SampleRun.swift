/// Winning trace. The course is a slalom: left of limb 1, right of 2 and 3, left of 4.
/// Three tilts of one strength, each let go so that the squirrel brakes and holds its line.
/// Each entry is (120 Hz steps, steer) and the last one is held until the run ends.
let winningTrace: [(steps: Int, steer: Float)] = [
    (120, 0),        // 1.0 s: gather speed straight up the front
    (85, -0.75),     // left to about -0.8 rad, clear of limb 1 at 3.6 m
    (185, 0),        // hold
    (157, 0.75),     // right to about 0.7 rad, clear of limb 2 at 7.6 m
    (503, 0),        // hold past limb 3 at 12.0 m
    (157, -0.75),    // left to about -0.8 rad again, clear of limb 4 at 16.0 m
    (1, 0)           // hold on to 18 m
]

func traceSteer(_ tick: Int) -> Float {
    var end = 0
    for part in winningTrace {
        end += part.steps
        if tick < end { return part.steer }
    }
    return winningTrace.last!.steer
}

/// Brush the first collar, lose speed and recover for a clean next turn.
func grazeSteer(_ tick: Int) -> Float {
    if (120..<205).contains(tick) {return -0.36}
    if (390..<547).contains(tick) {return 0.545}
    return traceSteer(tick)
}

/// Only used during opt-in frame trials. Runs are one-based so that a
/// presentation can be matched to its route without another per-frame field.
/// `endless` has no fixed route: `AuditDriver` steers it from the state of the run.
enum AuditScenario: String {
    case clean, mixed, endless

    enum Path: String {
        case clean, graze, impact
        var terminalTick: Int {
            switch self {
            case .clean: return 1500
            case .graze: return 1518
            case .impact: return 328
            }
        }
        func steer(_ tick: Int) -> Float {
            switch self {
            case .clean: return traceSteer(tick)
            case .graze: return grazeSteer(tick)
            case .impact: return 0
            }
        }
        func matches(tick: Int, grazes: Int, phase: RunPhase) -> Bool {
            tick == terminalTick && grazes == (self == .graze ? 1 : 0)
                && phase == (self == .impact ? .impact : .summit)
        }
    }
    func path(_ run: Int) -> Path {
        guard self == .mixed, run > 0 else {return .clean}
        switch run % 4 {
        case 2: return .graze
        case 3: return .impact
        default: return .clean
        }
    }
}
