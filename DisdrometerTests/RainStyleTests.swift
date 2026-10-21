//
//  RainStyleTests.swift
//  DisdrometerTests
//

import CoreGraphics
import Testing
@testable import Disdrometer

@Suite("DropStyle persistence")
struct DropStylePersistenceTests {
  @Test("Accepts raw values", arguments: DropStyle.allCases)
  func rawValues(style: DropStyle) {
    #expect(DropStyle(persistedValue: style.rawValue) == style)
  }

  @Test("Accepts legacy display names", arguments: DropStyle.allCases)
  func legacyNames(style: DropStyle) {
    #expect(DropStyle(persistedValue: style.legacyName) == style)
  }

  @Test("Crisp Drops legacy name")
  func crispDropsLegacy() {
    #expect(DropStyle(persistedValue: "Crisp Drops") == .crispDrops)
    #expect(DropStyle(persistedValue: "crispDrops") == .crispDrops)
  }

  @Test("Rejects junk", arguments: ["", "junk", "crisp drops", "CrispDrops", " Crisp Drops", "Crisp Drops "])
  func rejectsJunk(value: String) {
    #expect(DropStyle(persistedValue: value) == nil)
  }

  @Test("Legacy names and raw values are unique")
  func uniqueness() {
    let names = DropStyle.allCases.map(\.legacyName) + DropStyle.allCases.map(\.rawValue)
    #expect(Set(names).count == names.count)
  }
}

@Suite("ClosedRange.clamp")
struct ClampTests {
  @Test func clamps() {
    let range = 0.0...10.0
    #expect(range.clamp(-5) == 0)
    #expect(range.clamp(0) == 0)
    #expect(range.clamp(4.5) == 4.5)
    #expect(range.clamp(10) == 10)
    #expect(range.clamp(42) == 10)
    #expect((1...1).clamp(7) == 1)
    #expect(RainConfiguration.angleRange.clamp(-90) == -30)
  }
}

@Suite("RainConfiguration.default")
struct RainConfigurationDefaultTests {
  let config = RainConfiguration.default

  @Test func valuesWithinRanges() {
    #expect(RainConfiguration.intensityRange.contains(config.intensity))
    #expect(RainConfiguration.fallSpeedRange.contains(config.fallSpeed))
    #expect(RainConfiguration.angleRange.contains(config.angleDegrees))
    #expect(RainConfiguration.opacityRange.contains(config.opacity))
    #expect(RainConfiguration.dimOpacityRange.contains(config.dimOpacity))
  }

  @Test func depthAndSplashesEnabled() {
    #expect(config.depthEnabled)
    #expect(config.splashesEnabled)
  }
}

@Suite("DepthLayer.all")
struct DepthLayerTests {
  let layers = DepthLayer.all

  @Test("Shares sum to 1")
  func sharesSumToOne() {
    let total = layers.reduce(0) { $0 + Double($1.share) }
    #expect(abs(total - 1) <= 1e-9, "total share \(total)")
    #expect(layers.allSatisfy { $0.share > 0 })
  }

  @Test("Ordered back to front")
  func orderedBackToFront() {
    #expect(!layers.isEmpty)
    for (back, front) in zip(layers, layers.dropFirst()) {
      #expect(back.scale <= front.scale)
      #expect(back.speedFactor <= front.speedFactor)
      #expect(back.alphaFactor <= front.alphaFactor)
    }
  }

  @Test("Near layer is last and full size")
  func nearIsLast() {
    #expect(layers.last == .near)
    #expect(DepthLayer.near.scale == 1)
    #expect(DepthLayer.near.speedFactor == 1)
    #expect(DepthLayer.near.alphaFactor == 1)
  }
}

@Suite("DisplayInfo.disambiguatedNames")
struct DisplayNameTests {
  @Test func uniqueNamesUnchanged() {
    let names = ["Built-in Retina Display", "DELL U2720Q", "LG UltraFine"]
    #expect(DisplayInfo.disambiguatedNames(names) == names)
  }

  @Test func duplicatesNumberedInOrder() {
    #expect(DisplayInfo.disambiguatedNames(["DELL", "DELL"]) == ["DELL (1)", "DELL (2)"])
    #expect(DisplayInfo.disambiguatedNames(["LG", "LG", "LG"]) == ["LG (1)", "LG (2)", "LG (3)"])
  }

  @Test func mixed() {
    let names = ["DELL", "Built-in", "DELL", "LG", "LG", "DELL"]
    #expect(
      DisplayInfo.disambiguatedNames(names)
        == ["DELL (1)", "Built-in", "DELL (2)", "LG (1)", "LG (2)", "DELL (3)"]
    )
  }

  @Test func empty() {
    #expect(DisplayInfo.disambiguatedNames([]).isEmpty)
  }
}

@Suite("Persisted enum raw values")
struct PersistedEnumTests {
  private func checkRoundTrip<E: RawRepresentable & CaseIterable & Equatable>(_: E.Type)
  where E.RawValue == String {
    let raws = E.allCases.map(\.rawValue)
    #expect(Set(raws).count == raws.count, "duplicate raw values in \(E.self)")
    for value in E.allCases {
      #expect(E(rawValue: value.rawValue) == value)
    }
  }

  @Test func blendMode() { checkRoundTrip(BlendMode.self) }
  @Test func dimStyle() { checkRoundTrip(DimStyle.self) }
  @Test func overlayPlacement() { checkRoundTrip(OverlayPlacement.self) }
  @Test func dropColor() { checkRoundTrip(DropColor.self) }
  @Test func dropStyle() { checkRoundTrip(DropStyle.self) }
}
