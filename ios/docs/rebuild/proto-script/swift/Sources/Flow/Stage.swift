import Foundation
import Observation

// The stage: what is on screen, as data with timestamps. Views are pure functions of
// (stage, stage time), so a snapshot at any instant is deterministic.

public enum ScreenKind: String, Sendable { case centred, top, scroll, night, plate, help, err }

public struct DoorButton: Equatable, Sendable { public var key: String; public var label: String; public var lit: Bool }
public struct Card: Equatable, Sendable { public var key: String; public var label: String }

/// One element the scripts put on screen. `signature` mirrors the web's tag and classes so a
/// Swift transcript and a JS transcript can be diffed line by line.
public enum Content: Equatable, Sendable {
    case line(style: String, sentences: [String])    // p.<style> > span.s
    case meta(String)                                // div.meta
    case note(String, plain: Bool)                   // div.note[.plain]
    case hint(String)                                // div.hint
    case corner                                      // the "Privacy & help" entry
    case doors([DoorButton])                         // div.doors.fade > button.door[.lit]
    case cards([Card])                               // div.cards.fade > button.card

    public var signature: String {
        switch self {
        case .line(let style, let s): return "p.\(style.replacingOccurrences(of: " ", with: ".")) \"\(s.joined(separator: " "))\""
        case .meta(let t): return "div.meta \"\(t)\""
        case .note(let t, let plain): return "div.note\(plain ? ".plain" : "") \"\(t)\""
        case .hint(let t): return "div.hint \"\(t)\""
        case .corner: return "button.corner"
        case .doors(let d): return "div.doors [" + d.map { "\($0.label)\($0.lit ? "*" : "")" }.joined(separator: " ") + "]"
        case .cards(let c): return "div.cards [" + c.map(\.label).joined(separator: " | ") + "]"
        }
    }

    /// The visible text of the control that answers with `value` (transcripts log what she pressed).
    public func label(for value: String) -> String {
        switch self {
        case .doors(let d): return d.first { $0.key == value }?.label ?? value
        case .cards(let c): return c.first { $0.key == value }?.label ?? value
        default: return value
        }
    }

    /// The values a choose() on this element can resolve with.
    public var values: [String] {
        switch self {
        case .doors(let d): return d.map(\.key)
        case .cards(let c): return c.map(\.key)
        default: return []
        }
    }
}

public enum Flag: String, Sendable, Hashable { case on, chosen }

public struct Fade: Equatable, Sendable { public var at: Double; public var ms: Double }

@MainActor @Observable
public final class Item: Identifiable {
    public let id: Int
    public let content: Content
    public let at: Double
    public var revealAt: [Double] = []          // per sentence (say)
    public var showAt: Double?                  // hints
    public var flags: [Flag: Double] = [:]      // class added at
    public var picked: String?                  // the chosen value (door.open, card.on)
    public var hidden: Set<String> = []         // buttons set to display:none
    public var fade: Fade?                      // vanish()
    init(id: Int, content: Content, at: Double) { self.id = id; self.content = content; self.at = at }
}

@MainActor @Observable
public final class Screen: Identifiable {
    public let id: Int
    public let kind: ScreenKind
    public var enteredAt: Double = 0
    public var leftAt: Double?
    public var items: [Item] = []
    init(id: Int, kind: ScreenKind) { self.id = id; self.kind = kind }
}

public enum Ask: Equatable, Sendable {
    case tap(hint: String, delay: Double)
    case choose(item: Int, values: [String])
}

public enum Reply: Equatable, Sendable { case tap, value(String) }

public struct Prompt: Identifiable, Equatable, Sendable {
    public let id: Int
    public let ask: Ask
    public let at: Double
    public let armAt: Double
}

public struct Entry: Sendable, CustomStringConvertible {
    public let t: Double
    public let text: String
    public var description: String { String(format: "%7.0f  ", t) + text }
}

@MainActor public struct Line: Sendable {
    public let item: Item
    public let doneAt: Double
    let stage: Stage
    /// JS `await el.done`.
    public var done: Void { get async throws { try await stage.clock.sleep(until: doneAt) } }
}

