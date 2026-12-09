import AppKit

final class SurfaceSplashes: CALayer {
  private var emitters: [CAEmitterLayer] = []

  override init() { super.init() }
  override init(layer: Any) { super.init(layer: layer) }
  required init?(coder: NSCoder) { super.init(coder: coder) }

  func update(
    surfaces: [RainSurface], configuration: RainConfiguration,
    appearance: (outlined: Bool, scale: CGFloat, angle: CGFloat)
  ) {
    while emitters.count > surfaces.count { emitters.removeLast().removeFromSuperlayer() }
    while emitters.count < surfaces.count {
      let emitter = CAEmitterLayer()
      let cell = CAEmitterCell()
      cell.name = "splash"
      cell.lifetime = 0.45
      cell.lifetimeRange = 0.15
      cell.emissionLongitude = .pi
      cell.emissionRange = .pi / 2.5
      cell.yAcceleration = -500
      cell.scaleRange = 0.3
      emitter.emitterShape = .line
      emitter.emitterCells = [cell]
      emitters.append(emitter)
      addSublayer(emitter)
    }
    for (emitter, surface) in zip(emitters, surfaces) {
      configure(emitter, surface: surface, configuration: configuration, appearance: appearance)
    }
  }

  private func configure(
    _ emitter: CAEmitterLayer, surface: RainSurface, configuration: RainConfiguration,
    appearance: (outlined: Bool, scale: CGFloat, angle: CGFloat)
  ) {
    let bounds = superlayer?.bounds ?? .zero
    let center = surface.center
    let direction: CGFloat =
      surface.face == .left && center.x <= bounds.minX + 2
      ? .pi / 2
      : surface.face == .right && center.x >= bounds.maxX - 2 ? -.pi / 2 : surface.splashDirection
    emitter.emitterPosition = CGPoint(
      x: min(max(center.x, bounds.minX + 2), bounds.maxX - 2), y: min(center.y, bounds.maxY - 2))
    emitter.emitterShape = surface.isVertical ? .rectangle : .line
    emitter.emitterSize =
      surface.isVertical
      ? CGSize(width: 1, height: surface.length) : CGSize(width: surface.length, height: 1)
    emitter.renderMode = appearance.outlined ? .unordered : .additive
    let share =
      configuration.depthEnabled ? DepthLayer.all.filter(\.splashes).reduce(0) { $0 + $1.share } : 1
    let rate =
      configuration.splashesEnabled
      ? CGFloat(configuration.intensity) * surface.rainFedWidth(angle: appearance.angle) / 1000
        * share * RainPlane.surface.share * 2 : 0
    let values: [String: Any] = [
      "contents": DropSprite.splashImage(outlined: appearance.outlined, scale: appearance.scale)
        as Any,
      "contentsScale": appearance.scale, "birthRate": Float(rate),
      "emissionLongitude": direction,
      "velocity": 60 + configuration.fallSpeed * 0.05, "velocityRange": 40,
      "color": configuration.dropColor.nsColor.withAlphaComponent(configuration.opacity * 0.8)
        .cgColor,
      "alphaSpeed": Float(-configuration.opacity * 1.6),
    ]
    for (key, value) in values { emitter.setValue(value, forKeyPath: "emitterCells.splash." + key) }
  }
}
