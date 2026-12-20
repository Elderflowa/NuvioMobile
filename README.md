<div align="center">

  <img src="https://nuvio.tv/assets/nuvio-app-logo-wordmark.webp" alt="Nuvio" width="320" />

  <p>
    A free, open-source media app for your phone, your desktop, and the TV you already own.
    <br />
    Bring your own sources. Nuvio turns them into a library with artwork, ratings, subtitles, and your place saved on every screen.
  </p>

  [Website](https://nuvio.tv) · [GitHub releases](https://github.com/NuvioMedia/NuvioMobile/releases/latest) · [Support Nuvio](https://nuvio.tv/support)

</div>

> **This is an unofficial fork of [NuvioMedia/NuvioMobile](https://github.com/NuvioMedia/NuvioMobile)** that adds
> **external display support on iOS**. It is not affiliated with or endorsed by the Nuvio project. Everything else
> comes from upstream and is rebuilt automatically as upstream changes.

## What this fork adds

- **Video on an external display.** Plug in a monitor or TV (USB-C/HDMI cable) or use an AirPlay display and the
  video plays full screen on it, like Stremio does. Normal mirroring is left alone while you browse.
- **Phone as a remote.** The phone keeps the playback controls (seek, subtitles, skip intro) over a black
  "Playing on External Display" screen showing the display's resolution and refresh rate. Unplugging puts the video
  back on the phone.
- **Artwork while loading.** The external display shows the dimmed episode artwork with a spinner until the first
  frame is ready.
- **Gamepad support** (Settings, Playback, off by default). A connected game controller drives the player: A
  play/pause, B back, X next episode, Y or Menu show/hide controls, bumpers and D-pad left/right seek 10 s,
  triggers seek 60 s, D-pad up/down volume. Player controls only; menus still need touch.
- **Audio keeps playing** when the phone locks or you open another app while a display is connected. iOS does not
  allow video rendering from the background, so the picture on the display stops until you return to Nuvio.

Everything is iOS only. The external display code lives in `iosApp/iosApp/Player/ExternalDisplay.swift` and the player
view controller in `MPVPlayerBridge.swift`; gamepad input is in `GamepadController.swift`, with the setting and action
handling in the shared Kotlin player code. On iOS 27 and
later it uses the scene accessory API, which needs the Xcode 27 SDK (the `NUVIO_SCENE_ACCESSORY` flag in
`iosApp/Configuration/Config.xcconfig`).

## Install (iOS)

Download the latest IPA from [Releases](https://github.com/Elderflowa/NuvioMobile/releases). The IPA is **unsigned**:
sign and install it yourself, for example with AltStore or SideStore.

These are **Debug-configuration builds**. The free GitHub runner has 7 GB of RAM, which is not enough for the
Kotlin/Native Release link step (it runs out of memory), so a Release build needs a larger runner. Debug builds work
the same but can feel a little slower than upstream's Release builds.

Known limitations of these builds:

- No Supabase or other backend keys are compiled in, so **Nuvio account login and cloud sync do not work** (use a
  local account). Trakt, Simkl and MDBList connections are also unavailable. To include your own keys, add a
  base64-encoded `local.properties` as the `NUVIO_LOCAL_PROPERTIES_BASE64` repository secret.
- Android is not built by this fork. Use upstream for Android.
- Not tested with every display or on every iOS version; reports and fixes are welcome.

## How releases are made

The [Fork IPA release](.github/workflows/fork-ipa-release.yml) workflow runs every night and can be started by hand
from the Actions tab (with an option to force a rebuild). Release is selectable there too, but fails on the free runner.

1. It looks at the newest commit of the upstream `cmp-rewrite` branch and at this fork's `cmp-rewrite`.
2. If either changed since the last release, it merges upstream into this fork's branch inside the runner, builds
   an unsigned Debug IPA and publishes it as a pre-release. Nothing is pushed back to any branch.
3. If the merge conflicts, the run fails. Merge upstream into this branch by hand and resolve it; the next run
   picks it up.

This branch is the whole fork: the external display and gamepad code is committed here, next to the workflow and
this README. Merge upstream into it from time to time to keep the repository itself current.

---

## Upstream README

The rest of this file is the upstream project's README. Links point to the upstream project.

## Get Nuvio Mobile

- [Android on Google Play](https://play.google.com/store/apps/details?id=com.nuvio.app)
- [Android APK](https://github.com/NuvioMedia/NuvioMobile/releases/latest)
- iOS via AltStore or SideStore: add [this source URL](https://raw.githubusercontent.com/NuvioMedia/NuvioMobile/cmp-rewrite/store.json) in the app's Sources section, then install Nuvio.
- iOS beta builds: add [the beta source URL](https://raw.githubusercontent.com/NuvioMedia/NuvioMobile/cmp-rewrite/store-beta.json) instead to get pre-releases as well.

## Build from source

```bash
git clone https://github.com/NuvioMedia/NuvioMobile.git
cd NuvioMobile
```

### Android

Android development requires Android Studio and the Android SDK.

```bash
./gradlew :androidApp:assembleFullDebug
```

### iOS

iOS development requires macOS and Xcode.

```bash
env NUVIO_IOS_DISTRIBUTION=full xcodebuild \
  -project iosApp/iosApp.xcodeproj \
  -scheme iosApp \
  -configuration Debug \
  -sdk iphonesimulator \
  -derivedDataPath build/ios-derived-full-simulator \
  CODE_SIGNING_ALLOWED=NO \
  build
```

The shared app is built with Kotlin Multiplatform and Compose Multiplatform.

## License

[GNU General Public License v3.0](./LICENSE)
