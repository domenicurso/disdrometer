import SwiftUI

struct SliderControl: View {
  let label: LocalizedStringKey
  @Binding var value: Double
  let range: ClosedRange<Double>
  /// Spreads the low end of the range across more of the track.
  var logarithmic = false
  let format: (Double) -> Text

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack {
        Text(label)
          .font(.controlLabel)
        Spacer()
        format(value)
          .font(.system(size: 11, design: .monospaced))
          .foregroundStyle(.secondary)
          .frame(minWidth: 70, alignment: .trailing)
      }
      Slider(value: trackValue, in: trackRange)
        .accessibilityLabel(Text(label))
        .accessibilityValue(format(value))
    }
  }

  private var trackRange: ClosedRange<Double> {
    logarithmic ? log(range.lowerBound)...log(range.upperBound) : range
  }

  private var trackValue: Binding<Double> {
    guard logarithmic else { return $value }
    return Binding(
      get: { log(value) },
      set: { value = range.clamp(exp($0)) }
    )
  }
}
