import AppKit

/// Foreground rain remains visible over maximized windows; surface rain hits their outlines.
enum RainPlane {
  case foreground, surface
  var share: CGFloat { self == .foreground ? 0.6 : 0.4 }
}

final class RainEmitter: CAEmitterLayer {
  var plane: RainPlane = .surface
  private static func rainCellName(_ index: Int) -> String { "rain\(index)" }
  private var renderedSprite: (spec: DropSprite.Spec, scale: CGFloat)?
  override init() {
    super.init()
    // A thin rectangle avoids the uneven coverage observed with line emitters on macOS 27.
    emitterShape = .rectangle
    emitterCells = DepthLayer.all.enumerated().map { index, depth in
      let cell = CAEmitterCell()
      cell.name = Self.rainCellName(index)
      cell.scale = depth.scale
      cell.scaleRange = depth.scale * 0.3
      return cell
    }
  }
  override init(layer: Any) { super.init(layer: layer) }
  required init?(coder: NSCoder) { super.init(coder: coder) }
  func update(
    configuration: RainConfiguration, angle: CGFloat, appearance: (outlined: Bool, scale: CGFloat)
  ) {
    updateSprite(configuration: configuration, angle: angle, appearance: appearance)
    let line = RainGeometry.emitterLine(in: bounds, angleDegrees: angle)
    emitterPosition = line.position
    emitterSize = CGSize(width: line.width, height: 1)
    for (index, depth) in DepthLayer.all.enumerated() {
      updateCell(index: index, depth: depth, configuration: configuration, angle: angle)
    }
  }

  private func updateCell(
    index: Int, depth: DepthLayer, configuration: RainConfiguration, angle: CGFloat
  ) {
    let share = configuration.depthEnabled ? depth.share : (depth == .near ? 1 : 0)
    let speed = CGFloat(configuration.fallSpeed) * depth.speedFactor
    let lifetime = RainGeometry.lifetime(
      height: bounds.height, fallSpeed: speed, angleDegrees: angle)
    let alpha = CGFloat(configuration.opacity) * depth.alphaFactor
    let line = RainGeometry.emitterLine(in: bounds, angleDegrees: angle)
    let prefix = "emitterCells.\(Self.rainCellName(index))."
    let values: [String: Any] = [
      "birthRate": Float(
        CGFloat(configuration.intensity) * line.width / 1000 * share * plane.share),
      "lifetime": Float(lifetime), "velocity": speed,
      "velocityRange": speed * RainGeometry.velocitySpread,
      "emissionLongitude": RainGeometry.emissionLongitude(angle: angle),
      "color": configuration.dropColor.nsColor.withAlphaComponent(alpha).cgColor,
      "alphaSpeed": Float(0),
    ]
    for (key, value) in values { setValue(value, forKeyPath: prefix + key) }
  }

  private func updateSprite(
    configuration: RainConfiguration, angle: CGFloat, appearance: (outlined: Bool, scale: CGFloat)
  ) {
    let spec = DropSprite.Spec(
      style: configuration.dropStyle, angleDegrees: angle,
      lengthScale: RainGeometry.streakLengthScale(fallSpeed: configuration.fallSpeed),
      outlined: appearance.outlined)
    guard renderedSprite?.spec != spec || renderedSprite?.scale != appearance.scale else { return }
    renderedSprite = (spec, appearance.scale)
    for index in DepthLayer.all.indices {
      setValue(
        DropSprite.image(spec, scale: appearance.scale),
        forKeyPath: "emitterCells.\(Self.rainCellName(index)).contents")
      setValue(
        appearance.scale, forKeyPath: "emitterCells.\(Self.rainCellName(index)).contentsScale")
    }
    renderMode = spec.outlined ? .unordered : .additive
  }
}
