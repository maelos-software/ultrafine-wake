# UltraFine Wake

A macOS menu bar app in Swift that sends an LG UltraFine its brightness again after an unlock, because
the monitor sometimes wakes dimmer than macOS believes. The README explains the fault and the fix.

## Commands

```bash
./test.sh                                 # compile and run the tests
./build.sh                                # build ".build/UltraFine Wake.app"
shellcheck *.sh Icon/*.sh && plutil -lint *.plist
```

Before you call a change finished, run all three.

`".build/UltraFine Wake.app/Contents/MacOS/ultrafine-wake" --status` prints the connected monitors with
their vendor and model numbers and exits. It changes nothing.

## The user's real monitor

Someone may be working on the machine you work on.

- Try changes with `./test.sh` and `--status`.
- Ask the user before you run `./install.sh`, open the app, change the brightness, lock the screen or put
  the display to sleep. Two running copies would both write the brightness.
- `./release.sh` uploads the app to Apple, `./release.sh --publish` creates a public release and
  `./update-tap.sh` changes the public Homebrew tap. Run them only when the user asks for it.

## How this project works

- `Restorer` decides what to send after the unlock, and `Overview` holds what the menu says. They get the
  monitors through the `Displays` protocol and the waiting from the caller, so they can be tested.
  `MacDisplays` talks to macOS, `UnlockListener` listens for the unlock and `StatusMenu` draws the menu.
  Those three have no tests, so put new decisions in the others.
- The app only ever sends the level that macOS has stored at that moment. Don't remember an older one.
  Automatic brightness, the keys on the lock screen and the slider may have changed it since.
- The two changes in `Restorer.resend` run without a suspension in between. Another call that got in
  between would take the level in between for the right one.
- `UltraFine` in `Displays.swift` lists the supported monitors. Add only models whose brightness macOS sets
  itself. The vendor and model numbers are the ones `--status` prints, which aren't the USB ones.
- DisplayServices is a private framework. Load it with `dlopen`, so that the app still starts and says so
  when a macOS version doesn't have it.
- Use only frameworks that come with macOS, and keep the menu a plain `NSMenu` without windows. The one
  dialog confirms hiding the icon, because the user has to know how to get it back.
- `test.sh` lists the source files it compiles. Add a new testable file there, and call its test
  function in `Tests/TestMain.swift`.
- The app runs on macOS 14 and later. The compiler doesn't notice an SF Symbol that is newer than that,
  and the menu bar item vanishes without an image, so `MenuBarIcon` draws its own.
- `docs/menu-light.png` and `docs/menu-dark.png` show the menu with a made-up monitor. Take new ones when
  the menu changes, on GitHub's page colors `#ffffff` and `#0d1117`.
- After changing `Icon/AppIcon.svg`, run `Icon/make-icns.sh` and keep `MenuBarIcon` in line with it.
- For a release, raise both version strings in `Info.plist`, push, wait for CI and run `./release.sh`
  with `--publish`. Releases are built and signed on the maintainer's Mac, never in CI. GitHub locks a
  published release, so a mistake needs a new version.
- `release.sh` ends with `update-tap.sh`, which points the cask in maelos-software/homebrew-tap to the new
  release. If only that step fails, run `./update-tap.sh` again.
- Pin every GitHub action to a commit, with its version in a comment, so that Dependabot can update it.
  Run `actionlint` and `zizmor .github` after changing a workflow.

## Shared rules

- Match the existing patterns. Look for a component, helper or convention that already does the
  job before you add one.
- Don't commit, push, merge, deploy or publish unless you were asked to do that step.
- Use Conventional Commits, with an imperative summary and no trailing period.
- Run the project's checks before you call work finished, and say what you didn't run. Don't
  weaken a test or skip a hook to make them pass.
- Test decisions, error paths and anything that would hurt if it broke. There is no coverage
  target.
- Write no comment unless it gives a reason the code can't show, and never the history of the
  change. Public API docs are exempt.
- Never commit secrets or `.env` files.
- Write docs and copy in plain, full sentences. Don't use em dashes, filler or a closing
  recap.
