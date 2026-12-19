import SwiftUI

/// The system field owns Return, the input session and selection. In
/// particular there is no UIKit delegate synchronously resigning focus or
/// reading the keyboard's marked/selected range inside the Return callback.
struct NativeAddressField: View {
    let model: MiniBrowserModel
    let focus: FocusState<Bool>.Binding
    let ink: Color
    let caret: Color
    let onSubmit: () -> Void
    @State private var completing = false

    private var draft: Binding<String> {
        Binding(get: { model.addressText }, set: { next in
            completing = next.count > model.addressText.count && next.hasPrefix(model.addressText)
                || (!next.isEmpty && model.addressText == model.pageURL?.absoluteString)
            model.editAddress(next)
        })
    }

    var body: some View {
        Group {
            if #available(iOS 18.0, *) {
                SelectableAddress(text: draft, focus: focus)
            } else {
                TextField("browser.search_placeholder", text: draft)
                    .focused(focus)
            }
        }
        .font(.body)
        .foregroundStyle(ink)
        .tint(caret)
        .keyboardType(.webSearch)
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
        .submitLabel(.search)
        .onSubmit(onSubmit)
        .overlay(alignment: .leading) {
            if completing, let match = model.addressCompletion, focus.wrappedValue {
                // The transparent prefix uses the same font as the field.
                // Overlay content never participates in the editor's width.
                let prefix = model.addressText
                (Text(verbatim: prefix).foregroundColor(.clear)
                 + Text(verbatim: String(match.text.dropFirst(prefix.count)))
                    .foregroundColor(ink.opacity(0.52)))
                .font(.body)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
                .clipped()
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
        }
        .onAppear { focus.wrappedValue = true }
        .onDisappear { model.addressEditorDidClose() }
    }
}

@available(iOS 18.0, *)
private struct SelectableAddress: View {
    @Binding var text: String
    let focus: FocusState<Bool>.Binding
    @State private var selection: TextSelection?
    @State private var started = false

    var body: some View {
        TextField("browser.search_placeholder", text: $text, selection: $selection)
            .focused(focus)
            .onChange(of: focus.wrappedValue, initial: true) { _, focused in
                guard focused, !started else { return }
                started = true
                if !text.isEmpty {
                    selection = TextSelection(range: text.startIndex..<text.endIndex)
                }
            }
    }
}
