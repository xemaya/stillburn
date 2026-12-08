import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// The evening reminder, chosen. Why someone opens it: they want the book to
/// call them at a set hour, or to stop calling. It says what will arrive and
/// what will not, and asks the system's permission only when they say Done.
struct ReminderEditor: View {
    let store: AppStore
    let onClose: () -> Void
    @State private var time: Date
    @State private var asking = false
    @State private var refused = false
    @Environment(\.openURL) private var openURL

    init(store: AppStore, onClose: @escaping () -> Void) {
        self.store = store
        self.onClose = onClose
        let start = store.reminder ?? .usual
        _time = State(initialValue: Calendar.current.date(bySettingHour: start.hour, minute: start.minute, second: 0, of: Date()) ?? Date())
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(action: onClose) {
                    Text("Cancel").font(SBFont.display(17, italic: true)).foregroundStyle(Palette.pearl.opacity(0.9))
                        .frame(minWidth: 56, minHeight: 44, alignment: .leading).contentShape(Rectangle())
                }
                Spacer()
                Text("Evening reminder").metaStyle(9.5, color: Palette.pearl.opacity(0.78))
                Spacer()
                Button(action: done) {
                    Text("Done").font(SBFont.display(18)).foregroundStyle(Palette.paper.opacity(asking ? 0.7 : 1))
                        .frame(minWidth: 56, minHeight: 44, alignment: .trailing).contentShape(Rectangle())
                }
                .disabled(asking)
            }
            .buttonStyle(.plain)

            picker

            // What will arrive, and what never will; or, refused, where to undo that.
            ZStack {
                if refused {
                    VStack(spacing: 4) {
                        QuietLine("Notifications are off for Stillburn.")
                        TextLink("Turn them on in Settings") { openSettings() }
                    }
                } else {
                    Text("One line at this hour: what kind of night it is.\nNothing on a night you have already kept.")
                        .font(SBFont.display(15, italic: true)).lineSpacing(2).multilineTextAlignment(.center)
                        .foregroundStyle(Palette.paper.opacity(0.84))
                }
            }
            .frame(minHeight: 58)

            if store.reminder != nil {
                TextLink("Turn the reminder off") {
                    store.setReminder(nil)
                    onClose()
                }
                .padding(.top, 8)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 22)
        .padding(.top, 14)
    }

    @ViewBuilder private var picker: some View {
        #if os(iOS)
        DatePicker("", selection: $time, displayedComponents: .hourAndMinute)
            .datePickerStyle(.wheel).labelsHidden().frame(maxWidth: .infinity)
        #else
        DatePicker("", selection: $time, displayedComponents: .hourAndMinute).labelsHidden().padding(.vertical, 20)
        #endif
    }

    private func done() {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: time)
        let chosen = ReminderTime(hour: parts.hour ?? 21, minute: parts.minute ?? 0)
        asking = true
        Task { @MainActor in
            let allowed = await EveningReminder.shared.authorize()
            asking = false
            if allowed {
                store.setReminder(chosen)
                onClose()
            } else {
                withAnimation(.easeInOut(duration: 0.3)) { refused = true }
            }
        }
    }

    private func openSettings() {
        #if canImport(UIKit)
        if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
        #endif
    }
}

/// Where the book comes from, what it keeps, and the small print. Why someone
/// opens it: to know this was not made up, and what happens to what they tell
/// it. The origin is told here and nowhere on the pages themselves.
struct AboutSheet: View {
    let onClose: () -> Void
    @Environment(Membership.self) private var membership: Membership?
    @State private var restoring = false
    @State private var restored: String?

