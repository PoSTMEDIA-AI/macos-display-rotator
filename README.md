<p align="center">
  <img src="docs/images/hero.png" alt="DisplayRotator — rotate your MacBook's built-in display from the menu bar" width="100%">
</p>

# DisplayRotator for macOS

**Rotate your MacBook's built-in display to portrait (or upside down) from the menu bar.**

On Apple Silicon Macs, System Settings only offers rotation for external monitors. The built-in
display stays stuck in landscape. DisplayRotator adds the missing control: pick 0°, 90°, 180°, or
270° from the menu bar, or press <kbd>⌃</kbd><kbd>⌥</kbd><kbd>⌘</kbd><kbd>R</kbd> to flip between
landscape and portrait.

<p align="center">
  <a href="https://github.com/PoSTMEDIA-AI/macos-display-rotator/releases/latest"><b>⬇︎ Download the latest release</b></a>
</p>

## Features

- **Four orientations.** Rotate the built-in display to 0°, 90°, 180°, or 270°.
- **Safe by default.** After every rotation from the menu, a dialog asks you to keep it. If you
  do nothing for 15 seconds, the display reverts automatically, the same way System Settings
  handles display changes.
- **Global shortcut.** <kbd>⌃</kbd><kbd>⌥</kbd><kbd>⌘</kbd><kbd>R</kbd> toggles between landscape
  and your last portrait angle (90° or 270°), instantly and from any app. No Accessibility
  permission is needed.
- **Remembers your rotation.** macOS can reset the orientation when you plug or unplug an external
  monitor or when the Mac wakes from sleep. DisplayRotator puts it back.
- **Launch at login**, if you want it.
- **Tiny and native.** It is a Swift and AppKit menu bar app with no dependencies. It has no Dock
  icon, and its menu bar icon shows the current orientation (▭ / ▯).

## Screenshots

| Menu bar | Confirmation |
| :---: | :---: |
| <img src="docs/images/menu.png" alt="Menu with 0°, 90°, 180°, 270°, toggle, and settings" width="380"> | <img src="docs/images/confirm.png" alt="Keep this display rotation? Reverting to 0° in 14 seconds." width="380"> |

## Install

1. Download `DisplayRotator-<version>.dmg` from
   [Releases](https://github.com/PoSTMEDIA-AI/macos-display-rotator/releases/latest).
2. Open the DMG and drag **DisplayRotator** into **Applications**.
3. Launch it. The display icon appears in the menu bar.

The app is signed with a Developer ID and notarized by Apple, so it opens without Gatekeeper
warnings.

**Requirements:** an Apple Silicon Mac (M1 or later) running macOS 13 Ventura or later.

## Emergency recovery

If the display ends up in an orientation that is hard to work with:

1. If the confirmation dialog is still open, wait 15 seconds and the display reverts.
2. Press <kbd>⌃</kbd><kbd>⌥</kbd><kbd>⌘</kbd><kbd>R</kbd>. From portrait, this returns to landscape
   and saves landscape as your preferred orientation.
3. If that doesn't help, **quit the app and clear its saved angle first**. Otherwise "Remember &
   Reapply Rotation" restores the saved angle about two seconds after you change it another way.
   ```sh
   pkill -x DisplayRotator
   defaults delete ai.postmedia.DisplayRotator
   ```
4. Then reset the rotation with [displayplacer](https://github.com/jakehilborn/displayplacer)
   (`brew install displayplacer`). Run `displayplacer list` to find the built-in display's ID, then
   run `displayplacer "id:<built-in id> degree:0"`.
5. As a last resort, restart in Safe Mode, which resets the display configuration. If you turned
   on Launch at Login, run the `defaults delete` command from step 3 first.

## How it works

macOS has no public API for rotating a display. CoreGraphics can read the current angle but cannot
change it. DisplayRotator does what System Settings does internally for external monitors: at
runtime it loads Apple's private `MonitorPanel.framework` and calls `-[MPDisplay setOrientation:]`.
It then polls `CGDisplayRotation` until the change lands, which never blocks the UI. The same
approach is used by the excellent [displayplacer](https://github.com/jakehilborn/displayplacer) CLI.

Some things to know:

- A major macOS update could change or remove this private API. If that happens, the menu shows
  "Rotation unavailable" and the app keeps running instead of crashing.
- Because it uses a private API, DisplayRotator can't be distributed through the Mac App Store or
  TestFlight. App Store Review Guideline 2.5.1 only allows public APIs. It is distributed directly
  as a notarized download instead.

## Build from source

You need Xcode 16 or later (Swift 6 toolchain).

```sh
swift test              # unit tests for the rotation logic
./build.sh              # build/DisplayRotator.app (ad-hoc signed, for local use)
./build.sh install      # build and install into /Applications
./build.sh dmg          # ad-hoc signed DMG (Gatekeeper warns on other Macs)
./build.sh release      # Developer ID signed, notarized, and stapled DMG
```

`release` wraps the SwiftPM build in an `.xcarchive` and uses `xcodebuild -exportArchive` with a
cloud-managed Developer ID certificate. Signing and notarization use the Apple account signed in
to Xcode. No local certificate or app-specific password is needed. Set `TEAM_ID` to use your own
team.

### Project layout

| Path | What it is |
| --- | --- |
| `Sources/RotatorCore` | Pure logic: angles, toggle rules, the reapply gate, the countdown, and preferences. Unit tested. |
| `Sources/MonitorPanelBridge` | A small Objective-C bridge to the private MonitorPanel API. |
| `Sources/DisplayRotator` | The AppKit menu bar app: status menu, confirmation dialog, hot key, and display monitoring. |
| `scripts/` | Generators for the app icon and the README artwork. |

## License

DisplayRotator is released under the [MIT License](LICENSE).
