import AppKit

/// Each emitter uses surface-local coordinates, so live droplets move with their window.
final class SurfaceSplashes: CALayer {
  private var emitters: [RainSurface.Identity: CAEmitterLayer] = [:]

  override init() { super.init() }
  override init(layer: Any) { super.init(layer: layer) }
  required init?(coder: NSCoder) { super.init(coder: coder) }

  func update(
    surfaces: [RainSurface], configuration: SplashConfiguration,
    appearance: SplashAppearance
  ) {
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    defer { CATransaction.commit() }
    let selected = surfaces.filter { configuration.includes($0, bounds: bounds) }
    let wanted = Set(selected.map(\.identity))
    for (identity, emitter) in emitters where !wanted.contains(identity) {
      emitter.removeFromSuperlayer()
      emitters[identity] = nil
    }
    for surface in selected {
      let emitter = emitters[surface.identity] ?? makeEmitter()
      if emitters[surface.identity] == nil {
        emitters[surface.identity] = emitter
        addSublayer(emitter)
      }
      configure(emitter, surface: surface, configuration: configuration, appearance: appearance)
    }
  }

  private func makeEmitter() -> CAEmitterLayer {
    let emitter = CAEmitterLayer()
    let impact = CAEmitterCell()
    impact.name = "impact"
    impact.lifetime = 0.65
    impact.emitterCells = [
      droplets(name: "beads", fine: false), droplets(name: "mist", fine: true),
    ]
    emitter.emitterCells = [impact]
    emitter.emitterShape = .rectangle
    return emitter
  }

  private func droplets(name: String, fine: Bool) -> CAEmitterCell {
    let cell = CAEmitterCell()
    cell.name = name
    cell.duration = 0.025
    cell.birthRate = fine ? 100 : 140
    cell.lifetime = fine ? 0.22 : 0.4
    cell.lifetimeRange = 0.1
    cell.emissionRange = fine ? .pi : .pi / 1.8
    cell.yAcceleration = -650
    cell.scaleRange = fine ? 0.2 : 0.45
    cell.scaleSpeed = -0.4
    return cell
  }

  private func configure(
    _ emitter: CAEmitterLayer, surface: RainSurface,
    configuration: SplashConfiguration, appearance: SplashAppearance
  ) {
    emitter.position = surface.center
    emitter.emitterPosition = .zero
    emitter.emitterSize =
      surface.isVertical
      ? CGSize(width: 1, height: surface.length)
      : CGSize(width: surface.length, height: 1)
    emitter.renderMode = appearance.outlined ? .unordered : .additive
    emitter.setValue(
      configuration.impactRate(on: surface, angle: appearance.angle),
      forKeyPath: "emitterCells.impact.birthRate")
    for name in ["beads", "mist"] {
      let fine = name == "mist"
      let values: [String: Any] = [
        "contents": DropSprite.splashImage(outlined: appearance.outlined, scale: appearance.scale)
          as Any,
        "contentsScale": appearance.scale, "emissionLongitude": surface.splashDirection,
        "velocity": configuration.height * (fine ? 0.55 : 1),
        "velocityRange": configuration.height * 0.35,
        "scale": configuration.size * (fine ? 0.55 : 1.15),
        "color": appearance.tint.withAlphaComponent(configuration.opacity * (fine ? 0.45 : 0.95))
          .cgColor,
        "alphaSpeed": Float(-configuration.opacity * 2),
      ]
      for (key, value) in values {
        emitter.setValue(value, forKeyPath: "emitterCells.impact.emitterCells.\(name).\(key)")
      }
    }
  }
}
