import SwiftUI
import Observation

/// Incense smoke. It is never something the user lights: it rises on its own
/// after a vow is sealed.
@Observable
final class SmokeSystem {
    private struct Particle {
        var x: Double, y: Double, vx: Double, vy: Double, r: Double, life: Double, phase: Double, ember: Bool
    }

    @ObservationIgnored private var particles: [Particle] = []
    @ObservationIgnored private var risingUntil: Date = .distantPast
    @ObservationIgnored private var pendingSparks = 0
    @ObservationIgnored private var lastTick: Date?
    /// False once the last wisp has faded, so the canvas can stop redrawing.
    private(set) var active = false

    /// Let smoke rise for a while; `sparks` adds a burst of embers (the seal).
    func rise(for seconds: TimeInterval, sparks: Bool, now: Date = Date()) {
        risingUntil = now.addingTimeInterval(seconds)
        if sparks { pendingSparks = 18 }
        lastTick = nil
        active = true
    }

    func stop() { risingUntil = .distantPast }

    /// Advance to `now` and draw. `origin` is the mouth of the censer.
    func draw(in ctx: inout GraphicsContext, origin: CGPoint, now: Date) {
        let dt = min(0.1, lastTick.map { now.timeIntervalSince($0) } ?? 1.0 / 60)
        lastTick = now
        let t = now.timeIntervalSinceReferenceDate

        if now < risingUntil, Double.random(in: 0...1) < dt * 34 {
            particles.append(Particle(x: origin.x + .random(in: -3...3), y: origin.y, vx: .random(in: -4...4),
                                      vy: .random(in: -44 ... -26), r: .random(in: 5...10), life: 1, phase: .random(in: 0...6), ember: false))
        }
        while pendingSparks > 0 {
            pendingSparks -= 1
            particles.append(Particle(x: origin.x + .random(in: -30...30), y: origin.y + 4, vx: .random(in: -12...12),
                                      vy: .random(in: -130 ... -55), r: 1.3, life: 1, phase: 0, ember: true))
        }

        particles = particles.compactMap { p in
            var q = p
            q.x += (q.vx + sin(t * 1.1 + q.phase) * 17) * dt
            q.y += q.vy * dt
            q.life -= dt * (q.ember ? 0.72 : 0.25)
            if !q.ember { q.r += 5.4 * dt }
            return q.life > 0 ? q : nil
        }

        if particles.isEmpty, now >= risingUntil, active {
            // Changing observed state while a view is drawing is not allowed.
            DispatchQueue.main.async { self.active = false }
        }

        for p in particles {
            let rect = CGRect(x: p.x - p.r, y: p.y - p.r, width: p.r * 2, height: p.r * 2)
            if p.ember {
                ctx.fill(Path(ellipseIn: rect), with: .color(Palette.ember.opacity(p.life)))
            } else {
                let smoke = Color(hex: 0xD6DEDC)
                ctx.fill(Path(ellipseIn: rect), with: .radialGradient(
                    Gradient(colors: [smoke.opacity(0.085 * p.life), smoke.opacity(0)]),
                    center: CGPoint(x: p.x, y: p.y), startRadius: 0, endRadius: p.r))
            }
        }
    }
}

struct SmokeView: View {
    let system: SmokeSystem
    /// Where the censer's mouth sits, as a fraction of this view.
    var origin: UnitPoint = UnitPoint(x: 0.5, y: 0.95)

    var body: some View {
        TimelineView(.animation(paused: !system.active)) { timeline in
            Canvas { ctx, size in
                var ctx = ctx
                system.draw(in: &ctx, origin: CGPoint(x: size.width * origin.x, y: size.height * origin.y), now: timeline.date)
            }
        }
        .allowsHitTesting(false)
    }
}

/// A small lacquer censer in line, at the foot of the card.
struct Censer: Shape {
    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 80, sy = rect.height / 34
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * sx, y: rect.minY + y * sy) }
        var path = Path()
        path.move(to: p(14, 10)); path.addLine(to: p(66, 10))
        path.move(to: p(18, 10))
        path.addCurve(to: p(40, 28), control1: p(18, 22), control2: p(26, 28))
        path.addCurve(to: p(62, 10), control1: p(54, 28), control2: p(62, 22))
        path.move(to: p(30, 28)); path.addLine(to: p(27, 33))
        path.move(to: p(50, 28)); path.addLine(to: p(53, 33))
        path.move(to: p(40, 10)); path.addLine(to: p(40, 3))
        return path
    }
}
