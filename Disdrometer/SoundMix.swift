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
    patter =
      configuration.splashesEnabled
      ? min((0.04 + 0.08 * heaviness) * configuration.dropStyle.patterLevel, 0.16) : 0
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
