//
//  RainController.swift
//  Disdrometer
//
//  The central coordinator for the application. It owns the user settings
//  (persisted via UserDefaults), decides whether rain should currently be
//  showing, and manages one RainWindow per screen and the rain sounds. It is the single
//  source of truth for the menu bar UI and the rendering layers.
//
//  Created by Dylan Fraser on 6/17/26.
//

import AppKit
import Combine
import ServiceManagement

/// Why the rain is temporarily hidden even though it's switched on.
enum PauseReason: Equatable {
  case screenLocked
  case displaysAsleep
  case userSwitched
  case lowPowerMode
  case reduceMotion

  var displayName: LocalizedStringResource {
    switch self {
    case .screenLocked: "Screen locked"
    case .displaysAsleep: "Displays asleep"
    case .userSwitched: "User switched"
    case .lowPowerMode: "Low Power Mode"
    case .reduceMotion: "Reduce Motion"
    }
  }
}

final class RainController: ObservableObject {
  private enum Key: String {
    case isRunning
    case intensity
    case angleDegrees
    case fallSpeed
    case opacity
    case dropStyle
    case dropColor
    case blendMode
    case depthEnabled
    case splashesEnabled
    case gustsEnabled
    case lightningEnabled
    case soundEnabled
    case soundVolume
    case hideFromCapture
    case pauseInLowPowerMode
    case respectReduceMotion
  }

  static let soundVolumeRange: ClosedRange<Double> = 0...1

  /// Seconds for rain to fade in or out when it starts, stops or pauses.
  private static let fadeDuration: TimeInterval = 0.8

  // MARK: - Persisted settings

  @Published var isRunning: Bool {
    didSet { save(isRunning, for: .isRunning); syncWindows() }
  }

  @Published var intensity: Double {
    didSet { save(intensity, for: .intensity); pushConfiguration() }
  }

  @Published var fallSpeed: Double {
    didSet { save(fallSpeed, for: .fallSpeed); pushConfiguration() }
  }

  @Published var angleDegrees: Double {
    didSet { save(angleDegrees, for: .angleDegrees); pushConfiguration() }
  }

  @Published var opacity: Double {
    didSet { save(opacity, for: .opacity); pushConfiguration() }
  }

  @Published var dropStyle: DropStyle {
    didSet { save(dropStyle.rawValue, for: .dropStyle); pushConfiguration() }
  }

  @Published var dropColor: DropColor {
    didSet { save(dropColor.rawValue, for: .dropColor); pushConfiguration() }
  }

  @Published var blendMode: BlendMode {
    didSet { save(blendMode.rawValue, for: .blendMode); pushConfiguration() }
  }

  @Published var depthEnabled: Bool {
    didSet { save(depthEnabled, for: .depthEnabled); pushConfiguration() }
  }

  @Published var splashesEnabled: Bool {
    didSet { save(splashesEnabled, for: .splashesEnabled); pushConfiguration() }
  }

  @Published var gustsEnabled: Bool {
    didSet { save(gustsEnabled, for: .gustsEnabled); updateEffects() }
  }

  @Published var lightningEnabled: Bool {
    didSet { save(lightningEnabled, for: .lightningEnabled); updateEffects() }
  }

  /// Rain, wind and thunder sounds that follow the visual effects.
  @Published var soundEnabled: Bool {
    didSet { save(soundEnabled, for: .soundEnabled); updateEffects() }
  }

  @Published var soundVolume: Double {
    didSet { save(soundVolume, for: .soundVolume); sound.volume = soundVolume }
  }

  @Published var hideFromCapture: Bool {
    didSet { save(hideFromCapture, for: .hideFromCapture); syncWindows() }
  }

  @Published var pauseInLowPowerMode: Bool {
    didSet { save(pauseInLowPowerMode, for: .pauseInLowPowerMode); updatePauseReason() }
  }

  @Published var respectReduceMotion: Bool {
    didSet { save(respectReduceMotion, for: .respectReduceMotion); updatePauseReason() }
  }

  // MARK: - Derived state

  @Published private(set) var pauseReason: PauseReason?
  @Published private(set) var reduceMotionOn = false
  @Published private(set) var launchAtLoginStatus = SMAppService.mainApp.status
  @Published private(set) var launchAtLoginError: String?

  var isRaining: Bool { isRunning && pauseReason == nil }

  /// Lightning never flashes while Reduce Motion is on, whatever the pause
  /// settings say.
  var lightningAllowed: Bool { !reduceMotionOn }

