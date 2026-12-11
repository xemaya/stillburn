// DateWheels (D; architecture.md 3.12, map-look 2.11): the three date fields, centred, 14 apart: Month (8.2em), Day
// (3.6em), Year (4.8em) in mono 16, each over a 1 pt pearl .3 underline, its label in pearl-faint until set. Live, each
// opens a menu of its values; the days follow the month and year, so no 31 February can be set. The parts live in
// Drafts until a button gives the day. A snapshot draws the fields' faces (ImageRenderer draws a Picker as a yellow box).

import SwiftUI
import StillburnRules
import StillburnFlow

struct DateWheels: View {
    let stage: Stage
    let item: Item
    let t: StageMS

    @Environment(\.renderMode) private var mode
    @Environment(\.drafts) private var drafts
    @Environment(\.access) private var access

    var body: some View {
        if case .dates(let spec) = item.content {
            let parts = drafts?.dates[item.id] ?? DateParts()
            HStack(spacing: 14) {
                field(0, spec, width: 8.2 * 16, value: parts.month.flatMap { spec.months.indices.contains($0 - 1) ? spec.months[$0 - 1] : nil },
                      options: spec.months.enumerated().map { ($0.element, $0.offset + 1) }) { v in update { $0.month = v } }
                field(1, spec, width: 3.6 * 16, value: parts.day.map(String.init),
                      options: (1...Self.days(parts)).map { (String($0), $0) }) { v in update { $0.day = v } }
                field(2, spec, width: 4.8 * 16, value: parts.year.map(String.init),
                      options: spec.years.map { (String($0), $0) }) { v in update { $0.year = v } }
            }
            .privacySensitive()
        }
    }

    private func update(_ change: (inout DateParts) -> Void) {
        guard let d = drafts else { return }
        var p = d.dates[item.id] ?? DateParts()
        change(&p)
        if let day = p.day, day > Self.days(p) { p.day = nil }
        d.dates[item.id] = p
    }

    /// The days the month has (31 until the month is set; February by the year, 29 until the year is set).
    static func days(_ p: DateParts) -> Int {
        guard let m = p.month else { return 31 }
        switch m {
        case 2:
            guard let y = p.year else { return 29 }
            return (y % 4 == 0 && y % 100 != 0) || y % 400 == 0 ? 29 : 28
        case 4, 6, 9, 11: return 30
        default: return 31
        }
    }

    @ViewBuilder private func field(_ k: Int, _ spec: DateSpec, width: Double, value: String?, options: [(String, Int)],
                                    set: @escaping (Int) -> Void) -> some View {
        DateField(label: spec.labels.indices.contains(k) ? spec.labels[k] : "", width: width, value: value,
                  options: options.map { DateOption(label: $0.0, value: $0.1) }, faint: Palette.faint(access),
                  snapshot: mode == .snapshot, set: set)
            .equatable()
    }
}

struct DateOption: Hashable { let label: String; let value: Int }

/// One date field. The stage redraws every frame (StageView's TimelineView); a Menu rebuilt under it while open stops
/// taking taps and scrolls, so the field is redrawn only when what it shows changes (`set` always writes the same
/// item's draft, so it is left out of ==).
struct DateField: View, Equatable {
    let label: String
    let width: Double
    let value: String?
    let options: [DateOption]
    let faint: Color
    let snapshot: Bool
    let set: (Int) -> Void

    static func == (a: DateField, b: DateField) -> Bool {
        a.label == b.label && a.width == b.width && a.value == b.value && a.options == b.options && a.faint == b.faint
            && a.snapshot == b.snapshot
    }

    var body: some View {
        let face = Text(verbatim: value ?? label)
            .role(.dateSelect)
            .foregroundStyle(value == nil ? faint : Palette.pearl)
            .lineLimit(1)
            .padding(.horizontal, 4)
            .frame(width: width, height: 40)
            .overlay(alignment: .bottom) { Rectangle().fill(Palette.line30).frame(height: 1) }
        if snapshot {
            face
        } else {
            Menu {
                ForEach(options, id: \.value) { o in
                    Button { set(o.value) } label: { Text(verbatim: o.label) }
                }
            } label: { face }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .menuIndicator(.hidden)
            .accessibilityLabel(Text(verbatim: label))
            .accessibilityValue(Text(verbatim: value ?? ""))
        }
    }
}
