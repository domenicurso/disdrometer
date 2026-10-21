//
//  EffectsScheduler.swift
//  Disdrometer
//
//  Drives the time-based effects shared by every display: wind gusts and
//  lightning. Effects are computed once here so all screens stay in sync.
//
//  Created by Dylan Fraser on 6/17/26.
//

import Foundation

final class EffectsScheduler {
  /// Called with the new gust offset in whole degrees whenever it changes.
  var onGust: ((CGFloat) -> Void)?
  var onLightning: (() -> Void)?

  var gustsActive = false {
    didSet {
      if gustsActive != oldValue { updateGustTimer() }
    }
  }

  var lightningActive = false {
    didSet {
      if lightningActive != oldValue { scheduleLightning() }
    }
  }

  /// Seconds between lightning strikes.
  static let lightningInterval: ClosedRange<TimeInterval> = 8...25

  private var gustTimer: Timer?
  private var lightningTimer: Timer?
  private var lastGust: CGFloat = 0

  func stop() {
    gustsActive = false
    lightningActive = false
  }

  private func updateGustTimer() {
    gustTimer?.invalidate()
    gustTimer = nil
    guard gustsActive else {
      setGust(0)
      return
    }
    gustTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
      MainActor.assumeIsolated { self?.tickGust() }
    }
    tickGust()
  }

  private func tickGust() {
    // Whole degrees keep sprite re-renders to a handful per gust.
    setGust(RainGeometry.gustOffset(at: Date.timeIntervalSinceReferenceDate).rounded())
  }

  private func setGust(_ offset: CGFloat) {
    guard offset != lastGust else { return }
    lastGust = offset
    onGust?(offset)
  }

  private func scheduleLightning() {
    lightningTimer?.invalidate()
    lightningTimer = nil
    guard lightningActive else { return }
    let delay = TimeInterval.random(in: Self.lightningInterval)
    lightningTimer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
      MainActor.assumeIsolated {
        guard let self, self.lightningActive else { return }
        self.onLightning?()
        self.scheduleLightning()
      }
    }
  }
}
