import Combine
import Foundation

/// Visual controls shared by the menu and renderers, with independent rain and impact settings.
final class RainVisualPreferences: ObservableObject {
  static let shared = RainVisualPreferences(defaults: .standard)
  private let defaults: UserDefaults

  @Published var rainEnabled: Bool { didSet { defaults.set(rainEnabled, forKey: "rainVisible") } }
  @Published var density: Double { didSet { defaults.set(density, forKey: "splashDensity") } }
  @Published var size: Double { didSet { defaults.set(size, forKey: "splashSize") } }
  @Published var opacity: Double { didSet { defaults.set(opacity, forKey: "splashOpacity") } }
  @Published var height: Double { didSet { defaults.set(height, forKey: "splashHeight") } }
  @Published var tops: Bool { didSet { defaults.set(tops, forKey: "splashTops") } }
  @Published var sides: Bool { didSet { defaults.set(sides, forKey: "splashSides") } }
  @Published var desktop: Bool { didSet { defaults.set(desktop, forKey: "splashDesktop") } }

  init(defaults: UserDefaults) {
    self.defaults = defaults
    rainEnabled = defaults.object(forKey: "rainVisible") as? Bool ?? true
    density = (0...1800).clamp(defaults.object(forKey: "splashDensity") as? Double ?? 450)
    size = (0.25...2.5).clamp(defaults.object(forKey: "splashSize") as? Double ?? 1)
    opacity = (0...1).clamp(defaults.object(forKey: "splashOpacity") as? Double ?? 0.8)
    height = (20...220).clamp(defaults.object(forKey: "splashHeight") as? Double ?? 100)
    tops = defaults.object(forKey: "splashTops") as? Bool ?? true
    sides = defaults.object(forKey: "splashSides") as? Bool ?? true
    desktop = defaults.object(forKey: "splashDesktop") as? Bool ?? false
  }

  func splashes(enabled: Bool) -> SplashConfiguration {
    SplashConfiguration(
      enabled: enabled, density: density, size: size, opacity: opacity,
      height: height, tops: tops, sides: sides, desktop: desktop)
  }
}
