import Foundation

struct Functioner {
    let name: String
    let value: String
    let isQuoted: Bool
}

struct FunctionerHandler {
    let validate: (Functioner) -> String?
    let execute: (String) async -> String
}

enum FunctionerError: LocalizedError {
    case invalid(String)

    var errorDescription: String? {
        guard case let .invalid(message) = self else { return nil }
        return message
    }
}
