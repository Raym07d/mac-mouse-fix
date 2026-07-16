# MacMouseFix

Minimal background macOS app that flips scroll direction for a traditional mouse while leaving the trackpad on natural scrolling.

## Requirements

- macOS 13 or later
- Keep macOS "Natural scrolling" enabled in System Settings
- Grant the app Accessibility access on first launch

## Build

```sh
./build-app.sh
```

The app bundle will be created at `dist/MacMouseFix.app`.

## Run

Open `dist/MacMouseFix.app`, or run:

```sh
open dist/MacMouseFix.app
```

The settings window opens when the app is launched manually. Closing the window keeps Mouse Fix running in the background. Open the app again from Applications or Spotlight to return to settings. The app does not use a menu bar item or notifications.

On first launch:

1. If prompted, allow Accessibility access.
2. Keep "Natural scrolling" enabled in macOS settings.
3. Scroll with a regular wheel mouse to verify the direction is reversed.

## Notes

- The settings window shows whether Mouse Fix is working and which permissions it needs.
- Launching at login happens silently without opening the settings window.
- `Launch at Login` works best once the app is moved into `/Applications`.
- v1 intentionally does not support Magic Mouse or per-device settings.
