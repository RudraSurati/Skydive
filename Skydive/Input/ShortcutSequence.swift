import Foundation

struct ShortcutSequence {
    struct Segment {
        let heldKeys: [ShortcutKey]
        let chords: [[ShortcutKey]]
    }

    let segments: [Segment]

    init?(_ input: String) {
        var rawSegments: [[String]] = []
        var currentSegment: [String] = []
        var currentToken = ""
        var isInsideBrackets = false

        func appendToken() -> Bool {
            guard !currentToken.isEmpty else { return false }
            currentSegment.append(currentToken)
            currentToken = ""
            return true
        }

        func appendSegment() -> Bool {
            guard appendToken(), !currentSegment.isEmpty else { return false }
            rawSegments.append(currentSegment)
            currentSegment = []
            return true
        }

        for character in input {
            if character == "[" {
                guard !isInsideBrackets else { return nil }
                isInsideBrackets = true
                currentToken.append(character)
            } else if character == "]" {
                guard isInsideBrackets else { return nil }
                isInsideBrackets = false
                currentToken.append(character)
            } else if !isInsideBrackets, character == "+" {
                guard appendToken() else { return nil }
            } else if !isInsideBrackets, character.isWhitespace {
                if !currentToken.isEmpty {
                    guard appendSegment() else { return nil }
                }
            } else {
                currentToken.append(character)
            }
        }

        guard !isInsideBrackets else { return nil }
        if !currentToken.isEmpty {
            guard appendSegment() else { return nil }
        } else if !currentSegment.isEmpty {
            return nil
        }
        guard !rawSegments.isEmpty else { return nil }

        var segments: [Segment] = []
        for rawSegment in rawSegments {
            var heldKeys: [ShortcutKey] = []
            var tappedKeys: [ShortcutKey] = []
            var hasStartedTaps = false

            for token in rawSegment {
                if token.hasPrefix("[") || token.hasSuffix("]") {
                    guard !hasStartedTaps,
                          token.hasPrefix("["),
                          token.hasSuffix("]"),
                          token.count > 2 else { return nil }
                    let names = token.dropFirst().dropLast().split(separator: "+", omittingEmptySubsequences: false)
                    guard !names.isEmpty else { return nil }
                    for name in names {
                        guard let key = ShortcutKey.parse(String(name)),
                              !heldKeys.contains(where: { $0.keyCode == key.keyCode }) else { return nil }
                        heldKeys.append(key)
                    }
                } else {
                    hasStartedTaps = true
                    guard let key = ShortcutKey.parse(token) else { return nil }
                    tappedKeys.append(key)
                }
            }

            if heldKeys.isEmpty {
                guard !tappedKeys.isEmpty,
                      Set(tappedKeys.map(\.keyCode)).count == tappedKeys.count else { return nil }
                segments.append(Segment(heldKeys: [], chords: [tappedKeys]))
            } else {
                guard !tappedKeys.isEmpty else { return nil }
                let chords: [[ShortcutKey]]
                if Set(tappedKeys.map(\.keyCode)).count == tappedKeys.count {
                    chords = [tappedKeys]
                } else {
                    chords = tappedKeys.map { [$0] }
                }
                segments.append(Segment(heldKeys: heldKeys, chords: chords))
            }
        }

        self.segments = segments
    }
}
