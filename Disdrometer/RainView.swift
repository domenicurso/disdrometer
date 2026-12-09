import AppKit
import Combine

/// Surface rain collides with window outlines while foreground rain keeps large windows rainy.
final class RainView: NSView {
  private let rainContainer = CALayer()
  private let rainEmitter = RainEmitter()
  private let foregroundRain = RainEmitter()
  private let splashes = SurfaceSplashes()
  private let flashLayer = CALayer()
  private let collisionMask = CAShapeLayer()
  private var surfaceTimer: Timer?
  private var windows: [RainWindowFrame] = []
  private let preferences = RainVisualPreferences.shared
  private var preferencesObserver: AnyCancellable?
  private let horizontalFade = CAGradientLayer()
  private let verticalFade = CAGradientLayer()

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
    rainContainer.mask = horizontalFade
    horizontalFade.mask = verticalFade
    for fade in [horizontalFade, verticalFade] {
      fade.colors = [
        NSColor.clear.cgColor, NSColor.white.cgColor, NSColor.white.cgColor, NSColor.clear.cgColor,
      ]
    }
    horizontalFade.startPoint = CGPoint(x: 0, y: 0.5)
    horizontalFade.endPoint = CGPoint(x: 1, y: 0.5)
    verticalFade.startPoint = CGPoint(x: 0.5, y: 0)
    verticalFade.endPoint = CGPoint(x: 0.5, y: 1)
    preferencesObserver = preferences.objectWillChange.sink { [weak self] in
      // Published changes arrive before assignment; render the resulting settings on the next turn.
      DispatchQueue.main.async { self?.refresh() }
    }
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
    surfaceTimer = Timer(timeInterval: 1.0 / 30, repeats: true) { [weak self] _ in
      MainActor.assumeIsolated { self?.updateSurfaces() }
    }
    if let surfaceTimer { RunLoop.main.add(surfaceTimer, forMode: .common) }
  }

  private func updateSurfaces() {
    guard let window else { return }
    let snapshot = WindowSurfaces.windows(on: window.frame)
    guard snapshot != windows else { return }
    windows = snapshot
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
    splashes.frame = bounds
    updateViewportFade()
    for emitter in [rainEmitter, foregroundRain] {
      emitter.isHidden = !preferences.rainEnabled
      emitter.birthRate = preferences.rainEnabled ? 1 : 0
    }
    rainEmitter.frame = bounds
    foregroundRain.frame = bounds
    flashLayer.frame = bounds
    collisionMask.frame = bounds
    let angle = CGFloat(configuration.angleDegrees) + gustOffsetDegrees
    let appearance = (outlined: isOutlined, scale: window?.backingScaleFactor ?? 2)
    rainEmitter.update(configuration: configuration, angle: angle, appearance: appearance)
    updateMask(angle: angle)
    foregroundRain.update(configuration: configuration, angle: angle, appearance: appearance)
    let surfaces = WindowCollisions.surfaces(windows: windows, bounds: bounds, angle: angle)
    splashes.update(
      surfaces: surfaces,
      configuration: preferences.splashes(enabled: configuration.splashesEnabled),
      appearance: SplashAppearance(
        outlined: appearance.outlined, scale: appearance.scale,
        angle: angle, tint: configuration.dropColor.nsColor))
  }

  private func updateMask(angle: CGFloat) {
    collisionMask.path = WindowCollisions.rainPath(
      frames: windows.map(\.frame), bounds: bounds, angle: angle)
  }
  private func updateViewportFade() {
    horizontalFade.frame = bounds
    verticalFade.frame = bounds
    let x = min(16 / max(bounds.width, 1), 0.25)
    let y = min(16 / max(bounds.height, 1), 0.25)
    horizontalFade.locations = [0, NSNumber(value: Double(x)), NSNumber(value: Double(1 - x)), 1]
    verticalFade.locations = [0, NSNumber(value: Double(y)), NSNumber(value: Double(1 - y)), 1]
  }
}
