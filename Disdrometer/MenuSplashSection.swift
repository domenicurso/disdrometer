import SwiftUI

struct MenuSplashSection: View {
  @ObservedObject var controller: RainController
  @ObservedObject private var preferences = RainVisualPreferences.shared

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      ToggleRow("Splashes", isOn: $controller.splashesEnabled)
      if controller.splashesEnabled {
        SliderControl(
          label: "Splash Density", value: $preferences.density, range: 0...1800,
          format: { Text("\(Int($0.rounded())) impacts/s") })
        SliderControl(
          label: "Droplet Size", value: $preferences.size, range: 0.25...2.5,
          format: { Text($0, format: .number.precision(.fractionLength(2))) })
        SliderControl(
          label: "Splash Opacity", value: $preferences.opacity, range: 0...1,
          format: { Text($0, format: .percent.precision(.fractionLength(0))) })
        SliderControl(
          label: "Bounce", value: $preferences.height, range: 20...220,
          format: { Text("\(Int($0.rounded())) pt/s") })
        ToggleRow("Window Tops", isOn: $preferences.tops)
        ToggleRow("Vertical Sides", isOn: $preferences.sides)
        ToggleRow("Desktop Bottom", isOn: $preferences.desktop)
        Caption(
          "Independent of rain density and opacity. Side impacts follow the wind; display borders stay clear."
        )
      }
    }
  }
}
