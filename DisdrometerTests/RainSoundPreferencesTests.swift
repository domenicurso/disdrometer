import Foundation
import Testing

@testable import Disdrometer

@Suite("Rain ambience controls")
struct RainSoundPreferencesTests {
  @Test("Muffle rolls off progressively and clamps outside the slider range")
  func muffle() {
    #expect(RainSoundPreferences.cutoff(muffle: 0) == 18000)
    #expect(abs(RainSoundPreferences.cutoff(muffle: 1) - 700) < 1)
    #expect(RainSoundPreferences.cutoff(muffle: 0.75) < RainSoundPreferences.cutoff(muffle: 0.25))
    #expect(RainSoundPreferences.cutoff(muffle: -1) == RainSoundPreferences.cutoff(muffle: 0))
  }

  @Test("Muffle and independent thunder choices survive restart")
  func persisted() throws {
    let name = "DisdrometerTests.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: name))
    defer { defaults.removePersistentDomain(forName: name) }
    let preferences = RainSoundPreferences(defaults: defaults)
    #expect(preferences.thunderEnabled)
    preferences.muffle = 0.7
    preferences.thunderEnabled = false
    let restored = RainSoundPreferences(defaults: defaults)
    #expect(restored.muffle == 0.7)
    #expect(!restored.thunderEnabled)
  }

  @Test("Thunder schedules without lightning and resets when disabled")
  func thunderTiming() {
    var timing = ThunderTiming()
    let now = Date(timeIntervalSinceReferenceDate: 100)
    let due1 = !timing.isDue(active: true, now: now)
    #expect(due1)
    let due2 = timing.isDue(active: true, now: now.addingTimeInterval(3))
    #expect(due2)
    timing.didStrike(now: now.addingTimeInterval(3), interval: 20)
    let due3 = !timing.isDue(active: true, now: now.addingTimeInterval(22))
    #expect(due3)
    let due4 = timing.isDue(active: true, now: now.addingTimeInterval(23))
    #expect(due4)
    let due5 = !timing.isDue(active: false, now: now.addingTimeInterval(24))
    #expect(due5)
    let due6 = !timing.isDue(active: true, now: now.addingTimeInterval(30))
    #expect(due6)
  }

  @Test("Steady rain dominates close-up splashes", arguments: [20.0, 150, 400])
  func rainBalance(intensity: Double) {
    var configuration = RainConfiguration.default
    configuration.intensity = intensity
    configuration.splashesEnabled = true
    let mix = SoundMix(configuration: configuration, gustsEnabled: false, gustOffset: 0)
    #expect(mix.patter < 0.17)
    #expect(max(mix.light, mix.medium, mix.heavy) > mix.patter * 3)
  }
}
