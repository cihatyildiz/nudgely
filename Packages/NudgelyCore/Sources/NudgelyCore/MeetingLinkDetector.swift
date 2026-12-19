import Foundation

public struct DetectedMeetingLinks: Equatable, Sendable {
    public var primary: MeetingLink?
    public var secondary: [MeetingLink]

    public init(primary: MeetingLink?, secondary: [MeetingLink]) {
        self.primary = primary
        self.secondary = secondary
    }
}

public enum MeetingLinkDetector {
    public static func detect(
        url: URL?,
        location: String?,
        notes: String?,
        extraDomains: [String] = []
    ) -> DetectedMeetingLinks {
        var found: [URL] = []
        if let url {
            found.append(unwrap(url))
        }
        if let location {
            found.append(contentsOf: extract(from: location))
        }
        if let notes {
            found.append(contentsOf: extract(from: notes))
        }

        var seen: Set<String> = []
        var primary: MeetingLink?
        var secondary: [MeetingLink] = []
        for candidate in found {
            let cleaned = unwrap(candidate)
            let key = cleaned.absoluteString
            guard seen.insert(key).inserted else { continue }
            if let service = conferencingService(cleaned, extraDomains: extraDomains) {
                let link = MeetingLink(service: service, url: cleaned)
                if primary == nil {
                    primary = link
                } else {
                    secondary.append(link)
                }
            } else if let host = cleaned.host?.lowercased(), cleaned.scheme?.hasPrefix("http") == true {
                secondary.append(MeetingLink(service: .other(host: host), url: cleaned))
            }
        }
        return DetectedMeetingLinks(primary: primary, secondary: secondary)
    }

    static func extract(from text: String) -> [URL] {
        var urls: [URL] = []
        let patterns = [
            #"href\s*=\s*["']([^"']+)["']"#,
            #"<((?:zoommtg|zoomus)://[^>\s]+|https?://[^>\s]+)>"#,
            #"(?:zoommtg|zoomus)://[^\s<>\"']+"#,
            #"https?://[^\s<>\"']+"#
        ]
        for pattern in patterns {
            guard let expression = RegexCache.shared.expression(pattern) else { continue }
            let range = NSRange(text.startIndex..<text.endIndex, in: text)
            for match in expression.matches(in: text, range: range) {
                let group = match.numberOfRanges > 1 ? match.range(at: 1) : match.range
                guard let swiftRange = Range(group, in: text) else { continue }
                var raw = String(text[swiftRange])
                raw = raw.trimmingCharacters(in: CharacterSet(charactersIn: ".,;)]}>\"'"))
                if let url = URL(string: raw) {
                    urls.append(url)
                }
            }
        }
        return urls
    }

    /// Undoes link wrappers that hide the real meeting URL: Outlook Safe Links (`?url=`)
    /// and Google's redirect (`google.com/url?q=`), which Google Calendar puts around links in descriptions.
    public static func unwrap(_ url: URL) -> URL {
        let host = url.host?.lowercased() ?? ""
        let parameter: String
        if host == "safelinks.protection.outlook.com" || host.hasSuffix(".safelinks.protection.outlook.com") {
            parameter = "url"
        } else if (host == "google.com" || host == "www.google.com") && url.path == "/url" {
            parameter = "q"
        } else {
            return url
        }
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let value = components.queryItems?.first(where: { $0.name.caseInsensitiveCompare(parameter) == .orderedSame })?.value,
              let inner = URL(string: value) ?? value.removingPercentEncoding.flatMap(URL.init(string:)) else {
            return url
        }
        return inner
    }

    static func conferencingService(_ url: URL, extraDomains: [String]) -> MeetingService? {
        let scheme = url.scheme?.lowercased() ?? ""
        if scheme == "zoommtg" || scheme == "zoomus" {
            return .zoom
        }
        let host = url.host?.lowercased() ?? ""
        let path = url.path.lowercased()
        let isZoom = host == "zoom.us" || host.hasSuffix(".zoom.us") || host == "zoomgov.com" || host.hasSuffix(".zoomgov.com")
        if isZoom {
            // /j/ meetings, /w/ webinars, /my/ personal rooms, /s/ host start links.
            if path.contains("/j/") || path.contains("/w/") || path.contains("/my/") || path.contains("/s/") || path.contains("/join") {
                return .zoom
            }
            return nil
        }
        if host == "meet.google.com", path.split(separator: "/").count >= 1 {
            return .googleMeet
        }
        // Classic "/l/meetup-join/…" links and the newer short "/meet/<id>?p=…" links.
        if host == "teams.microsoft.com", path.contains("/l/meetup-join") || path.hasPrefix("/meet/") {
            return .teams
        }
        if host == "teams.live.com", path.contains("/meet") {
            return .teams
        }
        if host == "webex.com" || host.hasSuffix(".webex.com") {
            if path.contains("j.php") || path.contains("/meet") {
                return .webex
            }
        }
        if extraDomains.contains(where: { domain in
            let needle = domain.lowercased()
            return host == needle || host.hasSuffix("." + needle)
        }) {
            return .other(host: host)
        }
        return nil
    }
}
