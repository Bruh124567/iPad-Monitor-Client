import CoreGraphics
import Foundation

enum TouchPhase: UInt8 {
    case down = 0, move = 1, up = 2, cancel = 3
}

/// Gives each finger an id and builds the TouchContacts payload sent to the PC. Every message lists
/// all fingers that are down plus those that just ended.
struct TouchTracker {
    static let maxTouches = 10

    private struct Finger {
        let key: ObjectIdentifier
        let id: UInt8
        var x: UInt16
        var y: UInt16
    }
    private var fingers: [Finger] = []

    var isIdle: Bool { fingers.isEmpty }

    /// `picture` is the area the video covers, in the same coordinates as the points. A finger that
    /// lands outside it is ignored until it lifts; one that slides out stays on the edge.
    /// Returns nil if no tracked finger changed.
    mutating func update(_ touches: [(key: ObjectIdentifier, point: CGPoint)], phase: TouchPhase, picture: CGRect) -> Data? {
        guard picture.width > 0, picture.height > 0 else { return nil }
        var changed: Set<UInt8> = []
        for touch in touches {
            let x = TouchTracker.normalize(touch.point.x, picture.minX, picture.width)
            let y = TouchTracker.normalize(touch.point.y, picture.minY, picture.height)
            if phase == .down {
                guard picture.contains(touch.point),
                      let id = (0..<UInt8(TouchTracker.maxTouches)).first(where: { id in !fingers.contains { $0.id == id } })
                else { continue }
                fingers.append(Finger(key: touch.key, id: id, x: x, y: y))
                changed.insert(id)
            } else if let i = fingers.firstIndex(where: { $0.key == touch.key }) {
                fingers[i].x = x
                fingers[i].y = y
                changed.insert(fingers[i].id)
            }
        }
        guard !changed.isEmpty else { return nil }

        var w = ByteWriter()
        w.u8(UInt8(fingers.count))
        w.u8(0)
        w.u16(0)
        for finger in fingers {
            w.u8(finger.id)
            w.u8((changed.contains(finger.id) ? phase : .move).rawValue)
            w.u16(0)
            w.u16(finger.x)
            w.u16(finger.y)
        }
        if phase == .up || phase == .cancel {
            fingers.removeAll { changed.contains($0.id) }
        }
        return w.data
    }

    /// Forgets every finger. Returns the message that releases them on the PC, or nil if none was down.
    mutating func releaseAll() -> Data? {
        guard !fingers.isEmpty else { return nil }
        fingers.removeAll()
        return Data(count: 4)
    }

    private static func normalize(_ value: CGFloat, _ origin: CGFloat, _ size: CGFloat) -> UInt16 {
        UInt16((min(max((value - origin) / size, 0), 1) * 65535).rounded())
    }
}

/// Where VideoView draws a picture of `size`: centered, as large as fits, keeping its proportions.
func letterbox(_ size: CGSize, in bounds: CGRect) -> CGRect {
    guard size.width > 0, size.height > 0 else { return .zero }
    let scale = min(bounds.width / size.width, bounds.height / size.height)
    let w = size.width * scale, h = size.height * scale
    return CGRect(x: bounds.midX - w / 2, y: bounds.midY - h / 2, width: w, height: h)
}
