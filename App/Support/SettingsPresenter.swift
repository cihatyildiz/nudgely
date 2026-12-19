import AppKit
import SwiftUI

@MainActor
final class SettingsPresenter {
    static let shared = SettingsPresenter()

    private var window: NSWindow?
    private let size = NSSize(width: 780, height: 580)

    func show(model: AppModel) {
        let window = window ?? makeWindow(model: model)
        self.window = window
        NSApp.activate()
        place(window)
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
    }

    private func makeWindow(model: AppModel) -> NSWindow {
        let root = SettingsView()
            .environment(model)
            .frame(width: size.width, height: size.height)
        let host = NSHostingController(rootView: root)
        host.sizingOptions = []
        let window = NSWindow(contentViewController: host)
        window.title = "Nudgely Settings"
        // Like System Settings: the sidebar runs up under a see-through title bar.
        window.styleMask = [.titled, .closable, .miniaturizable, .fullSizeContentView]
        window.titleVisibility = .hidden
        window.setContentSize(size)
        window.contentMinSize = size
        window.contentMaxSize = size
        window.isReleasedWhenClosed = false
        window.titlebarAppearsTransparent = true
        window.toolbarStyle = .unified
        return window
    }

    private func place(_ window: NSWindow) {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
        guard let screen else {
            window.center()
            return
        }
        let visible = screen.visibleFrame
        let frame = window.frame
        window.setFrameOrigin(NSPoint(
            x: visible.midX - frame.width / 2,
            y: visible.midY - frame.height / 2
        ))
    }
}
