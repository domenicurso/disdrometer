//
//  MenuBarView.swift
//  Disdrometer
//
//  SwiftUI view displayed in the menu-bar dropdown. It presents a header
//  with the on/off switch, the main rain controls, collapsible Effects,
//  Sound and Options sections, and Reset / About / Quit buttons. Every row
//  puts its label on the left and its control flush right.
//
//  Created by Dylan Fraser on 6/17/26.
//

import SwiftUI

extension Font {
  static let controlLabel = Font.system(size: 11, weight: .semibold)
}

/// Menu bar icon that reflects whether it's raining, paused or off.
struct MenuBarIcon: View {
  @ObservedObject var controller: RainController

  var body: some View {
    Image(systemName: controller.menuBarSymbol)
      .accessibilityLabel(Text("Disdrometer"))
  }
}

struct MenuBarView: View {
  @ObservedObject var controller: RainController
  @AppStorage("menu.effectsExpanded") private var effectsExpanded = false
  @AppStorage("menu.soundExpanded") private var soundExpanded = false
  @AppStorage("menu.optionsExpanded") private var optionsExpanded = false

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      header

      Divider()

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

      Divider()

      VStack(alignment: .leading, spacing: 8) {
        MenuSection(title: "Effects", isExpanded: $effectsExpanded) { effectsSection }
        MenuSection(title: "Sound", isExpanded: $soundExpanded) { soundSection }
        MenuSection(title: "Options", isExpanded: $optionsExpanded) { optionsSection }
      }

      Divider()

