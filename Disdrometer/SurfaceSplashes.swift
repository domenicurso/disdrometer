import AppKit

final class SurfaceSplashes: CALayer {
  private var emitters: [CAEmitterLayer] = []

  override init() { super.init() }
  override init(layer: Any) { super.init(layer: layer) }
  required init?(coder: NSCoder) { super.init(coder: coder) }

  func update(
    edges: [CGRect], configuration: RainConfiguration, appearance: (outlined: Bool, scale: CGFloat)
  ) {
    while emitters.count > edges.count { emitters.removeLast().removeFromSuperlayer() }
    while emitters.count < edges.count {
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
    for (emitter, edge) in zip(emitters, edges) {
      configure(emitter, edge: edge, configuration: configuration, appearance: appearance)
    }
  }

  private func configure(
    _ emitter: CAEmitterLayer, edge: CGRect, configuration: RainConfiguration,
    appearance: (outlined: Bool, scale: CGFloat)
  ) {
    emitter.emitterPosition = CGPoint(x: edge.midX, y: edge.minY + 1)
    emitter.emitterSize = CGSize(width: edge.width, height: 1)
    emitter.renderMode = appearance.outlined ? .unordered : .additive
    let share =
      configuration.depthEnabled ? DepthLayer.all.filter(\.splashes).reduce(0) { $0 + $1.share } : 1
    let rate =
      configuration.splashesEnabled
      ? CGFloat(configuration.intensity) * edge.width / 1000 * share * 2 : 0
    let values: [String: Any] = [
      "contents": DropSprite.splashImage(outlined: appearance.outlined, scale: appearance.scale)
        as Any,
      "contentsScale": appearance.scale, "birthRate": Float(rate),
      "velocity": 60 + configuration.fallSpeed * 0.05, "velocityRange": 40,
      "color": configuration.dropColor.nsColor.withAlphaComponent(configuration.opacity * 0.8)
        .cgColor,
      "alphaSpeed": Float(-configuration.opacity * 1.6),
    ]
    for (key, value) in values { emitter.setValue(value, forKeyPath: "emitterCells.splash." + key) }
  }
}