@MainActor @Observable
public final class Stage {
    @ObservationIgnored public let clock: StageClock
    public private(set) var screens: [Screen] = []
    public private(set) var prompts: [Prompt] = []
    @ObservationIgnored public private(set) var transcript: [Entry] = []
    @ObservationIgnored public var onPrompt: (@MainActor (Prompt) -> Void)?
    @ObservationIgnored private var waiting: [Int: CheckedContinuation<Reply, Error>] = [:]
    @ObservationIgnored private var seq = 0

    public init(clock: StageClock) { self.clock = clock }

    func nextID() -> Int { seq += 1; return seq }
    public func log(_ text: String) { transcript.append(Entry(t: clock.now, text: text)) }

    // MARK: ui.js

    /// ui.js wait(ms)
    public func wait(_ ms: Double) async throws { try await clock.sleep(until: clock.now + ms) }

    /// ui.js screen(...classes): fade the old screen out, then the new one in. Returns
    /// once the new screen is there, without waiting for its fade.
    public func screen(_ kind: ScreenKind = .centred) async throws -> Screen {
        let next = Screen(id: nextID(), kind: kind)
        if let current = screens.last {
            current.leftAt = clock.now
            try await wait(560)
            screens.removeAll { $0 === current }
        }
        next.enteredAt = clock.now
        screens.append(next)
        log("screen \(kind.rawValue)")
        return next
    }

    /// el.append(h(...))
    @discardableResult
    public func add(_ s: Screen, _ content: Content, before: Item? = nil) -> Item {
        let item = Item(id: nextID(), content: content, at: clock.now)
        if let before, let i = s.items.firstIndex(where: { $0 === before }) { s.items.insert(item, at: i) } else { s.items.append(item) }
        log("+ \(content.signature)")
        return item
    }

    /// el.classList.add(flag)
    public func set(_ item: Item?, _ flag: Flag) {
        guard let item else { return }
        item.flags[flag] = clock.now
        log("\(flag.rawValue) #\(item.content.signature.prefix(while: { $0 != " " }))")
    }

    /// ui.js say(parent, text, {cls, stagger, before}): lines come in sentence by sentence.
    @discardableResult
    public func say(_ s: Screen, _ text: String, style: String = "voice", stagger: Double = 1000, before: Item? = nil) -> Line {
        let parts = Sentences.split(text)
        let item = add(s, .line(style: style, sentences: parts), before: before)
        let t0 = clock.now + 60
        item.revealAt = parts.indices.map { t0 + Double($0) * stagger }
        return Line(item: item, doneAt: (item.revealAt.last ?? t0) + 800, stage: self)
    }

    /// ui.js vanish(el, ms), and Promise.all over several.
    public func vanish(_ items: Item?..., ms: Double = 600) async throws {
        let some = items.compactMap { $0 }
        guard !some.isEmpty else { return }
        for it in some { it.fade = Fade(at: clock.now, ms: ms); log("vanish \(it.content.signature.prefix(while: { $0 != " " })) \(Int(ms))") }
        try await wait(ms)
        for s in screens { s.items.removeAll { x in some.contains { $0 === x } } }
    }

    /// ui.js hint(parent, text, delay)
    @discardableResult
    public func hint(_ s: Screen, _ text: String, delay: Double = 2200) -> Item {
        let item = add(s, .hint(text))
        item.showAt = clock.now + delay
        return item
    }

    public func remove(_ item: Item?) {
        guard let item else { return }
        for s in screens { s.items.removeAll { $0 === item } }
    }

    /// ui.js tap(parent, {text, delay}): a tap anywhere that is not a control.
    public func tap(_ s: Screen, text: String = "Tap to go on", delay: Double = 2400) async throws {
        let hl = hint(s, text, delay: delay)
        _ = try await ask(.tap(hint: text, delay: delay), armAfter: 350)
        remove(hl)
    }

    /// ui.js choose([[el, value]]): first press wins.
    public func choose(_ item: Item) async throws -> String {
        guard case .value(let v) = try await ask(.choose(item: item.id, values: item.content.values)) else { fatalError("choose answered with a tap") }
        return v
    }

    // MARK: prompts

