import AVFoundation
import Testing

@testable import Disdrometer

@Suite("Rain audio output")
struct RainAudioGraphTests {
  @Test("The bundled graph starts and renders audible samples")
  func rendersRain() throws {
    let graph = RainAudioGraph()
    try graph.build()
    #expect(!graph.loops.isEmpty)
    let format = graph.engine.mainMixerNode.outputFormat(forBus: 0)
    try graph.engine.enableManualRenderingMode(.offline, format: format, maximumFrameCount: 4096)
    defer { graph.engine.stop() }
    graph.engine.mainMixerNode.outputVolume = 1
    graph.heavy.volume = 1
    try graph.engine.start()
    for (player, buffer) in graph.loops {
      player.scheduleBuffer(buffer, at: nil, options: .loops)
      try player.playAudio()
    }
    let output = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 4096))
    var peak: Float = 0
    for _ in 0..<8 {
      let status = try graph.engine.renderOffline(4096, to: output)
      #expect(status == .success)
      let channels = try #require(output.floatChannelData)
      for frame in 0..<Int(output.frameLength) { peak = max(peak, abs(channels[0][frame])) }
    }
    #expect(peak > 0.001)
  }
}
