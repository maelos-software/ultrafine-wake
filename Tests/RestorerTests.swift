import CoreGraphics
import Foundation

/// Made-up monitors that note every change in order, together with the holds. Waits last until the test
/// ends them.
@MainActor
private final class FakeDisplays: Displays {
    struct Monitor {
        let id: CGDirectDisplayID
        var level: Float?
    }

    var canSetBrightness = true
    var monitors: [Monitor]
    /// Which changes macOS refuses, counted from 1 for each monitor.
    var refused: [CGDirectDisplayID: Set<Int>] = [:]

    /// Such as "1 98.0%" for a change of display 1 and "hold 0.15" for a hold.
    private(set) var events: [String] = []
    /// The exact levels of all changes.
    private(set) var levels: [Float] = []
    private(set) var waits: [Duration] = []
    /// What the overview said about the last attempt each time `onChange` was called.
    private(set) var reported: [Bool?] = []
    private var changes: [CGDirectDisplayID: Int] = [:]
    private var waiting: [CheckedContinuation<Void, Never>] = []

    init(_ monitors: Monitor...) {
        self.monitors = monitors
    }

    func makeRestorer() -> Restorer {
        let restorer = Restorer(
            self,
            wait: { duration in
                self.waits.append(duration)
                await withCheckedContinuation { self.waiting.append($0) }
            },
            hold: { self.events.append("hold \($0)") }
        )
        restorer.onChange = { [unowned self, unowned restorer] in
            reported.append(restorer.overview.lastAttempt?.succeeded)
        }
        return restorer
    }

    /// Ends the oldest wait, even that of a cancelled send, and lets everything that follows run.
    func endWait() async {
        await runTasks()
        if !waiting.isEmpty { waiting.removeFirst().resume() }
        await runTasks()
    }

    func runTasks() async {
        for _ in 0..<20 { await Task.yield() }
    }

    func takeEvents() -> [String] {
        defer { events = [] }
        return events
    }

    func ultraFines() -> [CGDirectDisplayID] {
        monitors.map(\.id)
    }

    func brightness(of display: CGDirectDisplayID) -> Float? {
        monitors.first { $0.id == display }?.level
    }

    func setBrightness(of display: CGDirectDisplayID, to level: Float) -> Bool {
        events.append("\(display) " + String(format: "%.1f%%", level * 100))
        levels.append(level)
        changes[display, default: 0] += 1
        guard let index = monitors.firstIndex(where: { $0.id == display }),
              refused[display]?.contains(changes[display]!) != true else { return false }
        monitors[index].level = level
        return true
    }
}

