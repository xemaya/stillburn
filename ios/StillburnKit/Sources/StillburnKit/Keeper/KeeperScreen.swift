import SwiftUI

/// The last page. Why someone turns here: to see whose book this is, as the
/// book knows them, and to put it right or leave it. It is the book's
/// colophon: the keeper's sign and name, the three facts everything else is
/// read from, the hour the book calls them, a person to reach on a heavy
/// night, where the book comes from, and the two ways to leave.
public struct KeeperScreen: View {
    let store: AppStore
    @State private var confirming = false
    @State private var correcting = false
    @State private var timing = false
    @State private var grounding = false
    @State private var aboutOpen = false

    public init(store: AppStore) { self.store = store }

    private static let dateFormat: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "d MMMM yyyy"
        return f
    }()

    private var born: String {
        guard let birth = store.birth else { return "Not given" }
        return Self.dateFormat.string(from: birth.date(in: .current))
    }

    public var body: some View {
        let sign = store.mansion
        let named = !store.keeperName.isEmpty
        GeometryReader { geo in
            // Composed for a 778 pt page; a shorter one draws it all a little smaller.
            let k = min(1, max(0.78, geo.size.height / 778))
            VStack(spacing: 0) {
                Spacer(minLength: 8)

                // the keeper's sign, as the Guardian's syllable is set on the card
                SignMedallion(mansion: sign, diameter: 104 * k)

                Text("This book is kept by").metaStyle(9.5, color: Palette.pearl.opacity(0.78))
                    .padding(.top, 20 * k)
                Text(named ? store.keeperName : "Its keeper")
                    .font(SBFont.display(44 * k)).foregroundStyle(Palette.paper)
                    .lineLimit(1).minimumScaleFactor(0.6)
                    .padding(.top, 2)
                    .accessibilityAddTraits(.isHeader)
                // who that is, in one line
                Text(sign.essence).font(SBFont.display(18 * k, italic: true))
                    .foregroundStyle(Palette.paper.opacity(0.84))
                    .lineLimit(1).minimumScaleFactor(0.8)
                    .padding(.top, 4)

                // the three facts the book reads everything else from
                VStack(spacing: 0) {
                    line
                    Button { correcting = true } label: { row("Born", born, touchable: true, k) }
                        .buttonStyle(.plain)
                        .accessibilityHint("Double tap to correct the date.")
                    line
                    row("Sign", sign.name, touchable: false, k)
                    line
                    row("Guardian", store.guardian.name, touchable: false, k)
                    line
                    // the one thing the book does unasked, and only if asked to
                    Button { timing = true } label: { row("Reminder", store.reminder?.label ?? "Off", touchable: true, k) }
                        .buttonStyle(.plain)
                        .accessibilityHint("Double tap to choose the evening reminder.")
                    line
                }
                .frame(width: min(310, geo.size.width - 64))
                .padding(.top, 22 * k)

                // a person to reach, on any night; then where all this comes from
                TextLink("Talk to someone tonight") { grounding = true }
                    .padding(.top, 14 * k)
                TextLink("Where this comes from") { aboutOpen = true }
                    .padding(.top, 4 * k)

                Spacer(minLength: 8)

                // the two ways to leave
                TextLink("Close the book") { store.signOut() }
                Button { confirming = true } label: {
                    Text("Erase everything").font(SBFont.display(15, italic: true))
                        .foregroundStyle(Palette.paper.opacity(0.72))
                        .frame(minHeight: 40).padding(.horizontal, 12).contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Color.clear.frame(height: TurnMarks.foot(in: geo))
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .confirmationDialog("Erase this book?", isPresented: $confirming, titleVisibility: .visible) {
            Button("Erase everything", role: .destructive) { store.eraseEverything() }
            Button("Keep the book", role: .cancel) {}
        } message: {
            Text("Your birth date, your vow and your sign-in are removed from this phone. This cannot be undone.")
        }
        .sheet(isPresented: $timing) {
            ReminderEditor(store: store) { timing = false }
                .presentationDetents([.height(400)])
                .presentationBackground(Palette.urushiRaised)
                .preferredColorScheme(.dark)
        }
        .sheet(isPresented: $aboutOpen) {
            AboutSheet { aboutOpen = false }
                .presentationDetents([.large])
                .presentationBackground(Palette.urushiRaised)
                .preferredColorScheme(.dark)
        }
        .groundingCover(isPresented: $grounding)
        .sheet(isPresented: $correcting) {
            BirthEditor(initial: store.birth ?? CivilDate(year: 1998, month: 3, day: 15),
                        onDone: { store.setBirth($0); correcting = false },
                        onCancel: { correcting = false })
                .presentationDetents([.height(360)])
                .presentationBackground(Palette.urushiRaised)
                .preferredColorScheme(.dark)
        }
    }

    private var line: some View { Rectangle().fill(Palette.paper.opacity(0.1)).frame(height: 1) }

    /// A label and what it is. Pearl marks the one that can be touched.
    private func row(_ label: String, _ value: String, touchable: Bool, _ k: CGFloat) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(label).metaStyle(9.5, color: Palette.pearl.opacity(0.78))
                .frame(width: 84, alignment: .leading)
            Text(value).font(SBFont.display(20 * k))
                .foregroundStyle(touchable ? Palette.pearl.opacity(0.95) : Palette.paper.opacity(0.94))
                .lineLimit(1).minimumScaleFactor(0.7)
            Spacer(minLength: 0)
        }
        .frame(minHeight: 46 * k)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// The birth date, to be put right. The sign and the Guardian follow from it.
private struct BirthEditor: View {
    let onDone: (CivilDate) -> Void
    let onCancel: () -> Void
    @State private var date: Date

    init(initial: CivilDate, onDone: @escaping (CivilDate) -> Void, onCancel: @escaping () -> Void) {
        self.onDone = onDone
        self.onCancel = onCancel
        _date = State(initialValue: initial.date(in: .current))
    }

    private var range: ClosedRange<Date> {
        CivilDate(year: 1930, month: 1, day: 1).date(in: .current)...CivilDate(year: 2015, month: 12, day: 31).date(in: .current)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(action: onCancel) {
                    Text("Cancel").font(SBFont.display(17, italic: true)).foregroundStyle(Palette.pearl.opacity(0.9))
                        .frame(minWidth: 56, minHeight: 44, alignment: .leading).contentShape(Rectangle())
                }
                Spacer()
                Text("The day you were born").metaStyle(9.5, color: Palette.pearl.opacity(0.78))
                Spacer()
                Button { onDone(CivilDate(date)) } label: {
                    Text("Done").font(SBFont.display(18)).foregroundStyle(Palette.paper)
                        .frame(minWidth: 56, minHeight: 44, alignment: .trailing).contentShape(Rectangle())
                }
            }
            .buttonStyle(.plain)
            picker
            Text("Your sign and your Guardian follow from it.").font(SBFont.display(15, italic: true))
                .foregroundStyle(Palette.paper.opacity(0.8))
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 22)
        .padding(.top, 14)
    }

    @ViewBuilder private var picker: some View {
        #if os(iOS)
        DatePicker("", selection: $date, in: range, displayedComponents: .date)
            .datePickerStyle(.wheel).labelsHidden().frame(maxWidth: .infinity)
        #else
        DatePicker("", selection: $date, in: range, displayedComponents: .date).labelsHidden()
        #endif
    }
}
