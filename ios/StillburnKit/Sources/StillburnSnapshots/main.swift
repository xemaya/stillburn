// StillburnSnapshots (D; architecture.md 6): renders walks and the catalogue to PNG with ImageRenderer at the phone
// sizes and variants, lays the catalogue beside the web's references (pairs), runs the checks, and writes a local
// gallery. Exit status 1 when a check fails.
//
//   swift run StillburnSnapshots [--walks all|<ids>] [--catalog] [--specimens] [--sizes pro,se,max] [--scale 2|3]
//                                [--variants base,reduce,contrast,bold] [--out <dir>] [--pairs <ref dir>] [--grid]
//                                [--ocr [all] | --no-ocr] [--icon] [--only <ref,...>] [--string-checks]

import Foundation
import CoreGraphics
import StillburnFlow
import StillburnKit
import StillburnTestSupport

struct Options {
    var walks: String?
    var catalog = false
    var specimens = false
    var sizes: [PhoneSize] = [PhoneSize.named("pro")!, PhoneSize.named("se")!]
    var scale = 2.0
    var variants: [Variant] = Variant.all
    var out = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent(".snapshots/latest")
    var pairs: URL?
    var grid = false
    /// Vision reads the base frames for Han glyphs by default; `--ocr all` reads every variant, `--no-ocr` none.
    var ocr = OCRScope.base
    var icon = false
    var only: Set<String>?
    var stringChecks = false

    static func parse(_ args: [String]) throws -> Options {
        var o = Options()
        var i = 1
        func value() throws -> String {
            i += 1
            guard i < args.count else { throw HarnessError("\(args[i - 1]) needs a value") }
            return args[i]
        }
        while i < args.count {
            switch args[i] {
            case "--walks": o.walks = try value()
            case "--catalog": o.catalog = true
            case "--specimens": o.specimens = true
            case "--sizes": o.sizes = try value().split(separator: ",").compactMap { PhoneSize.named(String($0)) }
            case "--scale": o.scale = Double(try value()) ?? 2
            case "--variants": o.variants = try value().split(separator: ",").compactMap { Variant.named(String($0)) }
            case "--out": o.out = URL(fileURLWithPath: try value())
            case "--pairs": o.pairs = URL(fileURLWithPath: try value())
            case "--grid": o.grid = true
            case "--ocr":
                if i + 1 < args.count, args[i + 1] == "all" { o.ocr = .all; i += 1 } else { o.ocr = .base }
            case "--no-ocr": o.ocr = .none
            case "--icon": o.icon = true
            case "--only": o.only = Set(try value().split(separator: ",").map(String.init))
            case "--string-checks": o.stringChecks = true
            default: throw HarnessError("unknown option \(args[i])")
            }
            i += 1
        }
        if !o.variants.contains(.base) { o.variants.insert(.base, at: 0) }
        return o
    }
}

enum OCRScope { case none, base, all }

func say(_ s: String) { FileHandle.standardError.write(Data((s + "\n").utf8)) }

let options: Options
do { options = try Options.parse(CommandLine.arguments) } catch {
    say("StillburnSnapshots: \(error)")
    exit(2)
}
guard Faces.register() else {
    say("StillburnSnapshots: the bundled faces did not register")
    exit(1)
}

let broken = Checks.selfTest(ocr: options.ocr != .none)
if !broken.isEmpty {
    for b in broken { say("StillburnSnapshots: self-test: \(b)") }
    exit(1)
}

let out = options.out
let fm = FileManager.default
// Only what this run writes is cleared: the size folders, the pairs and the reports.
for sub in ["pro", "se", "max", "pairs", "layout.json", "layout-diff.json", "overflow.json", "yellow.json", "ocr.json", "strings.json",
            "catalog-skipped.json", "index.html", "app-icon.png"] {
    try? fm.removeItem(at: out.appendingPathComponent(sub))
}
try fm.createDirectory(at: out, withIntermediateDirectories: true)

let checks = Checks()
checks.runStringChecks = options.stringChecks
var gallery = Gallery()

func emit(_ name: String, _ frame: Frame, to url: URL, variant: Variant) {
    do { try PNG.write(frame.image, to: url) } catch { say("StillburnSnapshots: \(error)") }
    checks.yellow(name, frame.image)
    checks.texts(name, frame.texts)
    if options.ocr == .all || (options.ocr == .base && variant == .base) {
        for h in OCR.han(in: frame.image, masking: frame.art, scale: frame.scale) { checks.ocr.append(Finding(frame: name, what: h)) }
    }
}

// MARK: Icon

