import AppKit
import Combine
import SwiftUI

/// Owns the popover anchor so changes in content size stay attached to the status button.
final class StatusMenu: NSObject {
  private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
  private let popover = NSPopover()
  private var observation: AnyCancellable?

  init(controller: RainController) {
    super.init()
    let hosting = NSHostingController(rootView: MenuBarView(controller: controller))
    hosting.sizingOptions = [.preferredContentSize]
    popover.contentViewController = hosting
    popover.behavior = .transient
    popover.animates = false
    if let button = item.button {
      button.target = self
      button.action = #selector(toggle)
    }
    updateSymbol(controller.menuBarSymbol)
    observation = controller.objectWillChange.sink { [weak self, weak controller] _ in
      // Published values are committed after objectWillChange is delivered.
      Task { @MainActor in
        guard let controller else { return }
        self?.updateSymbol(controller.menuBarSymbol)
      }
    }
  }

  func show() {
    guard let button = item.button else { return }
    popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    popover.contentViewController?.view.window?.makeKey()
  }

  @objc private func toggle() {
    if popover.isShown {
      popover.performClose(nil)
    } else {
      show()
    }
  }

  private func updateSymbol(_ symbol: String) {
    item.button?.image = NSImage(
      systemSymbolName: symbol, accessibilityDescription: "Disdrometer")
  }
}
