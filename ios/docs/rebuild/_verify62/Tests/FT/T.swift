import Testing
import Foundation
@testable import F
@Test func bumps() async { let m = Model(); await m.bump(); #expect(m.n == 1) }
@Test func fixture() throws { #expect(Bundle.module.url(forResource: "x", withExtension: "json", subdirectory: "Fixtures") != nil) }
