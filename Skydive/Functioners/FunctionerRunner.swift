import Foundation

struct PreparedFunctioner {
    let name: String
    let value: String
    let handler: FunctionerHandler
}

struct FunctionerRunner {
    let handlers: [String: FunctionerHandler]

    init(handlers: [String: FunctionerHandler]) {
        self.handlers = handlers
    }

    func prepare(_ input: String) throws -> [PreparedFunctioner] {
        var parser = FunctionerParser(input)
        let functioners = try parser.parse()
        guard !functioners.isEmpty else {
            throw FunctionerError.invalid("Enter at least one functioner inside the braces.")
        }

        let supported = FunctionerCatalog.supportedNames.joined(separator: ", ")
        return try functioners.map { functioner in
            let name = functioner.name.lowercased()
            guard let handler = handlers[name] else {
                throw FunctionerError.invalid("Unknown functioner '\(functioner.name)'. Supported: \(supported).")
            }
            if let validationError = handler.validate(functioner) {
                throw FunctionerError.invalid(validationError)
            }
            return PreparedFunctioner(name: name, value: functioner.value, handler: handler)
        }
    }

    func run(
        _ prepared: [PreparedFunctioner],
        onStatusChange: @escaping (String) -> Void
    ) async -> String {
        var status = ""
        for (index, item) in prepared.enumerated() {
            onStatusChange("Executing \(index + 1)/\(prepared.count): \(item.name)...")
            status = await item.handler.execute(item.value)
            onStatusChange(status)
        }
        return status
    }
}
