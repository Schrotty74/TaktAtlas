# TaktAtlas

[Deutsch](README.de.md)

A Mac desktop clock inspired by the Swiss railway clock.

| Original dial | Dial with date |
| :---: | :---: |
| <img src="docs/screenshots/original.png" width="300" alt="TaktAtlas with the original dial"> | <img src="docs/screenshots/date.png" width="300" alt="TaktAtlas with weekday and date at three o’clock"> |

## Features

- Choose the original dial or one with the weekday and date at three o’clock.
- Rotate the clock through 360° horizontally or vertically to see both faces, and resize it to fit your desktop.
- In Swiss mode, the second hand reaches twelve in 58.5 seconds and pauses for 1.5 seconds. The minute hand jumps forward as the next minute begins.
- Keep the clock on the desktop, at the normal window level, or above other windows. You can let clicks pass through and choose whether the app appears in the Dock.
- Set a one-time or daily alarm. TaktAtlas must be running; it cannot wake the Mac.
- TaktAtlas uses the Mac’s local time and works offline.

## Build from source

On an Apple Silicon Mac, open `SwissClock.xcodeproj` in Xcode 26 or later, select the **TaktAtlas** scheme, then press ⌘R. TaktAtlas targets macOS 14 or later; the layered icon appearances require a compatible newer macOS. Xcode processes the icon files when it builds the app. You don’t need an Apple Developer team or any project dependencies to build and run it locally.

From the repository folder:

```sh
xcodebuild -project SwissClock.xcodeproj -scheme TaktAtlas -configuration Release -destination 'platform=macOS,arch=arm64' build
```

The Apple Silicon build was tested with Xcode 27.3. An Intel build cross-compiled but was not tested on an Intel Mac.

## First launch on macOS

There is no app download in this repository yet. If macOS blocks a future official build because it is not notarized, only proceed if you downloaded it from this repository and trust it.

1. Try to open **TaktAtlas** once.
2. Go to **System Settings → Privacy & Security** and scroll down to **Security**.
3. Click **Open Anyway** for TaktAtlas, then confirm **Open**. macOS may ask you to authenticate.

The button appears for a limited time after the blocked launch. If you don't see it, try opening the app again and return to the same settings. The exception applies only to TaktAtlas; Gatekeeper stays on. See [Apple’s guide to opening apps safely](https://support.apple.com/en-us/102445).

Developed independently by **Schrotty74**. TaktAtlas is not affiliated with Swiss Federal Railways (SBB). The code license does not grant rights to the [SBB railway clock design](https://digital.sbb.ch/en/foundation/brand/watch/).
