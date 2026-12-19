import SwiftUI

struct OnboardingView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "calendar.badge.clock")
                .font(.system(size: 36))
                .accessibilityHidden(true)
            Text(title)
                .font(.title3.weight(.semibold))
                .multilineTextAlignment(.center)
            Text(message)
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            if model.eventAccess == .notDetermined {
                Button("Grant access") { Task { await model.grantEventAccess() } }
                    .buttonStyle(.borderedProminent)
                    .axName("Grant calendar access")
            } else {
                Button("Open System Settings") { SystemLinks.calendarsPrivacy() }
                    .buttonStyle(.borderedProminent)
                    .axName("Open System Settings privacy calendars")
            }
            Button("Quit") { model.quit() }
                .axName("Quit Nudgely")
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var title: String {
        switch model.eventAccess {
        case .notDetermined: return "See what’s next"
        case .restricted: return "Calendar access is restricted"
        default: return "Calendar access is off"
        }
    }

    private var message: String {
        switch model.eventAccess {
        case .notDetermined:
            return "Nudgely reads the calendars already on this Mac so it can show your day, nudge you before meetings, and find time to focus."
        case .restricted:
            return "This Mac is restricting calendar access. A device manager or Screen Time setting has to allow it."
        default:
            return "Nudgely can’t show your day until calendar access is allowed in System Settings → Privacy & Security → Calendars."
        }
    }
}

struct EmptyCalendarsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(spacing: 12) {
            Text("No calendars yet")
                .font(.title3.weight(.semibold))
            Text("Add an account in System Settings → Internet Accounts. Nudgely reads whatever Calendar already syncs.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Button("Open Internet Accounts") { SystemLinks.internetAccounts() }
                .buttonStyle(.borderedProminent)
                .axName("Open Internet Accounts")
            Button("Quit") { model.quit() }
                .axName("Quit Nudgely")
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct FilteredEmptyView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(spacing: 12) {
            Text("Every calendar is hidden")
                .font(.title3.weight(.semibold))
            Button("Settings") { model.openSettings() }
                .axName("Open settings")
            Button("Quit") { model.quit() }
                .axName("Quit Nudgely")
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
