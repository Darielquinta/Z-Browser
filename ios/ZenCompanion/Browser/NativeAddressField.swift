import SwiftUI
import UIKit

/// The address editor, drawn by UIKit itself.
///
/// Safari's address field is a plain `UITextField` in a capsule, so the
/// native text field is what makes that state look standard: system caret and
/// selection, the `.webSearch` keyboard, dictation and the normal edit menu.
/// Re-drawing any of that in SwiftUI only approximates it.
struct NativeAddressField: UIViewRepresentable {
    var text: String
    var onEdit: (String) -> AddressCompletion?
    var placeholder: String
    var ink: UIColor
    var caret: UIColor
    /// Owned by the screen: when this flips, the field takes or gives up
    /// first responder, so the keyboard follows the chrome.
    var isFocused: Bool
    var onSubmit: (BrowserVisit?) -> Void
    var onFocusChange: (Bool) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> UITextField {
        let field = UITextField()
        field.delegate = context.coordinator
        field.borderStyle = .none
        field.backgroundColor = .clear
        // The pill draws its own clear button: the system one carries a
        // trailing inset of its own inside the field, which left more air on
        // that side of the pill than the text has on the other.
        field.clearButtonMode = .never
        field.returnKeyType = .go
        field.keyboardType = .webSearch
        field.textContentType = .URL
        field.autocapitalizationType = .none
        field.autocorrectionType = .no
        field.spellCheckingType = .no
        field.smartDashesType = .no
        field.smartQuotesType = .no
        field.font = .preferredFont(forTextStyle: .body)
        field.adjustsFontForContentSizeCategory = true
        field.textAlignment = .natural
        field.layoutMargins = .zero
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.addTarget(
            context.coordinator,
            action: #selector(Coordinator.editingChanged(_:)),
            for: .editingChanged
        )
        apply(to: field)
        return field
    }

    func updateUIView(_ field: UITextField, context: Context) {
        context.coordinator.parent = self
        apply(to: field)
        // Never fight the field's own text: writing while the user types would
        // move the caret to the end on every keystroke.
        context.coordinator.syncText(in: field)
        if isFocused, !field.isFirstResponder {
            field.becomeFirstResponder()
        } else if !isFocused, field.isFirstResponder {
            field.resignFirstResponder()
        }
    }

    private func apply(to field: UITextField) {
        field.textColor = ink
        field.tintColor = caret
        field.attributedPlaceholder = NSAttributedString(
            string: placeholder,
            attributes: [.foregroundColor: ink.withAlphaComponent(0.45)]
        )
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: NativeAddressField

        init(_ parent: NativeAddressField) {
            self.parent = parent
        }

        private var completion: AddressCompletion?
        private var typedPrefix = ""
        private var insertingAtEnd = false

        func syncText(in field: UITextField) {
            guard field.markedTextRange == nil else { return }
            if let completion, parent.text == typedPrefix, field.text == completion.text { return }
            completion = nil
            if field.text != parent.text { field.text = parent.text }
        }

        func textField(_ field: UITextField, shouldChangeCharactersIn range: NSRange,
                       replacementString string: String) -> Bool {
            insertingAtEnd = !string.isEmpty && NSMaxRange(range) == (field.text ?? "").utf16.count
            return true
        }

        @objc func editingChanged(_ field: UITextField) {
            let mayComplete = insertingAtEnd
            insertingAtEnd = false
            completion = nil
            typedPrefix = field.text ?? ""
            let match = parent.onEdit(typedPrefix)
            guard mayComplete, field.markedTextRange == nil, let match else { return }
            completion = match
            field.text = match.text
            if let start = field.position(from: field.beginningOfDocument, offset: typedPrefix.utf16.count) {
                field.selectedTextRange = field.textRange(from: start, to: field.endOfDocument)
            }
        }

        func textFieldDidBeginEditing(_ textField: UITextField) {
            parent.onFocusChange(true)
            // Safari hands the whole address over, ready to be replaced. Do it
            // once the field is first responder and laid out: selecting inline
            // leaves the highlight drawn against the previous layout.
            DispatchQueue.main.async {
                guard textField.isFirstResponder else { return }
                textField.selectedTextRange = textField.textRange(
                    from: textField.beginningOfDocument,
                    to: textField.endOfDocument
                )
            }
        }

        func textFieldDidEndEditing(_ textField: UITextField) {
            parent.onFocusChange(false)
        }

        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            parent.onSubmit(completion?.text == textField.text ? completion?.visit : nil)
            return false
        }
    }
}
