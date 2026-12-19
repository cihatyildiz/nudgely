import SwiftUI

enum NudgelyColor {
    static func color(hex: String) -> Color {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        guard cleaned.count == 6, let value = Int(cleaned, radix: 16) else { return .accentColor }
        return Color(
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255
        )
    }
}

struct CalendarBar: View {
    var hex: String
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        RoundedRectangle(cornerRadius: 2)
            .fill(NudgelyColor.color(hex: hex))
            .frame(width: contrast == .increased ? 4 : 3)
            .accessibilityHidden(true)
    }
}
