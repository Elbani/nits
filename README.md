<img src="docs/icon.png" width="96" alt="Nits icon">

# Nits

A macOS menu bar app that shows how bright your display is right now, in nits.

<img src="docs/demo.gif" width="613" alt="Opening the Nits menu from the menu bar, then raising the display brightness: the readings climb from 164 to 450 nits">

The menu bar shows the luminance of SDR white on the built-in display, for
example `212 nits`, updated twice a second. Click it for more, shown as tiles:

- **SDR white** – the brightness ordinary windows and text are shown at, and the most the slider can reach
- **HDR peak** – what the panel is currently driven to for the brightest HDR pixel, and the panel's maximum
- **Slider** – the brightness slider position and whether auto-brightness is on
- **Ambient light** – what the light sensor sees, in lux
- **Launch at Login**

## Install

Download `Nits-<version>.dmg` from the [releases page](https://github.com/Elbani/nits/releases),
open it and drag Nits to Applications.

The app is signed with a Developer ID and notarized by Apple, so it opens
without a Gatekeeper warning. Each release lists a SHA-256 checksum.

## Requirements and limits

- A Mac with a built-in display. External monitors do not report their
  luminance, so with the lid closed or on a desktop Mac the app shows `—`.
- Apple silicon only. The release DMG contains an arm64 binary and does not
  run on Intel Macs.
- Developed and tested on a MacBook Pro running macOS 27. It builds for
  macOS 13 and later, but older systems are untested.
- macOS has no public API for nits. Nits reads the private CoreBrightness
  framework (the daemon that drives the backlight), with the IORegistry as a
  fallback. A macOS update can break it, and it cannot ship on the App Store.

If the item does not appear, your menu bar is probably full: macOS hides items
that do not fit beside the notch. Quit another menu bar app, or hold ⌘ and drag
items to reorder them.

## Build from source

Requires Xcode or the Swift toolchain.

```sh
./build.sh           # build/Nits.app
./build.sh install   # also copy it to /Applications
./build.sh dmg       # also package build/Nits-<version>.dmg
./build.sh notarize  # also notarize and staple the DMG
```

The version is `CFBundleShortVersionString` in `Info.plist`.

Builds are ad-hoc signed by default. To sign with your own Developer ID, set
`NITS_SIGN_IDENTITY` to the certificate name. `notarize` also needs a
`notarytool` keychain profile, named by `NITS_NOTARY_PROFILE` (default
`nits-notary`).

The icon is drawn in code. Edit `scripts/make-icon.swift` and run
`./scripts/make-icon.sh` to regenerate `Resources/AppIcon.icns`.

## Command line

```sh
/Applications/Nits.app/Contents/MacOS/Nits --print
# sdr_nits=212.26
# hdr_nits=254.72
# slider=0.726
# lux=130.49
```

## License

[MIT](LICENSE)
