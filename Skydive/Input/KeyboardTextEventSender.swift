import CoreGraphics
import Foundation

enum KeyboardTextEventSender {
    /// Builds ordered key down/up events for the text. Text is chunked to at
    /// most 20 UTF-16 code units without splitting a surrogate pair.
    static func events(for text: String) -> [CGEvent]? {
        let units = Array(text.utf16)
        guard !units.isEmpty else { return [] }
        guard let eventSource = SyntheticEventSource.hid else { return nil }

        var events: [CGEvent] = []
        var offset = 0
        while offset < units.count {
            var end = min(offset + 20, units.count)
            if end < units.count,
               (0xD800...0xDBFF).contains(units[end - 1]),
               (0xDC00...0xDFFF).contains(units[end]) {
                end -= 1
            }
            guard end > offset,
                  let keyDown = CGEvent(keyboardEventSource: eventSource, virtualKey: 0, keyDown: true),
                  let keyUp = CGEvent(keyboardEventSource: eventSource, virtualKey: 0, keyDown: false) else {
                return nil
            }
            let chunk = Array(units[offset..<end])
            chunk.withUnsafeBufferPointer { buffer in
                guard let baseAddress = buffer.baseAddress else { return }
                keyDown.flags = []
                keyUp.flags = []
                keyDown.keyboardSetUnicodeString(stringLength: buffer.count, unicodeString: baseAddress)
            }
            SyntheticEventSource.stamp(keyDown)
            SyntheticEventSource.stamp(keyUp)
            events.append(keyDown)
            events.append(keyUp)
            offset = end
        }
        return events
    }

    static func send(_ text: String) -> Bool {
        guard let events = events(for: text) else { return false }
        for event in events {
            SyntheticEventSource.stamp(event)
            event.post(tap: .cghidEventTap)
        }
        return true
    }
}
