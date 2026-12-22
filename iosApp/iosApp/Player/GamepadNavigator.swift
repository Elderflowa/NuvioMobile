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
        bind(pad.leftShoulder, .keyboardPageUp, repeating: false)
        bind(pad.rightShoulder, .keyboardPageDown, repeating: false)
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

    // MARK: - Accessibility-based navigation

    private var selected: NSObject?
    private var highlight: UIView?

    private func send(_ code: UIKeyboardHIDUsage, down: Bool) {
        guard down else { return }
        switch code {
        case .keyboardUpArrow: move(dx: 0, dy: -1)
        case .keyboardDownArrow: move(dx: 0, dy: 1)
        case .keyboardLeftArrow: move(dx: -1, dy: 0)
        case .keyboardRightArrow: move(dx: 1, dy: 0)
        case .keyboardReturnOrEnter: activate()
        case .keyboardPageUp: switchTab(-1)
        case .keyboardPageDown: switchTab(1)
        default: break
        }
    }

    private func elements() -> [(NSObject, CGRect)] {
        guard let window = keyWindow(), let root = window.rootViewController?.view else { return [] }
        var out: [(NSObject, CGRect)] = []
        let screen = window.bounds
        func visit(_ o: NSObject, _ depth: Int) {
            if depth > 14 { return }
            if o.isAccessibilityElement {
                let f = window.convert(o.accessibilityFrame, from: nil)
                if f.width > 12, f.height > 12, f.intersects(screen), !out.contains(where: { $0.0 === o }) {
                    out.append((o, f))
                }
            }
            if let els = o.accessibilityElements { for case let e as NSObject in els { visit(e, depth + 1) } }
            if let v = o as? UIView { for sub in v.subviews { visit(sub, depth + 1) } }
        }
        visit(root, 0)
        return out
    }

    private func move(dx: CGFloat, dy: CGFloat) {
        let all = elements()
        guard !all.isEmpty else { toast("nav: 0 accessible elements"); return }
        guard let current = selected, let cur = all.first(where: { $0.0 === current }) else {
            let first = all.min { ($0.1.minY, $0.1.minX) < ($1.1.minY, $1.1.minX) }!
            select(first); return
        }
        let c = CGPoint(x: cur.1.midX, y: cur.1.midY)
        var best: (NSObject, CGRect)?
        var bestScore = CGFloat.greatestFiniteMagnitude
        for cand in all where cand.0 !== current {
            let p = CGPoint(x: cand.1.midX, y: cand.1.midY)
            let primary = (p.x - c.x) * dx + (p.y - c.y) * dy
            if primary <= 4 { continue }
            let ortho = abs((p.x - c.x) * dy) + abs((p.y - c.y) * dx)
            let score = primary + ortho * 2.5
            if score < bestScore { bestScore = score; best = cand }
        }
        if let best { select(best) }
        else if dy != 0 { scroll(dy: dy); selected = nil; highlight?.removeFromSuperview(); highlight = nil }
    }

    private func select(_ item: (NSObject, CGRect)) {
        selected = item.0
        guard let window = keyWindow() else { return }
        highlight?.removeFromSuperview()
        let v = UIView(frame: item.1.insetBy(dx: -3, dy: -3))
        v.isUserInteractionEnabled = false
        v.layer.borderColor = UIColor.white.cgColor
        v.layer.borderWidth = 3
        v.layer.cornerRadius = 10
        window.addSubview(v)
        highlight = v
    }

    private func activate() {
        guard let target = selected, let item = elements().first(where: { $0.0 === target }) else { move(dx: 0, dy: 1); return }
        tap(CGPoint(x: item.1.midX, y: item.1.midY))
        selected = nil
        highlight?.removeFromSuperview()
        highlight = nil
    }

    private let tabNames = ["Home", "Search", "Library", "Profile"]
    private var tabIndex = 0

    private func switchTab(_ delta: Int) {
        let all = elements()
        var tabs: [(String, CGRect)] = []
        for name in tabNames {
            if let hit = all.first(where: { ($0.0.accessibilityLabel ?? "").contains(name) && $0.1.minY > (keyWindow()?.bounds.height ?? 0) * 0.7 }) {
                tabs.append((name, hit.1))
            }
        }
        guard !tabs.isEmpty else { toast("nav: tab bar not found"); return }
        tabIndex = min(max(tabIndex + delta, 0), tabs.count - 1)
        let f = tabs[tabIndex].1
        tap(CGPoint(x: f.midX, y: f.midY))
        selected = nil
        highlight?.removeFromSuperview()
        highlight = nil
    }

    // MARK: - Synthetic touches (window coordinates)

    private func tap(_ p: CGPoint) {
        touches([p], phases: [.began, .ended], interval: 0.06)
    }

    private func scroll(dy: CGFloat) {
        guard let b = keyWindow()?.bounds else { return }
        let x = b.midX
        let start = CGPoint(x: x, y: b.height * (dy > 0 ? 0.7 : 0.3))
        let end = CGPoint(x: x, y: b.height * (dy > 0 ? 0.3 : 0.7))
        let steps = 8
        var pts = [start]
        var phases: [UITouch.Phase] = [.began]
        for i in 1...steps {
            pts.append(CGPoint(x: x, y: start.y + (end.y - start.y) * CGFloat(i) / CGFloat(steps)))
            phases.append(.moved)
        }
        pts.append(end)
        phases.append(.ended)
        touches(pts, phases: phases, interval: 0.016)
    }

    private func touches(_ points: [CGPoint], phases: [UITouch.Phase], interval: TimeInterval) {
        // Disabled: injecting touches crashed the app. Needs Kotlin-side support instead.
        toast("nav: tap/scroll not supported yet")
        return
        #if false
        guard let window = keyWindow(), let first = points.first else { return }
        let hit = window.hitTest(first, with: nil) ?? window
        var recognizers: [UIGestureRecognizer] = []
        var v: UIView? = hit
        while let view = v {
            for gr in view.gestureRecognizers ?? [] {
                let n = String(describing: type(of: gr))
                if !n.hasPrefix("UI") && !n.hasPrefix("_UI") { recognizers.append(gr) }
            }
            v = view.superview
        }
        let touch = SyntheticTouch(view: hit, window: window)
        for (i, pt) in points.enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + interval * Double(i)) {
                touch.loc = pt
                touch.ph = phases[i]
                touch.ts = ProcessInfo.processInfo.systemUptime
                let set: Set<UITouch> = [touch]
                let event = UIEvent()
                for gr in recognizers {
                    switch phases[i] {
                    case .began: gr.touchesBegan(set, with: event)
                    case .moved: gr.touchesMoved(set, with: event)
                    default: gr.touchesEnded(set, with: event)
                    }
                }
                switch phases[i] {
                case .began: hit.touchesBegan(set, with: event)
                case .moved: hit.touchesMoved(set, with: event)
                default: hit.touchesEnded(set, with: event)
                }
            }
        }
        #endif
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

private final class SyntheticTouch: UITouch {
    var loc = CGPoint.zero
    var ph: UITouch.Phase = .began
    var ts: TimeInterval = 0
    private weak var targetView: UIView?
    private weak var targetWindow: UIWindow?
    init(view: UIView, window: UIWindow) {
        targetView = view
        targetWindow = window
        super.init()
    }
    override func location(in view: UIView?) -> CGPoint {
        guard let view, let w = targetWindow else { return loc }
        return w.convert(loc, to: view)
    }
    override func previousLocation(in view: UIView?) -> CGPoint { location(in: view) }
    override var phase: UITouch.Phase { ph }
    override var view: UIView? { targetView }
    override var window: UIWindow? { targetWindow }
    override var timestamp: TimeInterval { ts }
    override var tapCount: Int { 1 }
    override var type: UITouch.TouchType { .direct }
    override var majorRadius: CGFloat { 1 }
    override var force: CGFloat { 0 }
}
