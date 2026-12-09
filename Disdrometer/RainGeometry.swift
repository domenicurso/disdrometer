import AppKit

enum RainGeometry {
  /// Core Animation measures azimuth from +x; our wind angle is measured from downward.
  static func emissionLongitude(angle: CGFloat) -> CGFloat { radians(angle) - .pi / 2 }

  /// Distance above and below the screen that drops spawn and die in, so
  /// they never pop in or out on screen.
  static let margin: CGFloat = 30

  /// Fraction of the fall speed used as the emitter's velocity range.
  static let velocitySpread: CGFloat = 0.25

  /// Peak wind change from gusts, in degrees either side of the set angle.
  static let gustAmplitude: CGFloat = 6

  static func radians(_ degrees: CGFloat) -> CGFloat {
    degrees * .pi / 180
  }

  /// Horizontal distance a drop drifts while falling `height` points.
  static func horizontalDrift(overHeight height: CGFloat, angleDegrees: CGFloat) -> CGFloat {
    tan(radians(angleDegrees)) * height
  }

  /// Centre and width of the emitter line so drops cover the whole screen
  /// regardless of wind angle.
  static func emitterLine(in bounds: CGRect, angleDegrees: CGFloat) -> (
    position: CGPoint, width: CGFloat
  ) {
    let drift = horizontalDrift(overHeight: bounds.height + 2 * margin, angleDegrees: angleDegrees)
    let position = CGPoint(x: bounds.midX - drift / 2, y: bounds.maxY + margin)
    return (position, bounds.width + abs(drift) + 2 * margin)
  }

  /// Seconds the slowest drop needs to fall from the emitter to below the
  /// bottom edge. Anything longer simulates invisible particles.
  static func lifetime(height: CGFloat, fallSpeed: CGFloat, angleDegrees: CGFloat) -> CGFloat {
    let slowest = max(fallSpeed * (1 - velocitySpread), 1)
    let verticalSpeed = slowest * cos(radians(angleDegrees))
    return (height + 2 * margin) / verticalSpeed
  }

  /// How much longer than its reference size a streak is drawn at
  /// `fallSpeed`. Quantised to tenths so dragging the speed slider only
  /// re-renders the sprite occasionally.
  static func streakLengthScale(fallSpeed: CGFloat) -> CGFloat {
    let range = RainConfiguration.fallSpeedRange
    let t =
      (CGFloat(range.clamp(Double(fallSpeed))) - range.lowerBound)
      / (range.upperBound - range.lowerBound)
    return ((0.75 + 0.6 * t) * 10).rounded() / 10
  }

  /// Smooth, non-repeating-looking wind variation in degrees, bounded by
  /// `gustAmplitude`.
  static func gustOffset(at time: TimeInterval) -> CGFloat {
    let t = CGFloat(time)
    let wave =
      0.6 * sin(2 * .pi * t / 13)
      + 0.3 * sin(2 * .pi * t / 5.3 + 1.3)
      + 0.1 * sin(2 * .pi * t / 2.1 + 2.7)
    return gustAmplitude * wave
  }
}
