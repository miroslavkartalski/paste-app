import SwiftUI
import AppKit

struct FocusableTextField: NSViewRepresentable {
    let placeholder: String
    @Binding var text: String
    var isFocused: Bool
    var font: NSFont = .systemFont(ofSize: 12, weight: .medium)
    var onSubmit: () -> Void = {}
    var onEscape: () -> Void = {}

    func makeNSView(context: Context) -> NSTextField {
        let field = NSTextField()
        field.isBordered = false
        field.backgroundColor = .clear
        field.focusRingType = .none
        field.textColor = .white
        field.font = font
        field.placeholderString = placeholder
        field.delegate = context.coordinator
        return field
    }

    func updateNSView(_ nsView: NSTextField, context: Context) {
        if nsView.stringValue != text {
            nsView.stringValue = text
        }
        context.coordinator.parent = self

        if isFocused {
            DispatchQueue.main.async {
                guard let window = nsView.window else { return }
                if window.firstResponder !== nsView.currentEditor() {
                    window.makeFirstResponder(nsView)
                }
            }
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: FocusableTextField

        init(parent: FocusableTextField) { self.parent = parent }

        func controlTextDidChange(_ obj: Notification) {
            if let field = obj.object as? NSTextField {
                parent.text = field.stringValue
            }
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy sel: Selector) -> Bool {
            if sel == #selector(NSResponder.insertNewline(_:)) {
                parent.onSubmit(); return true
            }
            if sel == #selector(NSResponder.cancelOperation(_:)) {
                parent.onEscape(); return true
            }
            return false
        }
    }
}
