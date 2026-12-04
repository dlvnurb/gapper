// gapper: let the cursor cross the dead zones between adjacent displays.
//
// When a mouse move would leave the current display at a point no display
// covers, but another display touches that edge, the cursor is warped to the
// nearest point on that display. Everywhere else macOS behaves as usual.
import AppKit
import CoreGraphics
import Foundation

var displays: [CGRect] = []
var tap: CFMachPort?

@MainActor
func loadDisplays() {
    var count: UInt32 = 0
    CGGetActiveDisplayList(0, nil, &count)
    var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
    CGGetActiveDisplayList(count, &ids, &count)
    let bounds = ids.prefix(Int(count)).map { CGDisplayBounds($0) }
    guard bounds != displays else { return } // macOS notifies once per display
    displays = bounds
    print("displays:", displays.map { "\($0)" }.joined(separator: " "))
    fflush(stdout)
}

// Distance from p to the nearest point of r.
func distance(_ p: CGPoint, _ r: CGRect) -> Double {
    let dx = max(r.minX - p.x, 0, p.x - r.maxX)
    let dy = max(r.minY - p.y, 0, p.y - r.maxY)
    return (dx * dx + dy * dy).squareRoot()
}

// Where the cursor should go, or nil to leave the move to macOS.
@MainActor
func bridge(from loc: CGPoint, dx: Double, dy: Double) -> CGPoint? {
    // Push at least one point in the direction of travel, so a cursor resting
    // on the last pixel row/column still registers as crossing the edge.
    let p = CGPoint(x: loc.x + dx + (dx > 0 ? 1 : dx < 0 ? -1 : 0),
                    y: loc.y + dy + (dy > 0 ? 1 : dy < 0 ? -1 : 0))
    guard !displays.contains(where: { $0.contains(p) }),
          let d = displays.first(where: { $0.contains(loc) }) else { return nil }

    let neighbours = displays.filter { e in
        let sideBySide = e.minY < d.maxY && e.maxY > d.minY &&
            ((p.x >= d.maxX && e.minX == d.maxX) || (p.x < d.minX && e.maxX == d.minX))
        let stacked = e.minX < d.maxX && e.maxX > d.minX &&
            ((p.y >= d.maxY && e.minY == d.maxY) || (p.y < d.minY && e.maxY == d.minY))
        return sideBySide || stacked
    }
    if let e = neighbours.min(by: { distance(p, $0) < distance(p, $1) }) {
        return CGPoint(x: min(max(p.x, e.minX), e.maxX - 1),
                       y: min(max(p.y, e.minY), e.maxY - 1))
    }

    // Nothing beyond the edge being pushed (e.g. a diagonal into the top of a
    // shorter display): follow the direction of travel to where it meets a
    // neighbour on one of d's other edges, instead of sliding along this one.
    // Only when pushing into the edge at least as much as along it; a move that
    // mostly runs along the edge would otherwise be thrown across the display.
    var hits: [CGPoint] = []
    for e in displays where e != d {
        if abs(dy) >= abs(dx), (dx < 0 && e.maxX == d.minX) || (dx > 0 && e.minX == d.maxX) {
            let x = dx < 0 ? d.minX - 1 : d.maxX
            let y = loc.y + (x - loc.x) * dy / dx
            if y >= e.minY && y < e.maxY { hits.append(CGPoint(x: x, y: y)) }
        }
        if abs(dx) >= abs(dy), (dy < 0 && e.maxY == d.minY) || (dy > 0 && e.minY == d.maxY) {
            let y = dy < 0 ? d.minY - 1 : d.maxY
            let x = loc.x + (y - loc.y) * dx / dy
            if x >= e.minX && x < e.maxX { hits.append(CGPoint(x: x, y: y)) }
        }
    }
    return hits.min(by: { hypot($0.x - loc.x, $0.y - loc.y) < hypot($1.x - loc.x, $1.y - loc.y) })
}

// The tap's run loop source is on the main run loop, so this runs on the main thread.
let callback: CGEventTapCallBack = { _, type, event, _ in
    MainActor.assumeIsolated {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
        } else if let target = bridge(from: event.location,
                                      dx: event.getDoubleValueField(.mouseEventDeltaX),
                                      dy: event.getDoubleValueField(.mouseEventDeltaY)) {
            CGAssociateMouseAndMouseCursorPosition(0)
            CGWarpMouseCursorPosition(target)
            CGAssociateMouseAndMouseCursorPosition(1)
        }
    }
    return Unmanaged.passUnretained(event)
}

if !CGPreflightListenEventAccess() {
    print("gapper: needs Input Monitoring permission (System Settings > Privacy & Security)")
    CGRequestListenEventAccess()
}
// Without this, macOS ignores the mouse for 250 ms after every warp.
let source = CGEventSource(stateID: .combinedSessionState)
source?.localEventsSuppressionInterval = 0

loadDisplays()
CGDisplayRegisterReconfigurationCallback({ _, flags, _ in
    if !flags.contains(.beginConfigurationFlag) { Task { @MainActor in loadDisplays() } }
}, nil)

let mask: CGEventMask = [CGEventType.mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged]
    .reduce(0) { $0 | (1 << $1.rawValue) }
guard let t = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap,
                                options: .listenOnly, eventsOfInterest: mask,
                                callback: callback, userInfo: nil) else {
    print("gapper: could not create event tap")
    exit(1)
}
tap = t
CFRunLoopAddSource(CFRunLoopGetCurrent(), CFMachPortCreateRunLoopSource(nil, t, 0), .commonModes)
// A running NSApplication is what connects us to display-change notifications;
// a bare CFRunLoopRun() never receives them.
NSApplication.shared.run()
