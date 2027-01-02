import UIKit

/// Transparent layer over the video that turns touches into messages for the PC: touches on the
/// picture, or pointer movement in Trackpad mode.
final class TouchView: UIView {
    /// Called on the main thread with a message type from Proto.Touch and its payload.
    var onInput: ((UInt16, Data) -> Void)?

    /// Follows the effective touch setting. Switching off releases everything held on the PC.
    var isOn = false {
        didSet {
            isUserInteractionEnabled = isOn
            guard !isOn else { return }
            if let payload = touches.releaseAll() { onInput?(Proto.Touch.contacts, payload) }
            sendPointer(trackpad.releaseAll())
        }
    }

    private let pictureSize: CGSize
    private var touches = TouchTracker()
    private var trackpad = TrackpadTracker()
    private var usesTrackpad = false

    init(pictureSize: CGSize) {
        self.pictureSize = pictureSize
        super.init(frame: .zero)
        backgroundColor = .clear
        isMultipleTouchEnabled = true
        isUserInteractionEnabled = false
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        // A change of mode or speed waits until every finger has lifted.
        if self.touches.isIdle && trackpad.isIdle {
            usesTrackpad = AppSettings.trackpadMode
            trackpad.pointerScale = TrackpadTracker.scale(forSlider: AppSettings.trackpadSpeed)
            trackpad.scrollScale = TrackpadTracker.scale(forSlider: AppSettings.scrollSpeed)
        }
        report(touches, .down)
    }
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) { report(touches, .move) }
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { report(touches, .up) }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { report(touches, .cancel) }

    private func report(_ changed: Set<UITouch>, _ phase: TouchPhase) {
        let points = changed.map { (key: ObjectIdentifier($0), point: $0.location(in: self)) }
        if usesTrackpad {
            sendPointer(trackpad.update(points, phase: phase, time: changed.first?.timestamp ?? 0))
            if let deadline = trackpad.deadline {
                let delay = max(0, deadline - ProcessInfo.processInfo.systemUptime)
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                    guard let self = self else { return }
                    self.sendPointer(self.trackpad.expire(deadline))
                }
            }
        } else if let payload = touches.update(points, phase: phase, picture: letterbox(pictureSize, in: bounds)) {
            onInput?(Proto.Touch.contacts, payload)
        }
    }

    private func sendPointer(_ payloads: [Data]) {
        for payload in payloads { onInput?(Proto.Touch.pointerInput, payload) }
    }
}
