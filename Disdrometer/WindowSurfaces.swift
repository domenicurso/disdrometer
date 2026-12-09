import AppKit

struct RainWindowFrame: Equatable {
  let id: CGWindowID
  let frame: CGRect
}

/// Local, bottom-left coordinates; rectangles arrive front to back.
enum WindowSurfaces {
  static func windows(on screen: CGRect) -> [RainWindowFrame] {
    let entries =
      CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
      as? [[String: Any]] ?? []
    let desktopTop = NSScreen.screens.first?.frame.maxY ?? screen.maxY
    return entries.compactMap { entry in
      guard let layer = entry[kCGWindowLayer as String] as? Int, layer == 0,
        let owner = entry[kCGWindowOwnerPID as String] as? Int32, owner != getpid(),
        let alpha = entry[kCGWindowAlpha as String] as? Double, alpha > 0,
        let dictionary = entry[kCGWindowBounds as String] as? [String: Any],
        let id = entry[kCGWindowNumber as String] as? CGWindowID,
        let frame = CGRect(dictionaryRepresentation: dictionary as CFDictionary), frame.width > 1,
        frame.height > 1
      else { return nil }
      let local = CGRect(
        x: frame.minX - screen.minX,
        y: desktopTop - frame.maxY - screen.minY,
        width: frame.width, height: frame.height)
      return local.intersects(CGRect(origin: .zero, size: screen.size))
        ? RainWindowFrame(id: id, frame: local) : nil
    }
  }

}
