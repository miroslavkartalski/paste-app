import AppKit
import Combine
import Foundation

class ClipboardMonitor: ObservableObject {
    private var timer: Timer?
    private var lastChangeCount: Int = NSPasteboard.general.changeCount

    init() {
        startMonitoring()
    }

    func startMonitoring() {
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.checkClipboard()
        }
        RunLoop.main.add(timer!, forMode: .common)
    }

    func stopMonitoring() {
        timer?.invalidate()
        timer = nil
    }

    private func checkClipboard() {
        let pasteboard = NSPasteboard.general
        guard pasteboard.changeCount != lastChangeCount else { return }
        print("📋 Clipboard changed, changeCount: \(pasteboard.changeCount)")
        lastChangeCount = pasteboard.changeCount

        guard let content = pasteboard.string(forType: .string),
              !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }

        let type: String
        if content.hasPrefix("http://") || content.hasPrefix("https://") {
            type = "url"
        } else if looksLikeCode(content) {
            type = "code"
        } else {
            type = "text"
        }

        // Capture source app (exclude our own app)
        let frontApp = NSWorkspace.shared.frontmostApplication
        let sourceApp = frontApp?.bundleIdentifier != Bundle.main.bundleIdentifier ? frontApp?.bundleIdentifier : nil
        let sourceAppName = frontApp?.bundleIdentifier != Bundle.main.bundleIdentifier ? frontApp?.localizedName : nil

        Task {
            do {
                try await SupabaseManager.shared.saveClip(content: content, type: type, sourceApp: sourceApp, sourceAppName: sourceAppName)
                print("✅ Clip saved from \(sourceAppName ?? "unknown"): \(content.prefix(30))")
            } catch {
                print("❌ Failed to save clip: \(error)")
            }
        }
    }

    private func looksLikeCode(_ text: String) -> Bool {
        let indicators = ["{", "}", "func ", "def ", "class ", "import ", "const ", "let ", "var ", "=>"]
        return text.contains("\n") && indicators.contains(where: { text.contains($0) })
    }

    func copyToClipboard(_ content: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(content, forType: .string)
        lastChangeCount = pasteboard.changeCount
    }
}
