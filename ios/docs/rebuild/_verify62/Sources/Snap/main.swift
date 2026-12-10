import SwiftUI
import F
let m = Model()
await m.bump()
let r = ImageRenderer(content: V(m: m)); r.scale = 2
if let img = r.cgImage { print("png", img.width, img.height, fontURL() != nil) } else { print("no image") }
