import SwiftUI

/// Focus sessions, transition nudges and the visual timer. Calm defaults: sessions stay
/// private, nudges are silent, and the full-screen alert is off until you ask for it.
struct FocusSettingsTab: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var settings = model.settings
        Form {
            Section("Focus sessions") {
                Stepper(value: $settings.focusMinutes, in: 5...90, step: 5) {
                    LabeledContent("Default length", value: "\(settings.focusMinutes) min")
                }
                Stepper(value: $settings.focusBufferMinutes, in: 0...15, step: 5) {
                    LabeledContent("End before meetings", value: settings.focusBufferMinutes == 0 ? "right at the start" : "\(settings.focusBufferMinutes) min early")
                }
                Toggle("Show focus sessions on my calendar", isOn: $settings.focusWritesToCalendar)
                    .help("Adds a “Focus” event to your focus calendar, so teammates see you're busy")
                TextField("Shortcut to run when focus starts", text: optional($settings.focusOnShortcut), prompt: Text("e.g. Focus On"))
                TextField("Shortcut to run when it ends", text: optional($settings.focusOffShortcut), prompt: Text("e.g. Focus Off"))
                Text("To turn on Do Not Disturb, make a Shortcut that sets a Focus and type its exact name here. Apps can't change Focus directly; Shortcuts can.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section("Try them") {
                HStack(spacing: 8) {
                    Button("Sample nudge") { model.alerts.showSample(.nudge) }
                        .axName("Show a sample focus nudge")
                    Button("Sample “time's up”") { model.alerts.showSample(.focusEnd) }
                        .axName("Show a sample time’s up alert")
                    Button("Sample full-screen alert") { model.alerts.showSample(.fullScreen) }
                        .axName("Show a sample full-screen alert")
                }
                .controlSize(.small)
            }
            Section("Transitions") {
                Toggle("Show the next meeting in the menu bar 15 min before", isOn: $settings.headsUpEnabled)
                Toggle("“Wrap up” nudge 5 min before meetings", isOn: $settings.wrapUpEnabled)
                Toggle("Soft sound for nudges and the end of focus", isOn: $settings.nudgeSound)
                Toggle("Full-screen alert when a meeting starts", isOn: $settings.fullScreenAlert)
                    .help("Covers the screen at meeting time. Return joins, Esc dismisses.")
                Text("For in-person meetings, open the event and add travel time to get “leave in 5 min” and “time to leave” instead.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section("Visual time") {
                HStack(spacing: 18) {
                    ForEach([1.0, 0.6, 0.25], id: \.self) { fraction in
                        VStack(spacing: 4) {
                            Image(nsImage: MenuBarIcon.disc(fraction: fraction))
                                .renderingMode(.template)
                                .resizable()
                                .frame(width: 26, height: 26)
                                .foregroundStyle(.purple)
                            Text(fraction == 1 ? "60 min" : fraction == 0.6 ? "36 min" : "15 min")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Time disc examples")
                Picker("Menu bar icon", selection: $settings.menuBarIconStyle) {
                    ForEach(MenuBarIconStyle.allCases) { style in Text(style.title).tag(style) }
                }
                Text("The time disc empties as your next meeting gets closer (over its last hour). During focus it always shows the session's time left.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Toggle("Now / Next mode (calm view)", isOn: $settings.calmMode)
            }
        }
        .formStyle(.grouped)
    }

    /// Shows nil as an empty field and saves an empty field as nil.
    private func optional(_ binding: Binding<String?>) -> Binding<String> {
        Binding(
            get: { binding.wrappedValue ?? "" },
            set: { binding.wrappedValue = $0.trimmingCharacters(in: .whitespaces).isEmpty ? nil : $0 }
        )
    }
}
