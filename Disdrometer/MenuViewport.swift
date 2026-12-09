import SwiftUI

/// Requests an explicit viewport even when MenuBarExtra initially proposes a one-point height.
struct MenuViewport<Content: View>: View {
  @ViewBuilder let content: Content
  @State private var contentHeight: CGFloat = 540

  var body: some View {
    ScrollView {
      content
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self) { geometry in
          geometry.size.height
        } action: { height in
          contentHeight = height
        }
    }
    .frame(width: 280, height: min(contentHeight, maximumHeight))
  }

  private var maximumHeight: CGFloat {
    min(780, max(300, (NSScreen.main?.visibleFrame.height ?? 800) - 80))
  }
}
