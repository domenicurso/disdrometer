import AppKit

/// Short child emissions produce localized impacts instead of a uniform fountain.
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
      let impact = CAEmitterCell()
      impact.name = "impact"
      impact.lifetime = 0.65
      impact.emitterCells = [
        droplets(name: "beads", fine: false), droplets(name: "mist", fine: true),
      ]
      emitter.emitterCells = [impact]
      emitters.append(emitter)
      addSublayer(emitter)
    }
    for (emitter, surface) in zip(emitters, surfaces) {
      configure(emitter, surface: surface, configuration: configuration, appearance: appearance)
    }
  }

  private func droplets(name: String, fine: Bool) -> CAEmitterCell {
    let cell = CAEmitterCell()
    cell.name = name
    cell.beginTime = 0
    cell.duration = 0.025
    cell.birthRate = fine ? 100 : 140
    cell.lifetime = fine ? 0.22 : 0.4
    cell.lifetimeRange = 0.1
    cell.emissionRange = fine ? .pi : .pi / 1.8
    cell.yAcceleration = -650
    cell.scale = fine ? 0.55 : 1.15
    cell.scaleRange = fine ? 0.2 : 0.45
    cell.scaleSpeed = -0.4
    return cell
  }

  private func configure(
    _ emitter: CAEmitterLayer, surface: RainSurface,
    configuration: RainConfiguration,
    appearance: (outlined: Bool, scale: CGFloat, angle: CGFloat)
  ) {
    let bounds = superlayer?.bounds ?? .zero
    let center = surface.center
    let direction: CGFloat =
      surface.face == .left && center.x <= bounds.minX + 2
      ? 0
      : surface.face == .right && center.x >= bounds.maxX - 2 ? .pi : surface.splashDirection
    emitter.emitterPosition = CGPoint(
      x: min(max(center.x, bounds.minX + 2), bounds.maxX - 2),
      y: min(center.y, bounds.maxY - 3))
    emitter.emitterShape = surface.isVertical ? .rectangle : .line
    emitter.emitterSize =
      surface.isVertical
      ? CGSize(width: 1, height: surface.length)
      : CGSize(width: surface.length, height: 1)
    emitter.renderMode = appearance.outlined ? .unordered : .additive
    let rate =
      CGFloat(configuration.intensity) * surface.rainFedWidth(angle: appearance.angle) / 1000
      * RainPlane.surface.share
    emitter.setValue(
      Float(configuration.splashesEnabled ? rate : 0), forKeyPath: "emitterCells.impact.birthRate")
    for name in ["beads", "mist"] {
      let values: [String: Any] = [
        "contents": DropSprite.splashImage(outlined: appearance.outlined, scale: appearance.scale)
          as Any,
        "contentsScale": appearance.scale, "emissionLongitude": direction,
        "velocity": (name == "beads" ? 75 : 35) + configuration.fallSpeed * 0.035,
        "velocityRange": 45,
        "color": configuration.dropColor.nsColor.withAlphaComponent(
          configuration.opacity * (name == "beads" ? 0.95 : 0.45)
        ).cgColor,
        "alphaSpeed": Float(-configuration.opacity * 2),
      ]
      for (key, value) in values {
        emitter.setValue(value, forKeyPath: "emitterCells.impact.emitterCells.\(name).\(key)")
      }
    }
  }
}
