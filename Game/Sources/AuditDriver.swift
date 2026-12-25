/// Steers an endless run for a frame audit. It reads nothing but the run, so the same seed
/// gives the same run again. It plans over the bark just ahead, whatever grows there.
enum AuditDriver {
    /// The bark ahead as a grid: cells round the trunk, in slices up it.
    private static let cells = 64, slices = 14
    private static let cell = 2 * Float.pi / Float(cells), slice: Float = 0.25
    /// At speed the slices are longer, so that each still takes as long as crossing `reach` cells.
    private static func slice(_ climb: Climb) -> Float {
        slice*max(1,max(climb.speed,climb.legs == .quick ? climb.fullPace : 0)/Climb.Tuning.climbSpeed/climb.legs.turn)
    }
    /// Cells it can cross while climbing one slice, a little under what the paws manage.
    private static let reach = 2
    /// One limb in this many is steered into, so that slips and lost hearts are measured too.
    private static let lapse: UInt32 = 9
    /// Room left round a limb, in radians across and metres along.
    private static let clear: (across: Float, along: Float) = (0.10, 0.06)

    /// The seed of the run that follows one that has ended.
    static func seed(after seed: UInt32) -> UInt32 {max(1,seed &* 1_664_525 &+ 1_013_904_223)}

    /// Without `lapses` it keeps clear of everything, for checks that need a very long run.
    static func steer(_ run: Ascent, lapses: Bool = true) -> Float {
        guard run.phase == .climbing, run.crossing == nil, run.slip == nil else {return 0}
        let climb = run.climb, slice = slice(climb)
        var cost = [Float](repeating:0,count:slices*cells)
        /// Adds to every cell within these distances of a place on the bark.
        func mark(_ height: Float, _ angle: Float, _ along: Float, _ across: Float, _ value: Float) {
            let up = height-climb.height, turn = Climb.wrap(angle-climb.angle)
            let low = max(1,Int(((up-along)/slice).rounded(.up)))
            let high = min(slices,Int(((up+along)/slice).rounded(.down)))
            let left = Int(((turn-across)/cell).rounded(.up)), right = Int(((turn+across)/cell).rounded(.down))
            guard low <= high, left <= right else {return}
            for s in low...high {
                for i in left...right {cost[(s-1)*cells+wrapped(i)] += value}
            }
        }
        for (index,limb) in climb.course.boughs.enumerated() where !climb.broken.contains(index) {
            // Fire goes through whatever it reaches in time, and each limb is worth something.
            if run.burning > Int(120*max(0,limb.height-climb.height)/max(1,climb.speed)) {
                mark(limb.height,limb.angle,slice/2,limb.halfWidth/2,-3)
                continue
            }
            if lapses && index < climb.course.limbs.count && index != climb.hit && aims(climb.course.seed,index) {
                mark(limb.height,limb.angle,limb.radius+Climb.Tuning.bodyHalfLength+(slice-Self.slice)/2,limb.halfWidth/2,-200)
            } else {
                mark(limb.height,limb.angle,limb.radius+Climb.Tuning.bodyHalfLength+clear.along+(slice-Self.slice)/2,
                     limb.halfWidth+Climb.Tuning.bodyHalfWidth+clear.across,1000)
            }
        }
        for find in climb.course.finds where !run.taken.contains(find.id) {
            let worth: Float = switch find.kind {
            case .acorn: 1
            case .heart: run.hearts < run.full ? 20 : 1
            case .speed: 2
            case .fireball: 6
            }
            mark(find.height,find.angle,slice/2,cell,-worth)
        }
        // From the far end back: the cheapest way on from every cell, and the first move of it.
        var best = [Float](repeating:0,count:cells)
        var move = [Int](repeating:0,count:slices*cells)
        for s in stride(from:slices-1,through:0,by:-1) {
            var here = [Float](repeating:0,count:cells)
            for i in 0..<cells {
                var least = Float.infinity
                // Straight on first, so that a tie never turns.
                for n in 0...2*reach {
                    let step = n.isMultiple(of:2) ? n/2 : -(n+1)/2
                    let j = wrapped(i+step)
                    let value = cost[s*cells+j]+best[j]+0.2*Float(abs(step))
                    if value < least {
                        least = value
                        move[s*cells+i] = step
                    }
                }
                here[i] = least
            }
            best = here
        }
        let first = move[0], then = move[cells+wrapped(first)]
        let turn = Float(first+then)*cell
        if turn == 0 {return 0}
        // Let go early enough for the paws to brake.
        let v = climb.angularVelocity
        let coming = v*abs(v)/(2*Climb.Tuning.turnBraking*climb.legs.turn)+v*0.09
        return min(1,max(-1,(turn-coming)*4))
    }

    private static func wrapped(_ i: Int) -> Int {((i % cells)+cells) % cells}

    private static func aims(_ seed: UInt32, _ limb: Int) -> Bool {
        var x = seed &+ UInt32(limb+1) &* 0x9E37_79B9
        x ^= x >> 16
        x &*= 0x85EB_CA6B
        x ^= x >> 13
        return x % lapse == 0
    }
}
