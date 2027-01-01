// UltraFine Wake: sends an LG UltraFine its brightness again after the screen is unlocked, because the
// monitor sometimes wakes up dimmer than macOS believes.
//
// Usage:
//   ultrafine-wake           run in the menu bar
//   ultrafine-wake --status  print the connected monitors and their brightness, then exit

import AppKit

setvbuf(stdout, nil, _IOLBF, 0)

switch Array(CommandLine.arguments.dropFirst()) {
case []:
    logToFile()
    let restorer = Restorer(MacDisplays())
    let statusMenu = StatusMenu(restorer)
    let listener = UnlockListener(onUnlock: restorer.screenUnlocked)
    let app = NSApplication.shared
    app.delegate = statusMenu

    if !UserDefaults.standard.bool(forKey: "hasLaunched") {
        UserDefaults.standard.set(true, forKey: "hasLaunched")
        StatusMenu.setLoginItem(true)
    }
    log("started. \(restorer.overview.headline)")
    withExtendedLifetime((statusMenu, listener)) { app.run() }

case ["--status"]:
    MacDisplays().printStatus()

default:
    FileHandle.standardError.write(Data("usage: ultrafine-wake [--status]\n".utf8))
    exit(2)
}