    public func ask(_ a: Ask, armAfter: Double = 0) async throws -> Reply {
        let p = Prompt(id: nextID(), ask: a, at: clock.now, armAt: clock.now + armAfter)
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (c: CheckedContinuation<Reply, Error>) in
                waiting[p.id] = c
                prompts.append(p)
                clock.ledger.blocked += 1
                onPrompt?(p)
            }
        } onCancel: {
            Task { @MainActor in self.settle(p.id, .failure(CancellationError())) }
        }
    }

    /// Views (live) or the runner's policy (headless) answer here.
    public func answer(_ id: Int, _ r: Reply) {
        if let p = prompts.first(where: { $0.id == id }) {
            switch (p.ask, r) {
            case (.tap, _): log("tap")
            case (.choose(let item, _), .value(let v)):
                let it = screens.lazy.flatMap(\.items).first { $0.id == item }
                log("choose -> \(it?.content.label(for: v) ?? v)")
            default: log("answer \(r)")
            }
        }
        settle(id, .success(r))
    }

    private func settle(_ id: Int, _ r: Result<Reply, Error>) {
        guard let c = waiting.removeValue(forKey: id) else { return }
        prompts.removeAll { $0.id == id }
        clock.ledger.blocked -= 1
        c.resume(with: r)
    }

    // MARK: concurrency the JS really has (a request while the sky turns)

    public func spawn<T: Sendable>(_ body: @escaping @MainActor () async throws -> T) -> Spawned<T> {
        let s = Spawned<T>()
        clock.ledger.live += 1
        s.task = Task { @MainActor in
            let r: Result<T, Error>
            do { r = .success(try await body()) } catch { r = .failure(error) }
            self.clock.ledger.live -= 1
            s.finish(r)
        }
        return s
    }

    /// JS: Promise.race([asked, wait(ms).then(() => 'late')]); nil when late. Errors count as nil,
    /// as `.catch(() => null)` does on the web.
    public func value<T: Sendable>(of s: Spawned<T>, within ms: Double) async throws -> T? {
        if let r = s.result { return try? r.get() }
        let once = Once()
        let ledger = clock.ledger
        return try await withCheckedThrowingContinuation { (c: CheckedContinuation<T?, Error>) in
            ledger.blocked += 1
            let timer = clock.schedule(at: clock.now + ms) {
                guard once.fire() else { return }
                ledger.blocked -= 1
                c.resume(returning: nil)
            }
            s.whenDone { r in
                guard once.fire() else { return }
                ledger.blocked -= 1
                self.clock.cancelTimer(timer)
                c.resume(returning: try? r.get())
            }
        }
    }

    /// lamp.js resting(): `return new Promise(() => {})`. Parks until the task is cancelled.
    public func park() async throws -> Never {
        log("park")
        _ = try await ask(.tap(hint: "", delay: .infinity), armAfter: .infinity)
        fatalError("a parked script was answered")
    }
}

@MainActor
final class Once {
    private var done = false
    func fire() -> Bool { if done { return false }; done = true; return true }
}

@MainActor
public final class Spawned<T: Sendable> {
    public private(set) var result: Result<T, Error>?
    var task: Task<Void, Never>?
    private var waiters: [@MainActor (Result<T, Error>) -> Void] = []
    func finish(_ r: Result<T, Error>) { result = r; let w = waiters; waiters = []; for f in w { f(r) } }
    func whenDone(_ f: @escaping @MainActor (Result<T, Error>) -> Void) { if let result { f(result) } else { waiters.append(f) } }
}

public enum Sentences {
    /// ui.js: t.match(/[^.!?]+[.!?]+["'’”]?|[^.!?]+$/g) || [t], trimmed, empties dropped.
    public static func split(_ t: String) -> [String] {
        let re = try! NSRegularExpression(pattern: "[^.!?]+[.!?]+[\"'\u{2019}\u{201D}]?|[^.!?]+$")
        let ns = t as NSString
        let found = re.matches(in: t, range: NSRange(location: 0, length: ns.length)).map { ns.substring(with: $0.range) }
        let parts = (found.isEmpty ? [t] : found).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        return parts
    }
}
