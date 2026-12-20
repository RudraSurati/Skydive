import Foundation

struct FunctionerParser {
    private let characters: [Character]
    private var position = 0

    init(_ input: String) {
        characters = Array(input)
    }

    mutating func parse() throws -> [Functioner] {
        skipWhitespace()
        try expect("{")
        skipWhitespace()

        if consume("}") {
            try expectEnd()
            return []
        }

        var functioners: [Functioner] = []
        while true {
            let name = try parseName()
            skipWhitespace()
            try expect(":")
            skipWhitespace()
            let value = try parseValue()
            functioners.append(Functioner(name: name, value: value.value, isQuoted: value.isQuoted))
            skipWhitespace()

            if consume("}") {
                try expectEnd()
                return functioners
            }

            try expect(",")
            skipWhitespace()
        }
    }

    private mutating func parseName() throws -> String {
        if position < characters.count, characters[position] == "\"" {
            let name = try parseQuotedString()
            guard !name.isEmpty else {
                throw FunctionerError.invalid("Expected a functioner name.")
            }
            return name
        }

        guard position < characters.count,
              characters[position].isLetter || characters[position] == "_" else {
            throw FunctionerError.invalid("Expected a functioner name.")
        }

        let start = position
        position += 1
        while position < characters.count,
              characters[position].isLetter || characters[position].isNumber || characters[position] == "_" {
            position += 1
        }
        return String(characters[start..<position])
    }

    private mutating func parseValue() throws -> (value: String, isQuoted: Bool) {
        guard position < characters.count else {
            throw FunctionerError.invalid("Expected a value after ':'.")
        }

        if characters[position] == "\"" {
            return (try parseQuotedString(), true)
        }

        let start = position
        while position < characters.count, characters[position] != ",", characters[position] != "}" {
            position += 1
        }

        let value = String(characters[start..<position]).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else {
            throw FunctionerError.invalid("Expected a value after ':'.")
        }
        return (value, false)
    }

    private mutating func parseQuotedString() throws -> String {
        let start = position
        position += 1

        while position < characters.count {
            if characters[position] == "\\" {
                position += 2
            } else if characters[position] == "\"" {
                position += 1
                let literal = String(characters[start..<position])
                guard let data = literal.data(using: .utf8),
                      let value = try? JSONDecoder().decode(String.self, from: data) else {
                    throw FunctionerError.invalid("The quoted value contains an invalid escape.")
                }
                return value
            } else {
                position += 1
            }
        }

        throw FunctionerError.invalid("A quoted value is missing its closing quote.")
    }

    private mutating func expect(_ character: Character) throws {
        guard consume(character) else {
            throw FunctionerError.invalid("Expected '\(character)' near character \(position + 1).")
        }
    }

    private mutating func consume(_ character: Character) -> Bool {
        guard position < characters.count, characters[position] == character else { return false }
        position += 1
        return true
    }

    private mutating func skipWhitespace() {
        while position < characters.count, characters[position].isWhitespace {
            position += 1
        }
    }

    private mutating func expectEnd() throws {
        skipWhitespace()
        guard position == characters.count else {
            throw FunctionerError.invalid("Unexpected text after '}'.")
        }
    }
}
