import AppKit
import SwiftUI
import Testing

@testable import Disdrometer

@Suite("Menu popover layout")
struct MenuLayoutTests {
  @Test("The menu requests a usable size before its popover supplies a height")
  func intrinsicSize() {
    let view = NSHostingView(rootView: MenuBarView(controller: RainController()))
    let size = view.fittingSize
    #expect(size.width == 280)
    #expect(size.height >= 300)
    #expect(size.height <= 780)
  }
  @Test("A collapsed popover proposal cannot squeeze the controls into a strip")
  func compressedProposal() throws {
    let renderer = ImageRenderer(content: MenuBarView(controller: RainController()))
    renderer.proposedSize = ProposedViewSize(width: 280, height: 1)
    let size = try #require(renderer.nsImage?.size)
    #expect(size.width == 280)
    #expect(size.height >= 300)
  }
}

@Suite("Menu section animation")
struct MenuSectionAnimationTests {
  @Test("Revealing a section changes its height without compressing its controls")
  func revealHeight() throws {
    for progress in [0.0, 0.5, 1.0] {
      let renderer = ImageRenderer(
        content: VStack(spacing: 0) {
          Color.clear.frame(width: 256, height: 10)
          SectionRevealLayout(progress: progress) {
            Color.blue.frame(width: 256, height: 120)
          }.clipped()
        })
      let size = try #require(renderer.nsImage?.size)
      #expect(size.width == 256)
      #expect(abs(size.height - (10 + 120 * progress)) < 0.01)
    }
  }

  @Test("Saved expansion is reflected in the first layout without a collapsed startup frame")
  func initialExpansion() throws {
    var heights: [CGFloat] = []
    for expanded in [false, true] {
      let renderer = ImageRenderer(
        content: MenuSection(title: "Effects", isExpanded: .constant(expanded)) {
          Color.blue.frame(height: 120)
        }.frame(width: 256))
      heights.append(try #require(renderer.nsImage?.size.height))
    }
    #expect(abs((heights[1] - heights[0]) - 126) < 1)
  }

  @Test("The scroll viewport shrinks to content and caps tall content")
  @MainActor
  func viewportHeight() async throws {
    for contentHeight in [240.0, 1_200.0] {
      let hosting = NSHostingView(
        rootView: MenuViewport { Color.clear.frame(height: contentHeight) })
      let window = NSWindow(
        contentRect: CGRect(x: 0, y: 0, width: 280, height: 540),
        styleMask: [.borderless], backing: .buffered, defer: false)
      window.contentView = hosting
      hosting.layoutSubtreeIfNeeded()
      try await Task.sleep(for: .milliseconds(100))
      hosting.layoutSubtreeIfNeeded()
      let cap = min(780, max(300, (NSScreen.main?.visibleFrame.height ?? 800) - 80))
      #expect(abs(hosting.fittingSize.height - min(contentHeight, cap)) < 1)
    }
  }
}
