import Foundation
import CoreText

let dir = URL(fileURLWithPath: CommandLine.arguments[1])
for name in ["CormorantGaramond-VF.ttf", "CormorantGaramond-Italic-VF.ttf", "Inter-VF.ttf", "JetBrainsMono-VF.ttf", "NotoSerifDevanagari-VF.ttf"] {
    var err: Unmanaged<CFError>?
    let ok = CTFontManagerRegisterFontsForURL(dir.appendingPathComponent(name) as CFURL, .process, &err)
    print("register \(name): \(ok)")
}
let wanted = ["CormorantGaramond-Regular", "CormorantGaramond-Medium", "CormorantGaramond-Italic", "CormorantGaramond-MediumItalic",
              "Inter-Light", "Inter-Regular", "Inter-Medium", "JetBrainsMono-Regular", "NotoSerifDevanagari-Regular", "NotoSerifDevanagari-SemiBold"]
for w in wanted {
    let f = CTFontCreateWithName(w as CFString, 20, nil)
    let ps = CTFontCopyPostScriptName(f) as String
    let traits = CTFontCopyTraits(f) as NSDictionary
    let weight = (traits[kCTFontWeightTrait] as? NSNumber)?.doubleValue ?? .nan
    let fam = CTFontCopyFamilyName(f) as String
    // variation axes in use
    let vars = (CTFontCopyVariation(f) as NSDictionary?) ?? [:]
    print(String(format: "%-34@ -> %-34@ family=%@ weightTrait=%.3f variation=%@", w as NSString, ps as NSString, fam as NSString, weight, vars.description.replacingOccurrences(of: "\n", with: " ") as NSString))
}
// Metrics that matter for line boxes: ascent/descent/leading/xHeight/capHeight per face at 100pt
for w in ["CormorantGaramond-Regular", "CormorantGaramond-Italic", "Inter-Regular", "JetBrainsMono-Regular", "NotoSerifDevanagari-SemiBold"] {
    let f = CTFontCreateWithName(w as CFString, 100, nil)
    print(String(format: "%-30@ ascent=%.1f descent=%.1f leading=%.1f capH=%.1f xH=%.1f", w as NSString, CTFontGetAscent(f), CTFontGetDescent(f), CTFontGetLeading(f), CTFontGetCapHeight(f), CTFontGetXHeight(f)))
}