if options.icon {
    guard let img = Renderer.image(AppIconView(), width: 1024, height: 1024, scale: 1, opaque: true) else {
        say("StillburnSnapshots: the icon did not render")
        exit(1)
    }
    try PNG.write(img, to: out.appendingPathComponent("app-icon.png"))
    say("StillburnSnapshots: \(out.path)/app-icon.png")
    if options.walks == nil && !options.catalog && !options.specimens { exit(0) }
}

// MARK: Walks

if let spec = options.walks {
    for walk in WalkShots.walks(spec) {
        let (frames, outcome) = await WalkShots.run(walk, sizes: options.sizes, variants: options.variants, scale: options.scale)
        say("StillburnSnapshots: walk \(walk.id): \(frames.count) frames, \(outcome)")
        for size in options.sizes {
            let dir = out.appendingPathComponent(size.name).appendingPathComponent(walk.id)
            var texts: [[String: String]] = []
            for v in options.variants {
                var cells: [ContactSheet.Cell] = []
                for wf in frames {
                    guard let f = wf.frames[size.name]?[v] else { continue }
                    let file = String(format: "%02d-%@%@.png", wf.index, wf.name, v.suffix)
                    emit("\(size.name)/\(walk.id)/\(file)", f, to: dir.appendingPathComponent(file), variant: v)
                    cells.append(ContactSheet.Cell(id: wf.index, image: f.image, caption: String(format: "%02d %@ t=%.0f", wf.index, wf.name, wf.t)))
                    if v == .base {
                        texts.append(["frame": file, "t": String(format: "%.0f", wf.t), "texts": f.texts.joined(separator: " | ")])
                    }
                }
                if let sheet = ContactSheet.make(cells, size: size.metrics, title: "\(walk.id) · \(size.name) · \(v.name)") {
                    let name = "sheet\(v.suffix).png"
                    try PNG.write(sheet, to: dir.appendingPathComponent(name))
                    gallery.sheets.append(("\(size.name)/\(walk.id)/\(name)", "\(walk.id) \(size.name) \(v.name)"))
                }
            }
            // A walk that stops before its first moment (its scripts not ported yet) draws nothing, and no frame or
            // sheet made its folder: its texts list is empty, and still written.
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let enc = JSONEncoder()
            enc.outputFormatting = [.prettyPrinted, .sortedKeys]
            try enc.encode(texts).write(to: dir.appendingPathComponent("texts.json"))
        }
    }
}

// MARK: Catalogue

/// The web's full-page captures (map-look appendix A), by the catalogue view they show whole.
let fullPages = ["26-reading": "26b-reading-full"]

if options.catalog || options.specimens {
    var skipped: [String: [String]] = [:]
    var cellsBySize: [String: [Variant: [ContactSheet.Cell]]] = [:]
    var pairsBySize: [String: [(name: String, web: CGImage, native: CGImage)]] = [:]
    var k = 0
    for view in CatalogData.views {
        if let only = options.only, !only.contains(view.name) { continue }
        if options.specimens && !options.catalog && !view.specimen { continue }
        // Each view at its own size; the pro views at max too, when max is asked for (no web reference there).
        var sizes = options.sizes.filter { $0.name == view.size }
        if view.size == "pro", let max = options.sizes.first(where: { $0.name == "max" }) { sizes.append(max) }
        guard !sizes.isEmpty else { continue }
        let staged = await CatalogBuilder(view).build()
        if !staged.skipped.isEmpty { skipped[view.name] = staged.skipped }
        k += 1
        for size in sizes {
            let dir = out.appendingPathComponent(size.name).appendingPathComponent("catalog")
            for v in options.variants {
                guard let f = Renderer.render(staged.stage, at: staged.t, size: size.metrics, variant: v, scale: options.scale,
                                              drafts: staged.drafts) else { continue }
                let file = view.name + v.suffix + ".png"
                emit("\(size.name)/catalog/\(file)", f, to: dir.appendingPathComponent(file), variant: v)
                checks.overflow("\(size.name)/catalog/\(file)", staged.stage, f, size.metrics)
                cellsBySize[size.name, default: [:]][v, default: []].append(ContactSheet.Cell(id: k, image: f.image, caption: view.name))
                guard v == .base, size.name == view.size else { continue }
                checks.compare(staged, f)
                if let refs = options.pairs, let web = PNG.read(refs.appendingPathComponent(view.name + ".png")),
                   let pair = Pairs.make(web: web, native: f.image, size: size.metrics, name: view.name, grid: options.grid) {
                    let p = "pairs/\(view.name).png"
                    try PNG.write(pair, to: out.appendingPathComponent(p))
                    gallery.pairs.append((p, view.name))
                    pairsBySize[size.name, default: []].append((view.name, web, f.image))
                }
                // The web's full-page capture of the same screen, beside the stage drawn as tall (map-look appendix A).
                if let refs = options.pairs, let full = fullPages[view.name], let web = PNG.read(refs.appendingPathComponent(full + ".png")) {
                    let m = size.metrics
                    let tall = (Double(web.height) / Double(web.width) * m.width).rounded()
                    let page = Metrics(width: m.width, height: tall, top: m.top, bottom: m.bottom)
                    if let f = Renderer.render(staged.stage, at: staged.t, size: m, variant: v, scale: options.scale, drafts: staged.drafts,
                                               canvas: tall),
                       let pair = Pairs.make(web: web, native: f.image, size: page, name: full, grid: options.grid) {
                        emit("\(size.name)/catalog/\(full).png", f, to: dir.appendingPathComponent(full + ".png"), variant: v)
                        let p = "pairs/\(full).png"
                        try PNG.write(pair, to: out.appendingPathComponent(p))
                        gallery.pairs.append((p, full))
                    }
                }
            }
        }
    }
    for (size, byVariant) in cellsBySize {
        guard let metrics = PhoneSize.named(size)?.metrics else { continue }
        for v in options.variants {
            guard let cells = byVariant[v], let sheet = ContactSheet.make(cells, size: metrics, title: "catalogue · \(size) · \(v.name)") else { continue }
            let name = "\(size)/catalog/sheet\(v.suffix).png"
            try PNG.write(sheet, to: out.appendingPathComponent(name))
            gallery.sheets.append((name, "catalogue \(size) \(v.name)"))
        }
    }
    for (size, pairs) in pairsBySize.sorted(by: { $0.key > $1.key }) {
        guard let metrics = PhoneSize.named(size)?.metrics else { continue }
        for (i, img) in Pairs.sheets(pairs, size: metrics, title: "pairs · \(size)").enumerated() {
            let name = "pairs/sheet-\(size)-\(i + 1).png"
            try PNG.write(img, to: out.appendingPathComponent(name))
            gallery.sheets.append((name, "web | native \(size) \(i + 1)"))
        }
    }
    let enc = JSONEncoder()
    enc.outputFormatting = [.prettyPrinted, .sortedKeys]
    try enc.encode(skipped).write(to: out.appendingPathComponent("catalog-skipped.json"))
    if options.pairs != nil && gallery.pairs.isEmpty {
        say("StillburnSnapshots: no web references found for pairs (copy the gallery's PNGs into the --pairs folder)")
    }
}

