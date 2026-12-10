import Foundation
import Observation
import SwiftUI
import R
@Observable public final class Model { public var n = 0; public init() {} ; public func bump() async { n += 1 } }
public struct V: View { let m: Model; public init(m: Model) { self.m = m }; @State private var on = false
  public var body: some View { Text("n \(m.n)").font(.custom("Inter", fixedSize: 14)).frame(width: 200, height: 80).background(Color.black) } }
public func fontURL() -> URL? { Bundle.module.url(forResource: "a", withExtension: "txt", subdirectory: "Fonts") }
