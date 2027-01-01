import Foundation

let logFile = URL.libraryDirectory.appending(path: "Logs/ultrafine-wake/ultrafine-wake.log")

private let timestamp: DateFormatter = {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS"
    return formatter
}()

func log(_ message: String) {
    print("\(timestamp.string(from: Date())) \(message)")
}

/// Sends everything printed from now on to the log file. If that can't be opened, the output stays where
/// it was.
func logToFile() {
    try? FileManager.default.createDirectory(at: logFile.deletingLastPathComponent(), withIntermediateDirectories: true)
    guard let file = fopen(logFile.path, "a") else {
        NSLog("could not open %@", logFile.path)
        return
    }
    dup2(fileno(file), STDOUT_FILENO)
    dup2(fileno(file), STDERR_FILENO)
    fclose(file)
}
