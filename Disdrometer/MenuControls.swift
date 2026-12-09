import SwiftUI

/// Collapsible group with a semibold header, styled like the other labels.
struct MenuSection<Content: View>: View {
  let title: LocalizedStringKey
  @Binding var isExpanded: Bool
  @ViewBuilder let content: Content

  var body: some View {
    DisclosureGroup(isExpanded: $isExpanded) {
      content
        .font(.system(size: 11))
        .padding(.top, 6)
    } label: {
      Text(title)
        .font(.controlLabel)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .onTapGesture { withAnimation { isExpanded.toggle() } }
    }
  }
}

struct Caption: View {
  let text: LocalizedStringKey

  init(_ text: LocalizedStringKey) {
    self.text = text
  }

  var body: some View {
    Text(text)
      .font(.system(size: 10))
      .foregroundStyle(.secondary)
      .fixedSize(horizontal: false, vertical: true)
  }
}

/// Label on the left, small switch flush right, matching LabeledRow.
struct ToggleRow: View {
  let label: LocalizedStringKey
  @Binding var isOn: Bool

  init(_ label: LocalizedStringKey, isOn: Binding<Bool>) {
    self.label = label
    _isOn = isOn
  }

  var body: some View {
    Toggle(isOn: $isOn) {
      Text(label)
        .font(.controlLabel)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    .toggleStyle(.switch)
    .controlSize(.mini)
  }
}

struct LabeledRow<Content: View>: View {
  let label: LocalizedStringKey
  @ViewBuilder let content: Content

  init(_ label: LocalizedStringKey, @ViewBuilder content: () -> Content) {
    self.label = label
    self.content = content()
  }

  var body: some View {
    HStack {
      Text(label)
        .font(.controlLabel)
      Spacer()
      content
    }
  }
}

/// Compact pop-up picker over a CaseIterable enum.
struct MenuPicker<Value: CaseIterable & Identifiable & Hashable>: View
where Value.AllCases: RandomAccessCollection {
  let title: LocalizedStringKey
  @Binding var selection: Value
  let label: KeyPath<Value, LocalizedStringResource>

  init(
    _ title: LocalizedStringKey, selection: Binding<Value>,
    label: KeyPath<Value, LocalizedStringResource>
  ) {
    self.title = title
    _selection = selection
    self.label = label
  }

  var body: some View {
    Picker(title, selection: $selection) {
      ForEach(Value.allCases) { value in
        Text(value[keyPath: label]).tag(value)
      }
    }
    .pickerStyle(.menu)
    .labelsHidden()
    .frame(width: 140)
  }
}

struct ColorSwatches: View {
  @Binding var selection: DropColor

  var body: some View {
    HStack(spacing: 6) {
      ForEach(DropColor.allCases) { color in
        let isSelected = color == selection
        Button {
          selection = color
        } label: {
          Circle()
            .fill(Color(nsColor: color.nsColor))
            .frame(width: 14, height: 14)
            .overlay(
              Circle().strokeBorder(
                isSelected ? Color.accentColor : Color.secondary.opacity(0.4),
                lineWidth: isSelected ? 2 : 1
              )
            )
        }
        .buttonStyle(.plain)
        .help(Text(color.displayName))
        .accessibilityLabel(Text(color.displayName))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
      }
    }
  }
}
