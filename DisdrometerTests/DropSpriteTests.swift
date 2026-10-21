//
//  DropSpriteTests.swift
//  DisdrometerTests
//

import CoreGraphics
import Foundation
import Testing
@testable import Disdrometer

@Suite("DropSprite.Spec")
struct DropSpriteSpecTests {
  nonisolated static let stretching: [DropStyle] = [.longStreaks, .heavyDrops, .softBlur, .crispDrops]
  nonisolated static let lengthScales: [Double] = [0.7, 1.0, 1.4]

  @Test("lengthScale stretches height only for stretching styles",
        arguments: stretching, lengthScales)
  func stretchesHeight(style: DropStyle, lengthScale: Double) {
    let spec = DropSprite.Spec(style: style, angleDegrees: 0, lengthScale: lengthScale)
    #expect(spec.size.width == style.size.width)
    #expect(abs(spec.size.height - style.size.height * lengthScale) < 1e-9)
  }

  @Test("Fine mist ignores lengthScale", arguments: lengthScales)
  func fineMistUnaffected(lengthScale: Double) {
    let spec = DropSprite.Spec(style: .fineMist, angleDegrees: 0, lengthScale: lengthScale)
    #expect(spec.size == DropStyle.fineMist.size)
  }

  @Test("Stretching argument list matches stretchesWithSpeed")
  func stretchingPartition() {
    #expect(Self.stretching.allSatisfy { $0.stretchesWithSpeed })
    #expect(Set(Self.stretching + [.fineMist]) == Set(DropStyle.allCases))
    #expect(!DropStyle.fineMist.stretchesWithSpeed)
  }

  @Test("Defaults are lengthScale 1, not outlined")
  func defaults() {
    let spec = DropSprite.Spec(style: .crispDrops, angleDegrees: 10)
    #expect(spec.lengthScale == 1)
    #expect(!spec.outlined)
    #expect(spec.size == DropStyle.crispDrops.size)
  }
}

@Suite("DropSprite.canvasSize")
struct DropSpriteCanvasSizeTests {
  // Literal lists so they can be used as nonisolated test arguments;
  // `stylePartition` checks they match `blurRadius`.
  nonisolated static let unblurred: [DropStyle] = [.longStreaks, .crispDrops]
  nonisolated static let blurred: [DropStyle] = [.fineMist, .heavyDrops, .softBlur]
  nonisolated static let lengthScales: [Double] = [0.7, 1.0, 1.4]

  private func rotatedRect(_ size: CGSize, angle: Double) -> CGSize {
    let radians = angle * .pi / 180
    return CGSize(
      width: abs(size.width * cos(radians)) + abs(size.height * sin(radians)),
      height: abs(size.width * sin(radians)) + abs(size.height * cos(radians))
    )
  }

  @Test("At 0° an unblurred canvas is the drop size rounded up", arguments: unblurred)
  func zeroAngleMatchesSize(style: DropStyle) {
    let canvas = DropSprite.canvasSize(for: .init(style: style, angleDegrees: 0))
    #expect(canvas.width == ceil(style.size.width))
    #expect(canvas.height == ceil(style.size.height))
  }

  @Test("Rotated canvas holds the rotated rect",
        arguments: DropStyle.allCases, [-30.0, -15.0, 15.0, 30.0])
  func rotatedCanvasHoldsRect(style: DropStyle, angle: Double) {
    for lengthScale in Self.lengthScales {
      let spec = DropSprite.Spec(style: style, angleDegrees: angle, lengthScale: lengthScale)
      let canvas = DropSprite.canvasSize(for: spec)
      let need = rotatedRect(spec.size, angle: angle)
      #expect(canvas.width >= need.width, "lengthScale \(lengthScale)")
      #expect(canvas.height >= need.height, "lengthScale \(lengthScale)")
      // Integral so the pixel buffer has no fractional rows/columns.
      #expect(canvas.width == canvas.width.rounded())
      #expect(canvas.height == canvas.height.rounded())
    }
  }

