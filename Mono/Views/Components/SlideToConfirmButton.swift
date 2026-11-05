import SwiftUI

/// Slide-to-commit control: drag the knob to the right end to call `onConfirm`, which returns success.
/// Shows a checkmark and "ADDED" while `isCompleted`; VoiceOver gets a plain action gated on `isEnabled`.
struct SlideToConfirmButton: View {
    let title: LocalizedStringKey
    var isEnabled: Bool
    var isCompleted: Bool
    let onConfirm: () -> Bool

    @Environment(\.colorScheme) private var colorScheme
    /// The live drag. `@GestureState`, not `@State`: a drag the system cancels (the keyboard closing moves the
    /// button under the finger) never calls `onEnded`, which left the knob stuck mid-track.
    @GestureState(resetTransaction: Transaction(animation: .spring(duration: 0.4, bounce: 0.15)))
    private var dragX: CGFloat = 0
    /// Holds the knob at the end from a successful slide until `isCompleted` takes over (and while it's shown).
    @State private var isConfirming = false

    private let completedTitle: LocalizedStringKey = "ADDED"
    @ScaledMetric private var scaledHeight: CGFloat = 70
    /// Capped so AX sizes don't produce a 200pt+ bar.
    private var height: CGFloat { min(scaledHeight, 110) }
    private let inset: CGFloat = 6
    private var knobSize: CGFloat { height - inset * 2 }
    private var isActive: Bool { isEnabled || isCompleted }

    private var solid: Color { colorScheme == .dark ? .white : .black }
    private var inverse: Color { colorScheme == .dark ? .black : .white }

    var body: some View {
        GeometryReader { geo in
            let maxX = max(geo.size.width - knobSize - inset * 2, 1)
            let knobX = isCompleted || isConfirming ? maxX : min(dragX, maxX)

            ZStack(alignment: .leading) {
                track

                Text(isCompleted ? completedTitle : title)
                    .scaledFont(size: 18, weight: .bold)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .padding(.horizontal, knobSize + inset * 2)
                    .foregroundStyle(isActive ? inverse : Color.primary.opacity(0.7))
                    .frame(maxWidth: .infinity)
                    .opacity(isCompleted ? 1 : 1 - Double(knobX / maxX))

                knob
                    .offset(x: knobX)
                    .padding(.leading, inset)
                    .gesture(dragGesture(maxX: maxX))
            }
        }
        .frame(height: height)
        .opacity(isActive ? 1 : 0.6)
        .animation(.smooth(duration: 0.25), value: isActive)
        .animation(.spring(duration: 0.4, bounce: 0.15), value: isCompleted)
        .onChange(of: isCompleted) { _, completed in
            guard !completed else {
                AccessibilityNotification.Announcement(String(localized: "ADDED")).post()
                return
            }
            withAnimation(.spring(duration: 0.45, bounce: 0.15)) { isConfirming = false }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isCompleted ? completedTitle : title)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(isActive ? Text("Adds the expense") : Text("Enter an amount first"))
        .disabled(!isActive)
        .accessibilityAction {
            guard isEnabled, !isCompleted else { return }
            _ = onConfirm()
        }
    }
}

extension SlideToConfirmButton {

    @ViewBuilder
    private var track: some View {
        if isActive {
            Capsule().fill(solid)
        } else {
            Color.clear.glassCard(cornerRadius: height / 2)
        }
    }

    private var knob: some View {
        Circle()
            .fill(isActive ? inverse : Color.primary.opacity(0.12))
            .frame(width: knobSize, height: knobSize)
            .overlay {
                ZStack {
                    knobIcon("arrow.right", visible: !isCompleted)
                    knobIcon("checkmark", visible: isCompleted)
                }
            }
    }

    private func knobIcon(_ systemName: String, visible: Bool) -> some View {
        Image(systemName: systemName)
            .scaledFont(size: 20, weight: .bold)
            .foregroundStyle(isActive ? solid : Color.primary.opacity(0.5))
            .opacity(visible ? 1 : 0)
            .scaleEffect(visible ? 1 : 0.5)
    }
    
    private func dragGesture(maxX: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .global)
            .updating($dragX) { value, state, _ in
                guard isEnabled, !isCompleted, !isConfirming else { return }
                state = min(max(value.translation.width, 0), maxX)
            }
            .onEnded { value in
                guard isEnabled, !isCompleted, !isConfirming,
                      value.translation.width >= maxX * 0.85 else { return }
                withAnimation(.spring(duration: 0.3, bounce: 0.1)) { isConfirming = true }
                if !onConfirm() {
                    withAnimation(.spring(duration: 0.45, bounce: 0.15)) { isConfirming = false }
                }
            }
    }
}
