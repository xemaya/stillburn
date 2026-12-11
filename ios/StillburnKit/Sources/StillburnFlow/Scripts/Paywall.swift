// paywall.js (B): the next lamp (doc 07 §9.1). The first lamp is free. A new matter after it needs a lamp of its own,
// offered once she has been heard ("This is it") and before the lot is cast: when a new trouble is in front of her, not
// before she has said it. Never at the tying of a lamp, and never between the reading and its lamp. The doors say so
// first, so it is no surprise. In the app the two packs are bought here with StoreKit, and the server counts what Apple
// signed (Native.swift paywall, storekit-shop): the web preview's gift button and its notes never appear.

import Foundation
import StillburnRules
import StillburnWire

extension Flow {
    // js: paywall.js#packs 4acbe9da
    // native: storekit-shop
    /// The two packs, as the app sells them: their words are VOW.packs', their prices the App Store's. `priced` is false
    /// when the App Store can't be reached (offers() throws or brings fewer than two): the packs show without a price and
    /// cannot be bought.
    public func packs() async -> (offers: [PackOffer], priced: Bool) {
        let store = (try? await s.purchases.offers()) ?? []
        let offers = zip(ProductID.allCases, VOW.packs).map { id, words in
            PackOffer(product: id, title: words[0], line: words[1], displayPrice: store.first { $0.product == id }?.displayPrice)
        }
        return (offers, store.count >= 2 && offers.allSatisfy { $0.displayPrice != nil })
    }

    // js: paywall.js#lampsLeft a53b151e
    /// Her lamps as the server counts them now. Nil if the server can't be asked.
    public func lampsLeft() async -> WalletDTO? {
        (try? await readMe())?.wallet
    }

    // js: paywall.js#lampFor 8761d40a
    // native: offline-gate
    /// A lamp for the matter she has just confirmed. Resolves true to go on to the lot, false if she sets it down for
    /// now. If the server can't be asked, the first lamp goes on, kept on this phone as it is whenever the server is
    /// away; a later one waits for the connection (D5 b).
    public func lampFor() async throws -> Bool {
        var w = await lampsLeft()
        while w == nil {
            if neverLit { return true }
            try await needsServer()
            w = await lampsLeft()
        }
        guard let wallet = w, wallet.balance < 1 else { return true }
        return try await paywall()
    }

    /// This phone has never had a lamp: none burning, none closed.
    var neverLit: Bool {
        let saved = s.phone.get()
        return saved.lamp == nil && (saved.past ?? []).isEmpty
    }
}
