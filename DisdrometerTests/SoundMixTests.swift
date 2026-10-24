//
//  SoundMixTests.swift
//  DisdrometerTests
//

import AVFoundation
import CoreGraphics
import Testing
@testable import Disdrometer

@Suite("SoundMix")
struct SoundMixTests {
  let base = RainConfiguration.default

  private func mix(
    _ change: (inout RainConfiguration) -> Void = { _ in },
    gusts: Bool = false,
    gust: CGFloat = 0
  ) -> SoundMix {
    var configuration = base
    change(&configuration)
    return SoundMix(configuration: configuration, gustsEnabled: gusts, gustOffset: gust)
  }

  private func bedPower(_ mix: SoundMix) -> Float {
    mix.light * mix.light + mix.medium * mix.medium + mix.heavy * mix.heavy
  }

  @Test("Intensity crossfades light → medium → heavy")
  func crossfade() {
    let lightest = mix { $0.intensity = RainConfiguration.intensityRange.lowerBound }
    let heaviest = mix { $0.intensity = RainConfiguration.intensityRange.upperBound }
    #expect(lightest.light > 0 && lightest.medium < 1e-6 && lightest.heavy < 1e-6)
    #expect(heaviest.heavy > 0 && heaviest.light < 1e-6 && heaviest.medium < 1e-6)
    #expect(bedPower(lightest) < bedPower(heaviest))
  }

  @Test("Crossfade keeps power smooth", arguments: [20.0, 40, 80, 150, 250, 400])
  func equalPower(intensity: Double) {
    let levels = mix { $0.intensity = intensity }
    let range = RainConfiguration.intensityRange
    let heaviness = Float(log(intensity / range.lowerBound) / log(range.upperBound / range.lowerBound))
    let level = 0.55 + 0.45 * heaviness
    #expect(abs(bedPower(levels) - level * level) < 1e-4)
  }

  @Test("Faster rain sounds brighter")
  func fallSpeed() {
    let slow = mix { $0.fallSpeed = RainConfiguration.fallSpeedRange.lowerBound }
    let fast = mix { $0.fallSpeed = RainConfiguration.fallSpeedRange.upperBound }
    #expect(slow.brightness < fast.brightness)
  }

  @Test("Splashes and depth layers switch their layers")
  func effectToggles() {
    #expect(mix { $0.splashesEnabled = false }.patter == 0)
    #expect(mix { $0.splashesEnabled = true }.patter > 0)
    #expect(mix { $0.depthEnabled = false }.distant == 0)
    #expect(mix { $0.depthEnabled = true }.distant > 0)
  }

  @Test("Still air is silent; wind grows with the angle either way")
  func wind() {
    #expect(mix { $0.angleDegrees = 0 }.wind == 0)
    let gentle = mix { $0.angleDegrees = 10 }
    let strong = mix { $0.angleDegrees = -30 }
    #expect(gentle.wind > 0)
    #expect(gentle.wind < strong.wind)
    #expect(gentle.windCutoff < strong.windCutoff)
    #expect(mix { $0.angleDegrees = 10 }.wind == mix { $0.angleDegrees = -10 }.wind)
  }

  @Test("Gusts are heard only when enabled, even in still air")
  func gusts() {
    let gust = RainGeometry.gustAmplitude
    #expect(mix({ $0.angleDegrees = 0 }, gusts: false, gust: gust).wind == 0)
    #expect(mix({ $0.angleDegrees = 0 }, gusts: true, gust: gust).wind > 0)
  }

  @Test("Levels stay in range", arguments: DropStyle.allCases)
  func ranges(style: DropStyle) {
    for intensity in [20.0, 150, 400] {
      for angle in [-30.0, 0, 30] {
        let levels = mix({ $0.dropStyle = style; $0.intensity = intensity; $0.angleDegrees = angle },
                         gusts: true, gust: RainGeometry.gustAmplitude)
        for gain in [levels.light, levels.medium, levels.heavy, levels.patter, levels.distant, levels.wind] {
          #expect((0...1).contains(gain))
        }
      }
    }
  }
}

@Suite("Seamless loops")
struct SeamlessLoopTests {
  private func ramp(frames: Int) -> AVAudioPCMBuffer {
    let format = AVAudioFormat(standardFormatWithSampleRate: 1000, channels: 2)!
    let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames))!
    buffer.frameLength = AVAudioFrameCount(frames)
    for channel in 0..<2 {
      for frame in 0..<frames { buffer.floatChannelData![channel][frame] = Float(frame) }
    }
    return buffer
  }

  @Test("Shortened by the crossfade, joining tail into head")
  func joins() throws {
    let loop = try RainSound.seamlessLoop(ramp(frames: 1000), crossfade: 100)
    #expect(loop.frameLength == 900)
    let samples = loop.floatChannelData![0]
    // Starts on the old tail, so wrapping from the end continues smoothly.
    #expect(samples[0] == 900)
    #expect(samples[899] == 899)
    #expect(samples[500] == 500)
  }

  @Test("Crossfade is capped for short clips")
  func shortClip() throws {
    let loop = try RainSound.seamlessLoop(ramp(frames: 100), crossfade: 1000)
    #expect(loop.frameLength == 75)
  }

  @Test("Rotation starts halfway")
  func rotation() throws {
    let rotated = try RainSound.rotated(ramp(frames: 10))
    let samples = rotated.floatChannelData![1]
    #expect(samples[0] == 5)
    #expect(samples[9] == 4)
  }
}