// MARK: The acts

// E's tests (ParticlesTests, MarkImageTests; `swift test` runs before this in test.sh) draw every act at its start,
// halfway and its end, and the kept mark, into <out>/acts/ at the pro size. They are checked here as the other frames
// are (the yellow, Vision's Han glyphs) and laid on a contact sheet in the web's order. This run never clears them.
if options.catalog {
    let acts = out.appendingPathComponent("acts")
    let order = ["burn", "seal", "untie", "lamp", "sendoff", "callback"]
    func key(_ file: String) -> (Int, Int) {
        let name = String(file.dropLast(4))
        let act = String(name[..<(name.lastIndex(of: "-") ?? name.endIndex)])
        return (order.firstIndex(of: act) ?? order.count, Int(name.split(separator: "-").last ?? "") ?? 0)
    }
    let files = ((try? fm.contentsOfDirectory(atPath: acts.path)) ?? [])
        .filter { $0.hasSuffix(".png") && $0 != "sheet.png" && $0 != "mark.png" }
        .sorted { key($0) < key($1) }
    var cells: [ContactSheet.Cell] = []
    for file in files {
        guard let img = PNG.read(acts.appendingPathComponent(file)) else { continue }
        checks.yellow("acts/\(file)", img)
        if options.ocr != .none {
            for h in OCR.han(in: img) { checks.ocr.append(Finding(frame: "acts/\(file)", what: h)) }
        }
        cells.append(ContactSheet.Cell(id: cells.count + 1, image: img, caption: String(file.dropLast(4))))
    }
    if let sheet = ContactSheet.make(cells, size: .pro, title: "acts · pro · base (E's tests)") {
        try PNG.write(sheet, to: acts.appendingPathComponent("sheet.png"))
        gallery.sheets.append(("acts/sheet.png", "acts pro base"))
    }
    if fm.fileExists(atPath: acts.appendingPathComponent("mark.png").path) {
        gallery.sheets.append(("acts/mark.png", "the kept mark"))
    }
    say("StillburnSnapshots: acts: \(cells.count) frames from the tests" + (cells.isEmpty ? " (run swift test first)" : ""))
}

try checks.write(to: out)
gallery.summary = checks.summary
try gallery.html().write(to: out.appendingPathComponent("index.html"), atomically: true, encoding: .utf8)
say("StillburnSnapshots: \(checks.summary)")
say("StillburnSnapshots: \(out.path)/index.html")
exit(checks.failed ? 1 : 0)
