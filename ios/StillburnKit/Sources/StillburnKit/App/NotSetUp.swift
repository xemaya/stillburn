// A build without <API_BASE_URL> (D; architecture.md 2.4): the night ground and nothing to press. It never reaches
// her: a build for the store always has the address (ios/Stillburn/Config/Base.xcconfig). In DEBUG one mono line
// says what is missing, for whoever built it.

import SwiftUI

public struct NotSetUp: View {
    public init() {}

    public var body: some View {
        ZStack {
            PrivacyCover()
            #if DEBUG
            Text(verbatim: "API_BASE_URL is not set: ios/.live/Stillburn.xcconfig")
                .font(Faces.mono(10))
                .foregroundStyle(Palette.pearlDim)
                .padding(26)
            #endif
        }
        .preferredColorScheme(.dark)
    }
}
