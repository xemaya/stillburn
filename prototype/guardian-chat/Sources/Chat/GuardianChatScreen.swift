import SwiftUI

/// PROTOTYPE. The whole app as one screen: your Guardian, and an evening's
/// conversation with it. Tonight's reading is the Guardian's first line.
public struct GuardianChatScreen: View {
    let store: AppStore
    let script: [String]?
    @State private var conversation: GuardianConversation?

    public init(store: AppStore, conversation: GuardianConversation) {
        self.store = store
        script = nil
        _conversation = State(initialValue: conversation)
    }

    /// Tonight's conversation with Apple's on-device model, or with `script` if one is given.
    public init(store: AppStore, script: [String]? = nil) {
        self.store = store
        self.script = script
    }

    public var body: some View {
        ZStack {
            // Made once, when the screen first appears: the model's session is not
            // something to build again on every pass of the view.
            if let conversation {
                ChatBody(store: store, conversation: conversation)
            }
        }
        .onAppear {
            guard conversation == nil else { return }
            let brief = GuardianBrief(store: store)
            let model: Result<GuardianModel, VoiceUnavailable> = script.map { .success(ScriptedGuardianModel(replies: $0)) }
                ?? GuardianModels.onDevice(brief)
            conversation = GuardianConversation(brief: brief, model: model)
        }
    }
}

private struct ChatBody: View {
    let store: AppStore
    @Bindable var conversation: GuardianConversation
    @State private var draft = ""
    @FocusState private var typing: Bool
    @Environment(\.stillburnAtRest) private var atRest

    private var lines: some View {
        VStack(alignment: .leading, spacing: 22) {
            ForEach(conversation.lines) { line in
                LineView(line: line, waiting: conversation.answering && line.id == conversation.lines.last?.id)
                    .fixedSize(horizontal: false, vertical: true)
                    .id(line.id)
            }
        }
        .padding(.horizontal, 26)
        .padding(.vertical, 20)
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            if atRest {
                // A still render cannot draw a scroll view: lay the lines out as they stand.
                lines.frame(maxHeight: .infinity, alignment: .top).clipped()
            } else {
                ScrollViewReader { reader in
                    ScrollView { lines }
                        .scrollDismissesKeyboard(.interactively)
                        .onChange(of: conversation.lines.last?.text) { _, _ in
                            if let last = conversation.lines.last?.id { withAnimation { reader.scrollTo(last, anchor: .bottom) } }
                        }
                }
            }
            footer
        }
        .groundingCover(isPresented: $conversation.needsGrounding)
    }

    private var header: some View {
        HStack(spacing: 16) {
            GuardianPlate(guardian: store.guardian, index: GuardianLibrary.shared.index(of: store.guardian))
                .frame(width: 64, height: 86)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(Palette.gilt.opacity(0.5), lineWidth: 0.6))
            VStack(alignment: .leading, spacing: 4) {
                Text("Your Guardian").metaStyle(8.5, color: Palette.pearl.opacity(0.7))
                Text(store.guardian.name).font(SBFont.display(24)).foregroundStyle(Palette.paper)
                    .lineLimit(1).minimumScaleFactor(0.7)
                Text(store.guardian.epithet).font(SBFont.display(14, italic: true)).foregroundStyle(Palette.paper.opacity(0.7))
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 26)
        .padding(.top, 12)
        .padding(.bottom, 14)
        .overlay(alignment: .bottom) { Rectangle().fill(Palette.gilt.opacity(0.18)).frame(height: 0.5) }
    }

    @ViewBuilder private var footer: some View {
        if let why = conversation.unavailable {
            Text(why.line)
                .font(SBFont.display(16, italic: true)).foregroundStyle(Palette.paper.opacity(0.8))
                .multilineTextAlignment(.center).frame(maxWidth: .infinity)
                .padding(.horizontal, 32).padding(.vertical, 18)
        } else {
            HStack(alignment: .bottom, spacing: 10) {
                field
                    .padding(.horizontal, 16).padding(.vertical, 11)
                    .background(Capsule().fill(Palette.ash.opacity(0.7)))
                    .onChange(of: draft) { _, now in
                        if now.count > GuardianConversation.messageLimit { draft = String(now.prefix(GuardianConversation.messageLimit)) }
                    }
                Button(action: send) {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Palette.urushi)
                        .frame(width: 42, height: 42)
                        .background(Circle().fill(Palette.pearl.opacity(canSend ? 0.92 : 0.3)))
                }
                .buttonStyle(.plain)
                .disabled(!canSend)
                .accessibilityLabel("Send")
            }
            .padding(.horizontal, 18).padding(.vertical, 12)
        }
    }

    @ViewBuilder private var field: some View {
        if atRest {
            Text(draft.isEmpty ? Self.prompt : draft).font(SBFont.body(16))
                .foregroundStyle(draft.isEmpty ? Palette.paper.opacity(0.4) : Palette.paper)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            TextField(Self.prompt, text: $draft, axis: .vertical)
                .lineLimit(1...4)
                .font(SBFont.body(16)).foregroundStyle(Palette.paper)
                .tint(Palette.pearl)
                .focused($typing)
        }
    }

    private static let prompt = "Say what is on your mind"

    private var canSend: Bool {
        conversation.canSend && !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func send() {
        guard canSend else { return }
        conversation.send(draft)
        draft = ""
    }
}

private struct LineView: View {
    let line: GuardianConversation.Line
    let waiting: Bool

    var body: some View {
        switch line.speaker {
        case .guardian:
            Group {
                if line.text.isEmpty && waiting {
                    Text("\u{2026}").font(SBFont.display(18, italic: true)).foregroundStyle(Palette.paper.opacity(0.5))
                } else {
                    Text(line.text).font(SBFont.display(18)).foregroundStyle(Palette.paper.opacity(0.92))
                        .lineSpacing(5)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .textSelection(.enabled)
        case .keeper:
            Text(line.text).font(SBFont.body(15)).foregroundStyle(Palette.pearl.opacity(0.88))
                .lineSpacing(3)
                .padding(.horizontal, 14).padding(.vertical, 10)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Palette.ash.opacity(0.55)))
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.leading, 48)
        }
    }
}

#if DEBUG
extension GuardianChatScreen {
    /// Launch with `-sb.prototype.chat YES` to see this screen in place of the book.
    /// Add `-sb.prototype.voice scripted` to hear canned replies where the model is unavailable.
    public static var prototypeOn: Bool { UserDefaults.standard.bool(forKey: "sb.prototype.chat") }
    static var prototypeScript: [String]? {
        guard UserDefaults.standard.string(forKey: "sb.prototype.voice") == "scripted" else { return nil }
        return [
            "That sounds like a long day to carry. What part of it is still with you now?",
            "Then let that be the one thing you set down tonight. The rest can wait for the morning.",
            "I am glad you told me. Rest well.",
        ]
    }
}
#endif
