import Foundation

public enum AgendaNavigation {
    /// The agenda row arrow keys should land on. Stays put at either end.
    public static func entry(after current: String?, in ids: [String], step: Int) -> String? {
        guard !ids.isEmpty else { return nil }
        guard let current, let index = ids.firstIndex(of: current) else {
            return step < 0 ? ids[ids.count - 1] : ids[0]
        }
        let next = index + step
        guard ids.indices.contains(next) else { return ids[index] }
        return ids[next]
    }
}
