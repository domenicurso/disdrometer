import SwiftUI

/// Keeps controls at their natural height while the visible region opens and closes.
struct SectionRevealLayout: Layout {
  var progress: CGFloat

  var animatableData: CGFloat {
    get { progress }
    set { progress = newValue }
  }

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let size =
      subviews.first?.sizeThatFits(
        ProposedViewSize(width: proposal.width, height: nil)) ?? .zero
    return CGSize(width: size.width, height: size.height * min(1, max(0, progress)))
  }

  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
  ) {
    subviews.first?.place(
      at: bounds.origin, anchor: .topLeading,
      proposal: ProposedViewSize(width: bounds.width, height: nil))
  }
}

struct MenuSection<Content: View>: View {
  let title: LocalizedStringKey
  @Binding var isExpanded: Bool
  @ViewBuilder let content: Content
  @State private var expanded = false
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  init(
    title: LocalizedStringKey, isExpanded: Binding<Bool>, @ViewBuilder content: () -> Content
  ) {
    self.title = title
    _isExpanded = isExpanded
    _expanded = State(initialValue: isExpanded.wrappedValue)
    self.content = content()
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Button {
        expanded.toggle()
        isExpanded = expanded
      } label: {
        HStack(spacing: 5) {
          Image(systemName: "chevron.right")
            .rotationEffect(.degrees(expanded ? 90 : 0))
            .accessibilityHidden(true)
          Text(title)
          Spacer()
        }
        .font(.controlLabel)
        .contentShape(Rectangle())
        .padding(.vertical, 3)
      }
      .buttonStyle(.plain)
      .accessibilityValue(expanded ? Text("Expanded") : Text("Collapsed"))
      SectionRevealLayout(progress: expanded ? 1 : 0) {
        content.font(.system(size: 11)).padding(.top, 6)
      }
      .clipped()
      .allowsHitTesting(expanded)
      .accessibilityHidden(!expanded)
    }
    .animation(reduceMotion ? nil : .easeInOut(duration: 0.22), value: expanded)
  }
}
