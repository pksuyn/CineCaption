import SwiftUI

/// Button style shared across the app.
struct StudioButtonStyle: ButtonStyle {
    var primary = false
    var tinted = false
    var compact = false
    @Environment(\.isEnabled) private var enabled
    @State private var hovered = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size: compact ? 13 : 15, weight: .semibold))
            .padding(.horizontal, compact ? 10 : 20).padding(.vertical, compact ? 5 : 12)
            .foregroundStyle(
                primary && enabled
                    ? Color.white : enabled ? (tinted ? StudioDesign.brand : Color.primary) : Color.secondary
            )
            .background(
                enabled && primary
                    ? StudioDesign.brand
                    : enabled && tinted ? StudioDesign.brand.opacity(0.10) : StudioDesign.buttonNeutral,
                in: RoundedRectangle(cornerRadius: StudioDesign.controlRadius)
            )
            .overlay(
                RoundedRectangle(cornerRadius: StudioDesign.controlRadius).fill(
                    Color.primary.opacity(enabled ? (configuration.isPressed ? 0.10 : hovered ? 0.05 : 0) : 0))
            )
            .opacity(enabled ? 1 : 0.55).contentShape(RoundedRectangle(cornerRadius: StudioDesign.controlRadius))
            .onHover { hovered = $0 }
    }
}

/// Text field style shared across the app.
struct StudioFieldStyle: TextFieldStyle {
    @Environment(\.isEnabled) private var enabled
    @FocusState private var focused: Bool
    func _body(configuration: TextField<Self._Label>) -> some View {
        configuration.textFieldStyle(.plain).studioText(16).padding(12)
            .background(
                enabled ? StudioDesign.surface : StudioDesign.subtle,
                in: RoundedRectangle(cornerRadius: StudioDesign.controlRadius)
            )
            .foregroundStyle(enabled ? Color.primary : Color.secondary)
            .overlay(
                RoundedRectangle(cornerRadius: StudioDesign.controlRadius).strokeBorder(
                    focused && enabled ? StudioDesign.brand : StudioDesign.border, lineWidth: focused && enabled ? 2 : 1
                ).allowsHitTesting(false)
            )
            .focused($focused)
    }
}

extension View {
    // Keep the same reading rhythm in labels, descriptions, and editable text.
    func studioText(_ size: CGFloat) -> some View {
        self.font(.system(size: size)).lineSpacing(size >= 20 ? 6 : size >= 15 ? 6 : 5)
    }

    func studioToolbarControl(primary: Bool = false) -> some View {
        self.font(.system(size: 14, weight: .semibold)).padding(.horizontal, 14).frame(height: 36)
            .foregroundStyle(primary ? Color.white : Color.primary)
            .background(
                primary ? StudioDesign.brand : StudioDesign.buttonNeutral,
                in: RoundedRectangle(cornerRadius: StudioDesign.controlRadius)
            )
            .contentShape(RoundedRectangle(cornerRadius: StudioDesign.controlRadius))
    }
    func studioPage() -> some View {
        self.frame(maxWidth: StudioDesign.pageWidth, alignment: .leading)
            .padding(StudioDesign.pageInset).frame(maxWidth: .infinity, alignment: .center)
    }
    func studioCard() -> some View {
        self.padding(StudioDesign.pageInset).frame(maxWidth: .infinity, alignment: .leading)
            .background(StudioDesign.surface, in: RoundedRectangle(cornerRadius: StudioDesign.cardRadius))
            .overlay(RoundedRectangle(cornerRadius: StudioDesign.cardRadius).stroke(StudioDesign.border.opacity(0.5)))
    }
}
