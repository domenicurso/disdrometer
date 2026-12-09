import AppKit

struct SplashConfiguration {
  var enabled = true
  var density: Double = 450
  var size: Double = 1
  var opacity: Double = 0.8
  var height: Double = 100
  var tops = true
  var sides = true
  var desktop = false

  func includes(_ surface: RainSurface, bounds: CGRect) -> Bool {
    guard enabled else { return false }
    if surface.owner == .desktop { return desktop }
    if surface.isVertical {
      return sides && surface.center.x > bounds.minX + 8 && surface.center.x < bounds.maxX - 8
    }
    return tops && surface.center.y < bounds.maxY - 8
  }

  func impactRate(on surface: RainSurface, angle: CGFloat) -> Float {
    enabled ? Float(density * surface.rainFedWidth(angle: angle) / 1000) : 0
  }
}

struct SplashAppearance {
  let outlined: Bool
  let scale: CGFloat
  let angle: CGFloat
  let tint: NSColor
}
