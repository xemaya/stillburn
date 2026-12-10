import Testing
import SwiftUI
@testable import K
@Test func rendersInATest() {
    let r = ImageRenderer(content: Probe().frame(width: 100, height: 40))
    #expect(r.cgImage != nil)
}
