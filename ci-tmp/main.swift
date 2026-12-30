import CoreGraphics

import Foundation
func check(_ ok: Bool, _ line: Int = #line) { if !ok { print("FAILED line \(line)"); exit(1) } }
let keys = (0..<12).map { _ in NSObject() }
func k(_ i: Int) -> ObjectIdentifier { ObjectIdentifier(keys[i]) }
let pic = letterbox(CGSize(width: 1920, height: 1080), in: CGRect(x: 0, y: 0, width: 1024, height: 768))
check(pic == CGRect(x: 0, y: 96, width: 1024, height: 576))
var t = TouchTracker()
let unit = CGRect(x: 0, y: 0, width: 65535, height: 65535)
check(t.update([(k(5), CGPoint(x: 1, y: 1))], phase: .move, picture: unit) == nil)
check(t.update([(k(0), CGPoint(x: 10, y: 95))], phase: .down, picture: pic) == nil)   // black bar
check(t.update([(k(0), CGPoint(x: 10, y: 300))], phase: .move, picture: pic) == nil)
// The same bytes as the host's decoding test, apart from id order.
check(t.update([(k(0), CGPoint(x: 1, y: 0x8000))], phase: .down, picture: unit) == Data([1,0,0,0, 0,0,0,0,1,0,0,0x80]))
check(t.update([(k(1), CGPoint(x: 0x1234, y: 0xFFFE))], phase: .down, picture: unit) == Data([2,0,0,0, 0,1,0,0,1,0,0,0x80, 1,0,0,0,0x34,0x12,0xFE,0xFF]))
check(t.update([(k(0), CGPoint(x: -50, y: 99999))], phase: .up, picture: unit) == Data([2,0,0,0, 0,2,0,0,0,0,0xFF,0xFF, 1,1,0,0,0x34,0x12,0xFE,0xFF]))
check(t.update([(k(2), .zero)], phase: .down, picture: unit)![4 + 8] == 0)   // id 0 is reused
check(t.releaseAll() == Data([0,0,0,0]) && t.releaseAll() == nil)
check(t.update((0..<12).map { (k($0), CGPoint(x: $0, y: 0)) }, phase: .down, picture: unit)!.count == 84)
print("PASS tracker")

// Trackpad
func P(_ dx: Int, _ dy: Int, _ wx: Int, _ wy: Int, _ b: UInt8) -> Data {
    var d = Data(); for v in [dx, dy, wx, wy] { let u = UInt16(bitPattern: Int16(v)); d.append(UInt8(u & 255)); d.append(UInt8(u >> 8)) }
    d.append(contentsOf: [b, 0, 0, 0]); return d
}
check(P(5, -3, 0, -240, 1) == Data([5,0,0xFD,0xFF,0,0,0x10,0xFF,1,0,0,0]))
func pt(_ i: Int, _ x: Double, _ y: Double) -> (key: ObjectIdentifier, point: CGPoint) { (k(i), CGPoint(x: x, y: y)) }
var p = TrackpadTracker()
// tap = press, then release at the deadline
check(p.update([pt(0, 100, 100)], phase: .down, time: 1) == [])
check(p.update([pt(0, 103, 100)], phase: .move, time: 1.05) == [])
check(p.update([pt(0, 103, 100)], phase: .up, time: 1.1) == [P(0,0,0,0,1)])
let due = p.deadline!
check(p.expire(due + 1) == [] && p.expire(due) == [P(0,0,0,0,0)] && p.deadline == nil && p.expire(due) == [])
// move
_ = p.update([pt(0, 0, 0)], phase: .down, time: 2)
check(p.update([pt(0, 20, -10)], phase: .move, time: 2.1) == [P(30,-15,0,0,0)])
check(p.update([pt(0, 21, -10)], phase: .move, time: 2.1) == [P(1,0,0,0,0)])
check(p.update([pt(0, 22, -10)], phase: .move, time: 2.1) == [P(2,0,0,0,0)])   // the half step is kept
check(p.update([pt(0, 22, -10)], phase: .up, time: 2.15) == [])
// double tap = two clicks
_ = p.update([pt(0, 0, 0)], phase: .down, time: 3); _ = p.update([pt(0, 0, 0)], phase: .up, time: 3.1)
check(p.update([pt(0, 0, 0)], phase: .down, time: 3.2) == [] && p.deadline == nil)
check(p.update([pt(0, 0, 0)], phase: .up, time: 3.3) == [P(0,0,0,0,0), P(0,0,0,0,1)])
check(p.expire(p.deadline!) == [P(0,0,0,0,0)])
// tap and drag
_ = p.update([pt(0, 0, 0)], phase: .down, time: 4); _ = p.update([pt(0, 0, 0)], phase: .up, time: 4.1)
_ = p.update([pt(0, 0, 0)], phase: .down, time: 4.2)
check(p.update([pt(0, 10, 0)], phase: .move, time: 4.9) == [P(15,0,0,0,1)])
check(p.update([pt(0, 10, 0)], phase: .up, time: 5.5) == [P(0,0,0,0,0)] && p.deadline == nil)
// two-finger tap and scroll
_ = p.update([pt(0, 0, 0)], phase: .down, time: 6); _ = p.update([pt(1, 50, 0)], phase: .down, time: 6.03)
check(p.update([pt(0, 0, 0)], phase: .up, time: 6.1) == [])
check(p.update([pt(1, 50, 0)], phase: .up, time: 6.12) == [P(0,0,0,0,2), P(0,0,0,0,0)])
_ = p.update([pt(0, 0, 0), pt(1, 50, 0)], phase: .down, time: 7)
check(p.update([pt(0, 0, 48), pt(1, 50, 48)], phase: .move, time: 7.1) == [P(0,0,0,120,0)])
check(p.update([pt(0, 8, 48), pt(1, 58, 48)], phase: .move, time: 7.1) == [P(0,0,-20,0,0)])
check(p.update([pt(0, 8, 48)], phase: .up, time: 7.15) == [])
check(p.update([pt(1, 90, 90)], phase: .move, time: 7.2) == [])   // the last finger does not move the pointer
check(p.update([pt(1, 90, 90)], phase: .up, time: 7.21) == [])
// long press, three fingers and cancels do nothing
_ = p.update([pt(0, 0, 0)], phase: .down, time: 8); check(p.update([pt(0, 0, 0)], phase: .up, time: 8.5) == [])
_ = p.update([pt(0, 0, 0), pt(1, 9, 0), pt(2, 20, 0)], phase: .down, time: 9)
check(p.update([pt(0, 0, 50), pt(1, 9, 50), pt(2, 20, 50)], phase: .move, time: 9.05) == [])
check(p.update([pt(0, 0, 50), pt(1, 9, 50), pt(2, 20, 50)], phase: .up, time: 9.1) == [])
_ = p.update([pt(0, 0, 0)], phase: .down, time: 10); _ = p.update([pt(0, 0, 0)], phase: .up, time: 10.1)
_ = p.update([pt(0, 0, 0)], phase: .down, time: 10.2)
check(p.update([pt(0, 0, 0)], phase: .cancel, time: 10.25) == [P(0,0,0,0,0)] && p.isIdle)
_ = p.update([pt(0, 0, 0)], phase: .down, time: 11); _ = p.update([pt(0, 0, 0)], phase: .up, time: 11.1)
check(p.releaseAll() == [P(0,0,0,0,0)] && p.releaseAll() == [])
print("PASS trackpad")
check(TrackpadTracker.scale(forSlider: 0) == 1 && abs(TrackpadTracker.scale(forSlider: 1) - 3) < 1e-9 && abs(TrackpadTracker.scale(forSlider: -9) - 1.0/3) < 1e-9)
p.pointerScale = 2; p.scrollScale = 0.5
_ = p.update([pt(0, 0, 0)], phase: .down, time: 20)
check(p.update([pt(0, 20, -10)], phase: .move, time: 20.1) == [P(60,-30,0,0,0)])
_ = p.update([pt(0, 20, -10)], phase: .up, time: 21)
_ = p.update([pt(0, 0, 0), pt(1, 50, 0)], phase: .down, time: 22)
check(p.update([pt(0, 0, 48), pt(1, 50, 48)], phase: .move, time: 22.1) == [P(0,0,0,60,0)])
print("PASS speed")
