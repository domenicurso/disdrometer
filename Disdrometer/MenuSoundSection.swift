import SwiftUI

struct MenuSoundSection: View {
  @ObservedObject var controller: RainController
  @ObservedObject private var preferences = RainSoundPreferences.shared

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      ToggleRow("Rain & Wind Sounds", isOn: $controller.soundEnabled)
      if controller.soundEnabled {
        SliderControl(
          label: "Volume", value: $controller.soundVolume,
          range: RainController.soundVolumeRange,
          format: { Text($0, format: .percent.precision(.fractionLength(0))) })
        SliderControl(
          label: "Muffle", value: $preferences.muffle, range: 0...1,
          format: { Text($0, format: .percent.precision(.fractionLength(0))) }
        )
        .help("Soften high frequencies, like listening to rain through a window")
        ToggleRow("Thunder", isOn: $preferences.thunderEnabled)
      }
      if SoundFile.isAvailable {
        Caption(
          "Steady rainfall with subtle close-up drops. Thunder rolls independently of lightning.")
      } else {
        Caption("This build has no sound recordings.")
      }
    }
  }
}
