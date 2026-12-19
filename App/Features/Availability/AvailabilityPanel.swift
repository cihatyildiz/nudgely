import NudgelyCore
import SwiftUI

struct AvailabilityPanel: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        @Bindable var settings = model.settings
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Button("Back", systemImage: "chevron.left") { model.showingAvailability = false }
                    .labelStyle(.iconOnly)
                    .axName("Back")
                Text("Availability").font(.headline)
                Spacer()
            }
            Picker("Range", selection: $model.availabilityRange) {
                ForEach(AvailabilityRange.allCases) { range in
                    Text(range.title).tag(range)
                }
            }
            .pickerStyle(.menu)
            .accessibilityLabel("Availability range")
            Picker("Also show in", selection: $settings.secondaryTimeZoneID) {
                Text("Off").tag(String?.none)
                ForEach(TimeZone.knownTimeZoneIdentifiers, id: \.self) { identifier in
                    Text(identifier.replacingOccurrences(of: "_", with: " ")).tag(Optional(identifier))
                }
            }
            .pickerStyle(.menu)
            .accessibilityLabel("Secondary time zone")
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    let days = model.slotsByDay()
                    if days.isEmpty {
                        Text("No open slots in this range.")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(days) { day in
                        Text(day.title)
                            .font(.subheadline.weight(.semibold))
                            .padding(.top, day.id == days.first?.id ? 0 : 6)
                            .accessibilityAddTraits(.isHeader)
                        if let window = model.workWindow(on: day.day) {
                            FreeBusyBar(window: window, free: day.slots)
                        }
                        ForEach(day.slots, id: \.self) { slot in
                            HStack {
                                Text("\(model.clockString(slot.start))–\(model.clockString(slot.end))")
                                    .font(.body.monospacedDigit())
                                Spacer()
                                Button("Block") { model.beginBlock(slot) }
                                    .axName("Block \(day.title) \(model.clockString(slot.start))")
                            }
                        }
                    }
                }
            }
            DisclosureGroup("Preview the text") {
                Text(model.availabilityText())
                    .font(.caption.monospacedDigit())
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(8)
                    .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 6))
            }
            .font(.caption)
            Button {
                model.copyAvailability()
            } label: {
                Label(model.copiedAvailability ? "Copied" : "Copy availability",
                      systemImage: model.copiedAvailability ? "checkmark" : "doc.on.doc")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .axName("Copy availability")
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onExitCommand { model.showingAvailability = false }
    }
}

struct BlockTimeSheet: View {
    @Environment(AppModel.self) private var model
    var draft: BlockDraft

    var body: some View {
        @Bindable var model = model
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Button("Back", systemImage: "chevron.left") { model.blockDraft = nil }
                    .labelStyle(.iconOnly)
                    .axName("Back")
                Text("Block time").font(.headline)
            }
            TextField("Title", text: title)
                .accessibilityLabel("Focus title")
            DatePicker("Starts", selection: start)
                .accessibilityLabel("Starts")
            DatePicker("Ends", selection: end)
                .accessibilityLabel("Ends")
            Picker("Calendar", selection: focus) {
                Text("Default").tag(String?.none)
                ForEach(model.calendars.filter(\.allowsModifications)) { calendar in
                    Text(calendar.title).tag(Optional(calendar.id))
                }
            }
            .accessibilityLabel("Focus calendar")
            if let error = model.blockError {
                Text(error).font(.caption).foregroundStyle(.red)
            }
            Button("Save") { Task { await model.saveBlock() } }
                .buttonStyle(.borderedProminent)
                .axName("Save focus block")
            Spacer()
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onExitCommand { model.blockDraft = nil }
    }

    private var title: Binding<String> {
        Binding(get: { model.blockDraft?.title ?? draft.title }, set: { model.blockDraft?.title = $0 })
    }
    private var start: Binding<Date> {
        Binding(get: { model.blockDraft?.start ?? draft.start }, set: { model.blockDraft?.start = $0 })
    }
    private var end: Binding<Date> {
        Binding(get: { model.blockDraft?.end ?? draft.end }, set: { model.blockDraft?.end = $0 })
    }
    private var focus: Binding<String?> {
        Binding(get: { model.settings.focusCalendarID }, set: { model.settings.focusCalendarID = $0 })
    }
}

/// One day's working hours as a bar: green where free, grey where busy.
private struct FreeBusyBar: View {
    var window: DateInterval
    var free: [TimeSlot]

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(.quaternary)
                ForEach(free, id: \.self) { slot in
                    let start = max(slot.start, window.start)
                    let end = min(slot.end, window.end)
                    if end > start {
                        let x = proxy.size.width * start.timeIntervalSince(window.start) / window.duration
                        let width = proxy.size.width * end.timeIntervalSince(start) / window.duration
                        Capsule()
                            .fill(.green.opacity(0.75))
                            .frame(width: max(2, width))
                            .offset(x: x)
                    }
                }
            }
        }
        .frame(height: 6)
        .accessibilityHidden(true)
    }
}