      HStack(spacing: 8) {
        Button("Reset") { controller.resetToDefaults() }
          .help(Text("Restore the default look"))
        Button("About") {
          NSApp.activate()
          NSApp.orderFrontStandardAboutPanel(nil)
        }
        Spacer()
        Button("Quit") { NSApp.terminate(nil) }
          .keyboardShortcut("q")
      }
    }
    .padding(12)
    .frame(width: 280)
  }

  private var header: some View {
    HStack(alignment: .top, spacing: 12) {
      VStack(alignment: .leading, spacing: 4) {
        HStack {
          Image(systemName: "cloud.rain.fill")
          Text("Disdrometer")
        }
        .font(.system(size: 12, weight: .semibold))

        statusText
          .font(.system(size: 10))
          .foregroundStyle(.secondary)
      }
      Spacer()
      Toggle("Rain", isOn: $controller.isRunning)
        .toggleStyle(.switch)
        .labelsHidden()
    }
  }

  private var statusText: Text {
    if !controller.isRunning { return Text("Off") }
    if let reason = controller.pauseReason { return Text("Paused: \(Text(reason.displayName))") }
    return Text("Raining")
  }

  private var effectsSection: some View {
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
      .help(Text("Glow suits dark backgrounds; Outlined stays visible on light ones. Auto follows Light/Dark Mode."))
    }
  }

  private var soundSection: some View {
    VStack(alignment: .leading, spacing: 8) {
      ToggleRow("Rain & Wind Sounds", isOn: $controller.soundEnabled)
      if controller.soundEnabled {
        SliderControl(
          label: "Volume",
          value: $controller.soundVolume,
          range: RainController.soundVolumeRange,
          format: { Text($0, format: .percent.precision(.fractionLength(0))) }
        )
      }
      if SoundFile.isAvailable {
        Caption("Follows the rain and wind settings. Splashes add close-up drops, Depth Layers a distant wash, Lightning brings thunder.")
      } else {
        Caption("This build has no sound recordings.")
      }
    }
  }

  private var optionsSection: some View {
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

/// Collapsible group with a semibold header, styled like the other labels.
private struct MenuSection<Content: View>: View {
  let title: LocalizedStringKey
  @Binding var isExpanded: Bool
  @ViewBuilder let content: Content

  var body: some View {
    DisclosureGroup(isExpanded: $isExpanded) {
      content
        .font(.system(size: 11))
        .padding(.top, 6)
    } label: {
      Text(title)
        .font(.controlLabel)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .onTapGesture { withAnimation { isExpanded.toggle() } }
    }
  }
}

private struct Caption: View {
  let text: LocalizedStringKey

  init(_ text: LocalizedStringKey) {
    self.text = text
  }

  var body: some View {
    Text(text)
      .font(.system(size: 10))
      .foregroundStyle(.secondary)
      .fixedSize(horizontal: false, vertical: true)
  }
}

/// Label on the left, small switch flush right, matching LabeledRow.
struct ToggleRow: View {
  let label: LocalizedStringKey
  @Binding var isOn: Bool

  init(_ label: LocalizedStringKey, isOn: Binding<Bool>) {
    self.label = label
    _isOn = isOn
  }

  var body: some View {
    Toggle(isOn: $isOn) {
      Text(label)
        .font(.controlLabel)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    .toggleStyle(.switch)
    .controlSize(.mini)
  }
}

struct LabeledRow<Content: View>: View {
  let label: LocalizedStringKey
  @ViewBuilder let content: Content

  init(_ label: LocalizedStringKey, @ViewBuilder content: () -> Content) {
    self.label = label
    self.content = content()
  }

  var body: some View {
    HStack {
      Text(label)
        .font(.controlLabel)
      Spacer()
      content
    }
  }
}

/// Compact pop-up picker over a CaseIterable enum.
struct MenuPicker<Value: CaseIterable & Identifiable & Hashable>: View where Value.AllCases: RandomAccessCollection {
  let title: LocalizedStringKey
  @Binding var selection: Value
  let label: KeyPath<Value, LocalizedStringResource>

  init(_ title: LocalizedStringKey, selection: Binding<Value>, label: KeyPath<Value, LocalizedStringResource>) {
    self.title = title
    _selection = selection
    self.label = label
  }

  var body: some View {
    Picker(title, selection: $selection) {
      ForEach(Value.allCases) { value in
        Text(value[keyPath: label]).tag(value)
      }
    }
    .pickerStyle(.menu)
    .labelsHidden()
    .frame(width: 140)
  }
}

struct ColorSwatches: View {
  @Binding var selection: DropColor

  var body: some View {
    HStack(spacing: 6) {
      ForEach(DropColor.allCases) { color in
        let isSelected = color == selection
        Button {
          selection = color
        } label: {
          Circle()
            .fill(Color(nsColor: color.nsColor))
            .frame(width: 14, height: 14)
            .overlay(
              Circle().strokeBorder(
                isSelected ? Color.accentColor : Color.secondary.opacity(0.4),
                lineWidth: isSelected ? 2 : 1
              )
            )
        }
        .buttonStyle(.plain)
        .help(Text(color.displayName))
        .accessibilityLabel(Text(color.displayName))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
      }
    }
  }
}

struct SliderControl: View {
  let label: LocalizedStringKey
  @Binding var value: Double
  let range: ClosedRange<Double>
  /// Spreads the low end of the range across more of the track.
  var logarithmic = false
  let format: (Double) -> Text

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack {
        Text(label)
          .font(.controlLabel)
        Spacer()
        format(value)
          .font(.system(size: 11, design: .monospaced))
          .foregroundStyle(.secondary)
          .frame(minWidth: 70, alignment: .trailing)
      }
      Slider(value: trackValue, in: trackRange)
        .accessibilityLabel(Text(label))
        .accessibilityValue(format(value))
    }
  }

  private var trackRange: ClosedRange<Double> {
    logarithmic ? log(range.lowerBound)...log(range.upperBound) : range
  }

  private var trackValue: Binding<Double> {
    guard logarithmic else { return $value }
    return Binding(
      get: { log(value) },
      set: { value = range.clamp(exp($0)) }
    )
  }
}

#Preview {
  MenuBarView(controller: RainController())
}
