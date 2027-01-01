import Foundation

func testOverview(_ t: inout Runner) {
    let succeeded = Overview.Attempt(date: Date(timeIntervalSince1970: 1_700_000_000), succeeded: true)
    let failed = Overview.Attempt(date: Date(timeIntervalSince1970: 1_700_000_000), succeeded: false)
    let unsupported = "Doesn’t work with this macOS version"
    let refused = "Couldn’t set the brightness"

    // MARK: headline, canResend, needsAttention, showsIcon

    for (isSupported, monitors, attempt, headline, canResend, needsAttention) in [
        (false, 0, nil, unsupported, false, true),
        (false, 1, failed, unsupported, false, true),
        (true, 1, failed, refused, true, true),
        (true, 2, failed, refused, true, true),
        (true, 0, failed, "No UltraFine connected", false, false),
        (true, 0, nil, "No UltraFine connected", false, false),
        (true, 1, nil, "Watching your UltraFine", true, false),
        (true, 1, succeeded, "Watching your UltraFine", true, false),
        (true, 2, succeeded, "Watching 2 UltraFines", true, false),
    ] as [(Bool, Int, Overview.Attempt?, String, Bool, Bool)] {
        let overview = Overview(isSupported: isSupported, monitors: monitors, lastAttempt: attempt)
        let last = attempt.map { $0.succeeded ? "success" : "failure" } ?? "nothing"
        let name = "supported: \(isSupported), monitors: \(monitors), last: \(last)"
        t.equal(overview.headline, headline, "headline: \(name)")
        t.equal(overview.canResend, canResend, "canResend: \(name)")
        t.equal(overview.needsAttention, needsAttention, "needsAttention: \(name)")
        t.equal(overview.showsIcon(isHidden: true), needsAttention, "hidden icon: \(name)")
        t.check(overview.showsIcon(isHidden: false), "visible icon: \(name)")
    }

    // MARK: attemptText

    let midnight = Calendar.current.startOfDay(for: succeeded.date)
    let now = midnight.addingTimeInterval(600)
    let yesterday = midnight.addingTimeInterval(-600)
    t.equal(Overview().attemptText(now: now), nil, "attempt: nothing before the first one")
    for (succeeded, start) in [(true, "Brightness sent again "), (false, "Last tried ")] {
        func text(_ date: Date) -> String? {
            Overview(monitors: 1, lastAttempt: .init(date: date, succeeded: succeeded)).attemptText(now: now)
        }
        func time(_ date: Date) -> String { date.formatted(date: .omitted, time: .shortened) }
        let day = yesterday.formatted(.dateTime.month(.abbreviated).day())
        t.equal(text(midnight), "\(start)at \(time(midnight))", "attempt today: only the time, success: \(succeeded)")
        t.equal(text(yesterday), "\(start)on \(day) at \(time(yesterday))",
                "attempt 20 minutes ago but yesterday: names the day, success: \(succeeded)")
    }
}
