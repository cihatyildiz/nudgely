import AppKit
import KeyboardShortcuts

extension KeyboardShortcuts.Name {
    static let joinNextMeeting = Self("joinNextMeeting", default: .init(.j, modifiers: [.command, .shift]))
    static let quickAdd = Self("quickAdd", default: .init(.space, modifiers: [.option]))
}

enum SystemLinks {
    static func calendarsPrivacy() {
        open("x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_Calendars")
    }

    static func internetAccounts() {
        open("x-apple.systempreferences:com.apple.Internet-Accounts-Settings.extension")
    }

    static func loginItems() {
        open("x-apple.systempreferences:com.apple.LoginItems-Settings.extension")
    }

    private static func open(_ string: String) {
        guard let url = URL(string: string) else { return }
        NSWorkspace.shared.open(url)
    }
}
