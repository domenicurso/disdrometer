import Combine
import Foundation

/// Shared by playback and the menu; changing either control persists immediately.
final class RainSoundPreferences: ObservableObject {
  static let shared = RainSoundPreferences(defaults: .standard)
  private let defaults: UserDefaults

  @Published var muffle: Double {
    didSet { defaults.set(muffle, forKey: "soundMuffle") }
  }
  @Published var thunderEnabled: Bool {
    didSet { defaults.set(thunderEnabled, forKey: "thunderEnabled") }
  }

  init(defaults: UserDefaults) {
    self.defaults = defaults
    muffle = (0...1).clamp((defaults.object(forKey: "soundMuffle") as? Double) ?? 0.25)
    thunderEnabled = defaults.object(forKey: "thunderEnabled") as? Bool ?? true
  }

  /// Logarithmic sweep gives the slider useful travel from open air to behind glass.
  static func cutoff(muffle: Double) -> Float {
    Float(18000 * pow(700 / 18000, (0...1).clamp(muffle)))
  }
}
