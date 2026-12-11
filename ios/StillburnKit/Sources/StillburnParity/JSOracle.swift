// The web's own rules in JavaScriptCore (A; architecture.md 4.3): the bundle of rules.js, copy.js, safety.js,
// bounds.js and where.js (ios/tools/parity/bundle.mjs) in a JSContext, called through one JSON shim. What a JS
// function takes as a Date is passed as milliseconds and made a Date in the shim, so the shim is the only JS written
// here; everything it calls is the web's. The context reads the clock in the process's own zone: a job that reads
// the local clock runs in a process started with TZ set to its zone (a context never follows a zone change).

import Foundation
import JavaScriptCore

struct ParityError: Error, CustomStringConvertible {
    let description: String
    init(_ d: String) { description = d }
}

// MARK: - JSON values

/// What both sides give, as JSON. Strings compare scalar for scalar (Swift's `==` calls "é" and "e" + U+0301 equal),
/// numbers exactly, and a missing key equals null (a JS object may leave out what Swift writes as nil).
indirect enum Value: Codable, CustomStringConvertible {
    case null
    case bool(Bool)
    case number(Double)
    case string(String)
    case array([Value])
    case object([String: Value])

    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null }
        else if let b = try? c.decode(Bool.self) { self = .bool(b) }
        else if let n = try? c.decode(Double.self) { self = .number(n) }
        else if let s = try? c.decode(String.self) { self = .string(s) }
        else if let a = try? c.decode([Value].self) { self = .array(a) }
        else { self = .object(try c.decode([String: Value].self)) }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .null: try c.encodeNil()
        case .bool(let b): try c.encode(b)
        case .number(let n): try c.encode(n)
        case .string(let s): try c.encode(s)
        case .array(let a): try c.encode(a)
        case .object(let o): try c.encode(o)
        }
    }

    static func n(_ i: Int) -> Value { .number(Double(i)) }
    static func opt(_ s: String?) -> Value { s.map(Value.string) ?? .null }

    subscript(_ k: String) -> Value { if case .object(let o) = self { return o[k] ?? .null }; return .null }
    subscript(_ i: Int) -> Value { if case .array(let a) = self, i < a.count { return a[i] }; return .null }
    var array: [Value] { if case .array(let a) = self { return a }; return [] }
    var string: String? { if case .string(let s) = self { return s }; return nil }

    /// Equal as the web would see it.
    static func same(_ a: Value, _ b: Value) -> Bool {
        switch (a, b) {
        case (.null, .null): return true
        case let (.bool(x), .bool(y)): return x == y
        case let (.number(x), .number(y)): return x == y
        case let (.string(x), .string(y)): return x.unicodeScalars.elementsEqual(y.unicodeScalars)
        case let (.array(x), .array(y)): return x.count == y.count && zip(x, y).allSatisfy { same($0, $1) }
        case let (.object(x), .object(y)): return Set(x.keys).union(y.keys).allSatisfy { same(x[$0] ?? .null, y[$0] ?? .null) }
        default: return false
        }
    }

    /// Compact JSON, every scalar outside printable ASCII written as \u escapes (UTF-16, as JSON does), so a
    /// difference in an invisible character can be seen.
    var description: String {
        switch self {
        case .null: return "null"
        case .bool(let b): return String(b)
        case .number(let n): return n == n.rounded() && abs(n) < 1e15 ? String(Int(n)) : String(n)
        case .string(let s): return Value.quote(s)
        case .array(let a): return "[" + a.map(\.description).joined(separator: ",") + "]"
        case .object(let o): return "{" + o.keys.sorted().map { Value.quote($0) + ":" + o[$0]!.description }.joined(separator: ",") + "}"
        }
    }

    static func quote(_ s: String) -> String {
        var out = "\""
        for u in s.utf16 {
            switch u {
            case 0x22: out += "\\\""
            case 0x5C: out += "\\\\"
            case 0x20...0x7E: out.unicodeScalars.append(Unicode.Scalar(u)!)
            default:
                let h = String(u, radix: 16, uppercase: true)
                out += "\\u" + String(repeating: "0", count: 4 - h.count) + h
            }
        }
        return out + "\""
    }
}

