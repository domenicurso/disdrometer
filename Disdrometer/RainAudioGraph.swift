import AVFoundation

/// Uses one explicit stereo format through EQ nodes; mixers convert each recording at their inputs.
final class RainAudioGraph {
  let engine = AVAudioEngine()
  let light = AVAudioPlayerNode()
  let medium = AVAudioPlayerNode()
  let heavy = AVAudioPlayerNode()
  let patter = AVAudioPlayerNode()
  let distant = AVAudioPlayerNode()
  let wind = AVAudioPlayerNode()
  private let distantBus = AVAudioMixerNode()
  private let windBus = AVAudioMixerNode()
  let thunder = AVAudioPlayerNode()
  private let rainBus = AVAudioMixerNode()
  /// Lets each thunder clip connect in its own format while running.
  let thunderBus = AVAudioMixerNode()
  let muffleEQ = AVAudioUnitEQ(numberOfBands: 1)
  private let ambienceBus = AVAudioMixerNode()
  let rainEQ = AVAudioUnitEQ(numberOfBands: 1)
  private let distantEQ = AVAudioUnitEQ(numberOfBands: 1)
  let windEQ = AVAudioUnitEQ(numberOfBands: 1)
  let thunderEQ = AVAudioUnitEQ(numberOfBands: 1)

  /// Player and loop buffer for each looping layer that has a recording.
  private(set) var loops: [(player: AVAudioPlayerNode, buffer: AVAudioPCMBuffer)] = []
  private(set) var thunderURLs: [URL] = []
  private var isBuilt = false
  func build() throws {
    guard !isBuilt else { return }
    loops = []

    configureFilters()
    try connectGraph()
    try loadRecordings()
    engine.mainMixerNode.outputVolume = 0
    isBuilt = true
  }

  private func configureFilters() {
    muffleEQ.bands[0].filterType = .lowPass
    muffleEQ.bands[0].frequency = 18000
    muffleEQ.bands[0].bypass = false
    let shelf = rainEQ.bands[0]
    shelf.filterType = .highShelf
    shelf.frequency = 4000
    shelf.bypass = false
    for (eq, cutoff) in [(distantEQ, 700), (windEQ, 2000), (thunderEQ, 8000)]
      as [(AVAudioUnitEQ, Float)]
    {
      let band = eq.bands[0]
      band.filterType = .lowPass
      band.frequency = cutoff
      band.bypass = false
    }

  }

  private func connectGraph() throws {
    let nodes: [AVAudioNode] = [
      light, medium, heavy, patter, distant, wind, thunder, distantBus, windBus, rainBus,
      thunderBus, ambienceBus, muffleEQ, rainEQ, distantEQ, windEQ, thunderEQ,
    ]
    for node in nodes where node.engine == nil {
      engine.attach(node)
    }

    let mixer = ambienceBus
    let output = engine.outputNode.inputFormat(forBus: 0)
    guard let format = AVAudioFormat(standardFormatWithSampleRate: output.sampleRate, channels: 2)
    else {
      throw CocoaError(.coderInvalidValue)
    }
    try engine.connectNode(ambienceBus, to: muffleEQ, format: format)
    try engine.connectNode(muffleEQ, to: engine.mainMixerNode, format: format)
    try engine.connectNode(rainBus, to: rainEQ, format: format)
    try engine.connectNode(rainEQ, to: mixer, format: format)
    try engine.connectNode(distantEQ, to: mixer, format: format)
    try engine.connectNode(windEQ, to: mixer, format: format)
    try engine.connectNode(thunderEQ, to: mixer, format: format)
    try engine.connectNode(thunderBus, to: thunderEQ, format: format)
    try engine.connectNode(thunder, to: thunderBus, format: format)

    try engine.connectNode(distantBus, to: distantEQ, format: format)
    try engine.connectNode(windBus, to: windEQ, format: format)

  }

  private func add(
    _ player: AVAudioPlayerNode, _ buffer: AVAudioPCMBuffer, to destination: AVAudioNode
  ) throws {
    try engine.connectNode(player, to: destination, format: buffer.format)
    loops.append((player, buffer))
  }

  private func loadRecordings() throws {
    // Missing rain beds borrow the nearest one, offset so the copies don't
    // play in step.
    let beds = [light, medium, heavy]
    let bedBuffers = [SoundFile.rainLight, .rainMedium, .rainHeavy].map {
      try? RainSound.loopBuffer($0.url)
    }
    for (index, player) in beds.enumerated() {
      let nearest = [index, index - 1, index + 1, index - 2, index + 2]
        .first { bedBuffers.indices.contains($0) && bedBuffers[$0] != nil }
      guard let nearest, let buffer = bedBuffers[nearest] else { continue }
      try add(player, nearest == index ? buffer : RainSound.rotated(buffer), to: rainBus)
    }
    // The distant wash is the heaviest bed, muffled and half a loop out of step.
    if let bed = bedBuffers.reversed().compactMap({ $0 }).first {
      try add(distant, RainSound.rotated(bed), to: distantBus)
    }
    if let buffer = try? RainSound.loopBuffer(SoundFile.patter.url) {
      try add(patter, buffer, to: rainBus)
    }
    if let buffer = try? RainSound.loopBuffer(SoundFile.wind.url) {
      try add(wind, buffer, to: windBus)
    }
    thunderURLs = SoundFile.thunderURLs

  }
}
