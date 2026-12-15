import Foundation
@preconcurrency import EventKit

/// Aggregates upcoming meetings from macOS Calendar (EventKit, including WeCom-synced calendars)
/// and direct WeCom ICS calendar subscription URLs (`https://...` or `webcal://...`).
public struct CalendarMeetingService: Sendable {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    /// Requests read-only calendar access (macOS 14+) and fetches upcoming events in the next 24 hours.
    public func fetchSystemCalendarEvents(now: Date = Date()) async -> [UpcomingMeetingEvent] {
        let store = EKEventStore()
        let status = EKEventStore.authorizationStatus(for: .event)
        let granted: Bool
        switch status {
        case .fullAccess, .authorized:
            granted = true
        case .notDetermined:
            granted = (try? await store.requestFullAccessToEvents()) ?? false
        default:
            granted = false
        }
        guard granted else { return [] }

        let end = now.addingTimeInterval(24 * 3600)
        let predicate = store.predicateForEvents(withStart: now.addingTimeInterval(-3600), end: end, calendars: nil)
        let ekEvents = store.events(matching: predicate)
            .filter { !$0.isAllDay && $0.endDate > now }
            .sorted { $0.startDate < $1.startDate }

        return ekEvents.prefix(12).map { ev in
            let meetingLink = Self.extractMeetingURL(from: [ev.url?.absoluteString, ev.location, ev.notes])
            let calName = ev.calendar?.title ?? "系统日历"
            return UpcomingMeetingEvent(
                id: ev.eventIdentifier ?? UUID().uuidString,
                title: ev.title ?? "未命名日程",
                startDate: ev.startDate,
                endDate: ev.endDate,
                location: ev.location ?? "",
                meetingURL: meetingLink,
                sourceName: calName
            )
        }
    }

    /// Fetches and parses a WeCom / standard ICS subscription URL (`https://` or `webcal://`).
    public func fetchWeComICSEvents(from rawURL: String, now: Date = Date()) async -> [UpcomingMeetingEvent] {
        let trimmed = rawURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        let normalized = trimmed.hasPrefix("webcal://")
            ? "https://" + trimmed.dropFirst("webcal://".count)
            : trimmed
        guard let url = URL(string: normalized),
              let scheme = url.scheme?.lowercased(),
              scheme == "https" || scheme == "http" else {
            return []
        }

        var req = URLRequest(url: url)
        req.timeoutInterval = 10.0
        do {
            let (data, response) = try await session.data(for: req)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
                  let text = String(data: data, encoding: .utf8) else {
                return []
            }
            return Self.parseICSEvents(text, now: now, sourceName: "企业微信")
        } catch {
            return []
        }
    }

    // shortcut: parses non-recurring VEVENT blocks; RRULE expansion can be added if users need recurring ICS rules.
    public static func parseICSEvents(_ icsText: String, now: Date = Date(), sourceName: String = "企业微信") -> [UpcomingMeetingEvent] {
        // Unfold RFC 5545 folded lines (CRLF/LF followed by space or tab)
        let unfolded = icsText
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\n ", with: "")
            .replacingOccurrences(of: "\n\t", with: "")

        let windowEnd = now.addingTimeInterval(24 * 3600)
        var events: [UpcomingMeetingEvent] = []
        var inEvent = false
        var uid = ""
        var summary = ""
        var location = ""
        var desc = ""
        var urlField = ""
        var startDate: Date?
        var endDate: Date?

        for line in unfolded.components(separatedBy: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed == "BEGIN:VEVENT" {
                inEvent = true
                uid = ""
                summary = ""
                location = ""
                desc = ""
                urlField = ""
                startDate = nil
                endDate = nil
                continue
            }
            if trimmed == "END:VEVENT" {
                if inEvent, let start = startDate, !summary.isEmpty {
                    let end = endDate ?? start.addingTimeInterval(3600)
                    if end > now && start <= windowEnd {
                        let link = extractMeetingURL(from: [urlField, location, desc])
                        events.append(
                            UpcomingMeetingEvent(
                                id: uid.isEmpty ? "\(summary)_\(Int(start.timeIntervalSince1970))" : uid,
                                title: unescapeICS(summary),
                                startDate: start,
                                endDate: end,
                                location: unescapeICS(location),
                                meetingURL: link,
                                sourceName: sourceName
                            )
                        )
                    }
                }
                inEvent = false
                continue
            }
            guard inEvent, let colonIdx = trimmed.firstIndex(of: ":") else { continue }
            let rawKey = String(trimmed[..<colonIdx]).uppercased()
            let keyName = rawKey.split(separator: ";").first.map(String.init) ?? rawKey
            let value = String(trimmed[trimmed.index(after: colonIdx)...])

            switch keyName {
            case "UID": uid = value
            case "SUMMARY": summary = value
            case "LOCATION": location = value
            case "DESCRIPTION": desc = value
            case "URL": urlField = value
            case "DTSTART": startDate = parseICSDate(value)
            case "DTEND": endDate = parseICSDate(value)
            default: break
            }
        }

        return events.sorted { $0.startDate < $1.startDate }
    }

    public static func extractMeetingURL(from fields: [String?]) -> String? {
        let joined = fields.compactMap { $0 }.joined(separator: " ")
        guard !joined.isEmpty else { return nil }
        let pattern = #"https?://[^\s<>")\]\\]+"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(joined.startIndex..., in: joined)
        let matches = regex.matches(in: joined, range: range).compactMap { match -> String? in
            guard let r = Range(match.range, in: joined) else { return nil }
            return String(joined[r])
        }
        // Prioritize known meeting URLs (WeCom / Tencent Meeting / Feishu / Zoom / Teams)
        let priorityHosts = ["meeting.tencent.com", "work.weixin.qq.com", "wemeet", "feishu.cn", "larksuite.com", "zoom.us", "teams.microsoft.com"]
        if let preferred = matches.first(where: { url in priorityHosts.contains(where: { url.lowercased().contains($0) }) }) {
            return preferred
        }
        return matches.first
    }

    private static func parseICSDate(_ raw: String) -> Date? {
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        if value.hasSuffix("Z") {
            df.timeZone = TimeZone(secondsFromGMT: 0)
            df.dateFormat = "yyyyMMdd'T'HHmmss'Z'"
            return df.date(from: value)
        }
        df.timeZone = .current
        if value.contains("T") {
            df.dateFormat = "yyyyMMdd'T'HHmmss"
            return df.date(from: value)
        }
        return nil
    }

    private static func unescapeICS(_ text: String) -> String {
        text.replacingOccurrences(of: "\\n", with: "\n")
            .replacingOccurrences(of: "\\,", with: ",")
            .replacingOccurrences(of: "\\;", with: ";")
            .replacingOccurrences(of: "\\\\", with: "\\")
    }
}
