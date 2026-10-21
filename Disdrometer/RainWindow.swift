//
//  RainWindow.swift
//  Disdrometer
//
//  Click-through borderless window that sits either above all app windows
//  or just above the wallpaper, and follows the user across Spaces. One is
//  created per enabled NSScreen.
//
//  Created by Dylan Fraser on 6/17/26.
//

import AppKit

final class RainWindow: NSWindow {
  let rainView: RainView

  var placement: OverlayPlacement {
    didSet { level = placement.windowLevel }
  }

  /// Keeps the rain out of screenshots, recordings and screen sharing.
  var hiddenFromCapture: Bool {
    get { sharingType == .none }
    set { sharingType = newValue ? .none : .readOnly }
  }

  init(screen: NSScreen, placement: OverlayPlacement) {
    self.placement = placement
    rainView = RainView(frame: CGRect(origin: .zero, size: screen.frame.size))

    super.init(
      contentRect: screen.frame,
      styleMask: [.borderless],
      backing: .buffered,
      defer: false
    )

    // Visual transparency
    backgroundColor = .clear
    isOpaque = false
    hasShadow = false

    level = placement.windowLevel
    ignoresMouseEvents = true

    collectionBehavior = [
      .canJoinAllSpaces, // follow the user across spaces/full-screen apps
      .stationary, // don't animate this window during space transitions
      .fullScreenAuxiliary, // allowed to show alongside full-screen apps
      .ignoresCycle, // skip in Cmd-` window cycling
    ]

    // RainController owns the window's lifecycle, so don't release on close.
    isReleasedWhenClosed = false

    // Cover the full screen, including the menu bar area.
    setFrame(screen.frame, display: true)

    rainView.autoresizingMask = [.width, .height]
    contentView = rainView
  }

  // Never take focus away from the user's apps.
  override var canBecomeKey: Bool { false }
  override var canBecomeMain: Bool { false }
}