  @Test("Canvas is symmetric for ±angle", arguments: DropStyle.allCases, [5.0, 15.0, 30.0])
  func symmetric(style: DropStyle, angle: Double) {
    #expect(
      DropSprite.canvasSize(for: .init(style: style, angleDegrees: angle))
        == DropSprite.canvasSize(for: .init(style: style, angleDegrees: -angle))
    )
  }

  @Test("Blurred styles get padding beyond the rotated rect", arguments: blurred, [0.0, -30.0, 30.0])
  func blurredStylesArePadded(style: DropStyle, angle: Double) {
    let canvas = DropSprite.canvasSize(for: .init(style: style, angleDegrees: angle))
    let need = rotatedRect(style.size, angle: angle)
    let padding = 2 * 3 * style.blurRadius
    #expect(canvas.width >= need.width + padding)
    #expect(canvas.height >= need.height + padding)
  }

  @Test("Outlined canvas adds outline padding on each side",
        arguments: DropStyle.allCases, [-30.0, 0.0, 30.0])
  func outlinedPadding(style: DropStyle, angle: Double) {
    for lengthScale in Self.lengthScales {
      let plain = DropSprite.Spec(style: style, angleDegrees: angle, lengthScale: lengthScale)
      var outlined = plain
      outlined.outlined = true
      let plainCanvas = DropSprite.canvasSize(for: plain)
      let outlinedCanvas = DropSprite.canvasSize(for: outlined)
      let need = rotatedRect(outlined.size, angle: angle)
      let padding = 2 * (3 * style.blurRadius + DropSprite.outlineWidth)
      #expect(outlinedCanvas.width >= need.width + padding, "lengthScale \(lengthScale)")
      #expect(outlinedCanvas.height >= need.height + padding, "lengthScale \(lengthScale)")
      #expect(outlinedCanvas.width >= plainCanvas.width)
      #expect(outlinedCanvas.height >= plainCanvas.height)
    }
  }

  @Test("Blurred/unblurred argument lists match blurRadius")
  func stylePartition() {
    #expect(Self.unblurred.allSatisfy { $0.blurRadius == 0 })
    #expect(Self.blurred.allSatisfy { $0.blurRadius > 0 })
    #expect(Set(Self.unblurred + Self.blurred) == Set(DropStyle.allCases))
  }
}

/// Raw premultiplied RGBA8 pixels of a CGImage, redrawn into a known format.
/// Memory row 0 is the top of the image (CG maxY); the last row is CG minY.
struct PixelBuffer {
  let width: Int
  let height: Int
  let bytes: [UInt8]

  init?(_ image: CGImage) {
    width = image.width
    height = image.height
    var data = [UInt8](repeating: 0, count: width * height * 4)
    guard
      let space = CGColorSpace(name: CGColorSpace.sRGB),
      let context = CGContext(
        data: &data,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: width * 4,
        space: space,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
      )
    else { return nil }
    context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    bytes = data
  }

  /// (r, g, b, a) of every pixel with nonzero alpha.
  var opaquePixels: [(UInt8, UInt8, UInt8, UInt8)] {
    var result: [(UInt8, UInt8, UInt8, UInt8)] = []
    for i in stride(from: 0, to: bytes.count, by: 4) where bytes[i + 3] > 0 {
      result.append((bytes[i], bytes[i + 1], bytes[i + 2], bytes[i + 3]))
    }
    return result
  }

  /// Sum of alpha over all pixels — a coverage measure robust to antialiasing.
  var totalAlpha: Int {
    var total = 0
    for index in stride(from: 3, to: bytes.count, by: 4) {
      total += Int(bytes[index])
    }
    return total
  }

  /// Sum of alpha in each memory row, top of the image first.
  var rowAlpha: [Int] {
    (0..<height).map { row in
      var total = 0
      for column in 0..<width {
        total += Int(bytes[(row * width + column) * 4 + 3])
      }
      return total
    }
  }

  /// Alpha summed over the upper and lower halves of the rows that contain
  /// any drawn pixels.
  var drawnHalves: (top: Int, bottom: Int)? {
    let rows = rowAlpha
    guard let first = rows.firstIndex(where: { $0 > 0 }),
          let last = rows.lastIndex(where: { $0 > 0 })
    else { return nil }
    let drawn = Array(rows[first...last])
    let half = drawn.count / 2
    let top = drawn.prefix(half).reduce(0, +)
    let bottom = drawn.suffix(half).reduce(0, +)
    return (top, bottom)
  }
}

@Suite("DropSprite.image")
struct DropSpriteImageTests {
  nonisolated static let unblurred: [DropStyle] = [.longStreaks, .crispDrops]

  @Test("Image exists and matches canvas size × scale",
        arguments: DropStyle.allCases, [-30.0, 0.0, 30.0])
  func dimensions(style: DropStyle, angle: Double) throws {
    for scale in [1.0, 2.0] {
      for outlined in [false, true] {
        let spec = DropSprite.Spec(style: style, angleDegrees: angle, lengthScale: 1.4, outlined: outlined)
        let image = try #require(DropSprite.image(spec, scale: scale))
        let canvas = DropSprite.canvasSize(for: spec)
        #expect(image.width == Int(canvas.width * scale))
        #expect(image.height == Int(canvas.height * scale))
      }
    }
  }

