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
    var completion: AddressCompletion?
    var onEdit: (String) -> Void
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
        let field = AddressTextField()
        field.addSubview(field.preview)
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
        field.adjustsFontSizeToFitWidth = true
        field.minimumFontSize = 14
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
        guard !context.coordinator.submitting else { return }
        apply(to: field)
        // Never fight the field's own text: writing while the user types would
        // move the caret to the end on every keystroke.
        context.coordinator.syncText(in: field)
        context.coordinator.updatePreview(in: field)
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

        private(set) var submitting = false
        private var edited = false
        private var insertingAtEnd = false
        private var previewPrefix: String?

        func syncText(in field: UITextField) {
            guard field.markedTextRange == nil, field.text != parent.text else { return }
            // A chosen suggestion or a navigation can update the model while
            // the editor is closing. Only an explicit Clear edits a live field.
            guard !field.isFirstResponder || (parent.isFocused && parent.text.isEmpty) else { return }
            previewPrefix = nil
            field.text = parent.text
        }

        func textField(_ field: UITextField, shouldChangeCharactersIn range: NSRange,
                       replacementString string: String) -> Bool {
            insertingAtEnd = !string.isEmpty && NSMaxRange(range) == (field.text ?? "").utf16.count
            return !submitting
        }

        @objc func editingChanged(_ field: UITextField) {
            guard !submitting else { return }
            edited = true
            let typed = field.text ?? ""
            previewPrefix = insertingAtEnd && field.markedTextRange == nil ? typed : nil
            insertingAtEnd = false
            (field as? AddressTextField)?.hidePreview()
            parent.onEdit(typed)
        }

        func updatePreview(in field: UITextField) {
            guard let field = field as? AddressTextField else { return }
            guard let prefix = previewPrefix, parent.isFocused, parent.text == prefix,
                  field.text == prefix, field.markedTextRange == nil, field.cursorAtEnd,
                  let match = parent.completion, match.text.hasPrefix(prefix) else {
                field.hidePreview()
                return
            }
            field.showPreview(match, after: prefix, color: parent.ink.withAlphaComponent(0.55))
        }

        func textFieldDidChangeSelection(_ textField: UITextField) {
            guard let field = textField as? AddressTextField, !field.cursorAtEnd else { return }
            previewPrefix = nil
            field.hidePreview()
        }

        func textFieldDidBeginEditing(_ textField: UITextField) {
            edited = false
            parent.onFocusChange(true)
            // Only select the original URL, never a user's first keystroke.
            DispatchQueue.main.async { [weak self, weak textField] in
                guard let self, let textField, textField.isFirstResponder, !self.edited,
                      !self.submitting, textField.hasText, textField.markedTextRange == nil else { return }
                textField.selectedTextRange = textField.textRange(
                    from: textField.beginningOfDocument, to: textField.endOfDocument
                )
            }
        }

        func textFieldDidEndEditing(_ textField: UITextField) {
            previewPrefix = nil
            (textField as? AddressTextField)?.hidePreview()
            parent.onFocusChange(false)
        }

        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            guard !submitting, textField.markedTextRange == nil else { return false }
            submitting = true
            let visit = (textField as? AddressTextField)?.visibleVisit
            let submit = parent.onSubmit
            // Let the keyboard finish processing Return before changing
            // first responder, removing the editor or asking WebKit to load.
            DispatchQueue.main.async {
                textField.resignFirstResponder()
                submit(visit)
                self.submitting = false
            }
            return false
        }
    }
}

/// The preview is a separate, non-interactive label. It has no effect on
/// UITextField's content width, selection, undo history or horizontal scroll.
final class AddressTextField: UITextField {
    let preview: UILabel = {
        let label = UILabel()
        label.isUserInteractionEnabled = false
        label.isAccessibilityElement = false
        label.lineBreakMode = .byTruncatingTail
        label.textAlignment = .left
        label.isHidden = true
        return label
    }()
    private var match: AddressCompletion?
    private var prefix = ""

    var cursorAtEnd: Bool {
        guard let range = selectedTextRange, range.isEmpty else { return false }
        return compare(range.end, to: endOfDocument) == .orderedSame
    }

    var visibleVisit: BrowserVisit? {
        guard !preview.isHidden, text == prefix, cursorAtEnd else { return nil }
        return match?.visit
    }

    func hidePreview() {
        match = nil
        preview.isHidden = true
    }

    func showPreview(_ completion: AddressCompletion, after typed: String, color: UIColor) {
        prefix = typed
        match = completion
        preview.text = String(completion.text.dropFirst(typed.count))
        preview.textColor = color
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard match != nil, let font, text == prefix else {
            preview.isHidden = true
            return
        }
        let rect = editingRect(forBounds: bounds)
        let x = rect.minX + ceil((prefix as NSString).size(withAttributes: [.font: font]).width) + 2
        let room = rect.maxX - x
        preview.isHidden = room < font.pointSize * 1.5
        guard !preview.isHidden else { return }
        preview.font = font
        preview.frame = CGRect(x: x, y: rect.minY, width: room, height: rect.height)
    }
}
