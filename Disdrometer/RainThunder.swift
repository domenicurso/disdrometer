import AVFoundation

struct ThunderTiming {
  private var nextStrike: Date?

  mutating func isDue(active: Bool, now: Date) -> Bool {
    guard active else {
      nextStrike = nil
      return false
    }
    guard let nextStrike else {
      self.nextStrike = now.addingTimeInterval(3)
      return false
    }
    return now >= nextStrike
  }

  mutating func didStrike(now: Date, interval: TimeInterval) {
    nextStrike = now.addingTimeInterval(interval)
  }
}

final class RainThunder {
  private let graph: RainAudioGraph
  private var timing = ThunderTiming()
  private var lastURL: URL?
  private var pending: DispatchWorkItem?

  init(graph: RainAudioGraph) { self.graph = graph }

  func update(active: Bool) {
    if timing.isDue(active: active, now: Date()) { play() }
    if !active { pending?.cancel() }
  }

  func play() {
    guard graph.engine.isRunning else { return }
    let candidates =
      graph.thunderURLs.count > 1 ? graph.thunderURLs.filter { $0 != lastURL } : graph.thunderURLs
    guard let url = candidates.randomElement() else { return }
    lastURL = url
    timing.didStrike(now: Date(), interval: Double.random(in: 12...30))
    let distance = Double.random(in: 0...1)
    pending?.cancel()
    let work = DispatchWorkItem { [weak self] in
      guard let self, graph.engine.isRunning else { return }
      do {
        let file = try AVAudioFile(forReading: url)
        graph.thunder.stop()
        if graph.thunder.outputFormat(forBus: 0) != file.processingFormat {
          try graph.engine.connectNode(
            graph.thunder, to: graph.thunderBus, format: file.processingFormat)
        }
        graph.thunder.volume = Float(1 - 0.6 * distance)
        graph.thunderEQ.bands[0].frequency = Float(8000 - 6500 * distance)
        graph.thunder.scheduleFile(file, at: nil)
        try graph.thunder.playAudio()
      } catch {
        NSLog("Thunder playback failed: %@", error.localizedDescription)
      }
    }
    pending = work
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5 + 4 * distance, execute: work)
  }
}
