import AppKit
import Testing

@testable import Disdrometer

@Suite("Visible particle motion")
struct RainMotionTests {
  @Test(
    "Configured rain travels downward and drifts with the collision geometry",
    arguments: [-30.0, 0, 30])
  func rainDirection(angle: Double) throws {
    let emitter = RainEmitter()
    emitter.bounds = CGRect(x: 0, y: 0, width: 1000, height: 800)
    emitter.update(configuration: .default, angle: angle, appearance: (outlined: false, scale: 2))
    let longitude = try #require(
      emitter.value(forKeyPath: "emitterCells.rain2.emissionLongitude") as? CGFloat)
    let dy = sin(longitude)
    let dx = cos(longitude)
    #expect(dy < -0.8)
    let drift = dx / -dy * 500
    #expect(abs(drift - RainGeometry.horizontalDrift(overHeight: 500, angleDegrees: angle)) < 0.001)
  }

  @Test("Splash normals point out of each collision surface")
  func splashDirections() {
    let top = RainSurface(start: .zero, end: CGPoint(x: 100, y: 0), face: .top)
    let left = RainSurface(start: .zero, end: CGPoint(x: 0, y: 100), face: .left)
    let right = RainSurface(start: .zero, end: CGPoint(x: 0, y: 100), face: .right)
    #expect(sin(top.splashDirection) > 0.99)
    #expect(cos(left.splashDirection) < -0.99)
    #expect(cos(right.splashDirection) > 0.99)
  }

  @Test("A maximized background does not suppress a floating window's impacts")
  func backgroundWindow() {
    let bounds = CGRect(x: 0, y: 0, width: 1000, height: 800)
    let floating = CGRect(x: 200, y: 200, width: 400, height: 300)
    let surfaces = WindowCollisions.surfaces(
      windows: [floating, bounds].enumerated().map {
        RainWindowFrame(id: UInt32($0.offset + 1), frame: $0.element)
      }, bounds: bounds, angle: 20)
    #expect(surfaces.contains { $0.face == .top && $0.center.y == 500 && $0.length == 400 })
    #expect(surfaces.contains { $0.face == .left && $0.center.x == 200 })
  }
  @Test("The configured source feeds both display edges and keeps rain visible through its fall")
  func displayCoverage() throws {
    let emitter = RainEmitter()
    emitter.bounds = CGRect(x: 0, y: 0, width: 1500, height: 1000)
    emitter.update(configuration: .default, angle: 25, appearance: (outlined: false, scale: 2))
    let drift = RainGeometry.horizontalDrift(
      overHeight: emitter.emitterPosition.y, angleDegrees: 25)
    let sourceLeft = emitter.emitterPosition.x - emitter.emitterSize.width / 2
    let sourceRight = emitter.emitterPosition.x + emitter.emitterSize.width / 2
    #expect(sourceLeft + drift <= 0)
    #expect(sourceRight + drift >= 1500)
    let fade = try #require(emitter.value(forKeyPath: "emitterCells.rain2.alphaSpeed") as? Float)
    let lifetime = try #require(emitter.value(forKeyPath: "emitterCells.rain2.lifetime") as? Float)
    #expect(Float(RainConfiguration.default.opacity) + fade * lifetime > 0.1)
  }
}
