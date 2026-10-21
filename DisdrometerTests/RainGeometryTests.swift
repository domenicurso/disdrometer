//
//  RainGeometryTests.swift
//  DisdrometerTests
//

import CoreGraphics
import Foundation
import Testing
@testable import Disdrometer

@Suite("RainGeometry")
struct RainGeometryTests {
  let bounds = CGRect(x: 100, y: 50, width: 1440, height: 900)

  @Test("horizontalDrift uses tan")
  func driftUsesTan() {
    #expect(abs(RainGeometry.horizontalDrift(overHeight: 100, angleDegrees: 45) - 100) < 1e-9)
    #expect(abs(RainGeometry.horizontalDrift(overHeight: 100, angleDegrees: -45) + 100) < 1e-9)
    #expect(RainGeometry.horizontalDrift(overHeight: 100, angleDegrees: 0) == 0)
    let expected = tan(30 * Double.pi / 180) * 250
    #expect(abs(RainGeometry.horizontalDrift(overHeight: 250, angleDegrees: 30) - expected) < 1e-9)
  }

  @Test("emitterLine is centred at midX at 0°")
  func emitterCentredAtZero() {
    let line = RainGeometry.emitterLine(in: bounds, angleDegrees: 0)
    #expect(line.position.x == bounds.midX)
    #expect(line.position.y >= bounds.maxY)
    #expect(line.width >= bounds.width)
  }

  @Test("emitterLine width covers bounds plus drift", arguments: [-30.0, -15.0, 0.0, 15.0, 30.0])
  func emitterCoversDrift(angle: Double) {
    let line = RainGeometry.emitterLine(in: bounds, angleDegrees: angle)
    let drift = RainGeometry.horizontalDrift(
      overHeight: bounds.height + 2 * RainGeometry.margin, angleDegrees: angle)
    #expect(line.width >= bounds.width + abs(drift))
    // Every drop landing on-screen must have started on the emitter line: the
    // line, shifted by the drift, still spans the screen horizontally.
    let minX = line.position.x - line.width / 2
    let maxX = line.position.x + line.width / 2
    #expect(minX + drift <= bounds.minX)
    #expect(maxX + drift >= bounds.maxX)
    #expect(minX <= bounds.minX)
    #expect(maxX >= bounds.maxX)
  }

  @Test("lifetime lets the slowest drop cross the screen",
        arguments: [200.0, 600.0, 1600.0], [-30.0, 0.0, 30.0])
  func lifetimeLongEnough(speed: Double, angle: Double) {
    let height = bounds.height
    let lifetime = RainGeometry.lifetime(height: height, fallSpeed: speed, angleDegrees: angle)
    let slowest = speed * (1 - RainGeometry.velocitySpread)
    let verticalTravel = slowest * cos(angle * .pi / 180) * lifetime
    #expect(verticalTravel >= height + 2 * RainGeometry.margin - 1e-6)
  }

  @Test("lifetime grows with |angle|")
  func lifetimeGrowsWithAngle() {
    let at0 = RainGeometry.lifetime(height: 900, fallSpeed: 600, angleDegrees: 0)
    let at15 = RainGeometry.lifetime(height: 900, fallSpeed: 600, angleDegrees: 15)
    let at30 = RainGeometry.lifetime(height: 900, fallSpeed: 600, angleDegrees: 30)
    let atMinus30 = RainGeometry.lifetime(height: 900, fallSpeed: 600, angleDegrees: -30)
    #expect(at0 < at15)
    #expect(at15 < at30)
    #expect(abs(at30 - atMinus30) < 1e-9)
  }

  @Test("lifetime is finite for a zero fall speed")
  func lifetimeZeroSpeed() {
    let lifetime = RainGeometry.lifetime(height: 900, fallSpeed: 0, angleDegrees: 0)
    #expect(lifetime.isFinite)
    #expect(lifetime > 0)
  }

  // MARK: - streakLengthScale

  private var speedRange: ClosedRange<Double> { RainConfiguration.fallSpeedRange }

  @Test("streakLengthScale spans about 0.75 to 1.35")
  func streakLengthEnds() {
    let atMin = RainGeometry.streakLengthScale(fallSpeed: speedRange.lowerBound)
    let atMax = RainGeometry.streakLengthScale(fallSpeed: speedRange.upperBound)
    #expect(abs(atMin - 0.75) <= 0.06, "at min \(atMin)")
    #expect(abs(atMax - 1.35) <= 0.06, "at max \(atMax)")
    #expect(atMax > atMin)
  }

  @Test("streakLengthScale is monotonic and quantised to tenths")
  func streakLengthMonotonicQuantised() {
    var previous = -Double.infinity
    for speed in stride(from: speedRange.lowerBound, through: speedRange.upperBound, by: 5) {
      let value = RainGeometry.streakLengthScale(fallSpeed: speed)
      #expect(value >= previous, "decreased at \(speed)")
      #expect(abs(value * 10 - (value * 10).rounded()) < 1e-9, "\(value) at \(speed) not a tenth")
      previous = value
    }
  }

  @Test("streakLengthScale clamps outside the speed range")
  func streakLengthClamps() {
    let atMin = RainGeometry.streakLengthScale(fallSpeed: speedRange.lowerBound)
    let atMax = RainGeometry.streakLengthScale(fallSpeed: speedRange.upperBound)
    #expect(RainGeometry.streakLengthScale(fallSpeed: 0) == atMin)
    #expect(RainGeometry.streakLengthScale(fallSpeed: -500) == atMin)
    #expect(RainGeometry.streakLengthScale(fallSpeed: speedRange.upperBound * 3) == atMax)
  }

  // MARK: - gustOffset

  private var gustSamples: [TimeInterval] { stride(from: 0.0, through: 600.0, by: 0.05).map { $0 } }

  @Test("gustOffset is bounded by gustAmplitude")
  func gustBounded() {
    for t in gustSamples {
      let value = RainGeometry.gustOffset(at: t)
      #expect(abs(value) <= RainGeometry.gustAmplitude + 1e-9, "\(value) at t=\(t)")
    }
  }

  @Test("gustOffset varies over a minute")
  func gustVaries() {
    let values = stride(from: 0.0, through: 60.0, by: 0.5).map { RainGeometry.gustOffset(at: $0) }
    let spread = (values.max() ?? 0) - (values.min() ?? 0)
    #expect(spread > RainGeometry.gustAmplitude / 2, "spread \(spread)")
  }

  @Test("gustOffset changes smoothly")
  func gustSmooth() {
    for t in gustSamples {
      let step = abs(RainGeometry.gustOffset(at: t + 0.1) - RainGeometry.gustOffset(at: t))
      #expect(step < 1.5, "jump of \(step)° at t=\(t)")
    }
  }
}
