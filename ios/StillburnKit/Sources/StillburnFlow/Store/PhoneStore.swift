// Where PhoneState lives (architecture.md 3.11). S0 declares the protocol; C writes FilePhoneStore beside it.

import Foundation

public protocol PhoneStore: AnyObject {
    func get() -> PhoneState
    /// Logs `store <keys>` to the transcript when recording (the walk runner's store does; the file store doesn't).
    func set(_ patch: (inout PhoneState) -> Void)
    func clear()
}
