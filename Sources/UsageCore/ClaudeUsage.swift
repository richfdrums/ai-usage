import Foundation

public struct UsageLimit: Codable, Equatable, Identifiable, Sendable {
    public var label: String
    public var percentUsed: Double
    public var resetsAt: Date?
    public var id: String { label }

    public init(label: String, percentUsed: Double, resetsAt: Date?) {
        self.label = label
        self.percentUsed = percentUsed
        self.resetsAt = resetsAt
    }

    /// Length of the limit's window: 5 hours for sessions, 7 days for weekly limits.
    public var window: TimeInterval? {
        let l = label.lowercased()
        if l.contains("session") { return 5 * 3600 }
        if l.contains("week") { return 7 * 86400 }
        return nil
    }

    /// Fraction of the window that has gone by, 0...1.
    public func elapsedFraction(at now: Date) -> Double? {
        guard let window, let resetsAt else { return nil }
        let f = 1 - resetsAt.timeIntervalSince(now) / window
        return (0...1).contains(f) ? f : nil
    }

    /// When the limit would be reached at the average rate so far.
    /// Nil if it would reset first, or if it is too early in the window to say.
    public func projectedLimitDate(asOf now: Date) -> Date? {
        guard let window, let resetsAt, let f = elapsedFraction(at: now),
              f >= 0.05, percentUsed > 0, percentUsed < 100 else { return nil }
        let hit = now.addingTimeInterval((100 - percentUsed) / percentUsed * f * window)
        return hit < resetsAt ? hit : nil
    }
}

public enum UsageError: LocalizedError, Equatable {
    case message(String)
    public var errorDescription: String? {
        if case .message(let m) = self { return m }
        return nil
    }
}

public enum ClaudeUsageParser {
    /// Parses the output of `claude -p /usage --output-format json`.
    public static func parse(json data: Data, now: Date = Date()) throws -> [UsageLimit] {
        struct Envelope: Decodable { var result: String?; var is_error: Bool? }
        guard let env = try? JSONDecoder().decode(Envelope.self, from: data), let text = env.result else {
            throw UsageError.message("Claude Code returned output this app doesn't understand.")
        }
        if env.is_error == true { throw UsageError.message(String(text.prefix(160))) }
        let limits = parse(text: text, now: now)
        guard !limits.isEmpty else {
            throw UsageError.message("No limits in Claude Code's output. Check that `claude` is signed in, or its format may have changed.")
        }
        return limits
    }

    /// Reads lines like
    /// `Current session: 12% used · 1h 36m of 5h · resets Dec 30 at 5:30pm (America/New_York)`
    static func parse(text: String, now: Date) -> [UsageLimit] {
        let line = #/^\s*Current ([^:]+):\s*(\d+(?:\.\d+)?)% used(.*)$/#
        return text.split(whereSeparator: \.isNewline).compactMap { raw in
            guard let m = String(raw).wholeMatch(of: line), let pct = Double(m.2) else { return nil }
            let label = m.1.prefix(1).uppercased() + m.1.dropFirst()
            return UsageLimit(label: label, percentUsed: pct, resetsAt: parseReset(String(m.3), now: now))
        }
    }

    static func parseReset(_ s: String, now: Date) -> Date? {
        let pattern = #/resets (?:([A-Z][a-z]{2}) (\d{1,2})(?:, (\d{4}))? at )?(\d{1,2})(?::(\d{2}))?(am|pm)(?: \(([^)]+)\))?/#
        guard let m = s.firstMatch(of: pattern), let h = Int(m.4) else { return nil }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = m.7.flatMap { TimeZone(identifier: String($0)) } ?? .current
        var c = DateComponents()
        c.hour = h % 12 + (m.6 == "pm" ? 12 : 0)
        c.minute = m.5.flatMap { Int($0) } ?? 0

        guard let mon = m.1, let day = m.2.flatMap({ Int($0) }) else {
            // Time only: the next time the clock reads this.
            return cal.nextDate(after: now, matching: c, matchingPolicy: .nextTime)
        }
        let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        guard let mi = months.firstIndex(of: String(mon)) else { return nil }
        c.month = mi + 1
        c.day = day
        if let y = m.3.flatMap({ Int($0) }) {
            c.year = y
            return cal.date(from: c)
        }
        // No year given: choose the candidate nearest to now.
        let year = cal.component(.year, from: now)
        return (year - 1...year + 1).compactMap { y -> Date? in
            c.year = y
            return cal.date(from: c)
        }.min { abs($0.timeIntervalSince(now)) < abs($1.timeIntervalSince(now)) }
    }
}
