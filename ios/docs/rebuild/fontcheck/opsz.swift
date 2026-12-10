import Foundation
import CoreText
let dir = URL(fileURLWithPath: CommandLine.arguments[1])
CTFontManagerRegisterFontsForURL(dir.appendingPathComponent("Inter-VF.ttf") as CFURL, .process, nil)
for size in [9.5, 11.5, 12.5, 14.5, 20, 40] as [CGFloat] {
    let f = CTFontCreateWithName("Inter-Regular" as CFString, size, nil)
    let v = (CTFontCopyVariation(f) as NSDictionary?) ?? [:]
    print(size, v[NSNumber(value: 1869640570)] ?? "none")
}
if let axes = CTFontCopyVariationAxes(CTFontCreateWithName("Inter-Regular" as CFString, 12, nil)) as? [[String: Any]] {
    for a in axes { print(a[kCTFontVariationAxisNameKey as String] ?? "", a[kCTFontVariationAxisMinimumValueKey as String] ?? "", a[kCTFontVariationAxisMaximumValueKey as String] ?? "", a[kCTFontVariationAxisDefaultValueKey as String] ?? "") }
}
