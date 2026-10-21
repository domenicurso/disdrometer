//
//  RainController.swift
//  Disdrometer
//
//  The central coordinator for the application. It owns the user settings
//  (persisted via UserDefaults), decides whether rain should currently be
//  showing, and manages one RainWindow per enabled screen. It is the single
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

struct DisplayInfo: Identifiable, Equatable {
  let id: String
  let name: String

  /// Appends " (1)", " (2)"… to names shared by more than one display, in
  /// the order given (left to right).
  static func disambiguatedNames(_ names: [String]) -> [String] {
    let counts = Dictionary(names.map { ($0, 1) }, uniquingKeysWith: +)
    var seen: [String: Int] = [:]
    return names.map { name in
      guard counts[name, default: 0] > 1 else { return name }
      seen[name, default: 0] += 1
      return "\(name) (\(seen[name]!))"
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
    case dimEnabled
    case dimStyle
    case dimOpacity
    case placement
    case avoidMenuBar
    case hideFromCapture
    case disabledDisplays
    case pauseInLowPowerMode
    case respectReduceMotion
  }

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

  @Published var dimEnabled: Bool {
    didSet { save(dimEnabled, for: .dimEnabled); pushConfiguration() }
  }

  @Published var dimStyle: DimStyle {
    didSet { save(dimStyle.rawValue, for: .dimStyle); pushConfiguration() }
  }

  @Published var dimOpacity: Double {
    didSet { save(dimOpacity, for: .dimOpacity); pushConfiguration() }
  }

  @Published var placement: OverlayPlacement {
    didSet { save(placement.rawValue, for: .placement); syncWindows() }
  }

  /// Keep the menu bar strip free of rain.
  @Published var avoidMenuBar: Bool {
    didSet { save(avoidMenuBar, for: .avoidMenuBar); syncWindows() }
  }

  @Published var hideFromCapture: Bool {
    didSet { save(hideFromCapture, for: .hideFromCapture); syncWindows() }
  }

  /// Display UUIDs the user has switched rain off for.
  @Published var disabledDisplays: Set<String> {
    didSet { save(Array(disabledDisplays).sorted(), for: .disabledDisplays); syncWindows() }
  }

  @Published var pauseInLowPowerMode: Bool {
    didSet { save(pauseInLowPowerMode, for: .pauseInLowPowerMode); updatePauseReason() }
  }

  @Published var respectReduceMotion: Bool {
    didSet { save(respectReduceMotion, for: .respectReduceMotion); updatePauseReason() }
  }

  // MARK: - Derived state

  @Published private(set) var pauseReason: PauseReason?
  @Published private(set) var displays: [DisplayInfo] = []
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
      splashesEnabled: splashesEnabled,
      dimEnabled: dimEnabled,
      dimStyle: dimStyle,
      dimOpacity: dimOpacity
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
    dimEnabled = Self.load(.dimEnabled) ?? defaults.dimEnabled
    dimStyle = Self.load(.dimStyle).flatMap { DimStyle(rawValue: $0) } ?? defaults.dimStyle
    dimOpacity = Self.load(.dimOpacity, default: defaults.dimOpacity, in: RainConfiguration.dimOpacityRange)
    placement = Self.load(.placement).flatMap { OverlayPlacement(rawValue: $0) } ?? .aboveWindows
    avoidMenuBar = Self.load(.avoidMenuBar) ?? false
    hideFromCapture = Self.load(.hideFromCapture) ?? true
    disabledDisplays = Set(Self.load(.disabledDisplays) ?? [String]())
    pauseInLowPowerMode = Self.load(.pauseInLowPowerMode) ?? true
    respectReduceMotion = Self.load(.respectReduceMotion) ?? true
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
    }

    screenObserver = NotificationCenter.default.addObserver(
      forName: NSApplication.didChangeScreenParametersNotification,
      object: nil,
      queue: .main
    ) { [weak self] _ in
      MainActor.assumeIsolated { self?.screensDidChange() }
    }

    refreshDisplays()
    updatePauseReason()
    syncWindows()
  }

  func shutdown() {
    monitor.stop()
    effects.stop()
    if let screenObserver {
      NotificationCenter.default.removeObserver(screenObserver)
    }
    screenObserver = nil
    windows.values.forEach { $0.orderOut(nil) }
    windows.removeAll()
    isStarted = false
  }

  /// Restores the rain's look to the defaults. Leaves on/off state,
  /// per-display choices and system options alone.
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
    dimEnabled = defaults.dimEnabled
    dimStyle = defaults.dimStyle
    dimOpacity = defaults.dimOpacity
    placement = .aboveWindows
    avoidMenuBar = false
  }

  // MARK: - Displays

  func isDisplayEnabled(_ id: String) -> Bool {
    !disabledDisplays.contains(id)
  }

  func setDisplay(_ id: String, enabled: Bool) {
    if enabled {
      disabledDisplays.remove(id)
    } else {
      disabledDisplays.insert(id)
    }
  }

  private func screensDidChange() {
    refreshDisplays()
    syncWindows()
  }

  private func refreshDisplays() {
    let screens = NSScreen.screens.sorted { $0.frame.minX < $1.frame.minX }
    let names = DisplayInfo.disambiguatedNames(screens.map(\.localizedName))
    displays = zip(screens, names).map { DisplayInfo(id: $0.displayID, name: $1) }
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
  /// per enabled screen while raining, none otherwise. Windows that stay are
  /// updated in place so their rain keeps falling; others fade in or out.
  private func syncWindows() {
    let wanted = isStarted && isRaining
      ? NSScreen.screens.filter { isDisplayEnabled($0.displayID) }
      : []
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
        window = RainWindow(screen: screen, placement: placement)
        windows[id] = window
        fadeIn(window)
      }
      window.placement = placement
      window.hiddenFromCapture = hideFromCapture
      window.rainView.topInset = avoidMenuBar ? max(screen.frame.maxY - screen.visibleFrame.maxY, 0) : 0
      window.rainView.gustOffsetDegrees = gustOffset
      window.rainView.configuration = configuration
    }

    updateEffects()
  }

  private func updateEffects() {
    let active = isStarted && isRaining && !windows.isEmpty
    effects.gustsActive = active && gustsEnabled
    effects.lightningActive = active && lightningEnabled && lightningAllowed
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
