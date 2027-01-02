import CoreGraphics
import Foundation

/// Turns finger movement into the PointerInput messages of Trackpad mode: one finger moves the
/// pointer, a tap clicks, a two-finger tap right-clicks, two fingers scroll, and a tap followed by a
/// second touch that moves drags.
struct TrackpadTracker {
    static let pointerSpeed: CGFloat = 1.5   // mouse steps per point; Windows applies its own speed on top
    static let wheelSpeed: CGFloat = 2.5     // wheel units per point; 120 is one notch
    static let slop: CGFloat = 6             // points a finger may drift and still count as a tap
    static let tapTime: TimeInterval = 0.25
    static let dragWindow: TimeInterval = 0.25   // how long a tap waits for a drag before it is released

    /// Scale pointer movement and scrolling. 1 is normal speed.
    var pointerScale: CGFloat = 1
    var scrollScale: CGFloat = 1

    /// From a third of normal speed at -1 to three times at 1, with equal steps feeling equal.
    static func scale(forSlider position: Float) -> CGFloat {
        CGFloat(pow(3, Double(min(max(position, -1), 1))))
    }

    private static let primary: UInt8 = 1
    private static let secondary: UInt8 = 2

    private struct Finger {
        let start: CGPoint
        var last: CGPoint
    }
    private var fingers: [ObjectIdentifier: Finger] = [:]
    private var fingerCount = 0          // most fingers at once in this gesture
    private var began: TimeInterval = 0
    private var moved = false
    private var ignored = false          // after a cancel, until every finger has lifted
    private var primaryHeld = false
    private var remainder = CGVector.zero

    /// When to call `expire`, with this value, to finish a click that did not become a drag.
    private(set) var deadline: TimeInterval?

    var isIdle: Bool { fingers.isEmpty }

    mutating func update(_ touches: [(key: ObjectIdentifier, point: CGPoint)], phase: TouchPhase, time: TimeInterval) -> [Data] {
        switch phase {
        case .down: return down(touches, time)
        case .move: return move(touches)
        case .up: return up(touches, time)
        case .cancel:
            for touch in touches { fingers[touch.key] = nil }
            ignored = !fingers.isEmpty
            return releasePrimary()
        }
    }

    mutating func expire(_ due: TimeInterval) -> [Data] {
        guard deadline == due else { return [] }
        return releasePrimary()
    }

    /// Forgets every finger and releases the button if it is held.
    mutating func releaseAll() -> [Data] {
        fingers.removeAll()
        ignored = false
        return releasePrimary()
    }

    private mutating func down(_ touches: [(key: ObjectIdentifier, point: CGPoint)], _ time: TimeInterval) -> [Data] {
        if fingers.isEmpty {
            fingerCount = 0
            began = time
            moved = false
            ignored = false
            remainder = .zero
            deadline = nil   // a click still waiting to be released may now become a drag
        }
        for touch in touches { fingers[touch.key] = Finger(start: touch.point, last: touch.point) }
        fingerCount = max(fingerCount, fingers.count)
        guard fingerCount > 1 else { return [] }
        remainder = .zero
        return releasePrimary()
    }

    private mutating func move(_ touches: [(key: ObjectIdentifier, point: CGPoint)]) -> [Data] {
        var delta = CGVector.zero
        for touch in touches {
            guard let finger = fingers[touch.key] else { continue }
            if hypot(touch.point.x - finger.start.x, touch.point.y - finger.start.y) > TrackpadTracker.slop { moved = true }
            delta.dx += touch.point.x - finger.last.x
            delta.dy += touch.point.y - finger.last.y
            fingers[touch.key]?.last = touch.point
        }
        // Once a second finger has touched, the gesture scrolls and never moves the pointer.
        guard moved, !ignored, fingers.count == fingerCount, fingerCount <= 2 else { return [] }
        let scale = fingerCount == 1
            ? TrackpadTracker.pointerSpeed * pointerScale
            : TrackpadTracker.wheelSpeed * scrollScale / 2   // mean of two fingers
        remainder.dx += delta.dx * scale
        remainder.dy += delta.dy * scale
        let x = Int16(clamping: Int(remainder.dx)), y = Int16(clamping: Int(remainder.dy))
        guard x != 0 || y != 0 else { return [] }
        remainder.dx -= CGFloat(x)
        remainder.dy -= CGFloat(y)
        // The content follows the fingers: moving down turns the wheel up, moving right turns it left.
        return fingerCount == 1 ? [message(dx: x, dy: y)] : [message(wheelX: Int16(clamping: -Int(x)), wheelY: y)]
    }

    private mutating func up(_ touches: [(key: ObjectIdentifier, point: CGPoint)], _ time: TimeInterval) -> [Data] {
        let hadFingers = !fingers.isEmpty
        for touch in touches { fingers[touch.key] = nil }
        guard hadFingers, fingers.isEmpty else { return [] }
        let tapped = !moved && !ignored && time - began <= TrackpadTracker.tapTime
        var out = releasePrimary()   // the end of a drag, or of the first click of a double click
        if tapped && fingerCount == 1 {
            primaryHeld = true
            deadline = time + TrackpadTracker.dragWindow
            out.append(message())
        } else if tapped && fingerCount == 2 {
            out.append(message(buttons: TrackpadTracker.secondary))
            out.append(message())
        }
        return out
    }

    private mutating func releasePrimary() -> [Data] {
        deadline = nil
        guard primaryHeld else { return [] }
        primaryHeld = false
        return [message()]
    }

    private func message(dx: Int16 = 0, dy: Int16 = 0, wheelX: Int16 = 0, wheelY: Int16 = 0, buttons: UInt8 = 0) -> Data {
        var w = ByteWriter()
        for value in [dx, dy, wheelX, wheelY] { w.u16(UInt16(bitPattern: value)) }
        w.u8(buttons | (primaryHeld ? TrackpadTracker.primary : 0))
        w.u8(0)
        w.u16(0)
        return w.data
    }
}
