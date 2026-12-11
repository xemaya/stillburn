// How a walk's golden and the app's transcript of it are read before they are compared (B; architecture.md 5.5,
// DEVIATIONS.json). A deviation that shows in a web walk's transcript is a rule that reads one side as the other would
// have written it, and every web walk is compared through all of them: WalkTests, and `StillburnWalk <id> --diff`. An
// ios walk's golden is the app's own, read as it is.
//
// - pending-lamp (LEAD REQUEST C-15): the app keeps the lamp before lightLamp and fills its id in after; the web keeps
//   it once, after. Read in the app's transcript: the `store lamp` just before `api POST /api/lamp` moves after it,
//   where the id's own `store lamp`, if there is one, stands for both.
// - storekit-shop (LEAD REQUEST C-16): the app's shop has no preview note (VOW.preview, the web's stand-in for the App
//   Store). Read in the golden: the note's line goes, with its `on`, and the items after it on that screen are numbered
//   one lower.
//
// The two rules are C's, from BackScriptTests (pendingLamp, withoutThePreviewNote), which reads the back scripts'
// lines the same way.

import Foundation
import StillburnRules

public enum GoldenRules {
    /// Both sides as they are compared, line by line, and the deviations that changed either.
    public struct Reading: Equatable, Sendable {
        public let golden: [String]
        public let mine: [String]
        public let applied: [String]

        public var matches: Bool { golden == mine }
    }

    /// A walk's golden and the app's transcript, read through every rule when the golden is the web's (`oracle`).
    public static func read(golden: String, mine: String, oracle: String) -> Reading {
        let g = lines(golden), m = lines(mine)
        guard oracle == "web" else { return Reading(golden: g, mine: m, applied: []) }
        let readMine = pendingLamp(m)
        let readGolden = withoutThePreviewNote(g)
        let applied = (readMine != m ? ["pending-lamp"] : []) + (readGolden != g ? ["storekit-shop"] : [])
        return Reading(golden: readGolden, mine: readMine, applied: applied)
    }

    /// A rendered transcript's lines, the empty one after its last newline included.
    public static func lines(_ s: String) -> [String] {
        s.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
    }

    /// Deviation pending-lamp, in the app's lines (rendered or trimmed).
    public static func pendingLamp(_ lines: [String]) -> [String] {
        var out = lines
        var i = 0
        while i + 1 < out.count {
            guard out[i].hasSuffix("  store lamp"), out[i + 1].contains("  api POST /api/lamp ") else {
                i += 1
                continue
            }
            let pending = out.remove(at: i)
            if !(i + 1 < out.count && out[i + 1].hasSuffix("  store lamp")) { out.insert(pending, at: i + 1) }
            i += 2
        }
        return out
    }

    /// Deviation storekit-shop, in the web's lines (rendered or trimmed).
    public static func withoutThePreviewNote(_ lines: [String]) -> [String] {
        guard let i = lines.firstIndex(where: { $0.hasSuffix("  + div.note \"\(VOW.preview)\"") }) else { return lines }
        let screenAt = lines[..<i].lastIndex { $0.contains("  screen ") } ?? -1
        let k = lines[(screenAt + 1)...i].filter { $0.contains("  + ") }.count
        let end = lines[(i + 1)...].firstIndex { $0.contains("  screen ") } ?? lines.count
        var out = Array(lines[..<i])
        for line in lines[(i + 1)..<end] {
            let ns = line as NSString
            let refs = itemRef.matches(in: line, range: NSRange(location: 0, length: ns.length))
            if refs.contains(where: { Int(ns.substring(with: $0.range(at: 1))) == k }) { continue }
            var l = line
            for m in refs.reversed() {
                let n = Int(ns.substring(with: m.range(at: 1)))!
                if n > k { l = (l as NSString).replacingCharacters(in: m.range, with: "#\(n - 1)") }
            }
            out.append(l)
        }
        return out + lines[end...]
    }

    private static let itemRef = try! NSRegularExpression(pattern: "#([0-9]+)")
}
