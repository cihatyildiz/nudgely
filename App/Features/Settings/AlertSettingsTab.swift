import SwiftUI

struct AlertSettingsTab: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var settings = model.settings
        Form {
            Section {
                Toggle("Alert me before meetings", isOn: $settings.alertsEnabled)
                Picker("When", selection: $settings.leadMinutes) {
                    Text("When it starts").tag(0)
                    Text("1 minute before").tag(1)
                    Text("2 minutes before").tag(2)
                    Text("5 minutes before").tag(5)
                    Text("10 minutes before").tag(10)
                }
                .disabled(!settings.alertsEnabled)
                Toggle("Only meetings with a video link", isOn: $settings.linksOnly)
                    .disabled(!settings.alertsEnabled)
                Toggle("Play a sound", isOn: $settings.soundEnabled)
                    .disabled(!settings.alertsEnabled)
                LabeledContent {
                    Button("Show a sample alert") { model.alerts.showSample(.meeting) }
                        .axName("Show a sample meeting alert")
                } label: {
                    Text("See what it looks like")
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("Alerts")
            } footer: {
                Text("Alerts float above other apps without taking your keyboard. Want one that's impossible to miss? Turn on the full-screen alert in Focus & Flow.")
            }

            Section {
                TextField("Extra video services", text: domains, prompt: Text("whereby.com, around.co"))
                    .accessibilityLabel("Extra meeting domains")
            } header: {
                Text("Video links")
            } footer: {
                Text("Zoom, Google Meet, Teams and Webex are found automatically. Add other services' domains, separated by commas.")
            }

            if !model.calendars.isEmpty {
                Section("Never alert for") {
                    ForEach(model.calendars) { calendar in
                        ColorToggleRow(title: calendar.title, colorHex: calendar.colorHex, badge: nil, isOn: excluded(calendar.id))
                            .accessibilityLabel("Skip alerts for \(calendar.title)")
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private var domains: Binding<String> {
        Binding(
            get: { model.settings.extraMeetingDomains.joined(separator: ", ") },
            set: { text in
                model.settings.extraMeetingDomains = text
                    .split(separator: ",")
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }
            }
        )
    }

    private func excluded(_ id: String) -> Binding<Bool> {
        Binding(
            get: { model.settings.excludedAlertCalendarIDs.contains(id) },
            set: { skip in
                if skip { model.settings.excludedAlertCalendarIDs.insert(id) }
                else { model.settings.excludedAlertCalendarIDs.remove(id) }
            }
        )
    }
}

struct AvailabilitySettingsTab: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var settings = model.settings
        Form {
            Section {
                WorkHoursBar(startMinutes: settings.workStartMinutes, endMinutes: settings.workEndMinutes)
                    .listRowInsets(EdgeInsets(top: 12, leading: 12, bottom: 8, trailing: 12))
                Stepper(value: $settings.workStartMinutes, in: 0...(23 * 60), step: 30) {
                    LabeledContent("Start", value: clock(settings.workStartMinutes))
                }
                Stepper(value: $settings.workEndMinutes, in: 30...(24 * 60 - 30), step: 30) {
                    LabeledContent("End", value: clock(settings.workEndMinutes))
                }
                LabeledContent("Work days") {
                    HStack(spacing: 4) {
                        ForEach(orderedWeekdays, id: \.self) { day in
                            DayChip(day: day, calendar: model.calendar, isOn: weekday(day))
                        }
                    }
                }
            } header: {
                Text("Working hours")
            } footer: {
                Text("Free slots, “Copy availability” and the day summary only count time inside these hours.")
            }

            Section("Free slots") {
                Stepper(value: $settings.minimumSlotMinutes, in: 15...240, step: 15) {
                    LabeledContent("Shortest slot worth offering", value: "\(settings.minimumSlotMinutes) min")
                }
                Stepper(value: $settings.bufferMinutes, in: 0...60, step: 5) {
                    LabeledContent("Breathing room around meetings", value: settings.bufferMinutes == 0 ? "none" : "\(settings.bufferMinutes) min")
                }
                Toggle("“Maybe” meetings count as busy", isOn: $settings.tentativeAsBusy)
                Toggle("All-day events block the whole day", isOn: $settings.allDayBlocks)
            }

            Section {
                Picker("Also show times in", selection: $settings.secondaryTimeZoneID) {
                    Text("Off").tag(String?.none)
                    ForEach(TimeZone.knownTimeZoneIdentifiers, id: \.self) { identifier in
                        Text(identifier.replacingOccurrences(of: "_", with: " ")).tag(Optional(identifier))
                    }
                }
                .pickerStyle(.menu)
            } header: {
                Text("Second time zone")
            } footer: {
                Text("Handy when you share free times with people abroad: each slot gets a second line in their time.")
            }
        }
        .formStyle(.grouped)
    }

    /// Weekdays starting on the user's first day of the week.
    private var orderedWeekdays: [Int] {
        let first = model.calendar.firstWeekday
        return (0..<7).map { (first - 1 + $0) % 7 + 1 }
    }

    private func clock(_ minutes: Int) -> String {
        let start = model.calendar.startOfDay(for: model.now)
        return model.clockString(start.addingTimeInterval(TimeInterval(minutes * 60)))
    }

    private func weekday(_ day: Int) -> Binding<Bool> {
        Binding(
            get: { model.settings.workWeekdays.contains(day) },
            set: { on in
                if on { model.settings.workWeekdays.insert(day) }
                else { model.settings.workWeekdays.remove(day) }
            }
        )
    }
}

/// A round day letter you click to include or leave out.
struct DayChip: View {
    let day: Int
    let calendar: Calendar
    @Binding var isOn: Bool

    var letter: String { calendar.veryShortStandaloneWeekdaySymbols[day - 1] }
    var accessibilityName: String { "Work on \(calendar.standaloneWeekdaySymbols[day - 1])" }

    var body: some View {
        Button {
            isOn.toggle()
        } label: {
            Text(letter)
                .font(.caption.weight(.semibold))
                .frame(width: 24, height: 24)
                .background(isOn ? Color.green : Color.secondary.opacity(0.15), in: Circle())
                .foregroundStyle(isOn ? .white : .secondary)
        }
        .buttonStyle(.plain)
        .axName(accessibilityName)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
