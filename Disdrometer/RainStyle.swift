//
//  RainStyle.swift
//  Disdrometer
//
//  Value types describing how the rain looks: drop styles, colour presets,
//  blending, dimming, depth layers, overlay placement, and the configuration
//  snapshot pushed to each RainView.
//
//  Created by Dylan Fraser on 6/17/26.
//

import AppKit

/// Shape of an individual raindrop. Raw values are persisted, so they must
/// stay stable even if the display names change.
enum DropStyle: String, CaseIterable, Identifiable {
  case fineMist
  case longStreaks
  case heavyDrops
  case softBlur
  case crispDrops

  var id: Self { self }

  var displayName: LocalizedStringResource {
    switch self {
    case .fineMist: "Fine Mist"
    case .longStreaks: "Long Streaks"
    case .heavyDrops: "Heavy Drops"
    case .softBlur: "Soft Blur"
    case .crispDrops: "Crisp Drops"
    }
  }

  /// The English display name that builds before 1.1 persisted.
  var legacyName: String {
    switch self {
    case .fineMist: "Fine Mist"
    case .longStreaks: "Long Streaks"
    case .heavyDrops: "Heavy Drops"
    case .softBlur: "Soft Blur"
    case .crispDrops: "Crisp Drops"
    }
  }

  /// On-screen size of the drop in points at the reference fall speed,
  /// before rotation.
  var size: CGSize {
    switch self {
    case .fineMist: CGSize(width: 1, height: 2.5)
    case .longStreaks: CGSize(width: 1, height: 14)
    case .heavyDrops: CGSize(width: 3, height: 18)
    case .softBlur: CGSize(width: 2, height: 9)
    case .crispDrops: CGSize(width: 1, height: 9)
    }
  }

  /// Gaussian blur radius in points baked into the sprite.
  var blurRadius: CGFloat {
    switch self {
    case .fineMist: 0.5
    case .longStreaks: 0
    case .heavyDrops: 0.5
    case .softBlur: 1.5
    case .crispDrops: 0
    }
  }

  /// Opacity of the trailing (upper) end relative to the leading end.
  /// 1 means no taper.
  var tailOpacity: CGFloat {
    switch self {
    case .fineMist: 1
    case .longStreaks: 0.15
    case .heavyDrops: 0.35
    case .softBlur: 0.3
    case .crispDrops: 0.2
    }
  }

  /// Whether the drop gets longer as it falls faster (motion blur).
  var stretchesWithSpeed: Bool { self != .fineMist }

  /// Accepts both the current raw value and the legacy display name.
  init?(persistedValue: String) {
    if let style = DropStyle(rawValue: persistedValue) {
      self = style
    } else if let style = DropStyle.allCases.first(where: { $0.legacyName == persistedValue }) {
      self = style
    } else {
      return nil
    }
  }
}

/// Preset drop tints. Raw values are persisted.
enum DropColor: String, CaseIterable, Identifiable {
  case ice
  case white
  case aqua
  case lavender
  case amber

  var id: Self { self }

  var displayName: LocalizedStringResource {
    switch self {
    case .ice: "Ice"
    case .white: "White"
    case .aqua: "Aqua"
    case .lavender: "Lavender"
    case .amber: "Amber"
    }
  }

  var nsColor: NSColor {
    switch self {
    case .ice: NSColor(srgbRed: 0.7, green: 0.85, blue: 1.0, alpha: 1)
    case .white: NSColor(srgbRed: 0.95, green: 0.95, blue: 0.95, alpha: 1)
    case .aqua: NSColor(srgbRed: 0.6, green: 1.0, blue: 0.9, alpha: 1)
    case .lavender: NSColor(srgbRed: 0.82, green: 0.76, blue: 1.0, alpha: 1)
    case .amber: NSColor(srgbRed: 1.0, green: 0.84, blue: 0.6, alpha: 1)
    }
  }
}

/// How drops are composited. Additive glow vanishes over light content, so
/// the outlined mode adds a dark rim that reads on any background.
/// Raw values are persisted.
enum BlendMode: String, CaseIterable, Identifiable {
  case auto
  case glow
  case outlined

  var id: Self { self }

  var displayName: LocalizedStringResource {
    switch self {
    case .auto: "Auto"
    case .glow: "Glow"
    case .outlined: "Outlined"
    }
  }
}

/// Look of the background dimming layer. Raw values are persisted.
enum DimStyle: String, CaseIterable, Identifiable {
  case flat
  case vignette
  case stormSky

  var id: Self { self }

  var displayName: LocalizedStringResource {
    switch self {
    case .flat: "Flat"
    case .vignette: "Vignette"
    case .stormSky: "Storm Sky"
    }
  }
}

/// Where the overlay windows sit in the window stack. Raw values are persisted.
enum OverlayPlacement: String, CaseIterable, Identifiable {
  case aboveWindows
  case desktop

  var id: Self { self }

  var displayName: LocalizedStringResource {
    switch self {
    case .aboveWindows: "Above Windows"
    case .desktop: "Desktop Only"
    }
  }

  var windowLevel: NSWindow.Level {
    switch self {
    case .aboveWindows:
      .statusBar
    case .desktop:
      // Just above the wallpaper, below desktop icons and every app window.
      NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)) + 1)
    }
  }
}

/// One parallax layer of rain. Distant drops are smaller, slower and dimmer.
struct DepthLayer: Equatable {
  let scale: CGFloat
  let speedFactor: CGFloat
  let alphaFactor: CGFloat
  /// Fraction of the total drop rate this layer gets.
  let share: CGFloat
  /// Whether drops in this layer splash at the bottom edge.
  let splashes: Bool

  static let far = DepthLayer(scale: 0.55, speedFactor: 0.55, alphaFactor: 0.45, share: 0.45, splashes: false)
  static let middle = DepthLayer(scale: 0.8, speedFactor: 0.78, alphaFactor: 0.7, share: 0.33, splashes: true)
  static let near = DepthLayer(scale: 1, speedFactor: 1, alphaFactor: 1, share: 0.22, splashes: true)

  /// Back to front. The emitter has one cell per entry.
  static let all: [DepthLayer] = [.far, .middle, .near]
}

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
  var dimEnabled: Bool
  var dimStyle: DimStyle
  var dimOpacity: Double

  static let `default` = RainConfiguration(
    intensity: 150,
    fallSpeed: 600,
    angleDegrees: -15,
    opacity: 0.4,
    dropStyle: .crispDrops,
    dropColor: .ice,
    blendMode: .auto,
    depthEnabled: true,
    splashesEnabled: true,
    dimEnabled: false,
    dimStyle: .flat,
    dimOpacity: 0.3
  )

  static let intensityRange: ClosedRange<Double> = 20...400
  static let fallSpeedRange: ClosedRange<Double> = 200...1600
  static let angleRange: ClosedRange<Double> = -30...30
  static let opacityRange: ClosedRange<Double> = 0.1...1.0
  static let dimOpacityRange: ClosedRange<Double> = 0.0...0.8
}

extension ClosedRange {
  func clamp(_ value: Bound) -> Bound {
    Swift.min(Swift.max(value, lowerBound), upperBound)
  }
}
