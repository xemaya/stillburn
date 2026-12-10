import Foundation
import ImageIO
import CoreGraphics
// Share of pixels that are the "unsupported view" placeholder yellow (#FFCC00-ish).
for path in CommandLine.arguments.dropFirst() {
    let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil)!
    let img = CGImageSourceCreateImageAtIndex(src, 0, nil)!
    let w = img.width, h = img.height
    var d = [UInt8](repeating: 0, count: w * h * 4)
    let ctx = CGContext(data: &d, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
    var y = 0
    for i in stride(from: 0, to: d.count, by: 4) where d[i] > 230 && d[i + 1] > 180 && d[i + 1] < 220 && d[i + 2] < 40 { y += 1 }
    print(URL(fileURLWithPath: path).lastPathComponent, "placeholder-yellow px:", y)
}
