import Foundation
import Observation
import StoreKit
import SwiftUI

@Observable @MainActor final class StageModel { var lines: [String] = []; var hold: Double = 0 }

struct Probe: View {
  @State private var n = 0
  let model: StageModel
  var body: some View { VStack { ForEach(model.lines, id: \.self) { Text($0) } ; Text("\(n)") }.frame(width: 402, height: 874) }
}

@main struct Main {
  @MainActor static func main() async {
    let m = StageModel(); m.lines = ["The night is long.", "Tap to go on"]
    let r = ImageRenderer(content: Probe(model: m)); r.scale = 2
    print("image:", r.cgImage.map { "\($0.width)x\($0.height)" } ?? "nil")
    var cal = Calendar(identifier: .chinese); cal.timeZone = TimeZone(identifier: "Asia/Shanghai")!
    let d = DateComponents(calendar: Calendar(identifier: .gregorian), timeZone: TimeZone(identifier: "UTC"), year: 2027, month: 2, day: 6, hour: 4).date!
    let c = cal.dateComponents([.year, .month, .day, .isLeapMonth], from: d)
    print("lunar 2027-02-06:", c.year!, c.month!, c.day!, c.isLeapMonth!)
    print("storekit compiles; canMakePayments =", AppStore.canMakePayments)
    let re = try! NSRegularExpression(pattern: "(?<![A-Za-z0-9_])kill(?![A-Za-z0-9_])")
    print("regex ok", re.numberOfCaptureGroups)
    print("swift lowercased ΣΑΣ:", "ΣΑΣ".lowercased(), "NSString:", ("ΣΑΣ" as NSString).lowercased)
  }
}
