import SwiftUI
import CoreText
import ImageIO
import UniformTypeIdentifiers
import Vision

let outDir = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "out")
let res = Bundle.module.url(forResource: "Res", withExtension: nil)!
for f in ["CormorantGaramond-Italic-VF.ttf", "NotoSerifDevanagari-VF.ttf", "JetBrainsMono-VF.ttf"] {
    var err: Unmanaged<CFError>?
    let ok = CTFontManagerRegisterFontsForURL(res.appendingPathComponent(f) as CFURL, .process, &err)
    print("register", f, ok)
}
for name in ["CormorantGaramond-Italic", "NotoSerifDevanagari-SemiBold", "JetBrainsMono-Regular"] {
    let f = CTFontCreateWithName(name as CFString, 20, nil)
    print("resolve", name, "->", CTFontCopyPostScriptName(f) as String)
}

func lit(_ img: CGImage) -> Int {   // pixels brighter than the black ground
    let w = img.width, h = img.height
    var data = [UInt8](repeating: 0, count: w * h * 4)
    let ctx = CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
    var n = 0
    for i in stride(from: 0, to: data.count, by: 4) where Int(data[i]) + Int(data[i + 1]) + Int(data[i + 2]) > 90 { n += 1 }
    return n
}
func save(_ img: CGImage, _ name: String) {
    let url = outDir.appendingPathComponent(name + ".png")
    let d = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(d, img, nil); CGImageDestinationFinalize(d)
}
@discardableResult func render<V: View>(_ name: String, _ v: V) -> CGImage? {
    let r = ImageRenderer(content: v.frame(width: 240, height: 120).background(Color.black).foregroundStyle(Color.white))
    r.scale = 2
    guard let img = r.cgImage else { print(name.padding(toLength: 16, withPad: " ", startingAt: 0), "NO IMAGE"); return nil }
    save(img, name)
    print(name.padding(toLength: 16, withPad: " ", startingAt: 0), "lit px", lit(img))
    return img
}

let plate: CGImage = {
    let src = CGImageSourceCreateWithURL(res.appendingPathComponent("plate.jpg") as CFURL, nil)!
    return CGImageSourceCreateImageAtIndex(src, 0, nil)!
}()

render("empty", Color.clear)
render("text-cormorant", Text(verbatim: "Tap to go on").font(.custom("CormorantGaramond-Italic", size: 22)))
render("text-deva", Text(verbatim: "\u{0939}\u{094D}\u{0930}\u{0940}\u{0903}").font(.custom("NotoSerifDevanagari-SemiBold", size: 46)))
render("canvas", Canvas { ctx, size in
    let c = CGPoint(x: size.width / 2, y: size.height / 2)
    ctx.fill(Path(ellipseIn: CGRect(x: c.x - 30, y: c.y - 30, width: 60, height: 60)),
             with: .radialGradient(Gradient(colors: [.white, .orange, .clear]), center: c, startRadius: 0, endRadius: 30))
    ctx.drawLayer { l in
        l.addFilter(.blur(radius: 4))
        l.addFilter(.shadow(color: .orange, radius: 6))
        l.blendMode = .plusLighter
        l.stroke(Path { p in p.move(to: CGPoint(x: 10, y: 10)); p.addLine(to: CGPoint(x: 230, y: 110)) }, with: .color(.white), lineWidth: 2)
    }
    if let t = ctx.resolveSymbol(id: 1) { ctx.draw(t, at: CGPoint(x: 40, y: 20)) }
} symbols: { Text(verbatim: "sym").font(.custom("JetBrainsMono-Regular", size: 10)).tag(1) })
render("blend-plusLighter", ZStack { Circle().fill(Color.orange.opacity(0.6)).frame(width: 60); Circle().fill(Color.blue.opacity(0.6)).frame(width: 60).offset(x: 30).blendMode(.plusLighter) })
render("blur-mask", Text(verbatim: "Hello").font(.system(size: 40)).blur(radius: 3).mask(LinearGradient(colors: [.white, .clear], startPoint: .top, endPoint: .bottom)))
render("drawingGroup", Circle().fill(Color.white).frame(width: 50).shadow(color: .orange, radius: 10).drawingGroup())
render("image-plate", Image(decorative: plate, scale: 1).resizable().scaledToFit().saturation(0.4).brightness(-0.3))
render("timeline", TimelineView(.animation) { ctx in Text(verbatim: "t \(Int(ctx.date.timeIntervalSince1970) % 1000)").font(.system(size: 30)) })
render("timeline-periodic", TimelineView(.periodic(from: .now, by: 1)) { ctx in Circle().fill(Color.white).frame(width: 40) })
render("scrollview", ScrollView { VStack { ForEach(0..<12) { i in Text(verbatim: "Line \(i)").font(.system(size: 18)) } } })
render("textfield", TextField("Code", text: .constant("ABC123")).textFieldStyle(.plain).font(.system(size: 24)))
render("texteditor", TextEditor(text: .constant("Her words here")).font(.system(size: 20)).scrollContentBackground(.hidden))
render("toggle", Toggle("Tick", isOn: .constant(true)))
render("picker-menu", Picker("Year", selection: .constant(1990)) { ForEach(1988..<1993) { Text(verbatim: "\($0)").tag($0) } }.pickerStyle(.menu))
render("button-plain", Button { } label: { Text(verbatim: "KEEP THE MARK").font(.system(size: 12)).padding(12).overlay(Capsule().stroke(Color.white)) }.buttonStyle(.plain))
render("sharelink", ShareLink(item: URL(string: "https://example.com")!) { Text(verbatim: "Keep").font(.system(size: 24)) })
render("geometry", GeometryReader { g in Text(verbatim: "w \(Int(g.size.width))").font(.system(size: 24)) })

// Vision: does OCR find a Han glyph in a render, and nothing in an English-only render?
func ocr(_ img: CGImage) -> [String] {
    let req = VNRecognizeTextRequest()
    req.recognitionLevel = .accurate
    req.recognitionLanguages = ["zh-Hans", "en-US"]
    req.usesLanguageCorrection = false
    try? VNImageRequestHandler(cgImage: img).perform([req])
    return (req.results ?? []).compactMap { $0.topCandidates(1).first?.string }
}
if let han = render("ocr-han", Text(verbatim: "Stillburn \u{9759} lamp").font(.system(size: 30))),
   let en = render("ocr-en", Text(verbatim: "Stillburn lamp").font(.custom("CormorantGaramond-Italic", size: 30))) {
    let a = ocr(han), b = ocr(en)
    func hasHan(_ s: [String]) -> Bool { s.joined().unicodeScalars.contains { (0x4E00...0x9FFF).contains($0.value) } }
    print("ocr han:", a, hasHan(a), " en:", b, hasHan(b))
    print("ocr revisions:", VNRecognizeTextRequest.supportedRevisions.map { $0 }, try VNRecognizeTextRequest().supportedRecognitionLanguages().contains("zh-Hans"))
}
