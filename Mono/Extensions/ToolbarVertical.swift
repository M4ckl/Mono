import SwiftUI

extension View {
    /// Writes whether the system presents the bars vertically (iPhone Duo outer display, iOS 27.1+).
    func readsVerticalToolbar(_ isVertical: Binding<Bool>) -> some View {
        modifier(VerticalToolbarReader(isVertical: isVertical))
    }
}

private struct VerticalToolbarReader: ViewModifier {
    @Binding var isVertical: Bool

    func body(content: Content) -> some View {
        if #available(iOS 27.1, *) {
            content.modifier(VerticalEdgeReader(isVertical: $isVertical))
        } else {
            content
        }
    }
}

@available(iOS 27.1, *)
private struct VerticalEdgeReader: ViewModifier {
    @Binding var isVertical: Bool
    @Environment(\.toolbarVerticalEdge) private var toolbarVerticalEdge

    func body(content: Content) -> some View {
        content.onChange(of: toolbarVerticalEdge != nil, initial: true) { _, vertical in
            isVertical = vertical
        }
    }
}

extension View {
    /// Keeps this screen's bars horizontal (iOS 27.1+). The system presents a detail pane's bar vertically, which
    /// moved the Trends pane's title out of the fixed top bar; the Blocks pane next to it stays horizontal.
    func horizontalBars() -> some View {
        modifier(HorizontalBars())
    }
}

private struct HorizontalBars: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 27.1, *) {
            content.toolbarVerticalBehavior(.disabled)
        } else {
            content
        }
    }
}
