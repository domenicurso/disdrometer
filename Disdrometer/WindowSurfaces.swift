import AppKit

/// Local, bottom-left coordinates; rectangles arrive front to back.
enum WindowSurfaces {
  static func frames(on screen: CGRect) -> [CGRect] {
    let entries =
      CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
      as? [[String: Any]] ?? []
    let desktopTop = NSScreen.screens.first?.frame.maxY ?? screen.maxY
    return entries.compactMap { entry in
      guard let layer = entry[kCGWindowLayer as String] as? Int, layer == 0,
        let owner = entry[kCGWindowOwnerPID as String] as? Int32, owner != getpid(),
        let alpha = entry[kCGWindowAlpha as String] as? Double, alpha > 0,
        let dictionary = entry[kCGWindowBounds as String] as? [String: Any],
        let frame = CGRect(dictionaryRepresentation: dictionary as CFDictionary), frame.width > 1,
        frame.height > 1
      else { return nil }
      let local = CGRect(
        x: frame.minX - screen.minX,
        y: desktopTop - frame.maxY - screen.minY,
        width: frame.width, height: frame.height)
      return local.intersects(CGRect(origin: .zero, size: screen.size)) ? local : nil
    }
  }

  /// Only exposed, rain-fed portions of each top edge receive splashes.
  static func landingEdges(frames: [CGRect], bounds: CGRect, angle: CGFloat) -> [CGRect] {
    var edges: [CGRect] = []
    for (index, frame) in frames.enumerated()
    where frame.maxY > bounds.minY && frame.maxY < bounds.maxY {
      var spans = [
        max(
          frame.minX, bounds.minX)...max(max(frame.minX, bounds.minX), min(frame.maxX, bounds.maxX))
      ]
      for (otherIndex, other) in frames.enumerated() where otherIndex != index {
        if other.maxY > frame.maxY {
          let drift = RainGeometry.horizontalDrift(
            overHeight: other.maxY - frame.maxY, angleDegrees: angle)
          spans = subtract((other.minX + drift)...(other.maxX + drift), from: spans)
        } else if otherIndex < index && other.maxY >= frame.maxY && other.minY < frame.maxY {
          spans = subtract(other.minX...other.maxX, from: spans)
        }
      }
      edges += spans.filter { $0.upperBound > $0.lowerBound }.map {
        CGRect(x: $0.lowerBound, y: frame.maxY, width: $0.upperBound - $0.lowerBound, height: 1)
      }
    }
    return edges
  }

  static func subtract(_ cut: ClosedRange<CGFloat>, from spans: [ClosedRange<CGFloat>])
    -> [ClosedRange<CGFloat>]
  {
    spans.flatMap { span -> [ClosedRange<CGFloat>] in
      guard cut.lowerBound < span.upperBound && cut.upperBound > span.lowerBound else {
        return [span]
      }
      var remaining: [ClosedRange<CGFloat>] = []
      if cut.lowerBound > span.lowerBound { remaining.append(span.lowerBound...cut.lowerBound) }
      if cut.upperBound < span.upperBound { remaining.append(cut.upperBound...span.upperBound) }
      return remaining
    }
  }

  static func rainPath(frames: [CGRect], bounds: CGRect, angle: CGFloat) -> CGPath {
    var path = CGPath(rect: bounds, transform: nil)
    for frame in frames where frame.maxY > bounds.minY {
      path = path.subtracting(
        shadow(below: frame, bottom: bounds.minY, angle: angle), using: .winding)
    }
    return path
  }

  /// A window catches the rain, leaving a downwind shadow beneath its top.
  static func shadow(below frame: CGRect, bottom: CGFloat, angle: CGFloat) -> CGPath {
    let drift = RainGeometry.horizontalDrift(overHeight: frame.maxY - bottom, angleDegrees: angle)
    let path = CGMutablePath()
    path.move(to: CGPoint(x: frame.minX, y: frame.maxY))
    path.addLine(to: CGPoint(x: frame.maxX, y: frame.maxY))
    path.addLine(to: CGPoint(x: frame.maxX + drift, y: bottom))
    path.addLine(to: CGPoint(x: frame.minX + drift, y: bottom))
    path.closeSubpath()
    return path
  }
}
