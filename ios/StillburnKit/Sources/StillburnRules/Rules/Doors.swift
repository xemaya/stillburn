// Doors and shadows (A; architecture.md 3.3). S0 stub: the value type.

import Foundation

public struct Shadow: Codable, Equatable, Sendable {
    public let key: ShadowKey
    public let label: String
    public let block: Block
    public let cls: String
    public let remedies: [Remedy]
    public init(key: ShadowKey, label: String, block: Block, cls: String, remedies: [Remedy]) {
        self.key = key; self.label = label; self.block = block; self.cls = cls; self.remedies = remedies
    }
}
