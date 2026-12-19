import SwiftUI

struct HeaderView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(model.dayTitle(model.now))
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Text(model.remainingText)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button(model.settings.calmMode ? "Show the full day" : "Now / Next mode",
                   systemImage: model.settings.calmMode ? "list.bullet.rectangle" : "circle.lefthalf.filled") {
                model.settings.calmMode.toggle()
            }
            .labelStyle(.iconOnly)
            .help(model.settings.calmMode ? "Show the full day" : "Now / Next: a calm view with just what matters now")
            .axName(model.settings.calmMode ? "Show the full day" : "Now / Next mode")
            Button("Search", systemImage: "magnifyingglass") {
                model.quickAdd.open()
            }
            .labelStyle(.iconOnly)
            .keyboardShortcut("f", modifiers: .command)
            .help("Search, create or run a command (⌘F or ⌥Space)")
            .axName("Search")
            Button("Availability", systemImage: "calendar.badge.checkmark") {
                model.showingAvailability = true
            }
            .labelStyle(.iconOnly)
            .help("Availability: copy free times or block focus time")
            .axName("Availability")
            Button("Settings", systemImage: "gearshape") {
                model.openSettings()
            }
            .labelStyle(.iconOnly)
            .help("Settings (⌘,)")
            .keyboardShortcut(",", modifiers: .command)
            .axName("Settings")
        }
        // Borderless icon buttons leave room for the date on one line.
        .buttonStyle(.borderless)
        .imageScale(.large)
    }
}

struct DayHealthLine: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Text(model.health.summary)
            .font(.caption)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityLabel(model.health.summary)
    }
}

struct FooterView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: 8) {
            Button {
                model.quickAdd.open()
            } label: {
                Label("New", systemImage: "plus")
            }
            .axName("New event or reminder")
            .help("Command bar: create, search or run a command (⌥Space)")
            Spacer()
            Button("Quit") { model.quit() }
                .axName("Quit Nudgely")
        }
        .controlSize(.small)
    }
}
