import Foundation
import Testing
@testable import UsageCore

private func date(_ s: String) -> Date { ISO8601DateFormatter().date(from: s)! }
private let now = date("2026-12-30T14:06:00-05:00")

@Test func parsesRealOutput() throws {
    let result = """
    You are currently using your subscription to power your Claude Code usage

    Current session: 12% used · 1h 36m of 5h · resets Dec 30 at 5:30pm (America/New_York)
    Current week (all models): 24% used · day 5 of 7 · resets Jan 2, 2027 at 3am (America/New_York)

    Last 24h · 141 requests · 4 sessions
      55%  Start fresh when you switch tasks · run /clear
    """
    let json = try JSONSerialization.data(withJSONObject: ["result": result, "is_error": false])
    #expect(try ClaudeUsageParser.parse(json: json, now: now) == [
        UsageLimit(label: "Session", percentUsed: 12, resetsAt: date("2026-12-30T17:30:00-05:00")),
        UsageLimit(label: "Week (all models)", percentUsed: 24, resetsAt: date("2027-01-02T03:00:00-05:00")),
    ])
}

@Test func resetVariants() {
    #expect(ClaudeUsageParser.parseReset("resets Jan 2 at 3am (America/New_York)", now: now) == date("2027-01-02T03:00:00-05:00"))
    #expect(ClaudeUsageParser.parseReset("resets 12:15am (America/New_York)", now: now) == date("2026-12-31T00:15:00-05:00"))
    #expect(ClaudeUsageParser.parseReset("", now: now) == nil)
}

@Test func unrecognizedOutputIsAnError() {
    for s in ["not json", #"{"result":"Please run /login"}"#, #"{"result":"boom","is_error":true}"#] {
        #expect(throws: UsageError.self) { try ClaudeUsageParser.parse(json: Data(s.utf8), now: now) }
    }
}

@Test func pace() {
    // Halfway through a session.
    let reset = now.addingTimeInterval(2.5 * 3600)
    let fast = UsageLimit(label: "Session", percentUsed: 80, resetsAt: reset)
    let slow = UsageLimit(label: "Session", percentUsed: 40, resetsAt: reset)
    #expect(abs(fast.projectedLimitDate(asOf: now)!.timeIntervalSince(now) - 2250) < 1)
    #expect(slow.projectedLimitDate(asOf: now) == nil)
}

@Test func openRouter() throws {
    let ok = Data(#"{"data":{"total_credits":100.5,"total_usage":25.75}}"#.utf8)
    #expect(try OpenRouter.parse(ok, status: 200).remaining == 74.75)
    for s in [401, 403, 429, 500] {
        #expect(throws: UsageError.self) { try OpenRouter.parse(ok, status: s) }
    }
}
