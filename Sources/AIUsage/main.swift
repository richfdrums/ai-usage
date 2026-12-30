import AppKit
import SwiftUI

final class Panel: NSPanel {
    override var canBecomeKey: Bool { true }
}

/// Opens the panel on launch and quits when it is dismissed, so nothing stays running.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let model = Model()
    private var panel: Panel!
    private var top: CGFloat = 0
    private var shownAt = Date()

    func applicationDidFinishLaunching(_ note: Notification) {
        NSApp.mainMenu = makeMenu()

        panel = Panel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.title = "AI Usage"
        panel.appearance = NSAppearance(named: .darkAqua) // Always dark, whatever the system theme.
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false // The glass draws its own; a window shadow outlines the square window.
        panel.ignoresMouseEvents = false // Otherwise clicks can fall through see-through areas.
        panel.hidesOnDeactivate = false
        panel.isMovableByWindowBackground = true
        let host = NSHostingController(rootView: PanelView(model: model))
        host.sizingOptions = .preferredContentSize
        panel.contentViewController = host
        panel.setContentSize(host.view.fittingSize)

        // The screen with the pointer, a little above center, like a launcher.
        let screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
        if let f = screen?.visibleFrame {
            top = f.maxY - f.height * 0.2
            panel.setFrameTopLeftPoint(NSPoint(x: f.midX - panel.frame.width / 2, y: top))
        }
        panel.delegate = self

        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] e in
            guard e.keyCode == 53, let self else { return e } // Esc
            if self.model.editingKey { self.model.editingKey = false } else { NSApp.terminate(nil) }
            return nil
        }

        // The clear margin around the glass counts as clicking away.
        NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown) { [weak self] e in
            guard let self, e.window === self.panel, !self.model.editingKey else { return e }
            let glass = NSRect(origin: .zero, size: self.panel.frame.size).insetBy(dx: PanelView.margin, dy: PanelView.margin)
            if !glass.contains(e.locationInWindow) { NSApp.terminate(nil) }
            return e
        }

        shownAt = Date()
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        model.refresh()
    }

    func applicationShouldHandleReopen(_ app: NSApplication, hasVisibleWindows: Bool) -> Bool {
        panel.makeKeyAndOrderFront(nil)
        model.refresh()
        return false
    }

    /// Clicking away dismisses, except while a key is being added (you may need to go copy it).
    func windowDidResignKey(_ note: Notification) {
        if model.editingKey { return }
        // Focus can bounce as the launcher's own window closes; take it back instead of quitting.
        if Date().timeIntervalSince(shownAt) < 0.75 {
            DispatchQueue.main.async { self.panel.makeKeyAndOrderFront(nil) }
            return
        }
        NSApp.terminate(nil)
    }

    func windowDidMove(_ note: Notification) { top = panel.frame.maxY }

    /// Grow and shrink from the top edge.
    func windowDidResize(_ note: Notification) {
        panel.setFrameTopLeftPoint(NSPoint(x: panel.frame.minX, y: top))
    }

    @objc private func refresh() { model.refresh() }

    /// Never visible, but supplies ⌘V in the key field, ⌘R and ⌘W.
    private func makeMenu() -> NSMenu {
        func submenu(_ title: String, _ items: [(String, Selector, String)]) -> NSMenuItem {
            let m = NSMenu(title: title)
            for (t, a, k) in items { m.addItem(withTitle: t, action: a, keyEquivalent: k) }
            let i = NSMenuItem()
            i.submenu = m
            return i
        }
        let menu = NSMenu()
        menu.addItem(submenu("AI Usage", [
            ("Refresh", #selector(refresh), "r"),
            ("Close", #selector(NSApplication.terminate(_:)), "w"),
            ("Quit", #selector(NSApplication.terminate(_:)), "q"),
        ]))
        menu.addItem(submenu("Edit", [
            ("Cut", #selector(NSText.cut(_:)), "x"),
            ("Copy", #selector(NSText.copy(_:)), "c"),
            ("Paste", #selector(NSText.paste(_:)), "v"),
            ("Select All", #selector(NSText.selectAll(_:)), "a"),
        ]))
        return menu
    }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    withExtendedLifetime(delegate) { app.run() } // NSApplication holds its delegate weakly.
}
