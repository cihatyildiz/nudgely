import SwiftUI

enum NudgelyMetrics {
    static let cardRadius: CGFloat = 10
    static let buttonRadius: CGFloat = 6
}

extension View {
    /// 6 pt button corners for every button under this view.
    func nudgelyButtons() -> some View {
        buttonBorderShape(.roundedRectangle(radius: NudgelyMetrics.buttonRadius))
    }

    /// 10 pt card. Neutral fill, with a stronger edge when Increase Contrast is on.
    func nudgelyCard() -> some View {
        modifier(NudgelyCard())
    }

    /// Menu bar popovers keep SwiftUI's spoken label, and also publish it as the
    /// accessibility identifier so the control has a name automation can read.
    func axName(_ name: String) -> some View {
        accessibilityLabel(name)
            .accessibilityIdentifier(name)
    }
}

private struct NudgelyCard: ViewModifier {
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        content
            .padding(8)
            .background {
                RoundedRectangle(cornerRadius: NudgelyMetrics.cardRadius, style: .continuous)
                    .fill(Color.primary.opacity(contrast == .increased ? 0.08 : 0.04))
            }
            .overlay {
                RoundedRectangle(cornerRadius: NudgelyMetrics.cardRadius, style: .continuous)
                    .strokeBorder(
                        Color.primary.opacity(contrast == .increased ? 0.7 : 0.12),
                        lineWidth: contrast == .increased ? 1.5 : 1
                    )
            }
    }
}
