// Probe: FilePhoneStore's write options on macOS (tests run here), and backup exclusion.
import Foundation
let dir = URL(fileURLWithPath: CommandLine.arguments[1]).appendingPathComponent("AppSupport/Stillburn", isDirectory: true)
try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
var url = dir.appendingPathComponent("phone.json")
do { try Data("{\"v\":1}".utf8).write(to: url, options: [.atomic, .completeFileProtection]); print("write atomic+completeFileProtection: ok") }
catch { print("write atomic+completeFileProtection: FAILED", error) }
var v = URLResourceValues(); v.isExcludedFromBackup = true
do { try url.setResourceValues(v); print("isExcludedFromBackup set:", (try url.resourceValues(forKeys: [.isExcludedFromBackupKey])).isExcludedFromBackup ?? false) }
catch { print("isExcludedFromBackup: FAILED", error) }
print("read back:", String(decoding: try Data(contentsOf: url), as: UTF8.self))
// Decoding a web-shaped lamp: optional fields present as null, a native-only key absent.
struct Mark: Codable { var label: String; var day: String? }
struct Lamp: Codable { var local: UUID?; var id: String?; var mark: Mark? }
let web = #"{"id":null,"mark":null}"#
print("web-shaped lamp decodes:", (try? JSONDecoder().decode(Lamp.self, from: Data(web.utf8))) != nil)
struct StrictLamp: Codable { var local: UUID; var id: String?; var mark: Mark }
print("strict lamp decodes:", (try? JSONDecoder().decode(StrictLamp.self, from: Data(web.utf8))) != nil)
