import SwiftUI

struct MenuEffectsSection: View {
  @ObservedObject var controller: RainController
  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      ToggleRow("Depth Layers", isOn: $controller.depthEnabled)
        .help(Text("Distant drops fall smaller, slower and dimmer"))
      ToggleRow("Splashes", isOn: $controller.splashesEnabled)
      ToggleRow("Wind Gusts", isOn: $controller.gustsEnabled)
      ToggleRow("Lightning", isOn: $controller.lightningEnabled)
        .disabled(!controller.lightningAllowed)
      if !controller.lightningAllowed {
        Caption("Lightning is off while Reduce Motion is on.")
      }

      LabeledRow("Blending") {
        MenuPicker("Blending", selection: $controller.blendMode, label: \.displayName)
      }
      .help(
        Text(
          "Glow suits dark backgrounds; Outlined stays visible on light ones. Auto follows Light/Dark Mode."
        ))
    }
  }

}

struct MenuOptionsSection: View {
  @ObservedObject var controller: RainController
  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      ToggleRow(
        "Launch at Login",
        isOn: Binding(
          get: { controller.launchAtLogin },
          set: { controller.setLaunchAtLogin($0) }
        )
      )
      if controller.launchAtLoginNeedsApproval {
        Caption("Approve in System Settings › General › Login Items.")
      }
      if let error = controller.launchAtLoginError {
        Text(verbatim: error)
          .font(.system(size: 10))
          .foregroundStyle(.red)
      }
      ToggleRow("Hide from Screenshots & Sharing", isOn: $controller.hideFromCapture)
      ToggleRow("Pause in Low Power Mode", isOn: $controller.pauseInLowPowerMode)
      ToggleRow("Pause when Reduce Motion is on", isOn: $controller.respectReduceMotion)
    }
  }
}