  var configuration: RainConfiguration {
    RainConfiguration(
      intensity: intensity,
      fallSpeed: fallSpeed,
      angleDegrees: angleDegrees,
      opacity: opacity,
      dropStyle: dropStyle,
      dropColor: dropColor,
      blendMode: blendMode,
      depthEnabled: depthEnabled,
      splashesEnabled: splashesEnabled
    )
  }

  /// SF Symbol for the menu bar icon, reflecting on/paused/intensity.
  var menuBarSymbol: String {
    guard isRunning else { return "cloud" }
    guard pauseReason == nil else { return "cloud.rain" }
    if lightningEnabled && lightningAllowed { return "cloud.bolt.rain.fill" }
    switch intensity {
    case ..<80: return "cloud.drizzle.fill"
    case ..<250: return "cloud.rain.fill"
    default: return "cloud.heavyrain.fill"
    }
  }

  /// Live windows keyed by display UUID.
  private var windows: [String: RainWindow] = [:]
  private let monitor = SystemMonitor()
  private let effects = EffectsScheduler()
  private let sound = RainSound()
  private var gustOffset: CGFloat = 0
  private var screenObserver: NSObjectProtocol?
  /// Windows are only created after `start()`, which keeps SwiftUI previews
  /// from spawning real overlays.
  private var isStarted = false

  init() {
    let defaults = RainConfiguration.default
    isRunning = Self.load(.isRunning) ?? true
    intensity = Self.load(.intensity, default: defaults.intensity, in: RainConfiguration.intensityRange)
    fallSpeed = Self.load(.fallSpeed, default: defaults.fallSpeed, in: RainConfiguration.fallSpeedRange)
    angleDegrees = Self.load(.angleDegrees, default: defaults.angleDegrees, in: RainConfiguration.angleRange)
    opacity = Self.load(.opacity, default: defaults.opacity, in: RainConfiguration.opacityRange)
    dropStyle = Self.load(.dropStyle).flatMap { DropStyle(persistedValue: $0) } ?? defaults.dropStyle
    dropColor = Self.load(.dropColor).flatMap { DropColor(rawValue: $0) } ?? defaults.dropColor
    blendMode = Self.load(.blendMode).flatMap { BlendMode(rawValue: $0) } ?? defaults.blendMode
    depthEnabled = Self.load(.depthEnabled) ?? defaults.depthEnabled
    splashesEnabled = Self.load(.splashesEnabled) ?? defaults.splashesEnabled
    gustsEnabled = Self.load(.gustsEnabled) ?? false
    lightningEnabled = Self.load(.lightningEnabled) ?? false
    soundEnabled = Self.load(.soundEnabled) ?? false
    soundVolume = Self.load(.soundVolume, default: 0.5, in: Self.soundVolumeRange)
    hideFromCapture = Self.load(.hideFromCapture) ?? true
    pauseInLowPowerMode = Self.load(.pauseInLowPowerMode) ?? true
    respectReduceMotion = Self.load(.respectReduceMotion) ?? true
    sound.volume = soundVolume
  }

  // MARK: - Lifecycle

  func start() {
    guard !isStarted else { return }
    isStarted = true

    monitor.onChange = { [weak self] _ in self?.updatePauseReason() }
    monitor.start()

    effects.onGust = { [weak self] offset in
      guard let self else { return }
      gustOffset = offset
      windows.values.forEach { $0.rainView.gustOffsetDegrees = offset }
    }
    effects.onLightning = { [weak self] in
      self?.windows.values.forEach { $0.rainView.flashLightning() }
      self?.sound.playThunder()
    }

    screenObserver = NotificationCenter.default.addObserver(
      forName: NSApplication.didChangeScreenParametersNotification,
      object: nil,
      queue: .main
    ) { [weak self] _ in
      MainActor.assumeIsolated { self?.syncWindows() }
    }

    updatePauseReason()
    syncWindows()
  }

  func shutdown() {
    monitor.stop()
    effects.stop()
    sound.stop()
    if let screenObserver {
      NotificationCenter.default.removeObserver(screenObserver)
    }
    screenObserver = nil
    windows.values.forEach { $0.orderOut(nil) }
    windows.removeAll()
    isStarted = false
  }

  /// Restores the rain's look to the defaults. Leaves on/off state, sound
  /// and system options alone.
  func resetToDefaults() {
    let defaults = RainConfiguration.default
    intensity = defaults.intensity
    fallSpeed = defaults.fallSpeed
    angleDegrees = defaults.angleDegrees
    opacity = defaults.opacity
    dropStyle = defaults.dropStyle
    dropColor = defaults.dropColor
    blendMode = defaults.blendMode
    depthEnabled = defaults.depthEnabled
    splashesEnabled = defaults.splashesEnabled
    gustsEnabled = false
    lightningEnabled = false
  }

