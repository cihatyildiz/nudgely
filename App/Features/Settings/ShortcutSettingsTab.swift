import AppKit
import KeyboardShortcuts
import SwiftUI

struct ShortcutSettingsTab: View {
    var body: some View {
        Form {
            Section {
                KeyboardShortcuts.Recorder("Open the command bar", name: .quickAdd)
                KeyboardShortcuts.Recorder("Join the next meeting", name: .joinNextMeeting)
            } header: {
                Text("Works in any app")
            } footer: {
                Text("If a shortcut never fires, macOS may be blocking it. Shortcuts with ⌘ or ⌃ work most reliably. The 🔍 button in the popover always opens the command bar.")
            }

            Section("In the popover") {
                ShortcutRow(keys: ["⌘", "F"], action: "Search and command bar")
                ShortcutRow(keys: ["⌘", ","], action: "Settings")
                ShortcutRow(keys: ["←", "→", "↑", "↓"], action: "Move between days")
                ShortcutRow(keys: ["⌘", "E"], action: "Edit the open event")
            }

            Section("In the command bar") {
                ShortcutRow(keys: ["↑", "↓"], action: "Choose a result")
                ShortcutRow(keys: ["↩"], action: "Run it")
                ShortcutRow(keys: ["Tab"], action: "Switch between event and reminder")
                ShortcutRow(keys: ["Esc"], action: "Go back, then close")
            }

            Section("On a meeting alert") {
                ShortcutRow(keys: ["↩"], action: "Join")
                ShortcutRow(keys: ["1"], action: "Snooze 1 minute")
                ShortcutRow(keys: ["5"], action: "Snooze 5 minutes")
                ShortcutRow(keys: ["Esc"], action: "Dismiss")
            }
        }
        .formStyle(.grouped)
    }
}

private struct ShortcutRow: View {
    var keys: [String]
    var action: String

    var body: some View {
        LabeledContent(action) {
            HStack(spacing: 3) {
                ForEach(keys, id: \.self) { KeyCap(text: $0) }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(action): \(keys.joined(separator: " "))")
    }
}

struct ReminderSettingsTab: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var settings = model.settings
        Form {
            Section {
                Toggle("Show reminders next to events", isOn: enabled)
                    .accessibilityLabel("Show reminders")
                if model.reminderAccess != .fullAccess && settings.remindersEnabled {
                    LabeledContent {
                        Button("Open Privacy Settings") { SystemLinks.calendarsPrivacy() }
                            .accessibilityLabel("Open privacy settings")
                    } label: {
                        Text("Nudgely needs access to Reminders.")
                            .foregroundStyle(.secondary)
                    }
                }
                Picker("New reminders go to", selection: $settings.defaultReminderListID) {
                    Text("macOS default").tag(String?.none)
                    ForEach(model.reminderLists) { list in
                        Text(list.title).tag(Optional(list.id))
                    }
                }
                .disabled(!settings.remindersEnabled)
            } header: {
                Text("Apple Reminders")
            } footer: {
                Text("Due reminders appear in today's agenda, undated ones under Anytime. Right-click one to focus on it or pin it as today's one thing.")
            }

            if settings.remindersEnabled && !model.reminderLists.isEmpty {
                Section("Lists to show") {
                    ForEach(model.reminderLists) { list in
                        ColorToggleRow(title: list.title, colorHex: list.colorHex, badge: nil, isOn: shown(list.id))
                            .accessibilityLabel("Show \(list.title)")
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private var enabled: Binding<Bool> {
        Binding(
            get: { model.settings.remindersEnabled },
            set: { value in Task { await model.enableReminders(value) } }
        )
    }

    private func shown(_ id: String) -> Binding<Bool> {
        Binding(
            get: {
                guard let lists = model.settings.visibleReminderListIDs else { return true }
                return lists.contains(id)
            },
            set: { visible in
                var lists = model.settings.visibleReminderListIDs ?? Set(model.reminderLists.map(\.id))
                if visible { lists.insert(id) } else { lists.remove(id) }
                model.settings.visibleReminderListIDs = lists
            }
        )
    }
}

struct AboutSettingsTab: View {
    var body: some View {
        Form {
            Section {
                VStack(spacing: 10) {
                    Image(nsImage: NSImage(named: "AppIcon") ?? NSApp.applicationIconImage ?? NSImage())
                        .resizable()
                        .frame(width: 96, height: 96)
                        .shadow(color: .black.opacity(0.2), radius: 6, y: 3)
                        .accessibilityHidden(true)
                    Text("Nudgely")
                        .font(.title.weight(.bold))
                    Text("Version \(version) (\(build))")
                        .font(.callout.monospacedDigit())
                        .foregroundStyle(.secondary)
                    Text("Your day at a glance. Into meetings on time. Room to focus in between.")
                        .font(.callout)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
            }

            Section("Privacy") {
                PromiseRow(symbol: "person.crop.circle.badge.xmark", text: "No account, no sign-in")
                PromiseRow(symbol: "icloud.slash", text: "No Nudgely server: nothing is uploaded")
                PromiseRow(symbol: "lock.laptopcomputer", text: "Reads the calendars already on this Mac")
                PromiseRow(symbol: "chart.bar.xaxis", text: "No analytics or tracking")
            }

            Section("Made with") {
                LabeledContent("KeyboardShortcuts", value: "Sindre Sorhus · MIT License")
                LabeledContent("Calendar data", value: "Apple EventKit")
            }
        }
        .formStyle(.grouped)
    }

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.1.0"
    }

    private var build: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
    }
}

private struct PromiseRow: View {
    var symbol: String
    var text: String

    var body: some View {
        Label {
            Text(text)
        } icon: {
            Image(systemName: symbol)
                .foregroundStyle(.green)
                .frame(width: 24)
        }
    }
}