    private var version: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String).map { "Stillburn \($0)" } ?? "Stillburn"
    }

    var body: some View {
        VStack(spacing: 0) {
            SheetDone(action: onClose)

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    SheetHeading("Where this comes from")
                    SheetParagraph("Your Guardian comes from an old East Asian custom: each year of birth is kept by one of eight Buddhist protectors, bodhisattvas and wisdom kings, and people keep their protector’s image and mantra close for life.")
                    SheetParagraph("Your sign and the nightly reading follow the Sukuyō-kyō, a star book of esoteric Buddhism translated in Chang’an in the eighth century and carried to Japan by the monk Kūkai in 806. It reads the moon rather than the sun: the twenty-seven mansions it passes through each month, and the one it stood in on the day you were born.")
                    SheetParagraph("Stillburn asks for no belief and makes no predictions. A reading is a mirror for the evening: how to stand in the day, never what will happen.")

                    KeepingNotes()

                    SheetHeading("Purchases")
                    TextLink("Restore purchases") { restore() }
                        .disabled(restoring)
                        .padding(.leading, -12)
                    ZStack(alignment: .leading) {
                        if let restored {
                            Text(restored).font(SBFont.display(16, italic: true))
                                .foregroundStyle(Palette.paper.opacity(0.84))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(minHeight: 28, alignment: .leading)

                    Text(version).metaStyle(9.5, color: Palette.pearl.opacity(0.78))
                        .padding(.top, 26)
                }
                .padding(.horizontal, 30)
                .padding(.bottom, 40)
            }
        }
    }

    /// Ask the App Store for this Apple Account's purchases again.
    private func restore() {
        guard let membership else { return }
        restoring = true
        Task { @MainActor in
            defer { restoring = false }
            do {
                restored = try await membership.restore() ? "Your subscription is restored."
                                                          : "No subscription was found for this Apple Account."
            } catch {
                restored = "The App Store could not be reached. Try again later."
            }
        }
    }
}

/// What the book keeps and what leaves the phone. Told in the About sheet,
/// and on its own from the offer's Privacy link.
struct KeepingNotes: View {
    var body: some View {
        SheetHeading("What the book keeps")
        SheetParagraph("Everything stays on this phone: your birth date, your vow, and the words of your last night. Words on a burned paper are never stored. Speech is turned into text on the phone, and the sound is not kept.")
        SheetParagraph("Sign in with Apple gives the book a private key and, if you chose, your first name. There is no server: nothing is sent to us. “Erase everything” on the last page removes it all.")
        SheetParagraph("Subscriptions are bought, renewed and cancelled through Apple. We never see your payment details.")
    }
}

/// The privacy notes alone, opened from the offer.
struct PrivacySheet: View {
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            SheetDone(action: onClose)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) { KeepingNotes() }
                    .padding(.horizontal, 30)
                    .padding(.bottom, 40)
            }
        }
    }
}

struct SheetDone: View {
    let action: () -> Void

    var body: some View {
        HStack {
            Spacer()
            Button(action: action) {
                Text("Done").font(SBFont.display(18)).foregroundStyle(Palette.paper)
                    .frame(minWidth: 56, minHeight: 44, alignment: .trailing).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 22)
        .padding(.top, 10)
    }
}

struct SheetHeading: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text).font(SBFont.display(26)).foregroundStyle(Palette.paper)
            .padding(.top, 26).padding(.bottom, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

struct SheetParagraph: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text).font(SBFont.body(14.5)).lineSpacing(5)
            .foregroundStyle(Palette.paper.opacity(0.86))
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, 12)
    }
}

/// The last page's two sheets as they open, for the snapshot tool.
public enum KeeperPreview {
    @MainActor public static func reminder(store: AppStore) -> some View {
        VStack(spacing: 0) {
            Spacer()
            ReminderEditor(store: store) {}
                .frame(height: 400)
                .background(Palette.urushiRaised, in: UnevenRoundedRectangle(topLeadingRadius: 30, topTrailingRadius: 30))
        }
    }

    @MainActor public static var about: some View {
        AboutSheet {}.background(Palette.urushiRaised).environment(Membership.sample(subscribed: true))
    }

    @MainActor public static var privacy: some View {
        PrivacySheet {}.background(Palette.urushiRaised)
    }
}
