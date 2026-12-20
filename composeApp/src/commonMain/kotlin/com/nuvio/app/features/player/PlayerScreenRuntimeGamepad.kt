package com.nuvio.app.features.player

/** Actions a game controller can trigger in the player. Names match what the iOS bridge sends. */
internal object PlayerGamepadActions {
    const val PlayPause = "playPause"
    const val SeekBack = "seekBack"
    const val SeekForward = "seekForward"
    const val SeekBackLong = "seekBackLong"
    const val SeekForwardLong = "seekForwardLong"
    const val VolumeUp = "volumeUp"
    const val VolumeDown = "volumeDown"
    const val ToggleControls = "toggleControls"
    const val NextEpisode = "nextEpisode"
    const val Back = "back"
    /** A controller connected: only reports whether gamepad support is on. */
    const val Connected = "connected"
}

private const val GamepadShortSeekMs = 10_000L
private const val GamepadLongSeekMs = 60_000L

/**
 * Runs a controller action with the same code paths as the on-screen controls, so party rules and
 * progress syncing still apply. Returns false when the setting is off or the controls are locked.
 */
internal fun PlayerScreenRuntime.performGamepadAction(action: String): Boolean {
    if (!playerSettingsUiState.gamepadSupportEnabled || playerControlsLocked) return false
    when (action) {
        PlayerGamepadActions.PlayPause -> if (!partyBlocksControl()) togglePlayback()
        PlayerGamepadActions.SeekBack -> seekBy(-GamepadShortSeekMs)
        PlayerGamepadActions.SeekForward -> seekBy(GamepadShortSeekMs)
        PlayerGamepadActions.SeekBackLong -> seekBy(-GamepadLongSeekMs)
        PlayerGamepadActions.SeekForwardLong -> seekBy(GamepadLongSeekMs)
        PlayerGamepadActions.VolumeUp -> changeVolumeBy(PlayerKeyVolumeStep)
        PlayerGamepadActions.VolumeDown -> changeVolumeBy(-PlayerKeyVolumeStep)
        PlayerGamepadActions.ToggleControls -> controlsVisible = !controlsVisible
        PlayerGamepadActions.NextEpisode -> if (!partyBlocksControl()) playNextEpisode()
        PlayerGamepadActions.Back -> {
            flushWatchProgress()
            args.onBack()
        }
        PlayerGamepadActions.Connected -> Unit
        else -> return false
    }
    return true
}
