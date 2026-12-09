import AppKit
import Testing

@testable import Disdrometer

@Suite("Independent splash controls")
struct SplashControlsTests {
  let bounds = CGRect(x: 0, y: 0, width: 1000, height: 800)

  @Test("Window particles translate with their surface and survive window reordering")
  func movingSurface() throws {
    let renderer = SurfaceSplashes()
    renderer.frame = bounds
    let appearance = SplashAppearance(outlined: false, scale: 2, angle: 20, tint: .white)
    let first = RainSurface(
      owner: .window(10), start: CGPoint(x: 100, y: 300),
      end: CGPoint(x: 400, y: 300), face: .top)
    let second = RainSurface(
      owner: .window(20), start: CGPoint(x: 600, y: 200),
      end: CGPoint(x: 800, y: 200), face: .top)
    renderer.update(
      surfaces: [first, second], configuration: SplashConfiguration(), appearance: appearance)
    let layer = try #require(renderer.sublayers?.first as? CAEmitterLayer)
    let localParticle = CGPoint(x: 15, y: 20)
    let before = renderer.convert(localParticle, from: layer)
    let moved = RainSurface(
      owner: .window(10), start: CGPoint(x: 250, y: 350),
      end: CGPoint(x: 550, y: 350), face: .top)
    renderer.update(
      surfaces: [second, moved], configuration: SplashConfiguration(), appearance: appearance)
    #expect(layer.superlayer === renderer)
    let after = renderer.convert(localParticle, from: layer)
    #expect(after.x - before.x == 150)
    #expect(after.y - before.y == 50)
    #expect(layer.emitterPosition == .zero)
    #expect(layer.animationKeys()?.isEmpty != false)
    renderer.update(
      surfaces: [second], configuration: SplashConfiguration(), appearance: appearance)
    #expect(layer.superlayer == nil)
  }

  @Test("Side and desktop controls are independent and screen borders never emit inward")
  func surfaceSelection() {
    let top = RainSurface(
      owner: .window(1), start: CGPoint(x: 100, y: 500),
      end: CGPoint(x: 500, y: 500), face: .top)
    let side = RainSurface(
      owner: .window(1), start: CGPoint(x: 100, y: 100),
      end: CGPoint(x: 100, y: 500), face: .left)
    let border = RainSurface(
      owner: .window(1), start: CGPoint(x: 0, y: 100),
      end: CGPoint(x: 0, y: 500), face: .left)
    let desktop = RainSurface(start: CGPoint(x: 0, y: 1), end: CGPoint(x: 1000, y: 1), face: .top)
    var settings = SplashConfiguration()
    #expect(settings.includes(top, bounds: bounds))
    #expect(settings.includes(side, bounds: bounds))
    #expect(!settings.includes(border, bounds: bounds))
    #expect(!settings.includes(desktop, bounds: bounds))
    settings.sides = false
    settings.desktop = true
    #expect(!settings.includes(side, bounds: bounds))
    #expect(settings.includes(top, bounds: bounds))
    #expect(settings.includes(desktop, bounds: bounds))
    settings.enabled = false
    #expect(!settings.includes(top, bounds: bounds))
  }

  @Test("Rain visibility does not change saved splash density or appearance")
  func preferences() throws {
    let name = "DisdrometerTests.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: name))
    defer { defaults.removePersistentDomain(forName: name) }
    let preferences = RainVisualPreferences(defaults: defaults)
    preferences.density = 800
    preferences.size = 1.4
    preferences.opacity = 0.6
    preferences.height = 130
    preferences.rainEnabled = false
    preferences.sides = false
    let restored = RainVisualPreferences(defaults: defaults)
    #expect(!restored.rainEnabled)
    let splashes = restored.splashes(enabled: true)
    #expect(splashes.density == 800 && splashes.size == 1.4)
    #expect(splashes.opacity == 0.6 && splashes.height == 130)
    #expect(!splashes.sides && splashes.tops)
    let surface = RainSurface(start: .zero, end: CGPoint(x: 1000, y: 0), face: .top)
    #expect(splashes.impactRate(on: surface, angle: 0) == 800)
  }
}
