import GameController
import UIKit

/// Lets a game controller drive the app's menus (outside the player) by feeding synthetic
/// hardware-keyboard presses to the Compose view: D-pad = arrow keys, A = Return, B = Escape.
/// Only active when "Gamepad Support" is on and no player screen is open.
final class GamepadNavigator {
    static let shared = GamepadNavigator()
    var playerActive = false {
        didSet { if !playerActive { GCController.controllers().forEach(attach) } }
    }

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
            if pressed, !self.enabled {
                self.toast("Gamepad nav off (player=\(self.playerActive), setting=\(UserDefaults.standard.bool(forKey: "gamepad_navigation_enabled")))")
            }
            guard self.enabled else { return }
            if pressed {
                self.toast("Gamepad nav -> \(self.composeTarget().map { String(describing: type(of: $0)) } ?? "none")")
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
        guard let target = composeTarget() else {
            if down { toast("Gamepad nav: no UI target found") }
            return
        }
        let press = SyntheticPress(code: code)
        if down { target.pressesBegan([press], with: nil) } else { target.pressesEnded([press], with: nil) }
    }

    private var lastToast = Date.distantPast
    private func toast(_ text: String) {
        guard Date().timeIntervalSince(lastToast) > 3,
              let window = keyWindow() else { return }
        lastToast = Date()
        let label = UILabel()
        label.text = "  \(text)  "
        label.font = .systemFont(ofSize: 14, weight: .semibold)
        label.textColor = .white
        label.backgroundColor = UIColor.black.withAlphaComponent(0.75)
        label.layer.cornerRadius = 14
        label.layer.masksToBounds = true
        label.sizeToFit()
        label.frame.size.height = 28
        label.center = CGPoint(x: window.bounds.midX, y: window.safeAreaInsets.top + 40)
        window.addSubview(label)
        UIView.animate(withDuration: 0.3, delay: 2, options: []) { label.alpha = 0 } completion: { _ in label.removeFromSuperview() }
    }

    private func keyWindow() -> UIWindow? {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            .first(where: { $0.activationState == .foregroundActive })?
            .windows.first(where: { $0.isKeyWindow })
    }

    /// Compose Multiplatform handles hardware keys in its hosting view controller (or its view).
    private func composeTarget() -> UIResponder? {
        guard let root = keyWindow()?.rootViewController else { return nil }
        if let vc = findVC(root) { return vc }
        return find(in: root.view) ?? root
    }

    private func findVC(_ vc: UIViewController) -> UIViewController? {
        var top = vc
        while let presented = top.presentedViewController { top = presented }
        let name = String(describing: type(of: top))
        if name.contains("Compose") { return top }
        for child in top.children { if let hit = findVC(child) { return hit } }
        return nil
    }

    private func find(in view: UIView) -> UIView? {
        let name = String(describing: type(of: view))
        if name.contains("Compose") || name.contains("CMP") { return view }
        for sub in view.subviews { if let hit = find(in: sub) { return hit } }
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
