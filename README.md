<div align="center">

  <img src="https://nuvio.tv/assets/nuvio-app-logo-wordmark.webp" alt="Nuvio" width="320" />

  <p>
    A free, open-source media app for your phone, your desktop, and the TV you already own.
    <br />
    </p>

  

</div>

> **This is an unofficial fork of [NuvioMedia/NuvioMobile](https://github.com/NuvioMedia/NuvioMobile)** that adds
> **external display and gamepad support on iOS**. It is not affiliated with or endorsed by the Nuvio project. Everything else
> comes from upstream and is rebuilt automatically as upstream changes.

## What this fork adds

- **Video on an external display.** Plug in a monitor or TV (USB-C/HDMI cable) or use an AirPlay display and the
  video plays full screen on it, like Stremio does. Normal mirroring is left alone while you browse.
- **Gamepad support** (Settings, Advanced, off by default). A connected game controller drives the player: A
  play/pause, B back, X next episode, Y or Menu show/hide controls, bumpers and D-pad left/right seek 10 s,
  triggers seek 60 s, D-pad up/down volume. Player controls only; menus still need touch.

Everything is iOS only. The external display code lives in `iosApp/iosApp/Player/ExternalDisplay.swift` and the player
view controller in `MPVPlayerBridge.swift`; gamepad input is in `GamepadController.swift`, with the setting and action
handling in the shared Kotlin player code. On iOS 27 and
later it uses the scene accessory API, which needs the Xcode 27 SDK (the `NUVIO_SCENE_ACCESSORY` flag in
`iosApp/Configuration/Config.xcconfig`).

## Upstream README

Find rest of this read me in the upstream project's README. Links point to the upstream project.

https://github.com/NuvioMedia/NuvioMobile

## License

[GNU General Public License v3.0](./LICENSE)
