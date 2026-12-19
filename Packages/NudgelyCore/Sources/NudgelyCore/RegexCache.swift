import Foundation

/// Compiles each case-insensitive pattern once. Link detection and quick add parsing run on
/// every refresh and every row, so compiling a fresh `NSRegularExpression` each time adds up.
final class RegexCache: @unchecked Sendable {
    static let shared = RegexCache()

    private var expressions: [String: NSRegularExpression] = [:]
    private let lock = NSLock()

    func expression(_ pattern: String) -> NSRegularExpression? {
        lock.lock()
        defer { lock.unlock() }
        if let cached = expressions[pattern] { return cached }
        guard let compiled = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        expressions[pattern] = compiled
        return compiled
    }
}
