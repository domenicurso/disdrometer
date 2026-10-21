//
//  RainView.swift
//  Disdrometer
//
//  Layer-backed view that renders the rain: a dimming layer, a clipped
//  container holding the rain and splash emitters, and a lightning flash
//  layer on top. Settings arrive as a RainConfiguration and are applied to
//  the live emitter cells so falling drops aren't reset.
//
//  Created by Dylan Fraser on 6/17/26.
//

import AppKit

final class RainView: NSView {
  private static let splashCellName = "splash"

  private static func rainCellName(_ index: Int) -> String { "rain\(index)" }

  private let dimLayer = CAGradientLayer()
  private let rainContainer = CALayer()
  private let rainEmitter = CAEmitterLayer()
  private let splashEmitter = CAEmitterLayer()
  private let flashLayer = CALayer()

  /// Last rendered sprite inputs, so sprites are only rebuilt when needed.
  private var renderedSprite: (spec: DropSprite.Spec, scale: CGFloat)?

  var configuration = RainConfiguration.default {
    didSet {
      if configuration != oldValue { refresh() }
    }
  }

  /// Extra wind from gusts, added to the configured angle.
  var gustOffsetDegrees: CGFloat = 0 {
    didSet {
      if gustOffsetDegrees != oldValue { refresh() }
    }
  }

