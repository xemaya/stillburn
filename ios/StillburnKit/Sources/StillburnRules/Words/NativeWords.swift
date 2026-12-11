// Copy the web lacks (A; architecture.md 3.4, 4.1; open-questions Q13, Q44, Q46). Each entry carries
// `// native: <deviation id>` (Walks/DEVIATIONS.json) and the copy-pending marker until the user approves the wording;
// lint --release fails while any marker remains, so a draft can never ship. Every line here is a draft.

import Foundation

public enum NATIVE {
    // native: age-day
    // COPY-PENDING
    /// The stop for anyone under 18 to the day (map-requirements: the gate). Nothing about them is kept (Q18).
    public static let underAge = "Stillburn is for adults. Nothing you entered was kept."

    // native: offline-gate
    // COPY-PENDING
    /// When a step needs the server and the phone cannot reach it (design-native D5 b: the gate's `needsServer`).
    public static let offline = "This needs a connection. Try again when you're online."

    // native: storekit-shop
    // COPY-PENDING
    /// The packs without prices: the App Store cannot be reached (Q44 a). The packs stay, unbought; "Not now" works.
    public static let pricesUnavailable = "The App Store can't be reached just now."

    // native: storekit-shop
    // COPY-PENDING
    /// Purchases are not allowed on this phone (Screen Time; AppStore.canMakePayments is false). No buy buttons.
    public static let purchasesOff = "Purchases are turned off on this phone."

    // native: storekit-shop
    // COPY-PENDING
    /// The purchase waits for approval (Ask to Buy, or the bank). The lamp arrives when it is approved.
    public static let purchasePending = "Waiting for approval. The lamp will come when it's given."

    // native: storekit-shop
    // COPY-PENDING
    /// She cancelled the purchase sheet: one quiet line, then back where she was (Q44 a).
    public static let purchaseCancelled = "Nothing was bought."

    // native: storekit-shop
    // COPY-PENDING
    /// The purchase failed.
    public static let purchaseFailed = "The purchase didn't go through."

    // native: storekit-shop
    // COPY-PENDING
    /// Bought, and the lamp not yet given by the server (outbox, reconcile).
    public static let lampOnItsWay = "Your lamp is on its way."

    // native: storekit-shop
    // COPY-PENDING
    /// Beside "Not now" when the packs did not load (never "Try again" alone).
    public static let tryAgain = "Try again"

    // native: disclosure
    // COPY-PENDING
    /// No person is on the other side: on the first screen of each night, and after three hours in one sitting (Q13).
    public static let disclosure = "There is no person on the other side of this."

    // native: photos-add
    // COPY-PENDING
    /// NSPhotoLibraryAddUsageDescription, for "Save Image" on the share sheet of the mark (Q46's suggested line).
    public static let photosAddUsage = "Stillburn saves the mark you choose to keep to your photos. It never reads your library."
}
