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
  @AppStorage("menu.splashesExpanded") private var splashesExpanded = false
  @AppStorage("menu.soundExpanded") private var soundExpanded = false
  @AppStorage("menu.optionsExpanded") private var optionsExpanded = false

  var body: some View {
    // MenuBarExtra can initially propose a near-zero height; a scroll view must request its viewport.
    ScrollView { controls }
      .frame(
        width: 280, height: min(780, max(300, (NSScreen.main?.visibleFrame.height ?? 800) - 80)))
  }

  private var controls: some View {
    VStack(alignment: .leading, spacing: 12) {
      header

      Divider()

      MenuRainControls(controller: controller)

      Divider()

      VStack(alignment: .leading, spacing: 8) {
        MenuSection(title: "Effects", isExpanded: $effectsExpanded) {
          MenuEffectsSection(controller: controller)
        }
        MenuSection(title: "Splashes", isExpanded: $splashesExpanded) {
          MenuSplashSection(controller: controller)
        }
        MenuSection(title: "Sound", isExpanded: $soundExpanded) {
          MenuSoundSection(controller: controller)
        }
        MenuSection(title: "Options", isExpanded: $optionsExpanded) {
          MenuOptionsSection(controller: controller)
        }
      }

      Divider()

      footer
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

  private var footer: some View {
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
}
