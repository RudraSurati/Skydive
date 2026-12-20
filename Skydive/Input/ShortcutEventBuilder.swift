import CoreGraphics
import Foundation

enum ShortcutEventBuilder {
    enum BuildError: LocalizedError {
        case heldKeyDown
        case shortcutKey
        case heldKeyUp

        var errorDescription: String? {
            switch self {
            case .heldKeyDown:
                return "Couldn't create a held-key event."
            case .shortcutKey:
                return "Couldn't create a shortcut key event."
            case .heldKeyUp:
                return "Couldn't create a held-key release event."
            }
        }
    }

    /// Builds the full, ordered list of keyboard events for a shortcut sequence.
    /// Events are returned without any inter-event delays so they can be posted back-to-back.
    static func events(for sequence: ShortcutSequence) -> Result<[CGEvent], BuildError> {
        var events: [CGEvent] = []
        do {
            for segment in sequence.segments {
                let heldModifiers = segment.heldKeys.filter { $0.modifierFlag != nil }
                let heldOtherKeys = segment.heldKeys.filter { $0.modifierFlag == nil }
                let orderedHeldKeys = heldModifiers + heldOtherKeys
                var flags: CGEventFlags = []

                for key in orderedHeldKeys {
                    if let modifierFlag = key.modifierFlag {
                        flags.insert(modifierFlag)
                        if key.postsKeyEvent {
                            events.append(try modifierEvent(for: key, flags: flags))
                        }
                    } else if key.postsKeyEvent {
                        events.append(try keyEvent(for: key, keyDown: true, flags: flags))
                    }
                }

                for chord in segment.chords {
                    events.append(contentsOf: try chordEvents(for: chord, whileHolding: flags))
                }

                for key in orderedHeldKeys.reversed() {
                    if let modifierFlag = key.modifierFlag {
                        flags.remove(modifierFlag)
                        if key.postsKeyEvent {
                            events.append(try modifierEvent(for: key, flags: flags))
                        }
                    } else if key.postsKeyEvent {
                        events.append(try keyEvent(for: key, keyDown: false, flags: flags))
                    }
                }
            }
            return .success(events)
        } catch let error as BuildError {
            return .failure(error)
        } catch {
            return .failure(.shortcutKey)
        }
    }

    private static func chordEvents(
        for chord: [ShortcutKey],
        whileHolding initialFlags: CGEventFlags
    ) throws -> [CGEvent] {
        let modifiers = chord.filter { $0.modifierFlag != nil }
        let otherKeys = chord.filter { $0.modifierFlag == nil }
        var flags = initialFlags
        var events: [CGEvent] = []

        for key in modifiers {
            guard let modifierFlag = key.modifierFlag else { continue }
            flags.insert(modifierFlag)
            if key.postsKeyEvent {
                events.append(try modifierEvent(for: key, flags: flags))
            }
        }

        for key in otherKeys {
            events.append(try keyEvent(for: key, keyDown: true, flags: flags))
        }

        for key in otherKeys.reversed() {
            events.append(try keyEvent(for: key, keyDown: false, flags: flags))
        }

        for key in modifiers.reversed() {
            guard let modifierFlag = key.modifierFlag else { continue }
            if !initialFlags.contains(modifierFlag) {
                flags.remove(modifierFlag)
            }
            if key.postsKeyEvent {
                events.append(try modifierEvent(for: key, flags: flags))
            }
        }

        return events
    }

    private static func modifierEvent(for key: ShortcutKey, flags: CGEventFlags) throws -> CGEvent {
        guard let event = CGEvent(
            keyboardEventSource: SyntheticEventSource.hid,
            virtualKey: key.keyCode,
            keyDown: flags.contains(key.modifierFlag ?? [])
        ) else {
            throw BuildError.shortcutKey
        }
        event.type = .flagsChanged
        event.flags = flags
        SyntheticEventSource.stamp(event)
        return event
    }

    private static func keyEvent(
        for key: ShortcutKey,
        keyDown: Bool,
        flags: CGEventFlags
    ) throws -> CGEvent {
        guard let event = CGEvent(
            keyboardEventSource: SyntheticEventSource.hid,
            virtualKey: key.keyCode,
            keyDown: keyDown
        ) else {
            throw BuildError.shortcutKey
        }
        event.flags = flags.union(key.implicitFlags)
        SyntheticEventSource.stamp(event)
        return event
    }
}
