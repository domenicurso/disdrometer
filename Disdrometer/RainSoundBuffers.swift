import AVFoundation

extension RainSound {
  private static let loopCrossfade: TimeInterval = 2

  /// Reads a clip and blends its last couple of seconds into its start, so
  /// playing it on repeat has no audible seam.
  static func loopBuffer(_ url: URL?) throws -> AVAudioPCMBuffer {
    guard let url else { throw CocoaError(.fileNoSuchFile) }
    let file = try AVAudioFile(forReading: url)
    let frames = AVAudioFrameCount(file.length)
    guard let source = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: frames)
    else {
      throw CocoaError(.fileReadCorruptFile)
    }
    try file.read(into: source)
    return try seamlessLoop(
      source, crossfade: AVAudioFrameCount(loopCrossfade * file.processingFormat.sampleRate))
  }

  /// Returns `source` shortened by the crossfade length, with its tail
  /// faded out over its head at equal power.
  static func seamlessLoop(_ source: AVAudioPCMBuffer, crossfade: AVAudioFrameCount) throws
    -> AVAudioPCMBuffer
  {
    let total = Int(source.frameLength)
    let overlap = min(Int(crossfade), total / 4)
    let length = total - overlap
    guard length > 0,
      let input = source.floatChannelData,
      let loop = AVAudioPCMBuffer(
        pcmFormat: source.format, frameCapacity: AVAudioFrameCount(length)),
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
    Self.extensions.lazy.compactMap { Bundle.main.url(forResource: rawValue, withExtension: $0) }
      .first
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
