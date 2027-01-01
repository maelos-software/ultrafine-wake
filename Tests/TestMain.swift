// Tests for the decisions in Sources/. Run with ../test.sh.
// A tiny assertion runner keeps the build to a single swiftc call (no XCTest bundle or SwiftPM).

import Foundation

struct Runner {
    private(set) var passed = 0
    private(set) var failed = 0

    mutating func check(_ condition: Bool, _ name: String, file: StaticString = #file, line: UInt = #line) {
        if condition {
            passed += 1
        } else {
            failed += 1
            report("FAIL \(file):\(line): \(name)")
        }
    }

    mutating func equal<Value: Equatable>(
        _ actual: Value, _ expected: Value, _ name: String, file: StaticString = #file, line: UInt = #line
    ) {
        if actual != expected { report("  expected \(expected), got \(actual)") }
        check(actual == expected, name, file: file, line: line)
    }

    private func report(_ text: String) {
        FileHandle.standardError.write(Data("\(text)\n".utf8))
    }
}

@main
enum UltraFineWakeTests {
    @MainActor
    static func main() async {
        var t = Runner()
        testDisplays(&t)
        testOverview(&t)

        // Restorer logs to stdout. Failures go to stderr, so they stay visible.
        fflush(nil)
        let output = dup(STDOUT_FILENO)
        let nowhere = open("/dev/null", O_WRONLY)
        dup2(nowhere, STDOUT_FILENO)
        await testRestorer(&t)
        fflush(nil)
        dup2(output, STDOUT_FILENO)

        print("\(t.passed) passed, \(t.failed) failed")
        if t.failed > 0 { exit(1) }
    }
}
