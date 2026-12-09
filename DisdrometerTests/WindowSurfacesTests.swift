import AppKit
import Testing

@testable import Disdrometer

@Suite("Window rain collisions")
struct WindowSurfacesTests {
  let bounds = CGRect(x: 0, y: 0, width: 1000, height: 800)

  @Test("Rain hits the windward side and cannot enter a window")
  func sideCollision() {
    let window = CGRect(x: 300, y: 200, width: 300, height: 300)
    for angle: CGFloat in [-30, 30] {
      let surfaces = WindowCollisions.surfaces(
        windows: [window].enumerated().map {
          RainWindowFrame(id: UInt32($0.offset + 1), frame: $0.element)
        }, bounds: bounds, angle: angle)
      let sides = surfaces.filter(\.isVertical)
      #expect(sides.count == 1)
      #expect(sides.first?.face == (angle > 0 ? .left : .right))
      let rain = WindowCollisions.rainPath(frames: [window], bounds: bounds, angle: angle)
      #expect(!rain.contains(CGPoint(x: angle > 0 ? 310 : 590, y: 250)))
      #expect(rain.contains(CGPoint(x: angle > 0 ? 290 : 610, y: 250)))
    }
  }

  @Test("A higher window shelters lower tops and the desktop")
  func stackedWindows() {
    let frames = [
      CGRect(x: 200, y: 400, width: 300, height: 200),
      CGRect(x: 100, y: 100, width: 600, height: 200),
    ]
    let surfaces = WindowCollisions.surfaces(
      windows: frames.enumerated().map {
        RainWindowFrame(id: UInt32($0.offset + 1), frame: $0.element)
      }, bounds: bounds, angle: 0)
    let lower = surfaces.filter { $0.center.y == 300 }
    #expect(lower.count == 2)
    #expect(lower.map(\.length) == [100, 200])
    #expect(surfaces.filter { $0.center.y == 1 }.map(\.length) == [100, 300])
    #expect(surfaces.allSatisfy { !$0.isVertical })
  }

  @Test("Windows touching display edges still have visible collision surfaces")
  func maximizedWindow() {
    for frame in [bounds, CGRect(x: 0, y: 0, width: 1000, height: 770)] {
      let surfaces = WindowCollisions.surfaces(
        windows: [frame].enumerated().map {
          RainWindowFrame(id: UInt32($0.offset + 1), frame: $0.element)
        }, bounds: bounds, angle: 20)
      #expect(surfaces.contains { $0.face == .top && $0.length == 1000 })
      #expect(surfaces.contains { $0.face == .left && $0.length == frame.height })
    }
  }

  @Test("Overlapping shadows remain dry and exposed sides are clipped")
  func occludedSide() {
    let frames = [
      CGRect(x: 100, y: 200, width: 300, height: 300),
      CGRect(x: 300, y: 100, width: 300, height: 200),
    ]
    let surfaces = WindowCollisions.surfaces(
      windows: frames.enumerated().map {
        RainWindowFrame(id: UInt32($0.offset + 1), frame: $0.element)
      }, bounds: bounds, angle: 30)
    #expect(!surfaces.contains { $0.face == .left && $0.center.x == 300 })
    let rain = WindowCollisions.rainPath(frames: frames, bounds: bounds, angle: 0)
    #expect(!rain.contains(CGPoint(x: 300, y: 50)))
    #expect(rain.contains(CGPoint(x: 700, y: 100)))
  }

  @Test("Side splash rate follows wind strength")
  func sideRate() {
    let side = RainSurface(start: .zero, end: CGPoint(x: 0, y: 500), face: .left)
    #expect(side.rainFedWidth(angle: 0) == 0)
    #expect(side.rainFedWidth(angle: 30) > side.rainFedWidth(angle: 10))
    #expect(side.rainFedWidth(angle: 30) == side.rainFedWidth(angle: -30))
  }
}
