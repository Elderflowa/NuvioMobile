import GameController
import UIKit

/// Translates game controller input into player actions.
///
/// Actions are sent to Kotlin as strings (see PlayerGamepadActions) and run through the same code
/// as the on-screen controls. Kotlin ignores them while "Gamepad Support" is off in settings, so
/// this class can listen all the time without changing behavior.
///
/// Layout (extended gamepad, by position, so it matches Xbox, PlayStation and Switch layouts):
///   A play/pause · B back · X next episode · Y/Menu show or hide controls
///   LB/RB and D-pad left/right seek 10 s · LT/RT seek 60 s · D-pad up/down volume
final class PlayerGamepadController {
    /// Returns true when the action was handled.
    var onAction: ((String) -> Bool)?
    /// Called for a controller that is connected while gamepad support is on.
    var onControllerReady: ((String) -> Void)?

    private var observers: [NSObjectProtocol] = []
    private var repeatTimers: [ObjectIdentifier: Timer] = [:]

    func start() {
        guard observers.isEmpty else { return }
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: .GCControllerDidConnect, object: nil, queue: .main) { [weak self] note in
            if let controller = note.object as? GCController { self?.attach(controller) }
        })
        observers.append(center.addObserver(forName: .GCControllerDidDisconnect, object: nil, queue: .main) { [weak self] note in
            if let controller = note.object as? GCController { self?.detach(controller) }
        })
        GCController.controllers().forEach(attach)
    }

    /// Reports controllers that were already connected, once Kotlin is ready to answer.
    func announce() {
        guard let controller = GCController.controllers().first(where: { $0.extendedGamepad != nil }) else { return }
        if send("connected") { onControllerReady?(controller.vendorName ?? "Controller") }
    }

    func stop() {
        observers.forEach { NotificationCenter.default.removeObserver($0) }
        observers.removeAll()
        repeatTimers.values.forEach { $0.invalidate() }
        repeatTimers.removeAll()
        GCController.controllers().forEach(detach)
    }

    // MARK: - Binding

    private func attach(_ controller: GCController) {
        guard let pad = controller.extendedGamepad else { return }

        press(pad.buttonA, "playPause")
        press(pad.buttonB, "back")
        press(pad.buttonX, "nextEpisode")
        press(pad.buttonY, "toggleControls")
        press(pad.buttonMenu, "toggleControls")

        press(pad.leftShoulder, "seekBack", repeating: 0.4)
        press(pad.rightShoulder, "seekForward", repeating: 0.4)
        press(pad.leftTrigger, "seekBackLong", repeating: 0.6)
        press(pad.rightTrigger, "seekForwardLong", repeating: 0.6)

        press(pad.dpad.left, "seekBack", repeating: 0.4)
        press(pad.dpad.right, "seekForward", repeating: 0.4)
        press(pad.dpad.up, "volumeUp", repeating: 0.15)
        press(pad.dpad.down, "volumeDown", repeating: 0.15)

        if send("connected") {
            onControllerReady?(controller.vendorName ?? "Controller")
        }
    }

    private func detach(_ controller: GCController) {
        guard let pad = controller.extendedGamepad else { return }
        let inputs: [GCControllerButtonInput] = [
            pad.buttonA, pad.buttonB, pad.buttonX, pad.buttonY, pad.buttonMenu,
            pad.leftShoulder, pad.rightShoulder, pad.leftTrigger, pad.rightTrigger,
            pad.dpad.left, pad.dpad.right, pad.dpad.up, pad.dpad.down,
        ]
        inputs.forEach { $0.pressedChangedHandler = nil }
    }

    /// Fires `action` when the button goes down; with `repeating`, again at that interval while held.
    private func press(_ button: GCControllerButtonInput, _ action: String, repeating interval: TimeInterval? = nil) {
        let id = ObjectIdentifier(button)
        button.pressedChangedHandler = { [weak self] _, _, pressed in
            guard let self else { return }
            self.repeatTimers[id]?.invalidate()
            self.repeatTimers[id] = nil
            guard pressed else { return }
            _ = self.send(action)
            if let interval {
                // Wait a little before repeating so a tap only fires once.
                self.repeatTimers[id] = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
                    _ = self?.send(action)
                }
            }
        }
    }

    private func send(_ action: String) -> Bool {
        onAction?(action) ?? false
    }
}