  // MARK: - Launch at login

  var launchAtLogin: Bool {
    launchAtLoginStatus == .enabled || launchAtLoginNeedsApproval
  }

  var launchAtLoginNeedsApproval: Bool {
    launchAtLoginStatus == .requiresApproval
  }

  func setLaunchAtLogin(_ enabled: Bool) {
    do {
      if enabled {
        try SMAppService.mainApp.register()
      } else {
        try SMAppService.mainApp.unregister()
      }
      launchAtLoginError = nil
    } catch {
      launchAtLoginError = error.localizedDescription
    }
    launchAtLoginStatus = SMAppService.mainApp.status
  }

  // MARK: - Windows

  private func updatePauseReason() {
    let state = monitor.state
    reduceMotionOn = state.reduceMotion
    let reason: PauseReason? =
      if state.screenLocked { .screenLocked }
      else if state.screensAsleep { .displaysAsleep }
      else if state.sessionInactive { .userSwitched }
      else if pauseInLowPowerMode && state.lowPowerMode { .lowPowerMode }
      else if respectReduceMotion && state.reduceMotion { .reduceMotion }
      else { nil }

    if reason != pauseReason {
      pauseReason = reason
      syncWindows()
    } else {
      updateEffects()
    }
  }

  /// Brings the overlay windows in line with the current state: one window
  /// per screen while raining, none otherwise. Windows that stay are
  /// updated in place so their rain keeps falling; others fade in or out.
  private func syncWindows() {
    let wanted = isStarted && isRaining ? NSScreen.screens : []
    let wantedByID = Dictionary(wanted.map { ($0.displayID, $0) }, uniquingKeysWith: { first, _ in first })

    for (id, window) in windows where wantedByID[id] == nil {
      windows[id] = nil
      fadeOut(window)
    }

    let configuration = configuration
    for (id, screen) in wantedByID {
      let window: RainWindow
      if let existing = windows[id] {
        window = existing
        window.setFrame(screen.frame, display: false)
      } else {
        window = RainWindow(screen: screen)
        windows[id] = window
        fadeIn(window)
      }
      window.hiddenFromCapture = hideFromCapture
      window.rainView.gustOffsetDegrees = gustOffset
      window.rainView.configuration = configuration
    }

    updateEffects()
  }

  private func updateEffects() {
    let active = isStarted && isRaining && !windows.isEmpty
    effects.gustsActive = active && gustsEnabled
    effects.lightningActive = active && lightningEnabled && lightningAllowed
    sound.configuration = configuration
    sound.gustsEnabled = gustsEnabled
    sound.isActive = active && soundEnabled
  }

  private func fadeIn(_ window: RainWindow) {
    window.alphaValue = 0
    window.orderFrontRegardless()
    NSAnimationContext.runAnimationGroup { context in
      context.duration = Self.fadeDuration
      window.animator().alphaValue = 1
    }
  }

  private func fadeOut(_ window: RainWindow) {
    NSAnimationContext.runAnimationGroup { context in
      context.duration = Self.fadeDuration
      window.animator().alphaValue = 0
    } completionHandler: {
      MainActor.assumeIsolated { window.orderOut(nil) }
    }
  }

  private func pushConfiguration() {
    let configuration = configuration
    windows.values.forEach { $0.rainView.configuration = configuration }
    sound.configuration = configuration
  }

  // MARK: - Persistence

  private func save(_ value: Any, for key: Key) {
    UserDefaults.standard.set(value, forKey: key.rawValue)
  }

  private static func load<T>(_ key: Key) -> T? {
    UserDefaults.standard.object(forKey: key.rawValue) as? T
  }

  private static func load(_ key: Key, default fallback: Double, in range: ClosedRange<Double>) -> Double {
    // Read as NSNumber: older builds stored intensity as a Float.
    guard let number: NSNumber = load(key) else { return fallback }
    return range.clamp(number.doubleValue)
  }
}

extension NSScreen {
  /// Stable identifier for the physical display, surviving reboots and
  /// rearrangement. Falls back to the display name.
  var displayID: String {
    guard
      let number = deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber,
      let uuid = CGDisplayCreateUUIDFromDisplayID(number.uint32Value)?.takeRetainedValue(),
      let string = CFUUIDCreateString(nil, uuid)
    else { return localizedName }
    return string as String
  }
}
