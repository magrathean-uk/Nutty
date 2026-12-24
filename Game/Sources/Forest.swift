import Foundation

/// The endless wood. The same seed always grows the same trees.
struct Forest: Equatable, Sendable {
    let seed: UInt32
    init(seed: UInt32) {self.seed = seed}

    func tree(_ number: Int) -> Course {
        var course = Course(length:17.2,limbs:Course.limbs,sideLimbs:Course.sideLimbs)
        course.top = .broken
        course.seed = seed &+ UInt32(number)
        course.barkTurn = Float(number)*2.4
        return course
    }
}
