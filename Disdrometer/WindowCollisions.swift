import AppKit

struct RainSurface: Equatable {
  enum Face: Hashable { case top, left, right }
  enum Owner: Hashable {
    case window(CGWindowID)
    case desktop
  }
  struct Identity: Hashable {
    let owner: Owner
    let face: Face
    let fragment: Int
  }
  var owner: Owner = .desktop
  var fragment = 0
  var identity: Identity { Identity(owner: owner, face: face, fragment: fragment) }
  let start: CGPoint
  let end: CGPoint
  let face: Face

  var length: CGFloat { hypot(end.x - start.x, end.y - start.y) }
  var center: CGPoint { CGPoint(x: (start.x + end.x) / 2, y: (start.y + end.y) / 2) }
  var isVertical: Bool { face != .top }
  var splashDirection: CGFloat {
    switch face {
    case .top: .pi / 2
    case .left: .pi
    case .right: 0
    }
  }

  func rainFedWidth(angle: CGFloat) -> CGFloat {
    isVertical ? length * abs(tan(RainGeometry.radians(angle))) : length
  }
}

/// Sweeps the whole rectangle downwind, including the windward side's shadow.
enum WindowCollisions {
  static func shadowVertices(frame: CGRect, bottom: CGFloat, angle: CGFloat) -> [CGPoint] {
    let lower = max(frame.minY, bottom)
    let topDrift = RainGeometry.horizontalDrift(
      overHeight: frame.maxY - bottom, angleDegrees: angle)
    let lowerDrift = RainGeometry.horizontalDrift(overHeight: lower - bottom, angleDegrees: angle)
    let windward = angle >= 0 ? frame.minX : frame.maxX
    let leeward = angle >= 0 ? frame.maxX : frame.minX
    return [
      CGPoint(x: windward, y: frame.maxY), CGPoint(x: leeward, y: frame.maxY),
      CGPoint(x: leeward + topDrift, y: bottom),
      CGPoint(x: windward + lowerDrift, y: bottom), CGPoint(x: windward, y: lower),
    ]
  }

  static func rainPath(frames: [CGRect], bounds: CGRect, angle: CGFloat) -> CGPath {
    var rain = CGPath(rect: bounds, transform: nil)
    for frame in frames where frame.maxY > bounds.minY {
      let vertices = shadowVertices(frame: frame, bottom: bounds.minY, angle: angle)
      let shadow = CGMutablePath()
      shadow.addLines(between: vertices)
      shadow.closeSubpath()
      rain = rain.subtracting(shadow, using: .winding)
    }
    return rain
  }

  static func surfaces(windows: [RainWindowFrame], bounds: CGRect, angle: CGFloat) -> [RainSurface]
  {
    let frames = windows.map(\.frame)
    var result: [RainSurface] = []
    for (index, frame) in frames.enumerated() {
      let candidates = candidates(frame: frame, bounds: bounds, angle: angle)
      for surface in candidates {
        let fragments = exposed(
          surface, blockers: Array(frames.prefix(index)),
          bounds: bounds, angle: angle)
        result += fragments.enumerated().map { fragment, exposed in
          var surface = exposed
          surface.owner = .window(windows[index].id)
          surface.fragment = fragment
          return surface
        }
      }
    }
    let floor = RainSurface(
      start: CGPoint(x: bounds.minX, y: bounds.minY + 1),
      end: CGPoint(x: bounds.maxX, y: bounds.minY + 1), face: .top)
    result += exposed(floor, blockers: frames, bounds: bounds, angle: angle)
    return result
  }

  private static func candidates(frame: CGRect, bounds: CGRect, angle: CGFloat) -> [RainSurface] {
    var result: [RainSurface] = []
    let left = max(frame.minX, bounds.minX)
    let right = min(frame.maxX, bounds.maxX)
    if right > left && frame.maxY > bounds.minY && frame.maxY <= bounds.maxY {
      result.append(
        RainSurface(
          start: CGPoint(x: left, y: frame.maxY),
          end: CGPoint(x: right, y: frame.maxY), face: .top))
    }
    let side = angle > 0 ? frame.minX : frame.maxX
    let bottom = max(frame.minY, bounds.minY)
    let top = min(frame.maxY, bounds.maxY)
    if abs(angle) > 0.01 && side >= bounds.minX && side <= bounds.maxX && top > bottom {
      result.append(
        RainSurface(
          start: CGPoint(x: side, y: bottom), end: CGPoint(x: side, y: top),
          face: angle > 0 ? .left : .right))
    }
    return result
  }

  private static func exposed(
    _ surface: RainSurface, blockers: [CGRect], bounds: CGRect, angle: CGFloat
  ) -> [RainSurface] {
    let vertical = surface.isVertical
    let fixed = vertical ? surface.center.x : surface.center.y
    var spans = [
      (vertical ? surface.start.y : surface.start.x)...(vertical ? surface.end.y : surface.end.x)
    ]
    for frame in blockers where frame.maxY >= surface.start.y {
      let vertices = shadowVertices(frame: frame, bottom: bounds.minY - 1, angle: angle)
      if let cut = slice(vertices: vertices, fixed: fixed, vertical: vertical) {
        spans = subtract(cut, from: spans)
      }
    }
    return spans.filter { $0.upperBound - $0.lowerBound > 0.5 }.map { span in
      RainSurface(
        start: vertical
          ? CGPoint(x: fixed, y: span.lowerBound) : CGPoint(x: span.lowerBound, y: fixed),
        end: vertical
          ? CGPoint(x: fixed, y: span.upperBound) : CGPoint(x: span.upperBound, y: fixed),
        face: surface.face)
    }
  }

  private static func slice(vertices: [CGPoint], fixed: CGFloat, vertical: Bool) -> ClosedRange<
    CGFloat
  >? {
    var intersections: [CGFloat] = []
    for (a, b) in zip(vertices, vertices.dropFirst() + vertices.prefix(1)) {
      let from = vertical ? a.x : a.y
      let to = vertical ? b.x : b.y
      guard abs(to - from) > 0.0001 else { continue }
      let t = (fixed - from) / (to - from)
      if t >= 0 && t <= 1 {
        intersections.append(vertical ? a.y + t * (b.y - a.y) : a.x + t * (b.x - a.x))
      }
    }
    guard let lower = intersections.min(), let upper = intersections.max(), upper > lower else {
      return nil
    }
    return lower...upper
  }

  private static func subtract(_ cut: ClosedRange<CGFloat>, from spans: [ClosedRange<CGFloat>])
    -> [ClosedRange<CGFloat>]
  {
    spans.flatMap { span -> [ClosedRange<CGFloat>] in
      guard cut.lowerBound < span.upperBound && cut.upperBound > span.lowerBound else {
        return [span]
      }
      var result: [ClosedRange<CGFloat>] = []
      if cut.lowerBound > span.lowerBound { result.append(span.lowerBound...cut.lowerBound) }
      if cut.upperBound < span.upperBound { result.append(cut.upperBound...span.upperBound) }
      return result
    }
  }
}
