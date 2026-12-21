import KeyboardShortcuts
import NudgelyCore
import ServiceManagement
import SwiftUI

/// Settings in the style of System Settings: a searchable sidebar of colored icons on the left,
/// and the chosen page, with its own header, on the right.
struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @AppStorage("nudgely.settingsPane") private var selectionRaw = SettingsPane.general.rawValue
    @State private var search = ""

    private var selection: Binding<SettingsPane?> {
        Binding(
            get: { SettingsPane(rawValue: selectionRaw) ?? .general },
            set: { if let pane = $0 { selectionRaw = pane.rawValue } }
        )
    }

    var body: some View {
        HStack(spacing: 0) {
            sidebar
                .frame(width: 220)
            Divider()
            detail
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .environment(model)
        .nudgelyButtons()
    }

    private var sidebar: some View {
        VStack(spacing: 8) {
            // Room for the window's close/minimize buttons, which sit over the sidebar.
            Spacer().frame(height: 30)
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Search", text: $search)
                    .textFieldStyle(.plain)
                    .accessibilityLabel("Search settings")
                if !search.isEmpty {
                    Button("Clear search", systemImage: "xmark.circle.fill") { search = "" }
                        .axName("Clear settings search")
                        .labelStyle(.iconOnly)
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(.quaternary.opacity(0.6), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            .padding(.horizontal, 10)

            List(selection: selection) {
                ForEach(SettingsPane.allCases.filter { $0.matches(search) }) { pane in
                    HStack(spacing: 9) {
                        IconTile(symbol: pane.symbol, color: pane.color)
                        Text(pane == .about ? "About" : pane.title)
                    }
                    .padding(.vertical, 1)
                    .tag(pane)
                }
            }
            .listStyle(.sidebar)
            .scrollContentBackground(.hidden)
            .onChange(of: search) { _, _ in
                // Jump to the first match so typing then looking right just works.
                if let first = SettingsPane.allCases.first(where: { $0.matches(search) }),
                   !(SettingsPane(rawValue: selectionRaw)?.matches(search) ?? false) {
                    selectionRaw = first.rawValue
                }
            }

            HStack(spacing: 6) {
                Image(systemName: "lock.fill").font(.caption2)
                Text("Everything stays on this Mac")
                    .font(.caption2)
            }
            .foregroundStyle(.tertiary)
            .padding(.bottom, 10)
        }
        .background(SidebarBackground())
    }

    @ViewBuilder
    private var detail: some View {
        let pane = SettingsPane(rawValue: selectionRaw) ?? .general
        VStack(alignment: .leading, spacing: 0) {
            PaneHeader(pane: pane)
            Group {
                switch pane {
                case .general: GeneralSettingsTab()
                case .calendars: CalendarSettingsTab()
                case .alerts: AlertSettingsTab()
                case .focus: FocusSettingsTab()
                case .availability: AvailabilitySettingsTab()
                case .reminders: ReminderSettingsTab()
                case .shortcuts: ShortcutSettingsTab()
                case .about: AboutSettingsTab()
                }
            }
            .id(pane)
            .transition(.opacity)
        }
        .animation(.easeOut(duration: 0.12), value: selectionRaw)
    }
}

struct GeneralSettingsTab: View {
    @Environment(AppModel.self) private var model
    @State private var loginOn = SMAppService.mainApp.status == .enabled
    @State private var loginMessage: String?

    var body: some View {
        @Bindable var settings = model.settings
        Form {
            Section {
                MenuBarPreview()
                    .listRowInsets(EdgeInsets(top: 10, leading: 10, bottom: 10, trailing: 10))
                Picker("Show", selection: $settings.menuBarStyle) {
                    Text("Icon only").tag(MenuBarStyle.icon)
                    Text("Icon and next meeting").tag(MenuBarStyle.title)
                    Text("Icon, next meeting and countdown").tag(MenuBarStyle.countdown)
                }
                .accessibilityLabel("Menu bar format")
                Picker("Icon", selection: $settings.menuBarIconStyle) {
                    ForEach(MenuBarIconStyle.allCases) { style in Text(style.title).tag(style) }
                }
                Stepper(value: $settings.titleLimit, in: 8...40) {
                    LabeledContent("Longest meeting title", value: "\(settings.titleLimit) characters")
                }
                Stepper(value: $settings.withinHours, in: 1...24, step: 1) {
                    LabeledContent("Show meetings up to", value: "\(Int(settings.withinHours)) h ahead")
                }
            } header: {
                Text("Menu bar")
            } footer: {
                Text("The preview uses your real next meeting when there is one.")
            }

            Section("Date and time") {
                Picker("Time format", selection: $settings.hourCycle) {
                    ForEach(HourCycleChoice.allCases) { choice in Text(choice.title).tag(choice) }
                }
                LabeledContent("Example", value: model.clockString(model.now))
                    .foregroundStyle(.secondary)
                Picker("Week starts on", selection: $settings.weekStart) {
                    ForEach(WeekStart.allCases) { start in Text(start.title).tag(start) }
                }
            }

            Section("Startup") {
                Toggle("Open Nudgely when you log in", isOn: $loginOn)
                    .onChange(of: loginOn) { _, enabled in applyLogin(enabled) }
                    .accessibilityLabel("Launch at login")
                if SMAppService.mainApp.status == .requiresApproval || loginMessage != nil {
                    LabeledContent {
                        Button("Open Login Items") { SystemLinks.loginItems() }
                            .axName("Open Login Items settings")
                    } label: {
                        Text(loginMessage ?? "macOS is waiting for you to allow Nudgely in Login Items.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private func applyLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            loginMessage = SMAppService.mainApp.status == .requiresApproval
                ? "Allow Nudgely in System Settings → General → Login Items."
                : nil
        } catch {
            loginMessage = error.localizedDescription
            loginOn = SMAppService.mainApp.status == .enabled
        }
    }
}

struct CalendarSettingsTab: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var settings = model.settings
        Form {
            Section("New events") {
                Picker("Default calendar", selection: $settings.defaultCalendarID) {
                    Text("macOS default").tag(String?.none)
                    ForEach(writable) { calendar in
                        Text(calendar.title).tag(Optional(calendar.id))
                    }
                }
                Picker("Focus sessions and blocks go to", selection: $settings.focusCalendarID) {
                    Text("Same as default").tag(String?.none)
                    ForEach(writable) { calendar in
                        Text(calendar.title).tag(Optional(calendar.id))
                    }
                }
                Toggle("Show events I declined", isOn: $settings.includeDeclined)
            }

            if model.calendars.isEmpty {
                Section {
                    LabeledContent {
                        Button("Internet Accounts…") { SystemLinks.internetAccounts() }
                            .axName("Add a calendar account in Internet Accounts")
                    } label: {
                        Text("No calendars yet. Add Google, Outlook or iCloud in System Settings → Internet Accounts.")
                            .foregroundStyle(.secondary)
                    }
                }
            }

            ForEach(accounts, id: \.self) { account in
                Section(account) {
                    ForEach(model.calendars.filter { $0.sourceTitle == account }) { calendar in
                        ColorToggleRow(
                            title: calendar.title,
                            colorHex: calendar.colorHex,
                            badge: calendar.allowsModifications ? nil : "Read-only",
                            isOn: shown(calendar.id)
                        )
                        .accessibilityLabel("Show \(calendar.title)")
                    }
                }
            }

            Section {
                LabeledContent {
                    Button("Internet Accounts…") { SystemLinks.internetAccounts() }
                        .axName("Manage Internet Accounts")
                } label: {
                    Text("Missing a calendar? Accounts come from macOS.")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
    }

    /// Account names (iCloud, Google, Exchange…) in a stable order.
    private var accounts: [String] {
        var seen: [String] = []
        for calendar in model.calendars where !seen.contains(calendar.sourceTitle) {
            seen.append(calendar.sourceTitle)
        }
        return seen.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    private var writable: [CalendarInfo] {
        model.calendars.filter(\.allowsModifications)
    }

    private func shown(_ id: String) -> Binding<Bool> {
        Binding(
            get: { !model.settings.hiddenCalendarIDs.contains(id) },
            set: { visible in
                if visible { model.settings.hiddenCalendarIDs.remove(id) }
                else { model.settings.hiddenCalendarIDs.insert(id) }
            }
        )
    }
}
