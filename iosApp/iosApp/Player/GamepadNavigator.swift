import GameController
import UIKit

/// Lets a game controller drive the app's menus (outside the player) by feeding synthetic
/// hardware-keyboard presses to the Compose view: D-pad = arrow keys, A = Return, B = Escape.
/// Only active when "Gamepad Support" is on and no player screen is open.
final class GamepadNavigator {
    static let shared = GamepadNavigator()
    var playerActive = false

    private var observers: [NSObjectProtocol] = []
    private var timers: [ObjectIdentifier: Timer] = [:]

    func start() {
        guard observers.isEmpty else { return }
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: .GCControllerDidConnect, object: nil, queue: .main) { [weak self] note in
            if let c = note.object as? GCController { self?.attach(c) }
        })
        GCController.controllers().forEach(attach)
    }

    private var enabled: Bool {
        !playerActive && UserDefaults.standard.bool(forKey: "gamepad_navigation_enabled")
    }

    private func attach(_ controller: GCController) {
        guard let pad = controller.extendedGamepad else { return }
        bind(pad.dpad.up, .keyboardUpArrow, repeating: true)
        bind(pad.dpad.down, .keyboardDownArrow, repeating: true)
        bind(pad.dpad.left, .keyboardLeftArrow, repeating: true)
        bind(pad.dpad.right, .keyboardRightArrow, repeating: true)
        bind(pad.buttonA, .keyboardReturnOrEnter, repeating: false)
        bind(pad.buttonB, .keyboardEscape, repeating: false)
    }

    private func bind(_ button: GCControllerButtonInput, _ code: UIKeyboardHIDUsage, repeating: Bool) {
        let id = ObjectIdentifier(button)
        button.pressedChangedHandler = { [weak self] _, _, pressed in
            guard let self else { return }
            self.timers[id]?.invalidate()
            self.timers[id] = nil
            guard self.enabled else { return }
            if pressed {
                self.send(code, down: true)
                if repeating {
                    self.timers[id] = Timer.scheduledTimer(withTimeInterval: 0.35, repeats: false) { [weak self] _ in
                        guard let self else { return }
                        self.timers[id] = Timer.scheduledTimer(withTimeInterval: 0.12, repeats: true) { [weak self] _ in
                            self?.send(code, down: true)
                            self?.send(code, down: false)
                        }
                    }
                }
            } else {
                self.send(code, down: false)
            }
        }
    }

    private func send(_ code: UIKeyboardHIDUsage, down: Bool) {
        guard let target = composeView() else { return }
        if !target.isFirstResponder { _ = target.becomeFirstResponder() }
        let press = SyntheticPress(code: code)
        if down { target.pressesBegan([press], with: nil) } else { target.pressesEnded([press], with: nil) }
    }

    private func composeView() -> UIView? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let window = scenes.first(where: { $0.activationState == .foregroundActive })?
            .windows.first(where: { $0.isKeyWindow }) else { return nil }
        if let responder = window.findFirstResponder() { return responder }
        return window.rootViewController.flatMap { find(in: $0.view) }
    }

    private func find(in view: UIView) -> UIView? {
        let name = String(describing: type(of: view))
        if (name.contains("Compose") || name.contains("CMP")) && view.canBecomeFirstResponder { return view }
        for sub in view.subviews { if let hit = find(in: sub) { return hit } }
        return nil
    }
}

private extension UIView {
    func findFirstResponder() -> UIView? {
        if isFirstResponder { return self }
        for sub in subviews { if let hit = sub.findFirstResponder() { return hit } }
        return nil
    }
}

private final class SyntheticKey: UIKey {
    private let code: UIKeyboardHIDUsage
    init(code: UIKeyboardHIDUsage) { self.code = code; super.init() }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    override var keyCode: UIKeyboardHIDUsage { code }
    override var characters: String { "" }
    override var charactersIgnoringModifiers: String { "" }
    override var modifierFlags: UIKeyModifierFlags { [] }
}

private final class SyntheticPress: UIPress {
    private let synthetic: SyntheticKey
    init(code: UIKeyboardHIDUsage) { synthetic = SyntheticKey(code: code); super.init() }
    override var key: UIKey? { synthetic }
    override var type: UIPress.PressType { .select }
}
