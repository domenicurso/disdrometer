//
//  DropSprite.swift
//  Disdrometer
//
//  Pure geometry and procedural sprite rendering for the rain emitter. Kept
//  free of view state so it can be unit tested.
//
//  Created by Dylan Fraser on 6/17/26.
//

import AppKit
import CoreImage

enum RainGeometry {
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
  static func emitterLine(in bounds: CGRect, angleDegrees: CGFloat) -> (position: CGPoint, width: CGFloat) {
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
    let t = (CGFloat(range.clamp(Double(fallSpeed))) - range.lowerBound) / (range.upperBound - range.lowerBound)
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

enum DropSprite {
  /// Everything that affects a drop sprite's pixels.
  struct Spec: Hashable {
    var style: DropStyle
    var angleDegrees: CGFloat
    var lengthScale: CGFloat = 1
    var outlined = false

    /// Drop size after speed stretching.
    var size: CGSize {
      let base = style.size
      let stretch = style.stretchesWithSpeed ? lengthScale : 1
      return CGSize(width: base.width, height: base.height * stretch)
    }
  }

  /// Width of the dark rim drawn around outlined drops, in points.
  static let outlineWidth: CGFloat = 0.75

  /// Canvas size in points needed to hold the drop rotated by its angle,
  /// plus room for blur and outline.
  static func canvasSize(for spec: Spec) -> CGSize {
    let angle = RainGeometry.radians(spec.angleDegrees)
    let size = spec.size
    let rotatedWidth = abs(size.width * cos(angle)) + abs(size.height * sin(angle))
    let rotatedHeight = abs(size.width * sin(angle)) + abs(size.height * cos(angle))
    // A gaussian's visible tail is about 3σ.
    let padding = spec.style.blurRadius * 3 + (spec.outlined ? outlineWidth : 0)
    return CGSize(
      width: ceil(rotatedWidth + 2 * padding),
      height: ceil(rotatedHeight + 2 * padding)
    )
  }

  /// Renders a white drop sprite at `scale` pixels per point, tapering from
  /// its leading (lower) end to its tail. The tint and opacity come from the
  /// emitter cell's colour so they can change without re-rendering; an
  /// outlined sprite's dark rim stays dark under any tint.
  static func image(_ spec: Spec, scale: CGFloat) -> CGImage? {
    let key = "\(spec)@\(scale)" as NSString
    if let cached = cache.object(forKey: key) { return cached }

    let canvas = canvasSize(for: spec)
    guard let context = makeContext(size: canvas, scale: scale) else { return nil }
    context.translateBy(x: canvas.width / 2, y: canvas.height / 2)
    context.rotate(by: RainGeometry.radians(spec.angleDegrees))

    let size = spec.size
    let rect = CGRect(x: -size.width / 2, y: -size.height / 2, width: size.width, height: size.height)
    if spec.outlined {
      let rim = rect.insetBy(dx: -outlineWidth, dy: -outlineWidth)
      fillTapered(context, rect: rim, gray: 0, alpha: 0.55, tail: spec.style.tailOpacity)
    }
    fillTapered(context, rect: rect, gray: 1, alpha: 1, tail: spec.style.tailOpacity)

    guard let sharp = context.makeImage() else { return nil }
    var result = sharp
    if spec.style.blurRadius > 0 {
      result = blurred(sharp, sigma: spec.style.blurRadius * scale) ?? sharp
    }
    cache.setObject(result, forKey: key)
    return result
  }

  /// Small round droplet thrown up by splashes.
  static func splashImage(outlined: Bool, scale: CGFloat) -> CGImage? {
    let diameter: CGFloat = 1.5
    let padding = outlined ? outlineWidth : 0
    let side = ceil(diameter + 2 * padding)
    guard let context = makeContext(size: CGSize(width: side, height: side), scale: scale) else { return nil }
    let center = CGPoint(x: side / 2, y: side / 2)
    if outlined {
      let rim = diameter / 2 + outlineWidth
      context.setFillColor(CGColor(gray: 0, alpha: 0.55))
      context.fillEllipse(in: CGRect(x: center.x - rim, y: center.y - rim, width: rim * 2, height: rim * 2))
    }
    context.setFillColor(CGColor(gray: 1, alpha: 1))
    context.fillEllipse(
      in: CGRect(x: center.x - diameter / 2, y: center.y - diameter / 2, width: diameter, height: diameter))
    return context.makeImage()
  }

  // MARK: - Helpers

  private static let cache = NSCache<NSString, CGImage>()
  private static let ciContext = CIContext()

  private static func makeContext(size: CGSize, scale: CGFloat) -> CGContext? {
    guard
      let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
      let context = CGContext(
        data: nil,
        width: Int(size.width * scale),
        height: Int(size.height * scale),
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
      )
    else { return nil }
    context.scaleBy(x: scale, y: scale)
    return context
  }

  /// Fills a rounded rect with a vertical gradient: full `alpha` at the
  /// bottom (the end that leads as the drop falls), `alpha * tail` at the top.
  private static func fillTapered(_ context: CGContext, rect: CGRect, gray: CGFloat, alpha: CGFloat, tail: CGFloat) {
    let corner = rect.width / 2
    context.saveGState()
    context.addPath(CGPath(roundedRect: rect, cornerWidth: corner, cornerHeight: corner, transform: nil))
    context.clip()
    let colors = [CGColor(gray: gray, alpha: alpha), CGColor(gray: gray, alpha: alpha * tail)] as CFArray
    if let gradient = CGGradient(colorsSpace: context.colorSpace, colors: colors, locations: [0, 1]) {
      context.drawLinearGradient(
        gradient,
        start: CGPoint(x: rect.midX, y: rect.minY),
        end: CGPoint(x: rect.midX, y: rect.maxY),
        options: []
      )
    }
    context.restoreGState()
  }

  private static func blurred(_ image: CGImage, sigma: CGFloat) -> CGImage? {
    let input = CIImage(cgImage: image)
    let output = input.applyingGaussianBlur(sigma: Double(sigma)).cropped(to: input.extent)
    return ciContext.createCGImage(output, from: input.extent)
  }
}
