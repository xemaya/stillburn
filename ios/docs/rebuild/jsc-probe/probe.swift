import Foundation
import JavaScriptCore

func ms(_ t0: DispatchTime) -> Double { Double(DispatchTime.now().uptimeNanoseconds - t0.uptimeNanoseconds) / 1e6 }

let src = try! String(contentsOfFile: CommandLine.arguments[1], encoding: .utf8)
var t0 = DispatchTime.now()
let vm = JSVirtualMachine()!
let ctx = JSContext(virtualMachine: vm)!
ctx.exceptionHandler = { _, e in print("JS exception:", e?.toString() ?? "?") }
print(String(format: "context: %.2f ms", ms(t0)))
t0 = DispatchTime.now()
ctx.evaluateScript(src)
print(String(format: "evaluate 5 modules (%d chars): %.2f ms", src.count, ms(t0)))

// one call through a JSON shim: name + args in, JSON out
ctx.evaluateScript("""
var __call = function(mod, fn, argsJSON) { var a = JSON.parse(argsJSON); return JSON.stringify(SB[mod][fn].apply(null, a)); };
""")
let call = ctx.objectForKeyedSubscript("__call")!
func js(_ mod: String, _ fn: String, _ args: String) -> String { call.call(withArguments: [mod, fn, args])!.toString() }

t0 = DispatchTime.now()
print(js("rules.js", "chartOf", #"[{"y":1990,"m":5,"d":17}]"#))
print(String(format: "first chartOf: %.2f ms", ms(t0)))
t0 = DispatchTime.now()
var n = 0
for y in 1930...2008 { for m in 1...12 { _ = js("rules.js", "chartOf", "[{\"y\":\(y),\"m\":\(m),\"d\":15}]"); n += 1 } }
print(String(format: "%d chartOf calls: %.2f ms (%.1f us each)", n, ms(t0), ms(t0) * 1000 / Double(n)))
t0 = DispatchTime.now()
let sk = js("rules.js", "skeleton", #"[{"door":"love","shadowKey":"left","line":"Since they left, you keep the door open and call it hope, and it's wearing you down.","natal":15,"sealed":{"y":2026,"m":12,"d":10}}]"#)
print(String(format: "skeleton: %.2f ms -> %@", ms(t0), String(sk.prefix(160))))
t0 = DispatchTime.now()
for i in 0..<500 { _ = js("safety.js", "flagsCrisis", "[\"I keep thinking about the meeting \(i) and I can't sleep\"]") }
print(String(format: "500 flagsCrisis: %.2f ms", ms(t0)))
print(js("safety.js", "flagsCrisis", #"["i want to kill myself"]"#), js("bounds.js", "declineOf", #"["should I buy bitcoin tonight"]"#))
// time zone: what does the context think local time is?
print("local hour of epoch 0:", ctx.evaluateScript("new Date(0).getHours() + ' ' + Intl.DateTimeFormat().resolvedOptions().timeZone")!.toString()!)
setenv("TZ", "Pacific/Auckland", 1); tzset()
NSTimeZone.default = TimeZone(identifier: "Pacific/Auckland")!
print("after TZ change, same context:", ctx.evaluateScript("new Date(0).getHours() + ' ' + Intl.DateTimeFormat().resolvedOptions().timeZone")!.toString()!)
let ctx2 = JSContext(virtualMachine: JSVirtualMachine())!
print("after TZ change, new VM:", ctx2.evaluateScript("new Date(0).getHours() + ' ' + Intl.DateTimeFormat().resolvedOptions().timeZone")!.toString()!)
