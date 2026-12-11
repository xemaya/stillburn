// What the front does that the web does not (B; architecture.md 7, Walks/DEVIATIONS.json). Each function carries its
// deviation's `// native: <id>`; the ported functions that call them carry it too. Copy is A's NATIVE (COPY-PENDING).

import Foundation
import StillburnRules
import StillburnWire

extension Flow {
    // native: disclosure
    /// The line that says no person is on the other side becomes due (R19): boot raises it on the first screen of a
    /// launch that does not open on a burning lamp, and on the doors of a night whose lamp closed at launch; nightly on a
    /// later night's first screen (C), and FlowHost again after three hours in one sitting. It ends at her first answer
    /// after the raise (`Stage.disclosureEnd`). View-only: the chrome draws it, and no transcript has it.
    func disclose() {
        stage.raiseDisclosure()
    }

    // native: age-day
    /// Under 18 today, to the day (map-requirements: the gate): the stop. Nothing she entered is kept, not even the
    /// warm-up, and the flow rests here until the app is opened again, which starts the opening over.
    func underAge() async throws -> Never {
        s.phone.clear()
        let el = try await screen()
        try await say(el.main, NATIVE.underAge, style: .small).done
        try await park()
    }

    // native: offline-gate
    /// A later lamp while the server can't be asked (D5 b): it needs the connection, and she tries again when she is
    /// ready. lampFor asks the server again after each try.
    func needsServer() async throws {
        let el = try await screen()
        add(el.main, .meta(PAYWALL.meta, red: false))
        try await say(el.main, NATIVE.offline, style: .small).done
        let again = add(el.main, .buttons(ButtonGroup(buttons: [ButtonSpec(label: NATIVE.tryAgain)])))
        try await clicked(again.button(0))
    }

    // native: storekit-shop
    /// The paywall as the app has it (lampFor, balance below 1): the two packs, each bought with StoreKit, and "Not
    /// now". Choosing a pack opens the App Store's sheet: the `buy` prompt on the packs, whose `picked` names the pack.
    /// Without prices, or with purchases turned off on this phone, the packs show with a line saying so, and only "Not
    /// now" answers. Resolves true once the server counts a lamp, false for "Not now".
    func paywall() async throws -> Bool {
        let el = try await screen()
        add(el.main, .meta(PAYWALL.meta, red: false))
        try await say(el.main, PAYWALL.line, style: .small).done
        let (offers, priced) = await packs()
        let canPay = s.purchases.canMakePayments
        let shown = stage.add(el.main, .packs(offers), fades: true)
        let why = !canPay ? NATIVE.purchasesOff : !priced ? NATIVE.pricesUnavailable : nil
        var said = why.map { stage.add(el.main, .note($0, plain: false), fades: true) }
        let later = stage.add(el.main, .buttons(ButtonGroup(buttons: [ButtonSpec(label: VOW.later, quiet: true)])), fades: true)
        try await wait(60)
        for x in [shown, said, later] { set(x, .on) }
        let buyable = canPay && priced
        while true {
            var options = buyable ? offers.indices.map { (shown.button($0), Self.packName(offers[$0].product)) } : []
            options.append((later.button(0), "later"))
            let choice = try await choose(options)
            event(.paywall(choice: choice))
            guard choice != "later" else { return false }
            let reply = try await ask(.buy(packs: shown.id))
            guard case .bought(let outcome) = reply else { throw StageError.unexpected(reply) }
            let line: String
            switch outcome {
            case .purchased(let p):
                switch await s.verify(p) {
                case .counted(let w):
                    me = me?.with(wallet: w)
                    if w.balance >= 1 { return true }
                    line = NATIVE.purchaseFailed
                case .keep, .rejoin: line = NATIVE.lampOnItsWay
                case .finishedUncounted: line = NATIVE.purchaseFailed
                }
            case .pending: line = NATIVE.purchasePending
            case .cancelled: line = NATIVE.purchaseCancelled
            case .failed: line = NATIVE.purchaseFailed
            }
            if let said { update(said, to: .note(line, plain: false)) } else { said = add(el.main, .note(line, plain: false), before: later) }
        }
    }

    /// How a walk and the paywall event name a pack.
    static func packName(_ p: ProductID) -> String { p == .one ? "one" : "three" }

    // native: err-retry
    /// main.js's `boot().catch(...)`: the error screen. A tap starts the app again; so does coming back to it (FlowHost).
    /// The tap has no hint, as the web's screen has none.
    func wentQuiet() async throws {
        let el = try await screen(.err)
        add(el.main, .voice(.small, sentences: Sentences.split(INLINE.somethingWentQuiet)))
        _ = try await ask(.tap(hint: "", delay: 0))
        requestRestart()
    }
}
