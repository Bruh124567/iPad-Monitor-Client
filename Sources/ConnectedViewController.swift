import UIKit


final class ConnectedViewController: UIViewController {
    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }

    private let videoView: VideoView
    private let link: LinkServer
    private var flags: FeatureFlags
    private let overlay = PaddedLabel()
    private let config = UIButton(type: .system)
    private var timer: Timer?
    private var frameCount = 0
    private let waiting = UIStackView()
    private let paused = PaddedLabel()
    private var lastFrameTime: CFTimeInterval?   // nil until the first frame of this connection

    /// The PC says when video pauses. This covers the cases where it can't: it repeats the picture about twice
    /// a second even when nothing changes, so a longer gap means that video has stopped.
    private static let pausedAfter: CFTimeInterval = 2
    private weak var settingsViewController: SettingsViewController?

    init(videoView: VideoView, link: LinkServer, flags: FeatureFlags) {
        self.videoView = videoView
        self.link = link
        self.flags = flags
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }
    
    @objc private func handleDoubleTap(_ gesture: UITapGestureRecognizer) {
        let point = gesture.location(in: view)
        let activationArea = CGRect(
            x: view.bounds.maxX - 120,
            y: view.safeAreaInsets.top,
            width: 120,
            height: 120
        )
        
        guard activationArea.contains(point) else { return }
        config.isHidden.toggle()
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            self.config.isHidden.toggle()
        }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        

        
        videoView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(videoView)
        NSLayoutConstraint.activate([
            videoView.topAnchor.constraint(equalTo: view.topAnchor),
            videoView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            videoView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            videoView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])

        overlay.font = .monospacedDigitSystemFont(ofSize: 14, weight: .medium)
        overlay.textColor = .white
        overlay.backgroundColor = UIColor.black.withAlphaComponent(0.55)
        overlay.layer.cornerRadius = 8
        overlay.clipsToBounds = true

        paused.text = "Video paused"
        paused.font = .systemFont(ofSize: 14, weight: .medium)
        paused.textColor = .black
        paused.backgroundColor = UIColor.systemYellow.withAlphaComponent(0.9)
        paused.layer.cornerRadius = 8
        paused.clipsToBounds = true
        paused.isHidden = true

        // Stacked, so "Video paused" takes the corner itself when the overlay is switched off.
        let corner = UIStackView(arrangedSubviews: [overlay, paused])
        corner.axis = .vertical
        corner.alignment = .leading
        corner.spacing = 8
        corner.isUserInteractionEnabled = false
        corner.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(corner)
        NSLayoutConstraint.activate([
            corner.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            corner.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 8),
        ])

        let spinner = UIActivityIndicatorView(style: .large)
        spinner.color = .white
        spinner.startAnimating()
        let waitingLabel = UILabel()
        waitingLabel.text = "Waiting for video…"
        waitingLabel.font = .preferredFont(forTextStyle: .title3)
        waitingLabel.textColor = .white
        waiting.addArrangedSubview(spinner)
        waiting.addArrangedSubview(waitingLabel)
        waiting.axis = .vertical
        waiting.alignment = .center
        waiting.spacing = 16
        waiting.isUserInteractionEnabled = false
        waiting.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(waiting)
        NSLayoutConstraint.activate([
            waiting.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            waiting.centerYAnchor.constraint(equalTo: view.centerYAnchor),
        ])

        apply(flags: flags)
        videoView.onFrameDrawn = { [weak self] in self?.frameDrawn() }
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.tick() }
        tick()
        let doubleTap = UITapGestureRecognizer(
            target: self,
            action: #selector(handleDoubleTap(_:))
            )
        
        doubleTap.numberOfTapsRequired = 2
        view.addGestureRecognizer(doubleTap)
        
        config.setTitle("Settings", for: .normal)
        config.setTitleColor(.white, for: .normal)
        config.contentEdgeInsets = UIEdgeInsets(
            top: 10,
            left: 20,
            bottom: 10,
            right: 20
        )
        config.backgroundColor = .darkGray
        config.layer.cornerRadius = 14
        config.isHidden = true
        config.addTarget(self, action: #selector(ConnectedViewController.openSettings), for: .touchUpInside)
        
        config.translatesAutoresizingMaskIntoConstraints = false
        
        view.addSubview(config)

        NSLayoutConstraint.activate([
            config.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            config.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16)
        ])

    }
    
    @objc private func openSettings() {
        let vc = SettingsViewController { [weak self] flags in
            self?.apply(flags: flags)
            self?.link.sendSettingsUpdate(flags)
        }
        settingsViewController = vc
        vc.modalPresentationStyle = .pageSheet
        present(vc, animated: true)
    }

    /// Called when the PC switches features on or off while connected.
    func apply(flags: FeatureFlags) {
        self.flags = flags
        AppSettings.apply(flags: flags)
        overlay.isHidden = !flags.contains(.overlay)
        settingsViewController?.apply(flags: flags)
    }

    /// Called by the root controller just before this screen is removed.
    func stop() {
        timer?.invalidate()
        timer = nil
        videoView.onFrameDrawn = nil
        videoView.removeFromSuperview()
    }

    private func frameDrawn() {
        frameCount += 1
        lastFrameTime = CACurrentMediaTime()
        waiting.isHidden = true
        setPaused(false)
    }

    /// Called when the PC stops sending video, for example at its lock screen. The next frame ends the pause.
    func videoPaused() {
        // Before the first frame, "Waiting for video" already says it.
        if lastFrameTime != nil { setPaused(true) }
    }

    private func setPaused(_ isPaused: Bool) {
        paused.isHidden = !isPaused
        videoView.hidesPointer = isPaused
    }

    private func tick() {
        if let last = lastFrameTime, CACurrentMediaTime() - last > ConnectedViewController.pausedAfter { setPaused(true) }
        let fps = frameCount
        frameCount = 0
        let device = UIDevice.current
        let level = device.batteryLevel
        let percent = level < 0 ? 255 : Int((level * 100).rounded())
        let charging = device.batteryState == .charging || device.batteryState == .full
        let batteryText = percent == 255 ? "--" : "\(percent)%"
        overlay.text = "\(fps) FPS  ·  \(charging ? "⚡︎ " : "")\(batteryText)"
        link.sendTelemetry(battery: percent, charging: charging, fps: fps)
    }
    

    
}

final class PaddedLabel: UILabel {
    private let insets = UIEdgeInsets(top: 4, left: 10, bottom: 4, right: 10)

    override func drawText(in rect: CGRect) {
        super.drawText(in: rect.inset(by: insets))
    }

    override var intrinsicContentSize: CGSize {
        let s = super.intrinsicContentSize
        return CGSize(width: s.width + insets.left + insets.right, height: s.height + insets.top + insets.bottom)
    }
}
