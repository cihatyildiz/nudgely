import AppKit
import SwiftUI

final class AuxPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    static func make(size: NSSize) -> AuxPanel {
        let panel = AuxPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.nonactivatingPanel, .fullSizeContentView, .titled],
            backing: .buffered,
            defer: false
        )
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isMovableByWindowBackground = true
        panel.backgroundColor = .clear
        panel.contentMinSize = size
        panel.contentMaxSize = size
        return panel
    }

    /// True for the full-screen meeting alert, which the corner stack leaves alone.
    private(set) var coversScreen = false

    /// A borderless panel over the whole screen, above full-screen apps.
    static func makeFullScreen(on screen: NSScreen) -> AuxPanel {
        let panel = AuxPanel(
            contentRect: screen.frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = .screenSaver
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.coversScreen = true
        return panel
    }

    func host<Content: View>(width: CGFloat, height: CGFloat, @ViewBuilder content: () -> Content) {
        let root = content()
            .frame(width: width, height: height, alignment: .topLeading)
        let host = NSHostingController(rootView: root)
        // The hosting controller's default sizing options resize the panel to a
        // fitting size that does not match this frame.
        host.sizingOptions = []
        contentViewController = host
        setContentSize(NSSize(width: width, height: height))
    }

    /// Top-right corner of the screen under the mouse, moved down by `offset` so panels can stack.
    func placeTopRightOfMouse(down offset: CGFloat = 0) {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
        guard let screen else {
            center()
            return
        }
        let visible = screen.visibleFrame
        let size = frame.size
        setFrameOrigin(NSPoint(x: visible.maxX - size.width - 16, y: visible.maxY - size.height - 16 - offset))
    }
}
