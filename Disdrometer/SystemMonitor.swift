//
//  SystemMonitor.swift
//  Disdrometer
//
//  Watches system state that should pause the rain: screen lock, display
//  sleep, fast user switching, Low Power Mode and Reduce Motion.
//
//  Created by Dylan Fraser on 6/17/26.
//

import AppKit

final class SystemMonitor {
  struct State: Equatable {
    var screenLocked = false
    var screensAsleep = false
    var sessionInactive = false
    var lowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
    var reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
  }

  private(set) var state = State() {
    didSet {
      if state != oldValue { onChange?(state) }
    }
  }

  var onChange: ((State) -> Void)?

  private var observations: [(center: NotificationCenter, token: NSObjectProtocol)] = []

  func start() {
    guard observations.isEmpty else { return }
    let workspace = NSWorkspace.shared.notificationCenter
    let distributed = DistributedNotificationCenter.default()

    observe(workspace, NSWorkspace.screensDidSleepNotification) { $0.screensAsleep = true }
    observe(workspace, NSWorkspace.screensDidWakeNotification) { $0.screensAsleep = false }
    observe(workspace, NSWorkspace.sessionDidResignActiveNotification) { $0.sessionInactive = true }
    observe(workspace, NSWorkspace.sessionDidBecomeActiveNotification) { $0.sessionInactive = false }
    observe(distributed, Notification.Name("com.apple.screenIsLocked")) { $0.screenLocked = true }
    observe(distributed, Notification.Name("com.apple.screenIsUnlocked")) { $0.screenLocked = false }
    observe(NotificationCenter.default, .NSProcessInfoPowerStateDidChange) {
      $0.lowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
    }
    observe(workspace, NSWorkspace.accessibilityDisplayOptionsDidChangeNotification) {
      $0.reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }
  }

  func stop() {
    for observation in observations {
      observation.center.removeObserver(observation.token)
    }
    observations.removeAll()
  }

  private func observe(
    _ center: NotificationCenter,
    _ name: Notification.Name,
    update: @escaping (inout State) -> Void
  ) {
    let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
      MainActor.assumeIsolated {
        guard let self else { return }
        var state = self.state
        update(&state)
        self.state = state
      }
    }
    observations.append((center, token))
  }
}
