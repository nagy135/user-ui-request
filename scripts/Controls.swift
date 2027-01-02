import SwiftUI

extension Color {
    static let pine = Color(nsColor: NSColor(name: nil) { appearance in
        if appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua {
            return NSColor(srgbRed: 0.43, green: 0.88, blue: 0.76, alpha: 1)
        }
        return NSColor(srgbRed: 0.035, green: 0.4, blue: 0.36, alpha: 1)
    })
}

private struct ControlSurface: ViewModifier {
    var selected = false
    var highlighted = false
    var focused = false

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        content
            .background(Color.pine.opacity((selected ? 0.10 : 0) + (highlighted ? 0.07 : 0)), in: shape)
            .background(Color(nsColor: .controlBackgroundColor), in: shape)
            .overlay {
                shape.strokeBorder(focused || selected || highlighted
                    ? Color.pine : Color.primary.opacity(0.16), lineWidth: focused ? 2 : 1)
                    .allowsHitTesting(false)
            }
            .contentShape(shape)
            .focusEffectDisabled()
    }
}

extension View {
    func controlSurface(focused: Bool) -> some View {
        modifier(ControlSurface(focused: focused))
    }

    func clickableSurface(focused: Bool) -> some View {
        modifier(ClickableSurface(focused: focused))
    }
}

// For clickable controls that are not buttons with one of the styles below.
private struct ClickableSurface: ViewModifier {
    let focused: Bool
    @State private var hovered = false

    func body(content: Content) -> some View {
        content
            .modifier(ControlSurface(highlighted: hovered, focused: focused))
            .onHover { hovered = $0 }
            .pointerStyle(.link)
    }
}

struct LinkStyle: ButtonStyle {
    @State private var hovered = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .underline(hovered)
            .foregroundStyle(Color.pine)
            .opacity(configuration.isPressed ? 0.65 : 1)
            .contentShape(Rectangle())
            .onHover { hovered = $0 }
            .pointerStyle(.link)
    }
}

struct ChoiceStyle: PrimitiveButtonStyle {
    var selected = false
    let focused: Bool

    func makeBody(configuration: Configuration) -> some View {
        Button(configuration)
            .buttonStyle(ChoiceAppearance(selected: selected, focused: focused))
            .keyboardFocusable(configuration)
    }
}

struct QuickStyle: PrimitiveButtonStyle {
    let primary: Bool
    let focused: Bool

    func makeBody(configuration: Configuration) -> some View {
        Button(configuration)
            .buttonStyle(ActionStyle(primary: primary, ringed: focused))
            .keyboardFocusable(configuration)
    }
}

private extension View {
    // Include answers in the Tab order even when macOS Keyboard Navigation is off.
    func keyboardFocusable(_ configuration: PrimitiveButtonStyleConfiguration) -> some View {
        focusable(interactions: .edit)
            .focusEffectDisabled()
            .onKeyPress(.space, phases: .down) { _ in
                configuration.trigger()
                return .handled
            }
    }
}

private struct ChoiceAppearance: ButtonStyle {
    let selected: Bool
    let focused: Bool
    @State private var hovered = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 12).padding(.vertical, 9)
            .frame(maxWidth: .infinity, minHeight: 38, alignment: .leading)
            .modifier(ControlSurface(selected: selected, highlighted: hovered, focused: focused))
            .opacity(configuration.isPressed ? 0.65 : 1)
            .onHover { hovered = $0 }
            .pointerStyle(.link)
    }
}

struct ActionStyle: ButtonStyle {
    var primary = false
    var ringed = false
    @Environment(\.isEnabled) private var enabled
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isFocused) private var focused
    @State private var hovered = false

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        let ink = scheme == .dark ? Color.black : Color.white
        configuration.label
            .fontWeight(.semibold)
            .lineLimit(1)
            .padding(.horizontal, 15).frame(height: 36)
            .foregroundStyle(primary ? ink : Color.primary)
            .background(primary ? Color.pine : Color.primary.opacity(0.07), in: shape)
            .overlay(shape.fill(Color.primary.opacity(hovered && enabled ? 0.12 : 0)))
            .overlay(shape.inset(by: -3).stroke(focused || ringed ? Color.pine : .clear, lineWidth: 2))
            .opacity(!enabled ? 0.45 : configuration.isPressed ? 0.7 : 1)
            .contentShape(shape)
            .onHover { hovered = $0 }
            .pointerStyle(enabled ? .link : nil)
    }
}

// Sits on top of an image, so it brings its own background.
struct CornerStyle: ButtonStyle {
    @State private var hovered = false

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)
        configuration.label
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(Color.pine)
            .frame(width: 26, height: 26)
            .background(Color(nsColor: .controlBackgroundColor), in: shape)
            .overlay(shape.strokeBorder(hovered ? Color.pine : Color.primary.opacity(0.16)))
            .opacity(configuration.isPressed ? 0.65 : 1)
            .contentShape(shape)
            .onHover { hovered = $0 }
            .pointerStyle(.link)
    }
}

struct ChoiceMark: View {
    let multiple: Bool
    let selected: Bool

    var body: some View {
        Image(systemName: multiple
              ? (selected ? "checkmark.square.fill" : "square")
              : (selected ? "circle.inset.filled" : "circle"))
            .font(.system(size: 16, weight: .medium))
            .foregroundStyle(selected ? Color.pine : .secondary)
            .accessibilityHidden(true)
    }
}
