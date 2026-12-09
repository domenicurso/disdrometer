import AVFoundation

final class RainSound {
  /// Plays while true, fading in and out over the same time as the visuals.
  var isActive = false {
    didSet {
      if isActive != oldValue { activeChanged() }
    }
  }

  /// Master volume, 0...1.
  var volume: Double = 0.5

  var configuration = RainConfiguration.default
  var gustsEnabled = false

  static let fadeDuration: TimeInterval = 0.8

  private static let tickRate: Double = 30
  /// Keeps the layers from clipping when they're all loud at once.
  private static let headroom: Float = 0.7
  private let graph = RainAudioGraph()
  private var lastThunder: URL?

  private var timer: Timer?
  private var thunderWork: DispatchWorkItem?
  private var configObserver: NSObjectProtocol?
  /// Levels currently applied, eased towards the target each tick so
  /// changes never click.
  private var current = SoundMix.silent
  private var fade: Float = 0

  deinit {
    if let configObserver { NotificationCenter.default.removeObserver(configObserver) }
  }

  /// Rolls thunder a little after a lightning flash. Farther strikes arrive
  /// later and sound quieter and duller.
  func playThunder() {
    guard isActive, graph.engine.isRunning, !graph.thunderURLs.isEmpty else { return }
    let distance = Double.random(in: 0...1)
    let candidates =
      graph.thunderURLs.count > 1
      ? graph.thunderURLs.filter { $0 != lastThunder } : graph.thunderURLs
    guard let url = candidates.randomElement() else { return }
    lastThunder = url

    thunderWork?.cancel()
    let work = DispatchWorkItem { [weak self] in
      guard let self, isActive, graph.engine.isRunning,
        let file = try? AVAudioFile(forReading: url)
      else { return }
      graph.thunder.stop()
      if graph.thunder.outputFormat(forBus: 0) != file.processingFormat {
        try? graph.engine.connectNode(
          graph.thunder, to: graph.thunderBus, format: file.processingFormat)
      }
      graph.thunder.volume = Float(1 - 0.6 * distance)
      graph.thunderEQ.bands[0].frequency = Float(8000 - 6500 * distance)
      graph.thunder.scheduleFile(file, at: nil)
      try? graph.thunder.playAudio()
    }
    thunderWork = work
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5 + 4 * distance, execute: work)
  }

  func stop() {
    isActive = false
    finish()
  }

  // MARK: - Engine

  private func startPlaying() {
    guard !graph.engine.isRunning else { return }
    do {
      try graph.engine.start()
    } catch {
      return
    }
    for (player, buffer) in graph.loops {
      player.stop()
      player.scheduleBuffer(buffer, at: nil, options: .loops)
      try? player.playAudio()
    }
  }

  private func activeChanged() {
    guard isActive else { return }
    do {
      try graph.build()
      observeOutputChanges()
    } catch {
      // No usable output device; the rain carries on silently.
      return
    }
    guard !graph.loops.isEmpty else { return }
    startPlaying()
    guard timer == nil else { return }
    timer = Timer.scheduledTimer(withTimeInterval: 1 / Self.tickRate, repeats: true) {
      [weak self] _ in
      MainActor.assumeIsolated { self?.tick() }
    }
  }

  private func tick() {
    let fadeStep = Float(1 / (Self.fadeDuration * Self.tickRate))
    fade = isActive ? min(fade + fadeStep, 1) : max(fade - fadeStep, 0)
    graph.engine.mainMixerNode.outputVolume = fade * fade * Float(volume) * Self.headroom

    let gust = RainGeometry.gustOffset(at: Date.timeIntervalSinceReferenceDate)
    let target = SoundMix(
      configuration: configuration, gustsEnabled: gustsEnabled, gustOffset: gust)
    // Roughly a quarter-second glide.
    let ease: Float = 0.12
    func glide(_ from: Float, _ to: Float) -> Float { from + (to - from) * ease }
    current.light = glide(current.light, target.light)
    current.medium = glide(current.medium, target.medium)
    current.heavy = glide(current.heavy, target.heavy)
    current.patter = glide(current.patter, target.patter)
    current.distant = glide(current.distant, target.distant)
    current.wind = glide(current.wind, target.wind)
    current.brightness = glide(current.brightness, target.brightness)
    current.windCutoff = glide(current.windCutoff, target.windCutoff)
    apply(current)

    if !isActive && fade == 0 { finish() }
  }

  private func apply(_ mix: SoundMix) {
    graph.light.volume = mix.light
    graph.medium.volume = mix.medium
    graph.heavy.volume = mix.heavy
    graph.patter.volume = mix.patter
    graph.distant.volume = mix.distant
    graph.wind.volume = mix.wind
    graph.rainEQ.bands[0].gain = mix.brightness
    graph.windEQ.bands[0].frequency = mix.windCutoff
  }

  /// Stops the engine once silent so it costs nothing while idle.
  private func finish() {
    timer?.invalidate()
    timer = nil
    thunderWork?.cancel()
    thunderWork = nil
    fade = 0
    for (player, _) in graph.loops { player.stop() }
    graph.thunder.stop()
    graph.engine.mainMixerNode.outputVolume = 0
    graph.engine.stop()
  }

  private func observeOutputChanges() {
    guard configObserver == nil else { return }
    configObserver = NotificationCenter.default.addObserver(
      forName: .AVAudioEngineConfigurationChange, object: graph.engine, queue: .main
    ) { [weak self] _ in
      MainActor.assumeIsolated {
        guard let self, self.timer != nil else { return }
        self.startPlaying()
      }
    }
  }
}
