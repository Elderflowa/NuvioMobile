import GameController
import UIKit

// Routes the mpv video surface to an external display (HDMI/USB-C cable or AirPlay display)
// while the phone keeps showing the player controls.
//
// Flow:
//   1. The system connects a non-interactive external-display scene when a display is attached.
//      `ExternalDisplaySceneDelegate` creates a *hidden* window for it, so ordinary screen
//      mirroring keeps working while the user is browsing.
//   2. While a player exists, the window is shown and the player's CAMetalLayer is re-parented
//      into it, so the video fills the external screen. Without a player the window stays hidden.
//   3. On disconnect or player teardown the layer is moved back to the phone's view.

final class ExternalDisplayCoordinator {
    static let shared = ExternalDisplayCoordinator()

    private weak var player: MPVPlayerViewController?
    private weak var externalWindow: UIWindow?
    private weak var externalHostView: ExternalDisplayHostView?

    private init() {}

    func playerDidStart(_ player: MPVPlayerViewController) {
        self.player = player
        refresh()
    }

    func playerDidStop(_ player: MPVPlayerViewController) {
        guard self.player === player else { return }
        player.detachFromExternalDisplay()
        self.player = nil
        refresh()
    }

    func externalSceneDidConnect(window: UIWindow, hostView: ExternalDisplayHostView) {
        externalWindow = window
        externalHostView = hostView
        refresh()
    }

    func externalSceneDidDisconnect() {
        player?.detachFromExternalDisplay()
        externalWindow = nil
        externalHostView = nil
    }

    private func refresh() {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            if let player = self.player, let window = self.externalWindow, let host = self.externalHostView {
                window.isHidden = false
                player.attachToExternalDisplay(hostView: host)
            } else {
                self.externalWindow?.isHidden = true
            }
        }
    }
}