// MARK: - The oracle

final class JSOracle {
    private let context: JSContext
    private let caller: JSValue
    private let thrown = Thrown()
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    private final class Thrown { var message: String? }

    /// The shim: one entry per function under test, each calling the web's own function. Dates go in as milliseconds.
    private static let shim = """
    var __parity = (function () {
      var R = SB['rules.js'], C = SB['copy.js'], S = SB['safety.js'], B = SB['bounds.js'], W = SB['where.js'];
      var at = function (ms) { return new Date(ms); };
      return {
        flagsCrisis: function (t) { return S.flagsCrisis(t); },
        normalised: function (t) { return S.normalised(t); },
        declineOf: function (t) { return B.declineOf(t); },
        matterNumber: function (t) { return R.matterNumber(t); },
        castLot: function (o) { return R.castLot(o); },
        lotFor: function (o) { return R.lotFor(o); },
        civilOf: function (ms, b) { return R.civilOf(at(ms), b); },
        guessDoor: function (ms) { return R.guessDoor(at(ms)); },
        arrivalLine: function (ms, holiday, fullMoon, weekday) {
          return C.arrivalLine({ date: at(ms), holiday: holiday, fullMoon: fullMoon, weekday: weekday });
        },
        arrivalMeta: function (ms, weekday, phase) { return C.arrivalMeta({ date: at(ms), weekday: weekday, phase: phase }); },
        tonightOf: function (o) { return R.tonightOf(o); },
        tonightLine: function (t, act) { return C.tonightLine(t, { act: act }); },
        loosenNight: function (o) { return R.loosenNight(o); },
        whenToAct: function (o) { return R.whenToAct(o); },
        moon: function (ms) { return [R.moonAge(at(ms)), R.moonPhase(at(ms)), R.isFullMoon(at(ms))]; },
        countryOf: function (zone, languages) { return W.countryOf(zone, languages); },
        trim: function (s) { return s.trim(); },
        splitSpaces: function (s) { return s.trim().split(/\\s+/); },
        lower: function (s) { return s.toLowerCase(); },
        upper: function (s) { return s.toUpperCase(); },
        length: function (s) { return s.length; },
        zone: function () { return Intl.DateTimeFormat().resolvedOptions().timeZone; }
      };
    })();
    function __call(name, args) {
      var r = __parity[name].apply(null, JSON.parse(args));
      return r === undefined ? 'null' : JSON.stringify(r);
    }
    """

    init(bundle source: String) throws {
        guard let vm = JSVirtualMachine(), let ctx = JSContext(virtualMachine: vm) else { throw ParityError("no JSContext") }
        context = ctx
        let thrown = self.thrown
        ctx.exceptionHandler = { _, e in thrown.message = e?.toString() ?? "an exception" }
        ctx.evaluateScript(source)
        if let m = thrown.message { throw ParityError("the bundle threw: \(m)") }
        ctx.evaluateScript(JSOracle.shim)
        if let m = thrown.message { throw ParityError("the shim threw: \(m)") }
        guard let f = ctx.objectForKeyedSubscript("__call"), !f.isUndefined else { throw ParityError("no __call in the context") }
        caller = f
    }

    /// The web's answer for `name` over `args`, as JSON.
    func call(_ name: String, _ args: [Value]) throws -> Value {
        let text = String(decoding: try encoder.encode(args), as: UTF8.self)
        thrown.message = nil
        let r = caller.call(withArguments: [name, text])
        if let m = thrown.message { throw ParityError("\(name) threw: \(m)") }
        guard let out = r?.toString() else { throw ParityError("\(name) gave nothing") }
        return try decoder.decode(Value.self, from: Data(out.utf8))
    }

    /// The zone the context reads its clock in.
    func zone() throws -> String { try call("zone", []).string ?? "" }
}
