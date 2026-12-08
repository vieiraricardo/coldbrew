<p align="center">
  <img src="coldbrew/Assets.xcassets/AppIcon.appiconset/icon_128x128@2x.png" width="128" height="128" alt="Cold Brew icon" />
</p>

# Cold Brew

Cold Brew is a macOS menu bar utility built to replace both `caffeinate` and Macs Fan Control in a single app — reading AppleSMC thermal sensors, running proactive fan curves or fixed fan speeds, and keeping a Mac awake with native IOKit power assertions.

## Features

- **Fan modes.** Switch between **Automatic** (stock macOS SMC control), **Smart** (proactive curves across **Gentle** starting at 58°C, **Balanced** at 52°C, and **Aggressive** at 46°C), and **Custom** (manual presets **Quiet**, **Medium**, **Cool**, and **Max**, plus synchronized or individual fan sliders).
- **Thermal safety.** Automatic mode resumes if the reference sensor reaches the configured safety threshold (92°C by default, with options from 85°C to 98°C).
- **Temperature sensors.** Polls AppleSMC keys every 2 seconds by default (configurable from 1 to 10 seconds), deduplicates Apple Silicon core triplets (`Tp*` and `Te*`) and GPU cluster pairs (`Tg*`), and lists all detected thermal sensors and disk drives in **Temperature Sensors** with Celsius and Fahrenheit switching.
- **Keep Awake.** Creates native IOKit `IOPMAssertionCreateWithName` assertions (`PreventUserIdleDisplaySleep`, or `PreventUserIdleSystemSleep` when **Allow display to dim** is enabled) with **Indefinite**, **30m**, **1h**, and **2h** timers. Cold Brew releases active assertions when disabled, expired, or on quit.
- **Menu bar and Preferences.** Configure **System**, **Light**, or **Dark** appearance, menu bar readouts (temperature, compact or full RPM, Keep Awake indicator), launch at macOS login, Smart curve hysteresis (40 to 150 RPM deadband) and idle behavior below the start temperature, and global shortcuts (`⌃⌥C` to toggle Keep Awake and `⌃⌥F` to open the Cold Brew window by default).
- **Automatic localization.** Follows the macOS system language via `coldbrew/Localizable.xcstrings`. Primary languages starting with `pt` load Brazilian Portuguese (`pt-BR`), while English and all other languages fall back to English (`en`).

## Screenshots

| Smart mode | Custom mode | Temperature sensors |
| :---: | :---: | :---: |
| <img src="screenshots/main-window.png" width="260" alt="Cold Brew Smart mode" /> | <img src="screenshots/custom-mode.png" width="260" alt="Cold Brew Custom mode" /> | <img src="screenshots/sensors.png" width="260" alt="Cold Brew Temperature Sensors" /> |

## Requirements

- macOS 27.0 or later (`MACOSX_DEPLOYMENT_TARGET = 27.0` in `coldbrew.xcodeproj/project.pbxproj`).
- Xcode 27.1 or later with an Apple Development signing identity.
- Administrator permission on the first switch to **Smart** or **Custom** mode to install the privileged SMC helper LaunchDaemon.
- App Sandbox stays disabled (`ENABLE_APP_SANDBOX = NO`) so the app can read `AppleSMC` and talk to the helper over Mach XPC.

## Repository layout

