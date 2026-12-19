import AppKit
import SwiftUI

/// Shows and hides the command bar panel, and turns arrow keys, Return, Tab and Esc into
/// command bar moves while the text field keeps focus.
@MainActor
final class QuickAddController {
    weak var model: AppModel?
    private var panel: AuxPanel?
    private var monitor: Any?

    static let size = NSSize(width: 580, height: 440)

    var isOpen: Bool { panel != nil }

    func toggle() {
        if panel == nil { show() } else { close() }
    }

    func open() {
        if panel == nil { show() }
    }

    func close() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        panel?.close()
        panel = nil
        model?.quickAddError = nil
        model?.quickAddSaved = false
        model?.resetCommandBar()
    }

    private func show() {
        guard let model else { return }
        NSApp.activate()
        model.resetCommandBar()
        let size = Self.size
        let panel = AuxPanel.make(size: size)
        panel.host(width: size.width, height: size.height) {
            CommandBarView().environment(model)
        }
        panel.center()
        panel.makeKeyAndOrderFront(nil)
        self.panel = panel
        Task { await model.loadSearchPool() }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, event.window === self.panel, let model = self.model else { return event }
            let inSubview = model.commandDetail != nil || model.commandEditing != nil
            switch event.keyCode {
            case 53: // Esc: step back out of edit or detail, else close.
                if model.commandEditing != nil {
                    model.commandEditing = nil
                } else if model.commandDetail != nil {
                    model.commandDetail = nil
                } else {
                    self.close()
                }
                return nil
            case 48 where !inSubview: // Tab
                model.quickAddMode = model.quickAddMode == .event ? .reminder : .event
                return nil
            case 125 where !inSubview: // Down
                model.moveCommandSelection(1)
                return nil
            case 126 where !inSubview: // Up
                model.moveCommandSelection(-1)
                return nil
            case 36 where !inSubview, 76 where !inSubview: // Return, Enter
                Task { await model.performSelectedCommand() }
                return nil
            default:
                return event
            }
        }
    }
}
