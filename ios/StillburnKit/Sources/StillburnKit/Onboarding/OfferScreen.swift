import SwiftUI

/// The offer, met right after the mirror, and again whenever a subscription
/// has run out. Why someone is here: they have just seen their sign and their
/// Guardian, and want to know what keeping the book costs and what it holds.
/// It says that once, plainly, with the store's own prices, and then leaves
/// them to choose. There is no way past it: the reveal was the free part.
public struct OfferScreen: View {
    let store: AppStore
    let membership: Membership
    @State private var yearly = true
    @State private var busy = false
    @State private var note: String?
    @State private var privacyOpen = false
    @Environment(\.openURL) private var openURL

    /// Apple's standard licence agreement for apps, which Stillburn uses as its terms.
    static let termsURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!

    public init(store: AppStore, membership: Membership) {
        self.store = store
        self.membership = membership
    }

    private let offers: [(String, String, String)] = [
        ("I", "The Compass", "Your sign in the old sky, and each day read for it."),
        ("II", "The Ward", "Write what clings to you. Hold it to the flame."),
        ("III", "The Sanctuary", "One vow, kept each evening with your Guardian.")
    ]

    private var yearPlan: Plan? { membership.plans.first { $0.term == .year } }
    private var weekPlan: Plan? { membership.plans.first { $0.term == .week } }
    private var chosen: Plan? { (yearly ? yearPlan : weekPlan) ?? membership.plans.first }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Spacer(minLength: 0)
            Text("\(store.mansion.name) · \(store.guardian.name)").metaStyle()
                .lineLimit(1).minimumScaleFactor(0.7)
            Text("Keep what you have found").font(SBFont.display(32)).foregroundStyle(Palette.paper)
                .lineLimit(1).minimumScaleFactor(0.75)
            VStack(spacing: 0) {
                ForEach(offers, id: \.0) { offer in
                    Rectangle().fill(Palette.paper.opacity(0.08)).frame(height: 1)
                    HStack(alignment: .top, spacing: 16) {
                        Text(offer.0).font(SBFont.display(17)).foregroundStyle(Palette.pearl).frame(width: 22, alignment: .leading)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(offer.1).font(SBFont.display(19)).foregroundStyle(Palette.paper)
                            Text(offer.2).font(SBFont.body(12.5)).lineSpacing(3).foregroundStyle(Palette.paper.opacity(0.72))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 9)
                }
            }

            if membership.plansFailed {
                unreachable
            } else {
                choice
            }

            HStack(spacing: 0) {
                legal("Restore") { restore() }
                legal("Terms") { openURL(Self.termsURL) }
                legal("Privacy") { privacyOpen = true }
            }
            .disabled(busy)
        }
        .padding(.horizontal, 28)
        .padding(.bottom, 10)
        .task { if membership.plans.isEmpty { await membership.loadPlans() } }
        .sheet(isPresented: $privacyOpen) {
            PrivacySheet { privacyOpen = false }
                .presentationDetents([.large])
                .presentationBackground(Palette.urushiRaised)
                .presentationCornerRadius(30)
        }
    }

    /// The two plans, the button, and what it will charge.
    @ViewBuilder private var choice: some View {
        HStack(spacing: 10) {
            card(yearPlan, note: yearPlan.map { plan in
                plan.trialDays.map { "\($0) days free first" } ?? plan.perWeek.map { "About \($0) a week" } ?? "Billed once a year"
            }, selected: chosen?.term == .year) { yearly = true }
            card(weekPlan, note: yearPlan?.trialDays != nil ? "No free trial" : "Billed every week",
                 selected: chosen?.term == .week) { yearly = false }
        }
        Button { if let chosen { buy(chosen) } } label: {
            Text(chosen?.action ?? " ")
                .font(SBFont.display(19)).foregroundStyle(Palette.ink)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(Palette.paper.opacity(busy || chosen == nil ? 0.6 : 1), in: Capsule())
                .overlay { if busy { ProgressView().tint(Palette.ink) } }
        }
        .buttonStyle(.plain)
        .disabled(busy || chosen == nil)
        // What will be charged, or, after a try, what became of it.
        Text(note ?? chosen?.terms ?? " ")
            .font(SBFont.body(12)).foregroundStyle(Palette.paper.opacity(0.78))
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: 32)
    }

    /// The store could not be reached: say so, and offer to try again.
    private var unreachable: some View {
        VStack(spacing: 4) {
            QuietLine("The App Store could not be reached.")
            TextLink("Try again") { Task { await membership.loadPlans() } }
        }
        .frame(maxWidth: .infinity, minHeight: 150)
    }

    private func buy(_ plan: Plan) {
        busy = true
        note = nil
        Task { @MainActor in
            defer { busy = false }
            do {
                switch try await membership.buy(plan) {
                case .subscribed, .cancelled: break
                case .pending: note = "Waiting for approval. The book opens once it is given."
                }
            } catch {
                note = "The purchase did not go through. Try again."
            }
        }
    }

    private func restore() {
        busy = true
        note = nil
        Task { @MainActor in
            defer { busy = false }
            do {
                if try await !membership.restore() { note = "No subscription was found for this Apple Account." }
            } catch {
                note = "The App Store could not be reached. Try again later."
            }
        }
    }

    private func legal(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).metaStyle(9.5, color: Palette.paper.opacity(0.72))
                .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func card(_ plan: Plan?, note: String?, selected: Bool, pick: @escaping () -> Void) -> some View {
        Button(action: pick) {
            VStack(alignment: .leading, spacing: 2) {
                Text(plan?.name ?? " ").metaStyle(9.5, color: Palette.pearl.opacity(0.75))
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(plan?.price ?? " ").font(SBFont.display(26)).foregroundStyle(Palette.paper)
                    Text(plan?.period ?? " ").font(SBFont.body(12)).foregroundStyle(Palette.paper.opacity(0.78))
                }
                .lineLimit(1).minimumScaleFactor(0.7)
                Text(note ?? " ").font(SBFont.body(11.5)).foregroundStyle(Palette.paper.opacity(0.72))
                    .lineLimit(1).minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14).padding(.vertical, 12)
            .background(Palette.pearl.opacity(selected ? 0.05 : 0), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Palette.pearl.opacity(selected ? 0.8 : 0.22), lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(plan == nil || busy)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