final class ExternalDisplayHostView: UIView {
    var onLayout: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        onLayout?()
    }

    // MARK: - Pause indicator

    private var pauseView: UIView?
    private var legendView: UIView?

    func setPaused(_ paused: Bool) {
        if paused {
            if pauseView == nil {
                let size: CGFloat = 140
                let circle = UIView(frame: CGRect(x: 0, y: 0, width: size, height: size))
                circle.backgroundColor = UIColor.black.withAlphaComponent(0.55)
                circle.layer.cornerRadius = size / 2
                circle.center = CGPoint(x: bounds.midX, y: bounds.midY)
                circle.autoresizingMask = [.flexibleLeftMargin, .flexibleRightMargin, .flexibleTopMargin, .flexibleBottomMargin]
                let config = UIImage.SymbolConfiguration(pointSize: 64, weight: .bold)
                let icon = UIImageView(image: UIImage(systemName: "pause.fill", withConfiguration: config))
                icon.tintColor = .white
                icon.contentMode = .center
                icon.frame = circle.bounds
                circle.addSubview(icon)
                circle.alpha = 0
                addSubview(circle)
                pauseView = circle
            }
            if let pauseView { bringSubviewToFront(pauseView) }
            UIView.animate(withDuration: 0.15) { self.pauseView?.alpha = 1 }
            showLegend()
        } else if let view = pauseView {
            hideLegend()
            pauseView = nil
            UIView.animate(withDuration: 0.15, animations: { view.alpha = 0 }) { _ in view.removeFromSuperview() }
        }
    }

    private func hideLegend() {
        guard let view = legendView else { return }
        legendView = nil
        UIView.animate(withDuration: 0.15, animations: { view.alpha = 0 }) { _ in view.removeFromSuperview() }
    }

    /// Controller button guide along the bottom edge while paused (Xbox face button names).
    private func showLegend() {
        guard legendView == nil, !GCController.controllers().isEmpty else { return }
        let items: [(String, UIColor?, String)] = [
            ("A", UIColor(red: 0.30, green: 0.69, blue: 0.31, alpha: 1), "Play / Pause"),
            ("B", UIColor(red: 0.90, green: 0.29, blue: 0.25, alpha: 1), "Back"),
            ("X", UIColor(red: 0.25, green: 0.55, blue: 0.95, alpha: 1), "Next episode"),
            ("Y", UIColor(red: 0.96, green: 0.76, blue: 0.10, alpha: 1), "Controls"),
            ("LB RB", nil, "Seek 10s"),
            ("LT RT", nil, "Seek 60s"),
            ("D-pad ◀ ▶", nil, "Seek 10s"),
            ("D-pad ▲ ▼", nil, "Volume"),
        ]
        let stack = UIStackView()
        stack.axis = .horizontal
        stack.spacing = 28
        stack.alignment = .center
        for (key, color, text) in items {
            let badge = UILabel()
            badge.text = key
            badge.font = .systemFont(ofSize: 22, weight: .heavy)
            badge.textColor = .white
            badge.textAlignment = .center
            badge.backgroundColor = color ?? UIColor.white.withAlphaComponent(0.25)
            badge.layer.cornerRadius = 16
            badge.layer.masksToBounds = true
            badge.widthAnchor.constraint(greaterThanOrEqualToConstant: 32).isActive = true
            badge.heightAnchor.constraint(equalToConstant: 32).isActive = true
            let label = UILabel()
            label.text = text
            label.font = .systemFont(ofSize: 22, weight: .medium)
            label.textColor = UIColor.white.withAlphaComponent(0.9)
            let pair = UIStackView(arrangedSubviews: [badge, label])
            pair.spacing = 8
            pair.alignment = .center
            stack.addArrangedSubview(pair)
        }
        let bar = UIView()
        bar.backgroundColor = UIColor.black.withAlphaComponent(0.6)
        bar.layer.cornerRadius = 22
        stack.translatesAutoresizingMaskIntoConstraints = false
        bar.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: bar.leadingAnchor, constant: 28),
            stack.trailingAnchor.constraint(equalTo: bar.trailingAnchor, constant: -28),
            stack.topAnchor.constraint(equalTo: bar.topAnchor, constant: 14),
            stack.bottomAnchor.constraint(equalTo: bar.bottomAnchor, constant: -14),
        ])
        bar.translatesAutoresizingMaskIntoConstraints = false
        bar.alpha = 0
        addSubview(bar)
        NSLayoutConstraint.activate([
            bar.centerXAnchor.constraint(equalTo: centerXAnchor),
            bar.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -40),
            bar.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 20),
            bar.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -20),
        ])
        legendView = bar
        UIView.animate(withDuration: 0.15) { bar.alpha = 1 }
    }

    // MARK: - Loading backdrop

    private var backdropView: UIView?
    private var backdropImageView: UIImageView?

    /// Dimmed artwork with a spinner, shown above the video layer until the first frame is ready.
    func showBackdrop(_ image: UIImage?) {
        guard let image else { return }
        if backdropView == nil {
            let container = UIView(frame: bounds)
            container.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            container.backgroundColor = .black

            let imageView = UIImageView(frame: bounds)
            imageView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            imageView.contentMode = .scaleAspectFill
            imageView.clipsToBounds = true
            container.addSubview(imageView)
            backdropImageView = imageView

            let dim = UIView(frame: bounds)
            dim.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            dim.backgroundColor = UIColor.black.withAlphaComponent(0.55)
            container.addSubview(dim)

            let spinner = UIActivityIndicatorView(style: .large)
            spinner.color = UIColor.white.withAlphaComponent(0.8)
            spinner.center = CGPoint(x: bounds.midX, y: bounds.height * 0.88)
            spinner.autoresizingMask = [.flexibleLeftMargin, .flexibleRightMargin, .flexibleTopMargin, .flexibleBottomMargin]
            spinner.startAnimating()
            container.addSubview(spinner)

            container.alpha = 0
            addSubview(container)
            backdropView = container
            UIView.animate(withDuration: 0.3) { container.alpha = 1 }
        }
        backdropImageView?.image = image
        if let backdropView { bringSubviewToFront(backdropView) }
    }

    func hideBackdrop() {
        guard let container = backdropView else { return }
        backdropView = nil
        backdropImageView = nil
        UIView.animate(withDuration: 0.5, animations: { container.alpha = 0 }) { _ in
            container.removeFromSuperview()
        }
    }
}

final class ExternalDisplayViewController: UIViewController {
    let hostView = ExternalDisplayHostView()

    override func loadView() {
        view = hostView
    }

    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }
}

final class ExternalDisplaySceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard let windowScene = scene as? UIWindowScene else { return }

        let controller = ExternalDisplayViewController()
        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = controller
        window.isHidden = true  // stay hidden (system mirroring) until a player is active
        self.window = window

        ExternalDisplayCoordinator.shared.externalSceneDidConnect(window: window, hostView: controller.hostView)
    }

    func sceneDidDisconnect(_ scene: UIScene) {
        ExternalDisplayCoordinator.shared.externalSceneDidDisconnect()
        window = nil
    }
}
