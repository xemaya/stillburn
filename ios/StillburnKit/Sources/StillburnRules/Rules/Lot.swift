// The lot (A; architecture.md 3.3). S0 stub: the value types, with public memberwise inits so every stream
// can build them before A lands.

import Foundation

public struct Lot: Codable, Equatable, Sendable {
    public let number, upper, lower, moving: Int
    public let lines: [Int]
    public let grade: Grade
    public init(number: Int, upper: Int, lower: Int, moving: Int, lines: [Int], grade: Grade) {
        self.number = number; self.upper = upper; self.lower = lower; self.moving = moving; self.lines = lines; self.grade = grade
    }
}

public struct LotInput: Codable, Equatable, Sendable {
    public var yearBranch, lunarMonth, lunarDay, natal, matter: Int
    public init(yearBranch: Int, lunarMonth: Int, lunarDay: Int, natal: Int, matter: Int) {
        self.yearBranch = yearBranch; self.lunarMonth = lunarMonth; self.lunarDay = lunarDay; self.natal = natal; self.matter = matter
    }
}
