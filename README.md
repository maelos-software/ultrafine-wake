<p align="center">
  <img src="Icon/AppIcon.svg" width="144" alt="App icon, a monitor that goes from dim to bright">
</p>

<h1 align="center">UltraFine Wake</h1>

<p align="center">
  <b>Your LG UltraFine is too dim after your Mac wakes up, but the brightness slider hasn't moved.</b><br>
  This little Mac app sets the brightness again every time you unlock.
</p>

<p align="center">
  <a href="https://github.com/maelos-software/ultrafine-wake/releases/latest"><b>Download for Mac</b></a> · free and open source
</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/menu-dark.png">
    <img src="docs/menu-light.png" width="660" alt="The menu after an unlock, when it says that the brightness was sent again at 9:41 AM, and while no UltraFine is connected">
  </picture>
</p>

You lock your Mac, get a coffee and come back. The UltraFine wakes up darker than you left it, even
though the brightness slider still shows 100%. You drag the slider down and back up and the monitor is
bright again, until the next time.

UltraFine Wake does that for you.

- **It works by itself.** About a second and a half after you unlock, it moves the brightness by 2% and
  back, which is too little to notice.
- **It keeps your brightness.** The monitor goes back to what the brightness slider shows.
- **It leaves other monitors alone.** Only an LG UltraFine is touched.
- **You set it up once.** It lives in your menu bar and opens when you log in.

<sub>UltraFine Wake is an independent project. It is not made by or associated with LG, the makers of the
UltraFine, or Apple. See the [disclaimer](#disclaimer).</sub>

## Install

You need a Mac with macOS 14 or later and one of the monitors [below](#monitors).

1. Download the zip from the
   [latest release](https://github.com/maelos-software/ultrafine-wake/releases/latest) and unpack it.
2. Move UltraFine Wake to your Applications folder and open it.

It doesn't need any permission. macOS tells you once that it opens at login.

With [Homebrew](https://brew.sh), use these commands instead. Homebrew asks for the `trust` line because
the app isn't in its own catalog. Open the app from your Applications folder afterwards.

```bash
brew tap maelos-software/tap
brew trust --cask maelos-software/tap/ultrafine-wake
brew install --cask ultrafine-wake
```

## Monitors

The app recognizes the UltraFine monitors whose brightness macOS controls itself.

| Monitor                             | Model            | Used with this fix |
| ----------------------------------- | ---------------- | ------------------ |
| UltraFine 5K, Thunderbolt only      | 27MD5KA, 27MD5KB | Yes                |
| UltraFine 5K, Thunderbolt and USB-C | 27MD5KL          | Not yet            |
| UltraFine 4K, 21.5 inch             | 22MD4KA          | Not yet            |
| UltraFine 4K, 23.7 inch             | 24MD4KL          | Not yet            |

The 27MD5KA and 27MD5KB report the same model number, so the app can't tell them apart. Owners of the
other models describe the same fault, so the fix should help there too. Please
[open an issue](https://github.com/maelos-software/ultrafine-wake/issues) and say whether it does.

Other LG monitors with UltraFine in their name aren't supported, because macOS can't set their
brightness.

## The menu

The top line says whether the app has found your monitor. Below it is the last time it sent the
brightness. The icon is dimmed while no UltraFine is connected and shows an exclamation mark when the
brightness couldn't be set.

- **Fix Brightness Now** does the same as an unlock. Use it if the monitor is dim at another time.
- **Open at Login** starts the app when you log in. It is on after the first start.
- **Show Log** opens `~/Library/Logs/ultrafine-wake/ultrafine-wake.log`.
- **Hide Menu Bar Icon** hides the icon while the app keeps running. To bring it back, open UltraFine Wake
  from your Applications folder. It also comes back when the brightness can't be set.

## How it works

When the display goes to sleep on the lock screen, the UltraFine sometimes wakes dimmer than the level
that macOS has stored. macOS sends the stored level when the monitor wakes, but it seems that the
monitor sometimes drops it. macOS believes that the level is set, so it doesn't send it again. Only a
different level reaches the monitor.

The app listens for the notification that macOS sends when the screen is unlocked. About 1.5 seconds
later it does this for each connected UltraFine.

1. It reads the level that macOS has stored, which is the one the brightness slider shows.
2. It sets a level 2% lower, or 2% higher if there is no room below.
3. After another 0.15 seconds it sets the level from step 1 again.

The app can't see how bright the panel really is, so it does this after every unlock, whether the
monitor was dim or not.

macOS has no public way to set the brightness of an external monitor. The app uses DisplayServices, the
private framework behind macOS's own brightness slider. It works with and without other brightness apps
such as BetterDisplay.

## The log

The log has a line for each monitor after every unlock and use of Fix Brightness Now.

| Line                                                | Meaning                                                                    |
| --------------------------------------------------- | -------------------------------------------------------------------------- |
| `unlocked, sent 100.0% to display 3 again`          | macOS accepted both changes. It doesn't say whether the monitor did.       |
| `no UltraFine connected`                            | Nothing was sent.                                                          |
| `doesn't say how bright it is, so nothing was sent` | macOS had no level for the monitor.                                        |
| `didn't accept a new brightness`                    | macOS refused the first change, so nothing was changed.                    |
| `didn't go back to 100.0% and is slightly off`      | macOS refused the second change. Move the brightness slider to correct it. |

## Uninstall

Turn off **Open at Login**, choose **Quit** and move UltraFine Wake from Applications to the Trash. If you
have hidden the icon, open the app first to bring it back. The log stays in
`~/Library/Logs/ultrafine-wake`.

## Limitations

- The app acts once after an unlock. If your Mac wakes without asking for your password, or the monitor
  takes longer than 1.5 seconds to wake up, choose Fix Brightness Now.
- The app can only help while the brightness slider shows the right level. It doesn't correct the slider.
- A future version of macOS may remove the private framework. The menu then says that the app doesn't
  work with it.

## Development

To build the app yourself, you need Xcode or the Command Line Tools with a compiler that supports
Swift 6. This builds it, installs it to `/Applications` and starts it. Run `./install.sh` again after
changing the source.

```bash
git clone https://github.com/maelos-software/ultrafine-wake.git
cd ultrafine-wake
./install.sh
```

These are the other commands.

```bash
./test.sh                                                              # run the tests
./build.sh                                                             # build the app in .build/
".build/UltraFine Wake.app/Contents/MacOS/ultrafine-wake" --status     # list the monitors and their brightness
```

The tests cover what is sent and in which order, the supported models and the menu's wording. They
use made-up monitors, so they never change your brightness.

`./release.sh` builds the app for Apple silicon and Intel, signs it with the maintainer's Developer
ID and has Apple notarize it. `./release.sh --publish` also uploads it as a GitHub release for the
version in `Info.plist`.

## Disclaimer

This is an independent project, not an official LG or Apple product. It is not made, endorsed or
supported by LG or Apple. Neither company is associated with it. LG is a trademark of LG Corp.
UltraFine is a trademark of LG Electronics Inc. Mac and macOS are trademarks of Apple Inc. The names are
used here only to say what the app works with. Please don't ask LG or Apple for help with this app.

## License

[MIT](LICENSE)
