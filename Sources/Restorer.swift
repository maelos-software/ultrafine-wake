import CoreGraphics
import Foundation

/// Sends every UltraFine its brightness again after the screen is unlocked.
@MainActor
final class Restorer {
    /// Until the monitor is awake and macOS has sent it the level that it may drop.
    static let settleTime: Duration = .milliseconds(1500)
    /// How long the monitor stays at the level in between, in seconds.
    static let stepTime: TimeInterval = 0.15
    /// Too small to notice.
    static let step: Float = 0.02

    var onChange: () -> Void = {}

    private let displays: any Displays
    private let wait: @MainActor (Duration) async -> Void
    private let hold: (TimeInterval) -> Void
    private var lastAttempt: Overview.Attempt?
    private var pending: Task<Void, Never>?

    init(
        _ displays: any Displays,
        wait: @escaping @MainActor (Duration) async -> Void = { try? await Task.sleep(for: $0) },
        hold: @escaping (TimeInterval) -> Void = { Thread.sleep(forTimeInterval: $0) }
    ) {
        self.displays = displays
        self.wait = wait
        self.hold = hold
    }

    var overview: Overview {
        Overview(
            isSupported: displays.canSetBrightness, monitors: displays.ultraFines().count, lastAttempt: lastAttempt
        )
    }

    func screenUnlocked() {
        pending?.cancel()
        pending = Task {
            await wait(Self.settleTime)
            if !Task.isCancelled { resend(because: "unlocked") }
        }
    }

    /// Moves every UltraFine a little away from the level that macOS has stored and back, because macOS
    /// doesn't pass on a level that it believes is set already. It never suspends, because another call in
    /// between would take the level in between for the right one.
    func resend(because reason: String) {
        pending?.cancel()
        let ultraFines = displays.ultraFines()
        guard !ultraFines.isEmpty else {
            log("\(reason), no UltraFine connected")
            return
        }

        var moved: [(display: CGDirectDisplayID, level: Float)] = []
        for display in ultraFines {
            guard let level = displays.brightness(of: display), (0...1).contains(level) else {
                log("\(reason), display \(display) doesn't say how bright it is, so nothing was sent")
                continue
            }
            let detour = level >= Self.step ? level - Self.step : level + Self.step
            guard displays.setBrightness(of: display, to: detour) else {
                log("\(reason), display \(display) didn't accept a new brightness")
                continue
            }
            moved.append((display, level))
        }
        if !moved.isEmpty { hold(Self.stepTime) }
        var sent = 0
        for (display, level) in moved {
            if displays.setBrightness(of: display, to: level) {
                sent += 1
                log("\(reason), sent \(percent(level)) to display \(display) again")
            } else {
                log("\(reason), display \(display) didn't go back to \(percent(level)) and is slightly off")
            }
        }
        lastAttempt = Overview.Attempt(date: Date(), succeeded: sent == ultraFines.count)
        onChange()
    }
}
