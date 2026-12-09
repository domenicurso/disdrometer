import AppKit

/// Everything a RainView needs to render. The controller pushes a fresh
/// snapshot whenever a setting changes; the view diffs it against the last one.
struct RainConfiguration: Equatable {
  /// Drops per second per 1000 pt of screen width, so density looks the
  /// same on every display.
  var intensity: Double
  var fallSpeed: Double
  var angleDegrees: Double
  var opacity: Double
  var dropStyle: DropStyle
  var dropColor: DropColor
  var blendMode: BlendMode
  var depthEnabled: Bool
  var splashesEnabled: Bool

  static let `default` = RainConfiguration(
    intensity: 450,
    fallSpeed: 600,
    angleDegrees: -15,
    opacity: 0.4,
    dropStyle: .crispDrops,
    dropColor: .ice,
    blendMode: .auto,
    depthEnabled: true,
    splashesEnabled: true
  )

  static let intensityRange: ClosedRange<Double> = 20...1800
  static let fallSpeedRange: ClosedRange<Double> = 200...1600
  static let angleRange: ClosedRange<Double> = -30...30
  static let opacityRange: ClosedRange<Double> = 0.1...1.0
}

extension ClosedRange {
  func clamp(_ value: Bound) -> Bound {
    Swift.min(Swift.max(value, lowerBound), upperBound)
  }
}
