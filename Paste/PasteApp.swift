import SwiftUI
import AppKit
import Combine

@main
struct PasteApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings { EmptyView() }
    }
}

class KeyablePanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    var statusItem: NSStatusItem?
    var panel: KeyablePanel?
    var authWindow: NSWindow?
    let monitor = ClipboardMonitor()
    private var cancellables: Set<AnyCancellable> = []
    private var clickMonitor: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem?.button {
            button.image = NSImage(systemSymbolName: "clipboard", accessibilityDescription: "Paste")
            button.action = #selector(togglePanel)
            button.target = self
        }

        setupPanel()
        setupAuthWindow()

        // Watch auth state
        SupabaseManager.shared.$isAuthenticated
            .receive(on: DispatchQueue.main)
            .sink { [weak self] authenticated in
                if authenticated {
                    self?.authWindow?.orderOut(nil)
                } else {
                    self?.panel?.orderOut(nil)
                    self?.showAuthWindow()
                }
            }
            .store(in: &cancellables)

        // Show auth or panel on launch
        if SupabaseManager.shared.isAuthenticated {
            // Do nothing — user clicks menu bar to open panel
        } else {
            showAuthWindow()
        }
    }

    func setupAuthWindow() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 320, height: 280),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "Paste — Sign In"
        window.center()
        window.contentView = NSHostingView(rootView: AuthView())
        window.isReleasedWhenClosed = false
        authWindow = window
    }

    func showAuthWindow() {
        NSApp.activate(ignoringOtherApps: true)
        authWindow?.center()
        authWindow?.makeKeyAndOrderFront(nil)
    }

    func setupPanel() {
        guard let screen = NSScreen.main else { return }
        let visibleFrame = screen.visibleFrame
        let padding: CGFloat = 24
        let panelHeight: CGFloat = 220

        let contentView = ContentView().environmentObject(monitor)

        panel = KeyablePanel(
            contentRect: NSRect(x: visibleFrame.minX + padding,
                                y: visibleFrame.minY + padding,
                                width: visibleFrame.width - padding * 2,
                                height: panelHeight),
            styleMask: [.fullSizeContentView, .borderless],
            backing: .buffered,
            defer: false
        )
        panel?.isFloatingPanel = true
        panel?.level = .floating
        panel?.isMovable = false
        panel?.becomesKeyOnlyIfNeeded = false
        panel?.hasShadow = true
        panel?.backgroundColor = .clear

        let hostingView = NSHostingView(rootView: contentView)
        hostingView.wantsLayer = true
        hostingView.layer?.cornerRadius = 12
        hostingView.layer?.cornerCurve = .continuous
        hostingView.layer?.masksToBounds = true
        panel?.contentView = hostingView
    }

    @objc func togglePanel() {
        guard SupabaseManager.shared.isAuthenticated else {
            showAuthWindow()
            return
        }
        guard let panel = panel else { return }
        if panel.isVisible {
            hidePanel()
        } else {
            showPanel()
        }
    }

    func showPanel() {
        guard let panel = panel else { return }
        if let screen = NSScreen.main {
            let f = screen.visibleFrame
            let p: CGFloat = 24
            panel.setFrame(NSRect(x: f.minX + p, y: f.minY + p, width: f.width - p * 2, height: panel.frame.height), display: false)
        }
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)

        // Auto-hide on outside click
        clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            guard let self, let panel = self.panel else { return }
            let clickLocation = event.locationInWindow
            let screenPoint = NSEvent.mouseLocation
            if !panel.frame.contains(screenPoint) {
                self.hidePanel()
            }
        }
    }

    func hidePanel() {
        panel?.orderOut(nil)
        if let monitor = clickMonitor {
            NSEvent.removeMonitor(monitor)
            clickMonitor = nil
        }
    }

    func makePanelKey() {
        NSApp.activate(ignoringOtherApps: true)
        panel?.makeKeyAndOrderFront(nil)
    }
}
