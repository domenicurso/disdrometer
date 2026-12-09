import AppKit

/// Surface rain collides with window outlines while foreground rain keeps large windows rainy.
final class RainView: NSView {
  private let rainContainer = CALayer()
  private let rainEmitter = RainEmitter()
  private let foregroundRain = RainEmitter()
  private let splashes = SurfaceSplashes()
  private let flashLayer = CALayer()
  private let collisionMask = CAShapeLayer()
  private var surfaceTimer: Timer?
  private var windowFrames: [CGRect] = []

  var configuration = RainConfiguration.default {
    didSet { if configuration != oldValue { refresh() } }
  }

  var gustOffsetDegrees: CGFloat = 0 {
    didSet { if gustOffsetDegrees != oldValue { refresh() } }
  }

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    setupLayers()
  }

  required init?(coder: NSCoder) {
    super.init(coder: coder)
    setupLayers()
  }

  deinit { surfaceTimer?.invalidate() }

  private func setupLayers() {
    wantsLayer = true
    guard let layer else { return }
    rainContainer.masksToBounds = true
    flashLayer.backgroundColor = NSColor.white.cgColor
    flashLayer.opacity = 0
    layer.addSublayer(rainContainer)
    rainContainer.addSublayer(rainEmitter)
    rainContainer.addSublayer(splashes)
    foregroundRain.plane = .foreground
    rainContainer.addSublayer(foregroundRain)
    layer.addSublayer(flashLayer)
    rainEmitter.mask = collisionMask
  }

  override func viewDidMoveToWindow() {
    super.viewDidMoveToWindow()
    surfaceTimer?.invalidate()
    surfaceTimer = nil
    guard window != nil else { return }
    updateSurfaces()
    // Window metadata has no push notifications without Accessibility access.
    surfaceTimer = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
      MainActor.assumeIsolated { self?.updateSurfaces() }
    }
    if let surfaceTimer { RunLoop.main.add(surfaceTimer, forMode: .common) }
  }

  private func updateSurfaces() {
    guard let window else { return }
    let frames = WindowSurfaces.frames(on: window.frame)
    guard frames != windowFrames else { return }
    windowFrames = frames
    refresh()
  }

  override func layout() {
    super.layout()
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

  func flashLightning() {
    let flicker = CAKeyframeAnimation(keyPath: "opacity")
    flicker.values = [0, 0.18, 0.03, 0.12, 0]
    flicker.keyTimes = [0, 0.08, 0.3, 0.4, 1]
    flicker.duration = 0.8
    flashLayer.add(flicker, forKey: "lightning")
  }

  private var isOutlined: Bool {
    switch configuration.blendMode {
    case .glow: false
    case .outlined: true
    case .auto: effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) != .darkAqua
    }
  }

  private func refresh() {
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    defer { CATransaction.commit() }
    rainContainer.frame = bounds
    rainEmitter.frame = bounds
    foregroundRain.frame = bounds
    flashLayer.frame = bounds
    collisionMask.frame = bounds
    let angle = CGFloat(configuration.angleDegrees) + gustOffsetDegrees
    let appearance = (outlined: isOutlined, scale: window?.backingScaleFactor ?? 2)
    rainEmitter.update(configuration: configuration, angle: angle, appearance: appearance)
    updateMask(angle: angle)
    foregroundRain.update(configuration: configuration, angle: angle, appearance: appearance)
    let surfaces = WindowCollisions.surfaces(frames: windowFrames, bounds: bounds, angle: angle)
    splashes.update(
      surfaces: surfaces, configuration: configuration,
      appearance: (outlined: appearance.outlined, scale: appearance.scale, angle: angle))
  }

  private func updateMask(angle: CGFloat) {
    collisionMask.path = WindowCollisions.rainPath(
      frames: windowFrames, bounds: bounds, angle: angle)
  }
}
