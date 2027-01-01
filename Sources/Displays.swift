import CoreGraphics
import Foundation

/// The LG monitors whose brightness macOS sets itself. LG also sells UltraFine monitors where it can't.
enum UltraFine {
    /// macOS reports LG as 0x9E6D or, for the same monitors on some Macs, as 0x1E6D.
    private static let vendors: Set<UInt32> = [0x9E6D, 0x1E6D]
    private static let names: [UInt32: String] = [
        0x5B11: "UltraFine 5K (27MD5KA or 27MD5KB)",
        0x5B74: "UltraFine 5K (27MD5KL)",
        0x5B10: "UltraFine 4K (22MD4KA)",
        0x5B7B: "UltraFine 4K (24MD4KL)",
    ]

    /// Nil for any other monitor.
    static func name(vendor: UInt32, model: UInt32) -> String? {
        vendors.contains(vendor) ? names[model] : nil
    }
}

/// The monitors as the rest of the app sees them, so that tests can use made-up ones.
@MainActor
protocol Displays {
    /// Whether this version of macOS still has the calls that set the brightness.
    var canSetBrightness: Bool { get }
    func ultraFines() -> [CGDirectDisplayID]
    /// The level that macOS has stored, from 0 to 1. The monitor itself may be at another one.
    func brightness(of display: CGDirectDisplayID) -> Float?
    func setBrightness(of display: CGDirectDisplayID, to level: Float) -> Bool
}

/// The connected monitors. macOS has no public API for the brightness of an external monitor, so this uses
/// DisplayServices, the private framework behind macOS's own brightness slider.
struct MacDisplays: Displays {
    private typealias Getter = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    private typealias Setter = @convention(c) (CGDirectDisplayID, Float) -> Int32
    private let getter: Getter?
    private let setter: Setter?

    init() {
        let handle = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_NOW)
        getter = handle.flatMap { dlsym($0, "DisplayServicesGetBrightness") }
            .map { unsafeBitCast($0, to: Getter.self) }
        setter = handle.flatMap { dlsym($0, "DisplayServicesSetBrightness") }
            .map { unsafeBitCast($0, to: Setter.self) }
    }

    var canSetBrightness: Bool { getter != nil && setter != nil }

    func ultraFines() -> [CGDirectDisplayID] {
        connected().filter { name(of: $0) != nil }
    }

    func brightness(of display: CGDirectDisplayID) -> Float? {
        var level: Float = -1
        guard let getter, getter(display, &level) == 0 else { return nil }
        return level
    }

    func setBrightness(of display: CGDirectDisplayID, to level: Float) -> Bool {
        guard let setter else { return false }
        return setter(display, level) == 0
    }

    func printStatus() {
        if !canSetBrightness { print("This version of macOS doesn't have the calls that set the brightness.") }
        for display in connected() {
            let numbers = String(
                format: "vendor 0x%04X, model 0x%04X", CGDisplayVendorNumber(display), CGDisplayModelNumber(display)
            )
            print("display \(display): \(name(of: display) ?? "not a supported UltraFine"), \(numbers), "
                + "brightness \(percent(brightness(of: display)))")
        }
    }

    private func name(of display: CGDirectDisplayID) -> String? {
        UltraFine.name(vendor: CGDisplayVendorNumber(display), model: CGDisplayModelNumber(display))
    }

    private func connected() -> [CGDirectDisplayID] {
        var ids = [CGDirectDisplayID](repeating: 0, count: 16)
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(UInt32(ids.count), &ids, &count) == .success else { return [] }
        return Array(ids.prefix(Int(count)))
    }
}

func percent(_ level: Float?) -> String {
    level.map { String(format: "%.1f%%", $0 * 100) } ?? "unknown"
}
