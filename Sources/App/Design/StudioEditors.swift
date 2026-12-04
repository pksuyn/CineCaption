import SwiftUI
import AppKit

/// Multi-line editor for a caption's Korean translation.
struct SubtitleTranslationEditor: View {
    @Binding var text: String
    @FocusState private var focused: Bool
    var body: some View {
        TextEditor(text: $text).studioText(20).scrollContentBackground(.hidden)
            .focused($focused).padding(.horizontal, 7).padding(.vertical, 12).frame(height: 160)
            .background(StudioDesign.surface, in: RoundedRectangle(cornerRadius: StudioDesign.controlRadius))
            .overlay(
                RoundedRectangle(cornerRadius: StudioDesign.controlRadius).strokeBorder(
                    focused ? StudioDesign.brand : StudioDesign.border, lineWidth: focused ? 2 : 1
                ).allowsHitTesting(false))
    }
}

/// Multi-line editor for edit requests.
struct RequestTextEditor: View {
    @Binding var text: String
    var placeholder: String
    var height: CGFloat = 100
    @FocusState private var focused: Bool
    var body: some View {
        TextEditor(text: $text).studioText(16).scrollContentBackground(.hidden)
            .focused($focused).padding(.horizontal, 7).padding(.vertical, 10)
            .frame(height: height)
            .overlay(alignment: .topLeading) {
                if text.isEmpty {
                    Text(placeholder).studioText(16).foregroundStyle(.tertiary)
                        .padding(.horizontal, 12).padding(.vertical, 10).allowsHitTesting(false)
                }
            }
            .background(StudioDesign.surface, in: RoundedRectangle(cornerRadius: StudioDesign.controlRadius))
            .overlay(
                RoundedRectangle(cornerRadius: StudioDesign.controlRadius)
                    .strokeBorder(focused ? StudioDesign.brand : StudioDesign.border, lineWidth: focused ? 2 : 1)
                    .allowsHitTesting(false))
    }
}

/// Multi-line text editor with the app's line spacing and padding.
struct StudioTextEditor: View {
    @Binding var text: String
    @FocusState private var focused: Bool
    var body: some View {
        TextEditor(text: $text).studioText(16).scrollContentBackground(.hidden)
            .focused($focused).padding(10).frame(height: 140)
            .background(StudioDesign.surface, in: RoundedRectangle(cornerRadius: StudioDesign.controlRadius))
            .overlay(
                RoundedRectangle(cornerRadius: StudioDesign.controlRadius)
                    .strokeBorder(focused ? StudioDesign.brand : StudioDesign.border, lineWidth: focused ? 2 : 1)
                    .allowsHitTesting(false))
    }
}