@MainActor
func testRestorer(_ t: inout Runner) async {
    // MARK: unlock

    do {
        let displays = FakeDisplays(.init(id: 1, level: 1))
        let restorer = displays.makeRestorer()
        restorer.screenUnlocked()
        await displays.runTasks()
        t.equal(displays.waits, [.milliseconds(1500)], "unlock: waits 1.5 s")
        t.equal(displays.events, [], "unlock: sends nothing before the wait is over")
        displays.monitors[0].level = 0.8
        let start = Date()
        await displays.endWait()
        t.equal(displays.takeEvents(), ["1 78.0%", "hold 0.15", "1 80.0%"],
                "unlock: goes 2% away, holds and ends at the level stored after the wait")
        t.equal(displays.reported, [true], "unlock: reports the success once")
        t.check(restorer.overview.lastAttempt.map { (start...Date()).contains($0.date) } == true,
                "unlock: the attempt has the time of the send")

        displays.monitors[0].level = 0.6
        restorer.screenUnlocked()
        await displays.endWait()
        t.equal(displays.takeEvents(), ["1 58.0%", "hold 0.15", "1 60.0%"], "next unlock: sends the newer level")
    }

    // MARK: levels

    for (level, expected, name) in [
        (0, 0.02, "0 goes up"),
        (Restorer.step.nextDown, 0.04, "just below the step goes up"),
        (Restorer.step, 0, "exactly the step goes down to 0"),
        (1, 0.98, "1 goes down"),
    ] as [(Float, Float, String)] {
        let displays = FakeDisplays(.init(id: 1, level: level))
        displays.makeRestorer().resend(because: "test")
        t.check(displays.levels.first.map { abs($0 - expected) < 0.000001 } == true, "level in between: \(name)")
    }
    do {
        let edges = [Restorer.step, 1 - Restorer.step].flatMap { [$0.nextDown, $0, $0.nextUp] }
        let levels = (0...10_000).map { Float($0) / 10_000 } + edges + [.leastNonzeroMagnitude, Float(1).nextDown]
        var wrongEnd: [Float] = [], invalid: [Float] = [], wrongStep: [Float] = []
        for level in levels {
            let displays = FakeDisplays(.init(id: 1, level: level))
            displays.makeRestorer().resend(because: "test")
            if displays.levels.count != 2 || displays.levels.last != level { wrongEnd.append(level) }
            let between = displays.levels.first ?? .nan
            if !(0...1).contains(between) { invalid.append(level) }
            if !(abs(abs(between - level) - 0.02) < 0.000001) { wrongStep.append(level) }
        }
        t.equal(wrongEnd, [], "every level from 0 to 1: two changes, and the last is exactly that level")
        t.equal(invalid, [], "every level from 0 to 1: the level in between is valid")
        t.equal(wrongStep, [], "every level from 0 to 1: the level in between is 2% away")
    }
    for level in [nil, Float(0).nextDown, Float(1).nextUp, .nan, .infinity, -.infinity] as [Float?] {
        let name = String(describing: level)
        let alone = FakeDisplays(.init(id: 1, level: level))
        let restorer = alone.makeRestorer()
        restorer.resend(because: "test")
        t.equal(alone.events, [], "unusable level \(name): neither a change nor a hold")
        t.equal(alone.reported, [false], "unusable level \(name): reported as a failure")

        let displays = FakeDisplays(.init(id: 1, level: level), .init(id: 2, level: 0.5))
        let both = displays.makeRestorer()
        both.resend(because: "test")
        t.equal(displays.events, ["2 48.0%", "hold 0.15", "2 50.0%"], "unusable level \(name): the other monitor is sent")
        t.equal(displays.reported, [false], "unusable level \(name) on one of two: reported as a failure")
    }

    // MARK: several monitors

    do {
        let displays = FakeDisplays(.init(id: 1, level: 1), .init(id: 2, level: 0.5))
        let restorer = displays.makeRestorer()
        restorer.screenUnlocked()
        await displays.endWait()
        t.equal(displays.takeEvents(), ["1 98.0%", "2 48.0%", "hold 0.15", "1 100.0%", "2 50.0%"],
                "two monitors: both move away, one hold, each ends at its own level")
        t.equal(displays.reported, [true], "two monitors: one success for both")

        restorer.screenUnlocked()
        await displays.runTasks()
        displays.monitors = [.init(id: 1, level: 1), .init(id: 3, level: 0.4)]
        await displays.endWait()
        t.equal(displays.events, ["1 98.0%", "3 38.0%", "hold 0.15", "1 100.0%", "3 40.0%"],
                "monitors replaced during the wait: sends to those connected after it")
        t.equal(displays.reported, [true, true], "monitor disconnected during the wait: doesn't count as a failure")
    }

    // MARK: refused changes

    for (refused, expected, name) in [
        ([1: [1]], ["1 98.0%", "2 48.0%", "hold 0.15", "2 50.0%"], "first change of the first monitor"),
        ([2: [1]], ["1 98.0%", "2 48.0%", "hold 0.15", "1 100.0%"], "first change of the second monitor"),
        ([1: [2]], ["1 98.0%", "2 48.0%", "hold 0.15", "1 100.0%", "2 50.0%"], "second change of the first monitor"),
        ([2: [2]], ["1 98.0%", "2 48.0%", "hold 0.15", "1 100.0%", "2 50.0%"], "second change of the second monitor"),
        ([1: [1], 2: [1]], ["1 98.0%", "2 48.0%"], "first change of both monitors"),
    ] as [([CGDirectDisplayID: Set<Int>], [String], String)] {
        let displays = FakeDisplays(.init(id: 1, level: 1), .init(id: 2, level: 0.5))
        displays.refused = refused
        let restorer = displays.makeRestorer()
        restorer.resend(because: "test")
        t.equal(displays.events, expected, "refused, \(name): the changes that are sent")
        t.equal(displays.reported, [false], "refused, \(name): reported as a failure")
        restorer.resend(because: "test")
        t.equal(displays.reported, [false, true], "refused, \(name): a later success replaces the failure")
    }

    // MARK: second unlock during the wait

    do {
        let displays = FakeDisplays(.init(id: 1, level: 1))
        let restorer = displays.makeRestorer()
        restorer.screenUnlocked()
        await displays.runTasks()
        restorer.screenUnlocked()
        await displays.endWait()
        t.equal(displays.events, [], "second unlock during the wait: the first one sends nothing")
        await displays.endWait()
        t.equal(displays.events, ["1 98.0%", "hold 0.15", "1 100.0%"], "second unlock during the wait: one send")
        t.equal(displays.reported, [true], "second unlock during the wait: one attempt")
    }

    // MARK: Fix Brightness Now

    do {
        let displays = FakeDisplays(.init(id: 1, level: 0.7))
        let restorer = displays.makeRestorer()
        restorer.resend(because: "test")
        t.equal(displays.events, ["1 68.0%", "hold 0.15", "1 70.0%"], "menu: sends the stored level right away")
        t.equal(displays.waits, [], "menu: doesn't wait")
        t.equal(displays.reported, [true], "menu: reports the success")
    }
    do {
        let displays = FakeDisplays(.init(id: 1, level: 1))
        let restorer = displays.makeRestorer()
        restorer.screenUnlocked()
        await displays.runTasks()
        displays.monitors[0].level = 0.8
        restorer.resend(because: "test")
        t.equal(displays.takeEvents(), ["1 78.0%", "hold 0.15", "1 80.0%"], "menu during the wait: sends the level stored now")
        await displays.endWait()
        t.equal(displays.events, [], "menu during the wait: the pending send is cancelled")
        t.equal(displays.reported, [true], "menu during the wait: one attempt")
    }

    // MARK: overview

    do {
        let displays = FakeDisplays()
        let restorer = displays.makeRestorer()
        restorer.screenUnlocked()
        await displays.endWait()
        restorer.resend(because: "test")
        t.equal(displays.events, [], "no UltraFine: neither a change nor a hold")
        t.equal(displays.reported, [], "no UltraFine: nothing to report")
        t.equal(restorer.overview, Overview(isSupported: true, monitors: 0, lastAttempt: nil), "no UltraFine: no attempt")

        displays.monitors = [.init(id: 1, level: 1), .init(id: 2, level: 1)]
        displays.canSetBrightness = false
        t.equal(restorer.overview, Overview(isSupported: false, monitors: 2, lastAttempt: nil),
                "overview: follows the monitors and what macOS supports")
    }
}
