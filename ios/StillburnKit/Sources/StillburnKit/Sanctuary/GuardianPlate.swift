import SwiftUI

/// The face of the shrine card. Shows the commissioned woodblock plate when one
/// is bundled for this Guardian; otherwise draws a line-engraving placeholder.
struct GuardianPlate: View {
    let guardian: Guardian
    let index: Int

    var body: some View {
        if let plate = GuardianLibrary.shared.plate(for: guardian) {
            // Each plate carries about 3% of empty border; the card has its own
            // edge, so the engraving is drawn right up to it.
            Image(decorative: plate, scale: 1).resizable().scaledToFill().scaleEffect(1.055)
        } else {
            PlaceholderEngraving(index: index)
        }
    }
}

/// A seated figure under a shrine arch, in ivory line on lacquer. Stands in for
/// the eight plates; every Guardian looks nearly alike until the art arrives.
struct PlaceholderEngraving: View {
    let index: Int

    var body: some View {
        Canvas { ctx, size in
            ctx.scaleBy(x: size.width / 290, y: size.height / 387)
            let ink = { (a: Double) in GraphicsContext.Shading.color(Palette.ivory.opacity(a)) }
            let ground = GraphicsContext.Shading.color(Palette.urushi)

            func arch(_ inset: CGFloat) -> Path {
                var p = Path()
                p.move(to: CGPoint(x: 18 + inset, y: 371 - inset))
                p.addLine(to: CGPoint(x: 18 + inset, y: 145))
                p.addArc(center: CGPoint(x: 145, y: 145), radius: 127 - inset, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
                p.addLine(to: CGPoint(x: 272 - inset, y: 371 - inset))
                p.closeSubpath()
                return p
            }

            // woodblock hatching inside the arch
            var hatch = ctx
            hatch.clip(to: arch(0))
            var lines = Path()
            for y in stride(from: 20.0, to: 372.0, by: 4.0) {
                lines.move(to: CGPoint(x: 18, y: y))
                lines.addLine(to: CGPoint(x: 272, y: y))
            }
            hatch.stroke(lines, with: ink(0.07), lineWidth: 0.5)

            ctx.stroke(arch(0), with: ink(0.8), lineWidth: 0.9)
            ctx.stroke(arch(6), with: ink(0.32), lineWidth: 0.6)

            // mandorla and halo
            ctx.stroke(Path(ellipseIn: CGRect(x: 51, y: 80, width: 188, height: 264)), with: ink(0.28), lineWidth: 0.6)
            ctx.stroke(Path(ellipseIn: CGRect(x: 87, y: 92, width: 116, height: 116)), with: ink(0.7), lineWidth: 0.8)
            let rays = 32 + index * 4
            var rayPath = Path()
            for i in 0..<rays {
                let a = Double(i) / Double(rays) * 2 * .pi
                let r1 = 62.0 + (i % 2 == 1 ? 9 : 17)
                rayPath.move(to: CGPoint(x: 145 + cos(a) * 62, y: 150 + sin(a) * 62))
                rayPath.addLine(to: CGPoint(x: 145 + cos(a) * r1, y: 150 + sin(a) * r1))
            }
            ctx.stroke(rayPath, with: ink(0.42), lineWidth: 0.6)

            // seated figure
            var torso = Path()
            torso.move(to: CGPoint(x: 112, y: 184))
            torso.addQuadCurve(to: CGPoint(x: 178, y: 184), control: CGPoint(x: 145, y: 168))
            torso.addQuadCurve(to: CGPoint(x: 204, y: 262), control: CGPoint(x: 196, y: 222))
            torso.addLine(to: CGPoint(x: 86, y: 262))
            torso.addQuadCurve(to: CGPoint(x: 112, y: 184), control: CGPoint(x: 94, y: 222))
            torso.closeSubpath()
            ctx.fill(torso, with: ground)
            ctx.stroke(torso, with: ink(0.86), lineWidth: 1)

            let head = Path(ellipseIn: CGRect(x: 128, y: 135, width: 34, height: 34))
            ctx.fill(head, with: ground)
            ctx.stroke(head, with: ink(0.86), lineWidth: 1)
            var crown = Path()
            crown.addArc(center: CGPoint(x: 145, y: 133), radius: 6, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
            ctx.stroke(crown, with: ink(0.86), lineWidth: 1)

            var folds = Path()
            for i in 0..<5 {
                let k = CGFloat(i)
                folds.move(to: CGPoint(x: 118 + k * 4, y: 196 + k * 9))
                folds.addQuadCurve(to: CGPoint(x: 172 - k * 4, y: 196 + k * 9), control: CGPoint(x: 145, y: 206 + k * 11))
            }
            ctx.stroke(folds, with: ink(0.4), lineWidth: 0.6)

            let hands = Path(ellipseIn: CGRect(x: 126, y: 233, width: 38, height: 14))
            ctx.fill(hands, with: ground)
            ctx.stroke(hands, with: ink(0.86), lineWidth: 1)
            let legs = Path(ellipseIn: CGRect(x: 79, y: 247, width: 132, height: 38))
            ctx.fill(legs, with: ground)
            ctx.stroke(legs, with: ink(0.86), lineWidth: 1)

            // lotus seat
            var petals = Path()
            for i in -4...4 {
                let x = 145 + CGFloat(i) * 17
                petals.move(to: CGPoint(x: x - 10, y: 290))
                petals.addQuadCurve(to: CGPoint(x: x + 10, y: 290), control: CGPoint(x: x, y: 268 + abs(CGFloat(i)) * 1.5))
                petals.addQuadCurve(to: CGPoint(x: x - 10, y: 290), control: CGPoint(x: x, y: 302))
            }
            ctx.stroke(petals, with: ink(0.7), lineWidth: 0.8)
            ctx.stroke(Path(ellipseIn: CGRect(x: 61, y: 296, width: 168, height: 18)), with: ink(0.7), lineWidth: 0.8)
        }
        .background(Palette.urushi)
    }
}
