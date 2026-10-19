import SwiftUI

extension EnvironmentValues {
    /// `true` inside a two-pane pane: presentations stay within the pane instead of covering the window.
    @Entry var presentsInPane = false
    /// Closes the in-pane sheet that shows this view; `nil` outside one (use `dismiss` then).
    @Entry var paneClose: PaneCloseAction? = nil
}

/// Like `DismissAction`: a comparable wrapper, since a bare closure in the environment would invalidate every
/// reader on each update. All instances compare equal: the action only clears the presenting binding.
struct PaneCloseAction: Equatable {
    fileprivate let action: () -> Void

    func callAsFunction() { action() }

    static func == (lhs: PaneCloseAction, rhs: PaneCloseAction) -> Bool { true }
}

extension View {
    /// A sheet that, in a pane, slides up inside this view's bounds; otherwise the system sheet with `detents`.
    func paneSheet<Content: View>(
        isPresented: Binding<Bool>,
        detents: Set<PresentationDetent> = [.large],
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        modifier(PaneSheetModifier(isPresented: isPresented, detents: detents, sheetContent: content))
    }
}

private struct PaneSheetModifier<SheetContent: View>: ViewModifier {
    @Binding var isPresented: Bool
    let detents: Set<PresentationDetent>
    let sheetContent: () -> SheetContent

    @Environment(\.presentsInPane) private var inPane
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        if inPane {
            // The sheet is modal: VoiceOver must not reach the screen behind it.
            content.accessibilityHidden(isPresented).overlay {
                ZStack(alignment: .bottom) {
                    if isPresented {
                        Button(action: close) { Color.black.opacity(colorScheme == .dark || contrast == .increased ? 0.5 : 0.35).ignoresSafeArea() }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Close")
                            .transition(.opacity)
                        PaneSheetPanel(close: close, content: sheetContent).transition(reduceMotion ? .opacity : .move(edge: .bottom))
                    }
                }
                .animation(reduceMotion ? .easeOut(duration: 0.2) : .smooth(duration: 0.3), value: isPresented)
            }
        } else {
            content.sheet(isPresented: $isPresented) {
                sheetContent()
                    .presentationDetents(detents)
                    .presentationDragIndicator(.visible)
            }
        }
    }

    private func close() { isPresented = false }
}

/// The sheet body inside a pane: a handle plus the content at its natural height.
private struct PaneSheetPanel<Content: View>: View {
    let close: () -> Void
    let content: () -> Content

    @Environment(\.colorScheme) private var colorScheme
    /// `nil` while no drag runs; resets itself, also when the system cancels the drag.
    @GestureState private var dragOffset: CGFloat? = nil
    /// Where a closing drag was released, so the panel keeps sliding down from there instead of jumping back.
    @State private var releasedOffset: CGFloat = 0

    var body: some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(.secondary.opacity(0.5))
                .frame(width: 36, height: 5)
                .frame(maxWidth: .infinity, minHeight: 28)
                .contentShape(Rectangle())
                .gesture(drag)
                .accessibilityHidden(true)
            // Natural height, one layout only: switching to a scroll view while the keyboard animates made the
            // panel bounce up and down.
            content().fixedSize(horizontal: false, vertical: true)
        }
        .environment(\.paneClose, PaneCloseAction(action: close))
        .background {
            let shape = UnevenRoundedRectangle(topLeadingRadius: 28, topTrailingRadius: 28)
            shape
                .fill(colorScheme == .dark ? Color.monoDarkSheetFill : Color(.systemBackground))
                .overlay {
                    if colorScheme == .dark { shape.strokeBorder(Color.white.opacity(0.08), lineWidth: 1) }
                }
                .ignoresSafeArea(edges: .bottom)
        }
        .offset(y: releasedOffset + (dragOffset ?? 0))
        .animation(dragOffset == nil ? .smooth(duration: 0.25) : nil, value: dragOffset)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, close)
    }

    private var drag: some Gesture {
        DragGesture()
            .updating($dragOffset) { value, state, _ in state = max(0, value.translation.height) }
            .onEnded { value in
                guard value.translation.height > 80 || value.predictedEndTranslation.height > 160 else { return }
                releasedOffset = max(0, value.translation.height)
                close()
            }
    }
}
