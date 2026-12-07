import SwiftUI

/// Page I. Why someone turns here: to be told who they are by the old sky,
/// and what kind of day it is for them. The page holds exactly that: the
/// chart of the moon's twenty-seven mansions, and under it one of two things
/// to read, chosen by the two marks the chart carries. "Your sign" is the
/// mansion they were born under and its portrait; "Tonight" is the day's name
/// and how to stand in it. At the foot is the one thing to do with a day:
/// write down what it left and burn it.
public struct CompassScreen: View {
    let store: AppStore

    enum Face { case sign, tonight }
    @State private var face: Face
    @State private var burning = false

    public init(store: AppStore) {
        self.store = store
        // The first time, the book introduces the reader to themselves.
        _face = State(initialValue: store.metSign ? .tonight : .sign)
    }

    /// Room kept below the chart for the key and the reading. Fixed, so the
    /// chart never moves when the reading changes.
    private static let textHeight: CGFloat = 288

    public var body: some View {
        let today = store.reading
        let shown = face == .sign ? today.portrait : today.reading
        GeometryReader { geo in
            let foot = TurnMarks.foot(in: geo)
            let room = geo.size.height - Self.textHeight - foot
            let diameter = max(180, min(geo.size.width - 20, room - 20))
            // Height the chart and the reading do not need: most goes above
            // the chart, a little between the two.
            let spare = max(0, room - diameter)
            VStack(spacing: 0) {
                SkyChart(natal: today.natal, day: today.day, diameter: diameter)
                    .id("\(today.natal.rawValue)/\(today.day.rawValue)")
                    .padding(.top, max(12, spare * 0.5))
                    .padding(.bottom, max(8, min(22, spare * 0.3)))

                VStack(alignment: .leading, spacing: 0) {
                    // The chart's two marks. Each names its mark and opens what it means.
                    HStack(spacing: 24) {
                        key(.sign, Palette.cinnabar, "Your sign")
                        key(.tonight, Palette.pearl, store.isEvening ? "Tonight" : "Today")
                    }
                    VStack(alignment: .leading, spacing: 0) {
                        Text(shown.title).font(SBFont.display(44)).foregroundStyle(Palette.paper)
                            .lineLimit(1).minimumScaleFactor(0.7)
                            .accessibilityAddTraits(.isHeader)
                        Text(shown.text).font(SBFont.body(15)).lineSpacing(5.5)
                            .foregroundStyle(Palette.paper.opacity(0.86))
                            .minimumScaleFactor(0.9)
                            .padding(.top, 4)
                    }
                    .id(face)
                    .transition(.opacity)
                }
                .padding(.horizontal, 26)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: Self.textHeight, alignment: .top)

                Spacer(minLength: 0)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .overlay {
                burnLink.position(x: geo.size.width / 2, y: TurnMarks.centreY(in: geo))
            }
        }
        .onAppear { store.meetSign() }
        .wardCover(isPresented: $burning, store: store)
    }

    private func key(_ which: Face, _ colour: Color, _ label: String) -> some View {
        let chosen = face == which
        return Button {
            withAnimation(.easeInOut(duration: 0.4)) { face = which }
        } label: {
            HStack(spacing: 7) {
                Circle().fill(colour).frame(width: 6, height: 6)
                Text(label).metaStyle(10, color: chosen ? Palette.paper.opacity(0.96) : Palette.pearl.opacity(0.72))
            }
            .padding(.vertical, 6)
            .overlay(alignment: .bottom) {
                Rectangle().fill(Palette.paper.opacity(chosen ? 0.55 : 0)).frame(height: 1)
            }
            .frame(minHeight: 40)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }

    /// The one thing to do here: a slip of paper, and what it is for.
    private var burnLink: some View {
        Button { burning = true } label: {
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 1.5).fill(Palette.paper.opacity(0.92))
                    .frame(width: 11, height: 17)
                    .overlay(alignment: .top) {
                        RoundedRectangle(cornerRadius: 1).fill(Palette.cinnabar).frame(width: 4, height: 4).padding(.top, 2.5)
                    }
                    .rotationEffect(.degrees(-8))
                    .accessibilityHidden(true)
                Text("Burn what weighs on you").font(SBFont.display(17, italic: true))
                    .foregroundStyle(Palette.pearl.opacity(0.92))
            }
            .frame(minHeight: 44)
            .padding(.horizontal, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
