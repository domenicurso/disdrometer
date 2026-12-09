import AppKit
import Testing

@testable import Disdrometer

@Suite("Window rain collisions")
struct WindowSurfacesTests {
  let bounds = CGRect(x: 0, y: 0, width: 1000, height: 800)

  @Test("A higher window shelters lower tops and the desktop")
  func stackedWindows() {
    let top = CGRect(x: 200, y: 400, width: 300, height: 200)
    let lower = CGRect(x: 100, y: 100, width: 600, height: 200)
    let floor = CGRect(x: 0, y: -1, width: 1000, height: 1)
    let edges = WindowSurfaces.landingEdges(
      frames: [top, lower, floor],
      bounds: bounds.insetBy(dx: 0, dy: -1), angle: 0)
    #expect(
      edges == [
        CGRect(x: 200, y: 600, width: 300, height: 1),
        CGRect(x: 100, y: 300, width: 100, height: 1),
        CGRect(x: 500, y: 300, width: 200, height: 1),
        CGRect(x: 0, y: 0, width: 100, height: 1),
        CGRect(x: 700, y: 0, width: 300, height: 1),
      ])
  }

  @Test("Wind shifts the rain shadow to the landing height")
  func windShadow() {
    let top = CGRect(x: 200, y: 500, width: 100, height: 100)
    let bottom = CGRect(x: 0, y: 0, width: 1000, height: 100)
    let edges = WindowSurfaces.landingEdges(frames: [top, bottom], bounds: bounds, angle: 45)
    let lower = edges.filter { $0.minY == 100 }
    #expect(lower.count == 2)
    #expect(abs(lower[0].maxX - 700) < 0.001)
    #expect(abs(lower[1].minX - 800) < 0.001)
    let shadow = WindowSurfaces.shadow(below: top, bottom: 0, angle: 45)
    #expect(shadow.contains(CGPoint(x: 750, y: 100)))
    #expect(!shadow.contains(CGPoint(x: 250, y: 100)))
  }

  @Test("Edges are clipped to each display; offscreen tops cannot splash")
  func clippedWindows() {
    let frames = [
      CGRect(x: -100, y: 200, width: 300, height: 200),
      CGRect(x: 500, y: 700, width: 200, height: 200),
    ]
    let edges = WindowSurfaces.landingEdges(frames: frames, bounds: bounds, angle: 0)
    #expect(edges == [CGRect(x: 0, y: 400, width: 200, height: 1)])
  }

  @Test("Touching windows do not leave a rain gap")
  func adjacentWindows() {
    let frames = [
      CGRect(x: 0, y: 200, width: 500, height: 200),
      CGRect(x: 500, y: 200, width: 500, height: 200),
    ]
    #expect(WindowSurfaces.landingEdges(frames: frames, bounds: bounds, angle: 0).count == 2)
  }
  @Test("Overlapping rain shadows stay dry without holes")
  func maskedRain() {
    let frames = [
      CGRect(x: 100, y: 200, width: 300, height: 200),
      CGRect(x: 250, y: 100, width: 300, height: 200),
    ]
    let path = WindowSurfaces.rainPath(frames: frames, bounds: bounds, angle: 0)
    #expect(path.contains(CGPoint(x: 200, y: 500)))
    #expect(!path.contains(CGPoint(x: 300, y: 50)))
    #expect(!path.contains(CGPoint(x: 150, y: 100)))
    #expect(path.contains(CGPoint(x: 700, y: 100)))
  }
}
