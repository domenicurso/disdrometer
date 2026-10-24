//
//  RainSound.swift
//  Disdrometer
//
//  Ambience built from bundled recordings that follows the visual effects:
//  light, medium and heavy rain crossfade with intensity, fall speed adds
//  brightness, splashes bring close-up drops, depth layers add a muffled
//  distant wash, wind follows the angle and gusts, and each lightning flash
//  is followed by a roll of thunder from a random distance.
//
//  Recordings live in Disdrometer/Sounds. Any clip will do: each is made to
//  loop seamlessly by crossfading its end into its start when loaded.
//
//  Created by Dylan Fraser on 10/21/26.
//

import AVFoundation

/// Target levels for each part of the soundscape. Pure, so it can be tested.
struct SoundMix: Equatable {
  /// Linear gains, 0...1. The three rain beds crossfade at equal power.
  var light: Float
  var medium: Float
  var heavy: Float
  var patter: Float
  var distant: Float
  var wind: Float
  /// High-shelf gain on the rain in dB. Faster rain sounds crisper.
  var brightness: Float
  /// Low-pass cutoff on the wind in Hz. Stronger wind sounds harsher.
  var windCutoff: Float

  init(configuration: RainConfiguration, gustsEnabled: Bool, gustOffset: CGFloat) {
    let intensity = RainConfiguration.intensityRange
    let speed = RainConfiguration.fallSpeedRange
    // Intensity spans a 20× range, so judge it on a log scale like the slider.
    let logIntensity: Double = log(intensity.clamp(configuration.intensity) / intensity.lowerBound)
    let logSpan: Double = log(intensity.upperBound / intensity.lowerBound)
    let heaviness = Float(logIntensity / logSpan)
    let speedOffset: Double = speed.clamp(configuration.fallSpeed) - speed.lowerBound
    let pace = Float(speedOffset / (speed.upperBound - speed.lowerBound))

    // Light → medium over the first half, medium → heavy over the second.
    let level = 0.55 + 0.45 * heaviness
    let position = heaviness * 2
    let first = min(position, 1) * .pi / 2
    let second = max(position - 1, 0) * .pi / 2
    light = cos(first) * level
    medium = (position <= 1 ? sin(first) : cos(second)) * level
    heavy = sin(second) * level

    brightness = -5 + 8 * pace
    patter = configuration.splashesEnabled ? min((0.3 + 0.5 * heaviness) * configuration.dropStyle.patterLevel, 1) : 0
    distant = configuration.depthEnabled ? 0.35 + 0.3 * heaviness : 0

    let maxAngle = CGFloat(RainConfiguration.angleRange.upperBound) + RainGeometry.gustAmplitude
    let angle = CGFloat(configuration.angleDegrees) + (gustsEnabled ? gustOffset : 0)
    let strength = Float(min(abs(angle) / maxAngle, 1))
    // Gusts swell audibly even when the rain falls straight down.
    let swell = gustsEnabled ? Float(abs(gustOffset) / RainGeometry.gustAmplitude) * 0.3 : 0
    wind = min(0.7 * strength + swell, 1)
    windCutoff = 800 + 5000 * min(strength + swell, 1)
  }

  static let silent = SoundMix()

  private init() {
    light = 0
    medium = 0
    heavy = 0
    patter = 0
    distant = 0
    wind = 0
    brightness = 0
    windCutoff = 800
  }
}

extension DropStyle {
  /// How prominent close-up drops are relative to the rain bed.
  fileprivate var patterLevel: Float {
    switch self {
    case .fineMist: 0.3
    case .softBlur: 0.7
    case .longStreaks, .crispDrops: 1
    case .heavyDrops: 1.3
    }
  }
}

/// Bundled recordings, by file name without extension.
enum SoundFile: String, CaseIterable {
  case rainLight = "rain-light"
  case rainMedium = "rain-medium"
  case rainHeavy = "rain-heavy"
  /// Close-up drops on a surface, for splashes.
  case patter = "rain-patter"
  case wind = "wind"

  /// Thunder clips are any files named `thunder…`.
  static let thunderPrefix = "thunder"
  static let extensions = ["m4a", "caf", "wav", "aiff", "aif", "mp3"]

  var url: URL? {
    Self.extensions.lazy.compactMap { Bundle.main.url(forResource: rawValue, withExtension: $0) }.first
  }

  static var thunderURLs: [URL] {
    extensions
      .flatMap { Bundle.main.urls(forResourcesWithExtension: $0, subdirectory: nil) ?? [] }
      .filter { $0.lastPathComponent.lowercased().hasPrefix(thunderPrefix) }
  }