  @Test("Rotated crisp drop is not clipped", arguments: [-30.0, 30.0])
  func rotatedNotClipped(angle: Double) throws {
    let uprightImage = try #require(DropSprite.image(.init(style: .crispDrops, angleDegrees: 0), scale: 2))
    let rotatedImage = try #require(DropSprite.image(.init(style: .crispDrops, angleDegrees: angle), scale: 2))
    let upright = try #require(PixelBuffer(uprightImage))
    let rotated = try #require(PixelBuffer(rotatedImage))
    #expect(upright.totalAlpha > 0)
    let ratio = Double(rotated.totalAlpha) / Double(upright.totalAlpha)
    #expect(ratio >= 0.8, "rotated coverage ratio \(ratio)")
    #expect(ratio <= 1.2, "rotated coverage ratio \(ratio)")
  }

  @Test("Drawn pixels are white, not black", arguments: DropStyle.allCases, [-30.0, 0.0, 30.0])
  func pixelsAreWhite(style: DropStyle, angle: Double) throws {
    let image = try #require(DropSprite.image(.init(style: style, angleDegrees: angle), scale: 2))
    let pixels = try #require(PixelBuffer(image)).opaquePixels
    #expect(!pixels.isEmpty)
    // Premultiplied white: each colour channel ≈ alpha.
    let offWhite = pixels.filter { pixel in
      let alpha = Int(pixel.3)
      let channels: [Int] = [Int(pixel.0), Int(pixel.1), Int(pixel.2)]
      return channels.contains { abs($0 - alpha) > 3 }
    }
    #expect(offWhite.isEmpty, "\(offWhite.count) of \(pixels.count) pixels are not white")
  }

  @Test("Outlined sprite has a dark rim", arguments: unblurred, [-30.0, 0.0, 30.0])
  func outlinedHasDarkRim(style: DropStyle, angle: Double) throws {
    let spec = DropSprite.Spec(style: style, angleDegrees: angle, outlined: true)
    let image = try #require(DropSprite.image(spec, scale: 2))
    let pixels = try #require(PixelBuffer(image)).opaquePixels
    // Visible pixels whose colour is well below their alpha are dark.
    let dark = pixels.filter { pixel in
      let alpha = Int(pixel.3)
      return alpha >= 40 && Int(max(pixel.0, pixel.1, pixel.2)) * 2 < alpha
    }
    #expect(!dark.isEmpty, "no dark pixels among \(pixels.count)")
    // Still has a bright core. The tapered white fill is translucent and
    // composites over the rim, so it is bright rather than pure white.
    let bright = pixels.filter { $0.3 >= 150 && Int($0.0) * 4 >= Int($0.3) * 3 }
    #expect(!bright.isEmpty, "no bright pixels among \(pixels.count)")
  }

  @Test("Tapered streak is brighter at its leading (lower) end")
  func taperedStreak() throws {
    let spec = DropSprite.Spec(style: .longStreaks, angleDegrees: 0)
    let image = try #require(DropSprite.image(spec, scale: 2))
    let buffer = try #require(PixelBuffer(image))
    let halves = try #require(buffer.drawnHalves)
    // Memory row 0 is the image top (CG maxY), so the leading end is the
    // second half of the rows.
    #expect(halves.top > 0)
    #expect(Double(halves.bottom) > 1.5 * Double(halves.top), "top \(halves.top) bottom \(halves.bottom)")
  }

  @Test("Fine mist is not tapered")
  func fineMistUniform() throws {
    #expect(DropStyle.fineMist.tailOpacity == 1)
    let spec = DropSprite.Spec(style: .fineMist, angleDegrees: 0)
    let image = try #require(DropSprite.image(spec, scale: 4))
    let buffer = try #require(PixelBuffer(image))
    let halves = try #require(buffer.drawnHalves)
    #expect(halves.top > 0)
    let ratio = Double(halves.bottom) / Double(halves.top)
    #expect(ratio > 0.9 && ratio < 1.1, "bottom/top ratio \(ratio)")
  }

  @Test("Splash image renders", arguments: [false, true])
  func splash(outlined: Bool) throws {
    let image = try #require(DropSprite.splashImage(outlined: outlined, scale: 2))
    #expect(image.width > 0 && image.height > 0)
    let buffer = try #require(PixelBuffer(image))
    #expect(buffer.totalAlpha > 0)
  }
}
