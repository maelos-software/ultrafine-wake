import Foundation

/// What the menu says about the app and the monitor.
struct Overview: Equatable {
    struct Attempt: Equatable {
        let date: Date
        let succeeded: Bool
    }

    var isSupported = true
    var monitors = 0
    var lastAttempt: Attempt?

    var canResend: Bool { isSupported && monitors > 0 }

    /// Whether the app can't do its job. A hidden icon comes back then.
    var needsAttention: Bool {
        !isSupported || (monitors > 0 && lastAttempt?.succeeded == false)
    }

    func showsIcon(isHidden: Bool) -> Bool {
        !isHidden || needsAttention
    }

    var headline: String {
        if !isSupported { return "Doesn’t work with this macOS version" }
        if needsAttention { return "Couldn’t set the brightness" }
        switch monitors {
        case 0: return "No UltraFine connected"
        case 1: return "Watching your UltraFine"
        default: return "Watching \(monitors) UltraFines"
        }
    }

    func attemptText(now: Date) -> String? {
        guard let lastAttempt else { return nil }
        let isToday = Calendar.current.isDate(lastAttempt.date, inSameDayAs: now)
        let time = lastAttempt.date.formatted(date: .omitted, time: .shortened)
        let day = lastAttempt.date.formatted(.dateTime.month(.abbreviated).day())
        return (lastAttempt.succeeded ? "Brightness sent again " : "Last tried ")
            + (isToday ? "at \(time)" : "on \(day) at \(time)")
    }
}
