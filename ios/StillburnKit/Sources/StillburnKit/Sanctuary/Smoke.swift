import SwiftUI
import Observation

/// Incense smoke. It is never something the user lights: it rises on its own
/// after a vow is sealed.
///
/// Each stick gives off a thread: fine and nearly straight just above the tip,
/// then slower, wider and fainter as it wanders. A plume shares one slow
/// current, so it snakes as a ribbon instead of scattering into puffs.
@Observable
final class SmokeSystem {
    private struct Particle {
        var x: Double, y: Double, vx: Double, vy: Double, r: Double
        var age: Double, span: Double, phase: Double, plume: Int, ember: Bool
    }

    /// Wisps a stick gives off each second.
    private static let rate = 15.0

    @ObservationIgnored private var particles: [Particle] = []
    @ObservationIgnored private var risingUntil: Date = .distantPast
    @ObservationIgnored private var pendingSparks = 0
    @ObservationIgnored private var lastTick: Date?
    @ObservationIgnored private var due: [Double] = []
    /// False once the last wisp has faded, so the canvas can stop redrawing.
    private(set) var active = false

    /// Let smoke rise for a while; `sparks` adds a burst of embers (the seal).
    func rise(for seconds: TimeInterval, sparks: Bool, now: Date = Date()) {
        risingUntil = now.addingTimeInterval(seconds)
        if sparks { pendingSparks = 9 }
        lastTick = nil
        active = true
    }

    func stop() { risingUntil = .distantPast }

    /// Advance to `now` and draw. `origins` are the tips of the incense sticks.
    func draw(in ctx: inout GraphicsContext, origins: [CGPoint], now: Date) {
        let dt = min(0.1, lastTick.map { now.timeIntervalSince($0) } ?? 1.0 / 60)
        lastTick = now
        let t = now.timeIntervalSinceReferenceDate
        if due.count != origins.count { due = Array(repeating: 0, count: origins.count) }

        for (plume, origin) in origins.enumerated() {
            if now < risingUntil {
                // Evenly spaced, so the thread is unbroken where it leaves the stick.
                due[plume] += dt * Self.rate
                while due[plume] >= 1 {
                    due[plume] -= 1
                    // Most of the thread thins out early; the rest drifts on as haze.
                    let lingers = Double.random(in: 0...1) < 0.6
                    particles.append(Particle(x: origin.x + .random(in: -0.4...0.4), y: origin.y,
                                              vx: .random(in: -0.9...0.9), vy: .random(in: -16.5 ... -13.5),
                                              r: .random(in: 1.2...1.8), age: 0,
                                              span: lingers ? .random(in: 10...14) : .random(in: 4...7),
                                              phase: .random(in: 0...6.28), plume: plume, ember: false))
                }
            }
            for _ in 0..<pendingSparks {
                particles.append(Particle(x: origin.x + .random(in: -10...10), y: origin.y + 30, vx: .random(in: -9...9),
                                          vy: .random(in: -95 ... -40), r: 1.2, age: 0, span: 1.4,
                                          phase: 0, plume: plume, ember: true))
            }
        }
        pendingSparks = 0

        particles = particles.compactMap { p in
            var q = p
            q.age += dt
            guard q.age < q.span else { return nil }
            if q.ember {
                q.x += q.vx * dt
                q.y += q.vy * dt
                return q
            }
            // The shared current reaches further the longer a wisp has been
            // aloft; late on, each wisp also takes a little way of its own.
            let lane = Double(q.plume) * 2.3
            let current = sin(q.y * 0.034 + t * 0.5 + lane) + 0.6 * sin(q.y * 0.013 - t * 0.27 + lane * 1.9)
            let own = sin(t * 0.4 + q.phase) * min(5, q.age * 0.55)
            q.x += (q.vx + current * min(13, 0.6 + 2.1 * q.age) + own) * dt
            q.y += q.vy * dt
            q.vy *= 1 - 0.075 * dt
            q.r += (0.3 + 0.46 * q.age) * dt
            return q
        }

        if particles.isEmpty, now >= risingUntil, active {
            // Changing observed state while a view is drawing is not allowed.
            DispatchQueue.main.async { self.active = false }
        }

        let smoke = Color(hex: 0xDDE3E0)
        for p in particles {
            let rect = CGRect(x: p.x - p.r, y: p.y - p.r, width: p.r * 2, height: p.r * 2)
            let left = 1 - p.age / p.span
            if p.ember {
                ctx.fill(Path(ellipseIn: rect), with: .color(Palette.ember.opacity(left)))
            } else {
                // Thinner as it spreads: the same smoke over a wider wisp, and
                // once it is wide it is nearly gone.
                let alpha = min(0.24, 0.44 / p.r) * min(1, 9 / p.r) * min(1, p.age / 0.5) * pow(left, 1.25)
                ctx.fill(Path(ellipseIn: rect), with: .radialGradient(
                    Gradient(colors: [smoke.opacity(alpha), smoke.opacity(0)]),
                    center: CGPoint(x: p.x, y: p.y), startRadius: 0, endRadius: p.r))
            }
        }
    }
}

struct SmokeView: View {
    let system: SmokeSystem
    /// The tips of the incense sticks, in this view's coordinates.
    let origins: [CGPoint]

    var body: some View {
        TimelineView(.animation(paused: !system.active)) { timeline in
            Canvas { ctx, _ in
                var ctx = ctx
                system.draw(in: &ctx, origins: origins, now: timeline.date)
            }
        }
        .allowsHitTesting(false)
    }
}

/// A small lacquer censer in line: stands in only if the censer image is missing.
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
