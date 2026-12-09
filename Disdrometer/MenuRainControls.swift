import SwiftUI

struct MenuRainControls: View {
  @ObservedObject var controller: RainController
  @ObservedObject private var preferences = RainVisualPreferences.shared
  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      ToggleRow("Falling Rain", isOn: $preferences.rainEnabled)
      motion
      appearance
    }
  }
  private var motion: some View {
    VStack(alignment: .leading, spacing: 12) {
      SliderControl(
        label: "Intensity",
        value: $controller.intensity,
        range: RainConfiguration.intensityRange,
        logarithmic: true,
        format: { Text("\(Int($0.rounded())) drops/s") }
      )
      .help(Text("Drops per second for every 1000 points of screen width"))

      SliderControl(
        label: "Fall Speed",
        value: $controller.fallSpeed,
        range: RainConfiguration.fallSpeedRange,
        format: { Text("\(Int($0.rounded())) pt/s") }
      )

      SliderControl(
        label: "Wind Angle",
        value: $controller.angleDegrees,
        range: RainConfiguration.angleRange,
        format: { Text("\(Int($0.rounded()))°") }
      )

    }
  }
  private var appearance: some View {
    VStack(alignment: .leading, spacing: 12) {
      SliderControl(
        label: "Opacity",
        value: $controller.opacity,
        range: RainConfiguration.opacityRange,
        format: { Text($0, format: .percent.precision(.fractionLength(0))) }
      )

      LabeledRow("Drop Style") {
        MenuPicker("Drop Style", selection: $controller.dropStyle, label: \.displayName)
      }

      LabeledRow("Color") {
        ColorSwatches(selection: $controller.dropColor)
      }
    }
  }
}
