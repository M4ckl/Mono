import SwiftUI

/// Matches `Launch Screen.storyboard`, so the hand-off is seamless while `MonoApp` opens the store.
struct LaunchView: View {
    var body: some View {
        Image(.launchLogo)
            .resizable()
            .scaledToFit()
            .frame(width: 128, height: 128)
            .accessibilityHidden(true)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.monoBackground.ignoresSafeArea())
    }
}

#Preview {
    LaunchView()
}
