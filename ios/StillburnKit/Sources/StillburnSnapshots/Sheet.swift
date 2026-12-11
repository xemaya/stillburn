// Contact sheets and pairs (D; architecture.md 6 Output): frames six to a row with a caption under each, and the web
// reference beside the native frame, both at the refs' 2x, with an optional 8 pt grid over each.

import SwiftUI
import StillburnKit

enum ContactSheet {
    struct Cell: Identifiable {
        let id: Int
        let image: CGImage
        let caption: String
    }

    /// Six columns; each frame drawn at half its point size, its caption in mono under it.
    static func make(_ cells: [Cell], size: Metrics, title: String) -> CGImage? {
        guard !cells.isEmpty else { return nil }
        let w = size.width / 2, h = size.height / 2, gap = 16.0, columns = 6
        let rows = stride(from: 0, to: cells.count, by: columns).map { Array(cells[$0..<min($0 + columns, cells.count)]) }
        let width = gap + Double(columns) * (w + gap)
        let height = gap + 28 + Double(rows.count) * (h + 22 + gap)
        let view = VStack(alignment: .leading, spacing: gap) {
            Text(verbatim: title).font(Faces.mono(12)).foregroundStyle(Palette.pearl).frame(height: 28 - gap + 12, alignment: .bottom)
            ForEach(rows.indices, id: \.self) { r in
                HStack(alignment: .top, spacing: gap) {
                    ForEach(rows[r]) { c in
                        VStack(spacing: 6) {
                            Image(decorative: c.image, scale: Double(c.image.width) / size.width)
                                .resizable()
                                .frame(width: w, height: h)
                                .overlay(Rectangle().strokeBorder(Palette.pearl.opacity(0.18), lineWidth: 1))
                            Text(verbatim: c.caption).font(Faces.mono(10)).foregroundStyle(Palette.pearlDim).lineLimit(1)
                                .frame(width: w, height: 16)
                        }
                    }
                }
            }
        }
        .padding(gap)
        .frame(width: width, height: height, alignment: .topLeading)
        .background(Color(red: 0.03, green: 0.03, blue: 0.035))
        return Renderer.image(view, width: width, height: height, scale: 1)
    }
}

enum Pairs {
    /// Web | native, each at its point size, labelled, with the 8 pt grid if asked.
    static func make(web: CGImage, native: CGImage, size: Metrics, name: String, grid: Bool) -> CGImage? {
        let gap = 24.0
        let width = size.width * 2 + gap * 3
        let height = size.height + 44 + gap
        func panel(_ image: CGImage, _ label: String) -> some View {
            VStack(alignment: .leading, spacing: 8) {
                Text(verbatim: label).font(Faces.mono(11)).foregroundStyle(Palette.pearlDim).frame(height: 14)
                Image(decorative: image, scale: Double(image.width) / size.width)
                    .resizable()
                    .frame(width: size.width, height: size.height)
                    .overlay { if grid { Grid8() } }
            }
        }
        let view = HStack(alignment: .top, spacing: gap) {
            panel(web, "web  " + name)
            panel(native, "native  " + name)
        }
        .padding(gap)
        .frame(width: width, height: height, alignment: .topLeading)
        .background(Color(red: 0.03, green: 0.03, blue: 0.035))
        return Renderer.image(view, width: width, height: height, scale: 2)
    }

    /// Overview sheets of the pairs: three pairs to a row, four rows to a sheet, each frame at half its point size.
    static func sheets(_ pairs: [(name: String, web: CGImage, native: CGImage)], size: Metrics, title: String) -> [CGImage] {
        let w = size.width / 2, h = size.height / 2, gap = 14.0, inner = 4.0, perRow = 3, rowsPerSheet = 4
        let cellW = w * 2 + inner
        var out: [CGImage] = []
        for start in stride(from: 0, to: pairs.count, by: perRow * rowsPerSheet) {
            let chunk = Array(pairs[start..<min(start + perRow * rowsPerSheet, pairs.count)])
            let rows = stride(from: 0, to: chunk.count, by: perRow).map { Array(chunk[$0..<min($0 + perRow, chunk.count)]) }
            let width = gap + Double(perRow) * (cellW + gap)
            let height = gap + 26 + Double(rows.count) * (h + 20 + gap)
            let view = VStack(alignment: .leading, spacing: gap) {
                Text(verbatim: "\(title) · web | native · \(start / (perRow * rowsPerSheet) + 1)").font(Faces.mono(12))
                    .foregroundStyle(Palette.pearl).frame(height: 12)
                ForEach(rows.indices, id: \.self) { r in
                    HStack(alignment: .top, spacing: gap) {
                        ForEach(rows[r].indices, id: \.self) { k in
                            let p = rows[r][k]
                            VStack(spacing: 4) {
                                HStack(spacing: inner) {
                                    Image(decorative: p.web, scale: Double(p.web.width) / size.width).resizable().frame(width: w, height: h)
                                    Image(decorative: p.native, scale: Double(p.native.width) / size.width).resizable().frame(width: w, height: h)
                                }
                                Text(verbatim: p.name).font(Faces.mono(10)).foregroundStyle(Palette.pearlDim).frame(height: 16)
                            }
                        }
                    }
                }
            }
            .padding(gap)
            .frame(width: width, height: height, alignment: .topLeading)
            .background(Color(red: 0.03, green: 0.03, blue: 0.035))
            if let img = Renderer.image(view, width: width, height: height, scale: 2) { out.append(img) }
        }
        return out
    }

    /// An 8 pt grid, every fourth line a little stronger.
    struct Grid8: View {
        var body: some View {
            Canvas { ctx, s in
                var k = 0
                var x = 0.0
                while x <= s.width {
                    ctx.fill(Path(CGRect(x: x, y: 0, width: 0.5, height: s.height)), with: .color(.white.opacity(k % 4 == 0 ? 0.16 : 0.07)))
                    x += 8
                    k += 1
                }
                k = 0
                var y = 0.0
                while y <= s.height {
                    ctx.fill(Path(CGRect(x: 0, y: y, width: s.width, height: 0.5)), with: .color(.white.opacity(k % 4 == 0 ? 0.16 : 0.07)))
                    y += 8
                    k += 1
                }
            }
            .allowsHitTesting(false)
        }
    }
}
