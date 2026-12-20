import CoreGraphics
import Foundation

/// Shared HID event source and pointer helpers for synthetic input.
enum SyntheticEventSource {
    /// A HID event source whose local suppression interval is zero so
    /// WindowServer does not drop events posted right after moving the pointer.
    static let hid: CGEventSource? = {
        guard let source = CGEventSource(stateID: .hidSystemState) else {
            return nil
        }
        source.localEventsSuppressionInterval = 0
        return source
    }()

    static func stamp(_ event: CGEvent) {
        event.timestamp = CGEventTimestamp(DispatchTime.now().uptimeNanoseconds)
    }

    /// Moves the hardware pointer and immediately re-associates it, which
    /// cancels the transient suppression window created by a cursor warp.
    static func warpPointer(to point: CGPoint) {
        _ = CGWarpMouseCursorPosition(point)
        CGAssociateMouseAndMouseCursorPosition(1)
    }

    static func currentPointerLocation() -> CGPoint? {
        CGEvent(source: nil)?.location
    }

    static func mouseEvent(
        type: CGEventType,
        at point: CGPoint,
        button: CGMouseButton,
        clickState: Int = 0,
        flags: CGEventFlags = []
    ) -> CGEvent? {
        guard let source = hid,
              let event = CGEvent(
                mouseEventSource: source,
                mouseType: type,
                mouseCursorPosition: point,
                mouseButton: button
              ) else {
            return nil
        }
        stamp(event)
        event.flags = flags
        event.setIntegerValueField(.mouseEventClickState, value: Int64(clickState))
        event.setIntegerValueField(.mouseEventButtonNumber, value: Int64(button.rawValue))
        return event
    }

    @discardableResult
    static func postMouseMoved(to point: CGPoint, flags: CGEventFlags = []) -> Bool {
        guard let event = mouseEvent(type: .mouseMoved, at: point, button: .left, flags: flags) else {
            return false
        }
        event.post(tap: .cghidEventTap)
        return true
    }

    static func scrollEvent(vertical: Int32, horizontal: Int32, at point: CGPoint) -> CGEvent? {
        guard let source = hid,
              let event = CGEvent(
                scrollWheelEvent2Source: source,
                units: .pixel,
                wheelCount: 2,
                wheel1: vertical,
                wheel2: horizontal,
                wheel3: 0
              ) else {
            return nil
        }
        stamp(event)
        event.flags = []
        event.location = point
        return event
    }

    static func displayID(containing point: CGPoint) -> CGDirectDisplayID {
        var count: UInt32 = 0
        guard CGGetActiveDisplayList(0, nil, &count) == .success, count > 0 else {
            return CGMainDisplayID()
        }
        var displays = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetActiveDisplayList(count, &displays, &count) == .success else {
            return CGMainDisplayID()
        }
        return displays.first { CGDisplayBounds($0).contains(point) } ?? CGMainDisplayID()
    }

    static func displayIDs(covering points: [CGPoint]) -> [CGDirectDisplayID] {
        var ids: [CGDirectDisplayID] = []
        for point in points {
            let id = displayID(containing: point)
            if !ids.contains(id) {
                ids.append(id)
            }
        }
        return ids
    }

    @discardableResult
    static func hideCursor(on displayIDs: [CGDirectDisplayID]) -> [CGDirectDisplayID] {
        displayIDs.filter { CGDisplayHideCursor($0) == .success }
    }

    static func showCursor(on displayIDs: [CGDirectDisplayID]) {
        for id in displayIDs {
            _ = CGDisplayShowCursor(id)
        }
    }
}