- `coldbrew/App/`: status item window controller (`MenuBarController.swift`) and settings window (`PreferencesWindowController.swift`).
- `coldbrew/Models/`: thermal readings (`ThermalModels.swift`), persisted settings (`ColdBrewPreferences.swift`), and locale resolution (`ColdBrewLocalization.swift`).
- `coldbrew/Services/`: IOKit AppleSMC client (`SMCClient.swift`), proactive fan curve math (`SmartFanCurve.swift`), XPC helper installer and client (`PrivilegedFanController.swift`), power assertions (`AwakeManager.swift`), login item integration (`SystemIntegrationServices.swift`), and observable store (`ColdBrewStore.swift`).
- `coldbrew/UI/`: popover overview (`ColdBrewPopoverView.swift`), proactive curve chart (`SmartCurveChartView.swift`), sensor list (`SensorsDetailView.swift`), preferences tabs (`PreferencesView.swift`), menu bar status readout (`MenuBarStatusView.swift`), controls (`ColdBrewControls.swift`), icons (`ColdBrewIcons.swift`), and light and dark palettes (`ColdBrewTheme.swift`).
- `coldbrew/Localizable.xcstrings`: Xcode String Catalog containing `en` and `pt-BR` translations.
- `coldbrew-smc-helper/`: privileged Mach XPC daemon (`main.swift`, `SMCHelperEngine.swift`, `HelperXPCProtocol.swift`).
- `coldbrewTests/`: unit tests and UI snapshot tests (`coldbrewTests.swift`).

## Privileged fan helper

Cold Brew embeds a privileged helper binary at `Contents/Helpers/coldbrew-smc-helper` inside the app bundle. When you enable **Smart** or **Custom** mode for the first time, Cold Brew prompts for administrator authentication and installs the helper to `/Library/PrivilegedHelperTools/rvsoftlab.coldbrew.smc-helper` along with its LaunchDaemon plist at `/Library/LaunchDaemons/rvsoftlab.coldbrew.smc-helper.plist`.

For security and hardware protection, the helper:

- Verifies every incoming XPC client with `SecCodeCheckValidity` against bundle identifier `rvsoftlab.coldbrew`, the Apple generic anchor, and the signing Team ID (`ColdBrewHelperConstants.teamIdentifier`).
- Clamps target speeds strictly between each fan's hardware limits (`F*Mn` to `F*Mx`).
- Restores macOS automatic fan control (`F*Md = 0`) when you switch back to **Automatic** or quit Cold Brew.

## Build and run

### Xcode

Open `coldbrew.xcodeproj`, select the `coldbrew` scheme, and run (`⌘R`). If you sign the app with a different Apple Developer Team, update both `DEVELOPMENT_TEAM` in `coldbrew.xcodeproj/project.pbxproj` and `teamIdentifier` in `coldbrew-smc-helper/HelperXPCProtocol.swift` so XPC client validation succeeds.

### Command line

Build a Debug bundle:

```bash
xcodebuild -project coldbrew.xcodeproj -scheme coldbrew -configuration Debug -destination 'platform=macOS' build
```

Build a standalone Release bundle in `/tmp/coldbrew-release`:

```bash
xcodebuild -project coldbrew.xcodeproj -scheme coldbrew -configuration Release -destination 'platform=macOS,arch=arm64' -derivedDataPath /tmp/coldbrew-release build
```

The generated `/tmp/coldbrew-release/Build/Products/Release/coldbrew.app` bundle is self-contained and includes the embedded helper and compiled assets. Copy only `coldbrew.app` to `/Applications`.

## Run tests

```bash
xcodebuild -project coldbrew.xcodeproj -scheme coldbrew -configuration Debug -destination 'platform=macOS' test -only-testing:coldbrewTests
```

The test suite covers SMC structs and codecs, read-only live SMC reads, Smart curve math, Keep Awake assertions, preferences persistence, quit timeouts, localization coverage, and off-screen UI snapshots. Set `TEST_RUNNER_COLDBREW_SNAPSHOT_DIR=/path/to/dir` before `xcodebuild` to write rendered PNG snapshots for inspection.

## Remove the privileged helper

To unload and delete the installed LaunchDaemon from your Mac:

```bash
sudo launchctl bootout system/rvsoftlab.coldbrew.smc-helper
sudo rm -f /Library/LaunchDaemons/rvsoftlab.coldbrew.smc-helper.plist /Library/PrivilegedHelperTools/rvsoftlab.coldbrew.smc-helper
```

## Known limits

- Keep Awake uses user-idle IOKit assertions, which prevent sleep only while the MacBook lid stays open. Lid-closed sleep on battery without an external display is not overridden.
- On Apple Silicon Macs under light load in **Automatic** mode, macOS firmware can stop the fans (`0 RPM`) until heavier workloads start.
