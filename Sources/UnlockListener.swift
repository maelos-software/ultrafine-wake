import Foundation

/// Reports when the screen is unlocked. macOS doesn't document this notification.
@MainActor
final class UnlockListener: NSObject {
    private let onUnlock: () -> Void

    init(onUnlock: @escaping () -> Void) {
        self.onUnlock = onUnlock
        super.init()
        // Without deliverImmediately, macOS may hold it back while the app isn't the active one, which a
        // menu bar app almost never is.
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(unlocked), name: .init("com.apple.screenIsUnlocked"), object: nil,
            suspensionBehavior: .deliverImmediately
        )
    }

    @objc private func unlocked() { onUnlock() }
}