  /// Height at the top kept free of rain, e.g. for the menu bar.
  var topInset: CGFloat = 0 {
    didSet {
      if topInset != oldValue { needsLayout = true }
    }
  }

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    setupLayers()
  }

  required init?(coder: NSCoder) {
    super.init(coder: coder)
    setupLayers()
  }

  private func setupLayers() {
    wantsLayer = true
    guard let rootLayer = layer else { return }

    rainContainer.masksToBounds = true

    rainEmitter.emitterShape = .line
    rainEmitter.emitterCells = DepthLayer.all.indices.map { index in
      let cell = CAEmitterCell()
      cell.name = Self.rainCellName(index)
      cell.scale = DepthLayer.all[index].scale
      cell.scaleRange = DepthLayer.all[index].scale * 0.1
      return cell
    }

    let splash = CAEmitterCell()
    splash.name = Self.splashCellName
    splash.lifetime = 0.45
    splash.lifetimeRange = 0.15
    splash.emissionLongitude = .pi // straight up; rain falls at longitude 0
    splash.emissionRange = .pi / 2.5
    splash.yAcceleration = -500
    splash.scaleRange = 0.3
    splashEmitter.emitterShape = .line
    splashEmitter.emitterCells = [splash]

    flashLayer.backgroundColor = NSColor.white.cgColor
    flashLayer.opacity = 0

    rootLayer.addSublayer(dimLayer)
    rootLayer.addSublayer(rainContainer)
    rainContainer.addSublayer(rainEmitter)
    rainContainer.addSublayer(splashEmitter)
    rootLayer.addSublayer(flashLayer)

    refresh()
  }

  override func layout() {
    super.layout()
    withoutAnimation {
      dimLayer.frame = bounds
      flashLayer.frame = bounds
      rainContainer.frame = CGRect(
        x: 0, y: 0, width: bounds.width, height: max(bounds.height - topInset, 0))
    }
    refresh()
  }

  override func viewDidChangeBackingProperties() {
    super.viewDidChangeBackingProperties()
    refresh()
  }

  override func viewDidChangeEffectiveAppearance() {
    super.viewDidChangeEffectiveAppearance()
    refresh()
  }

  /// Plays a brief double flicker of lightning across the whole view. Peaks
  /// are kept dim and two flashes stay well under the three-per-second
  /// photosensitivity limit.
  func flashLightning() {
    let flicker = CAKeyframeAnimation(keyPath: "opacity")
    flicker.values = [0, 0.18, 0.03, 0.12, 0]
    flicker.keyTimes = [0, 0.08, 0.3, 0.4, 1]
    flicker.duration = 0.8
    flashLayer.add(flicker, forKey: "lightning")
  }

  // MARK: - Updates

  private var angleDegrees: CGFloat {
    CGFloat(configuration.angleDegrees) + gustOffsetDegrees
  }

  private var isOutlined: Bool {
    switch configuration.blendMode {
    case .glow: false
    case .outlined: true
    case .auto: effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) != .darkAqua
    }
  }

  private func refresh() {
    withoutAnimation {
      updateDimLayer()
      updateSprites()
      updateEmitters()
    }
  }

  /// Mutating cells through the layer's key paths keeps in-flight particles;
  /// replacing `emitterCells` would wipe them.
  private func setCell(_ emitter: CAEmitterLayer, _ name: String, _ property: String, _ value: Any?) {
    emitter.setValue(value, forKeyPath: "emitterCells.\(name).\(property)")
  }

  private func updateSprites() {
    let scale = window?.backingScaleFactor ?? 2
    let spec = DropSprite.Spec(
      style: configuration.dropStyle,
      angleDegrees: angleDegrees,
      lengthScale: RainGeometry.streakLengthScale(fallSpeed: CGFloat(configuration.fallSpeed)),
      outlined: isOutlined
    )
    if let renderedSprite, renderedSprite.spec == spec, renderedSprite.scale == scale { return }
    let outlineChanged = renderedSprite?.spec.outlined != spec.outlined || renderedSprite?.scale != scale
    renderedSprite = (spec, scale)

    let drop = DropSprite.image(spec, scale: scale)
    for index in DepthLayer.all.indices {
      setCell(rainEmitter, Self.rainCellName(index), "contents", drop)
      setCell(rainEmitter, Self.rainCellName(index), "contentsScale", scale)
    }
    if outlineChanged {
      setCell(splashEmitter, Self.splashCellName, "contents", DropSprite.splashImage(outlined: spec.outlined, scale: scale))
      setCell(splashEmitter, Self.splashCellName, "contentsScale", scale)
    }

    let renderMode: CAEmitterLayerRenderMode = spec.outlined ? .unordered : .additive
    rainEmitter.renderMode = renderMode
    splashEmitter.renderMode = renderMode
  }

  private func updateEmitters() {
    let area = rainContainer.bounds
    let angle = angleDegrees
    let line = RainGeometry.emitterLine(in: area, angleDegrees: angle)
    rainEmitter.emitterPosition = line.position
    rainEmitter.emitterSize = CGSize(width: line.width, height: 1)

    let fallSpeed = CGFloat(configuration.fallSpeed)
    let opacity = CGFloat(configuration.opacity)
    let tint = configuration.dropColor.nsColor
    // Intensity is per 1000 pt of width; the emitter line is wider than the
    // screen when the wind blows, and drops from the extra width land on it.
    let ratePerShare = CGFloat(configuration.intensity) * line.width / 1000
    var splashRate: CGFloat = 0

    for (index, depth) in DepthLayer.all.enumerated() {
      let share = configuration.depthEnabled ? depth.share : (depth == .near ? 1 : 0)
      let speed = fallSpeed * depth.speedFactor
      let lifetime = RainGeometry.lifetime(height: area.height, fallSpeed: speed, angleDegrees: angle)
      let alpha = opacity * depth.alphaFactor
      let name = Self.rainCellName(index)

      setCell(rainEmitter, name, "birthRate", Float(ratePerShare * share))
      setCell(rainEmitter, name, "lifetime", Float(lifetime))
      setCell(rainEmitter, name, "velocity", speed)
      setCell(rainEmitter, name, "velocityRange", speed * RainGeometry.velocitySpread)
      setCell(rainEmitter, name, "emissionLongitude", RainGeometry.radians(angle))
      setCell(rainEmitter, name, "color", tint.withAlphaComponent(alpha).cgColor)
      // Fade each drop to 40% of its starting opacity by the time it leaves
      // the bottom of the screen.
      setCell(rainEmitter, name, "alphaSpeed", Float(-alpha * 0.6 / lifetime))

      if depth.splashes {
        // Two droplets per drop that lands on the visible width.
        splashRate += CGFloat(configuration.intensity) * area.width / 1000 * share * 2
      }
    }

    splashEmitter.emitterPosition = CGPoint(x: area.midX, y: area.minY + 1)
    splashEmitter.emitterSize = CGSize(width: area.width, height: 1)
    let splash = Self.splashCellName
    setCell(splashEmitter, splash, "birthRate", Float(configuration.splashesEnabled ? splashRate : 0))
    setCell(splashEmitter, splash, "velocity", 60 + fallSpeed * 0.05)
    setCell(splashEmitter, splash, "velocityRange", 40)
    setCell(splashEmitter, splash, "color", tint.withAlphaComponent(opacity * 0.8).cgColor)
    setCell(splashEmitter, splash, "alphaSpeed", Float(-opacity * 1.6))
  }

  private func updateDimLayer() {
    dimLayer.isHidden = !configuration.dimEnabled
    let opacity = CGFloat(configuration.dimOpacity)
    func black(_ alpha: CGFloat) -> CGColor { NSColor.black.withAlphaComponent(min(alpha, 0.95)).cgColor }

    switch configuration.dimStyle {
    case .flat:
      dimLayer.type = .axial
      dimLayer.colors = [black(opacity), black(opacity)]
    case .vignette:
      dimLayer.type = .radial
      dimLayer.startPoint = CGPoint(x: 0.5, y: 0.5)
      dimLayer.endPoint = CGPoint(x: 1, y: 1)
      dimLayer.colors = [black(opacity * 0.3), black(opacity * 1.4)]
    case .stormSky:
      dimLayer.type = .axial
      // Unit coordinates are y-up: darker slate at the top, lighter below.
      dimLayer.startPoint = CGPoint(x: 0.5, y: 1)
      dimLayer.endPoint = CGPoint(x: 0.5, y: 0)
      dimLayer.colors = [
        NSColor(srgbRed: 0.06, green: 0.08, blue: 0.13, alpha: min(opacity * 1.15, 0.95)).cgColor,
        NSColor(srgbRed: 0.12, green: 0.15, blue: 0.22, alpha: opacity * 0.8).cgColor,
      ]
    }
  }

  private func withoutAnimation(_ body: () -> Void) {
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    body()
    CATransaction.commit()
  }
}
