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
