// Her star against theirs (A; architecture.md 3.3). S0 stub: the value type.

import Foundation

public struct Between: Codable, Equatable, Sendable {
    public let x: Kind
    public let y: Kind
    public init(x: Kind, y: Kind) { self.x = x; self.y = y }
}