  /// Sound needs at least one rain bed.
  static var isAvailable: Bool {
    [rainLight, rainMedium, rainHeavy].contains { $0.url != nil }
  }
}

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
  /// Seconds of each clip's end blended into its start to hide the seam.
  private static let loopCrossfade: TimeInterval = 2

  private let engine = AVAudioEngine()
  private let light = AVAudioPlayerNode()
  private let medium = AVAudioPlayerNode()
  private let heavy = AVAudioPlayerNode()
  private let patter = AVAudioPlayerNode()
  private let distant = AVAudioPlayerNode()
  private let wind = AVAudioPlayerNode()
  private let thunder = AVAudioPlayerNode()
  private let rainBus = AVAudioMixerNode()
  /// Lets each thunder clip connect in its own format while running.
  private let thunderBus = AVAudioMixerNode()
  private let rainEQ = AVAudioUnitEQ(numberOfBands: 1)
  private let distantEQ = AVAudioUnitEQ(numberOfBands: 1)
  private let windEQ = AVAudioUnitEQ(numberOfBands: 1)
  private let thunderEQ = AVAudioUnitEQ(numberOfBands: 1)

  /// Player and loop buffer for each looping layer that has a recording.
  private var loops: [(player: AVAudioPlayerNode, buffer: AVAudioPCMBuffer)] = []
  private var thunderURLs: [URL] = []
  private var lastThunder: URL?
  private var isBuilt = false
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
    guard isActive, engine.isRunning, !thunderURLs.isEmpty else { return }
    let distance = Double.random(in: 0...1)
    let candidates = thunderURLs.count > 1 ? thunderURLs.filter { $0 != lastThunder } : thunderURLs
    guard let url = candidates.randomElement() else { return }
    lastThunder = url

    thunderWork?.cancel()
    let work = DispatchWorkItem { [weak self] in
      guard let self, isActive, engine.isRunning,
            let file = try? AVAudioFile(forReading: url)
      else { return }
      thunder.stop()
      if thunder.outputFormat(forBus: 0) != file.processingFormat {
        try? engine.connectNode(thunder, to: thunderBus, format: file.processingFormat)
      }
      thunder.volume = Float(1 - 0.6 * distance)
      thunderEQ.bands[0].frequency = Float(8000 - 6500 * distance)
      thunder.scheduleFile(file, at: nil)
      try? thunder.playAudio()
    }
    thunderWork = work
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5 + 4 * distance, execute: work)
  }

  func stop() {
    isActive = false
    finish()
  }

  // MARK: - Engine

  private func build() throws {
    guard !isBuilt else { return }
    loops = []

    let shelf = rainEQ.bands[0]
    shelf.filterType = .highShelf
    shelf.frequency = 4000
    shelf.bypass = false
    for (eq, cutoff) in [(distantEQ, 700), (windEQ, 2000), (thunderEQ, 8000)] as [(AVAudioUnitEQ, Float)] {
      let band = eq.bands[0]
      band.filterType = .lowPass
      band.frequency = cutoff
      band.bypass = false
    }

    let nodes: [AVAudioNode] = [light, medium, heavy, patter, distant, wind, thunder, rainBus, thunderBus, rainEQ, distantEQ, windEQ, thunderEQ]
    for node in nodes where node.engine == nil {
      engine.attach(node)
    }

    let mixer = engine.mainMixerNode
    try engine.connectNode(rainBus, to: rainEQ, format: nil)
    try engine.connectNode(rainEQ, to: mixer, format: nil)
    try engine.connectNode(distantEQ, to: mixer, format: nil)
    try engine.connectNode(windEQ, to: mixer, format: nil)
    try engine.connectNode(thunderEQ, to: mixer, format: nil)
    try engine.connectNode(thunderBus, to: thunderEQ, format: nil)
    try engine.connectNode(thunder, to: thunderBus, format: nil)

    // Missing rain beds borrow the nearest one, offset so the copies don't
    // play in step.
    let beds = [light, medium, heavy]
    let bedBuffers = [SoundFile.rainLight, .rainMedium, .rainHeavy].map { try? Self.loopBuffer($0.url) }
    for (index, player) in beds.enumerated() {
      let nearest = [index, index - 1, index + 1, index - 2, index + 2]
        .first { bedBuffers.indices.contains($0) && bedBuffers[$0] != nil }
      guard let nearest, let buffer = bedBuffers[nearest] else { continue }
      try add(player, nearest == index ? buffer : Self.rotated(buffer), to: rainBus)
    }
    // The distant wash is the heaviest bed, muffled and half a loop out of step.
    if let bed = bedBuffers.reversed().compactMap({ $0 }).first {
      try add(distant, Self.rotated(bed), to: distantEQ)
    }
    if let buffer = try? Self.loopBuffer(SoundFile.patter.url) {
      try add(patter, buffer, to: rainBus)
    }
    if let buffer = try? Self.loopBuffer(SoundFile.wind.url) {
      try add(wind, buffer, to: windEQ)
    }
    thunderURLs = SoundFile.thunderURLs

    mixer.outputVolume = 0
    apply(.silent)
    isBuilt = true

    // The engine stops itself when the output device changes.
    configObserver = NotificationCenter.default.addObserver(
      forName: .AVAudioEngineConfigurationChange,
      object: engine,
      queue: .main
    ) { [weak self] _ in
      MainActor.assumeIsolated {
        guard let self, self.timer != nil else { return }
        self.startPlaying()
      }
    }
  }

  private func add(_ player: AVAudioPlayerNode, _ buffer: AVAudioPCMBuffer, to destination: AVAudioNode) throws {
    try engine.connectNode(player, to: destination, format: buffer.format)
    loops.append((player, buffer))
  }

  private func startPlaying() {
    guard !engine.isRunning else { return }
    do {
      try engine.start()
    } catch {
      return
    }
    for (player, buffer) in loops {
      player.stop()
      player.scheduleBuffer(buffer, at: nil, options: .loops)
      try? player.playAudio()
    }
  }

  private func activeChanged() {
    guard isActive else { return }
    do {
      try build()
    } catch {
      // No usable output device; the rain carries on silently.
      return
    }
    guard !loops.isEmpty else { return }
    startPlaying()
    guard timer == nil else { return }
    timer = Timer.scheduledTimer(withTimeInterval: 1 / Self.tickRate, repeats: true) { [weak self] _ in
      MainActor.assumeIsolated { self?.tick() }
    }
  }

  private func tick() {
    let fadeStep = Float(1 / (Self.fadeDuration * Self.tickRate))
    fade = isActive ? min(fade + fadeStep, 1) : max(fade - fadeStep, 0)
    engine.mainMixerNode.outputVolume = fade * fade * Float(volume) * Self.headroom

    let gust = RainGeometry.gustOffset(at: Date.timeIntervalSinceReferenceDate)
    let target = SoundMix(configuration: configuration, gustsEnabled: gustsEnabled, gustOffset: gust)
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
    light.volume = mix.light
    medium.volume = mix.medium
    heavy.volume = mix.heavy
    patter.volume = mix.patter
    distant.volume = mix.distant
    wind.volume = mix.wind
    rainEQ.bands[0].gain = mix.brightness
    windEQ.bands[0].frequency = mix.windCutoff
  }

  /// Stops the engine once silent so it costs nothing while idle.
  private func finish() {
    timer?.invalidate()
    timer = nil
    thunderWork?.cancel()
    thunderWork = nil
    fade = 0
    guard isBuilt else { return }
    for (player, _) in loops { player.stop() }
    thunder.stop()
    engine.mainMixerNode.outputVolume = 0
    engine.stop()
  }

  // MARK: - Loops

  /// Reads a clip and blends its last couple of seconds into its start, so
  /// playing it on repeat has no audible seam.
  static func loopBuffer(_ url: URL?) throws -> AVAudioPCMBuffer {
    guard let url else { throw CocoaError(.fileNoSuchFile) }
    let file = try AVAudioFile(forReading: url)
    let frames = AVAudioFrameCount(file.length)
    guard let source = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: frames) else {
      throw CocoaError(.fileReadCorruptFile)
    }
    try file.read(into: source)
    return try seamlessLoop(source, crossfade: AVAudioFrameCount(loopCrossfade * file.processingFormat.sampleRate))
  }

  /// Returns `source` shortened by the crossfade length, with its tail
  /// faded out over its head at equal power.
  static func seamlessLoop(_ source: AVAudioPCMBuffer, crossfade: AVAudioFrameCount) throws -> AVAudioPCMBuffer {
    let total = Int(source.frameLength)
    let overlap = min(Int(crossfade), total / 4)
    let length = total - overlap
    guard length > 0,
          let input = source.floatChannelData,
          let loop = AVAudioPCMBuffer(pcmFormat: source.format, frameCapacity: AVAudioFrameCount(length)),
          let output = loop.floatChannelData
    else { throw CocoaError(.fileReadCorruptFile) }
    loop.frameLength = AVAudioFrameCount(length)

    for channel in 0..<Int(source.format.channelCount) {
      let from = input[channel]
      let to = output[channel]
      for frame in 0..<overlap {
        let t = Float(frame) / Float(overlap)
        to[frame] = from[frame] * sqrt(t) + from[length + frame] * sqrt(1 - t)
      }
      for frame in overlap..<length {
        to[frame] = from[frame]
      }
    }
    return loop
  }

  /// A copy of a loop starting halfway through.
  static func rotated(_ source: AVAudioPCMBuffer) throws -> AVAudioPCMBuffer {
    let length = Int(source.frameLength)
    guard let input = source.floatChannelData,
          let copy = AVAudioPCMBuffer(pcmFormat: source.format, frameCapacity: source.frameLength),
          let output = copy.floatChannelData
    else { throw CocoaError(.fileReadCorruptFile) }
    copy.frameLength = source.frameLength
    let shift = length / 2
    for channel in 0..<Int(source.format.channelCount) {
      for frame in 0..<length {
        output[channel][frame] = input[channel][(frame + shift) % length]
      }
    }
    return copy
  }
}
