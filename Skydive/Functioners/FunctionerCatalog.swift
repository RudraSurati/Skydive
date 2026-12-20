import Foundation

enum FunctionerCatalog {
    static let supportedNames = [
        "xy", "click", "rc", "mc", "lc", "dc", "type", "com", "su", "sd", "sl", "sr",
        "open", "close", "quit", "camera"
    ]

    static func makeHandlers(
        moveCursor: @escaping (Double, Double) async -> String
    ) -> [String: FunctionerHandler] {
        let parseCoordinatePair: (String) -> (x: Double, y: Double)? = { value in
            let parts = value.split(whereSeparator: \.isWhitespace)
            guard parts.count == 2,
                  let x = Double(String(parts[0])),
                  let y = Double(String(parts[1])),
                  x.isFinite,
                  y.isFinite else {
                return nil
            }
            return (x, y)
        }

        let parseScrollPixels: (Functioner) -> Int? = { functioner in
            guard functioner.isQuoted else { return nil }
            let value = functioner.value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard value.lowercased().hasSuffix("px") else { return nil }
            let amount = value.dropLast(2).trimmingCharacters(in: .whitespacesAndNewlines)
            guard let pixels = Int(amount), (1...10_000).contains(pixels) else { return nil }
            return pixels
        }

        let scrollCommand: (ScrollDirection) -> FunctionerHandler = { direction in
            FunctionerHandler(
                validate: { functioner in
                    guard parseScrollPixels(functioner) != nil else {
                        return "Enter a whole-pixel amount from 1 to 10000 in quotes, such as \"10px\"."
                    }
                    return nil
                },
                execute: { value in
                    let functioner = Functioner(name: "", value: value, isQuoted: true)
                    guard let pixels = parseScrollPixels(functioner) else {
                        return "Invalid scroll amount."
                    }
                    return await FloatingCursorController.shared.scrollAtCursor(
                        direction: direction,
                        pixels: pixels
                    )
                }
            )
        }

        let mouseClickCommand: (FunctionerMouseAction) -> FunctionerHandler = { action in
            FunctionerHandler(
                validate: { functioner in
                    guard !functioner.isQuoted, functioner.value.lowercased() == "true" else {
                        return "Use '\(action.rawValue): true' to click at the current cursor position."
                    }
                    return nil
                },
                execute: { _ in
                    await FloatingCursorController.shared.performMouseAction(action)
                }
            )
        }

        let applicationCommand: (String, @escaping (String) async -> String) -> FunctionerHandler = { name, action in
            FunctionerHandler(
                validate: { functioner in
                    guard functioner.isQuoted,
                          !functioner.value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                        return "Use '\(name): \"Safari\"' with an application name, bundle identifier, or path in quotes."
                    }
                    return nil
                },
                execute: { value in
                    await action(value)
                }
            )
        }

        return [
            "open": applicationCommand("open") { value in
                await AppControlService.open(value)
            },
            "close": applicationCommand("close") { value in
                await AppControlService.close(value)
            },
            "quit": applicationCommand("quit") { value in
                AppControlService.quit(value)
            },
            "su": scrollCommand(.up),
            "sd": scrollCommand(.down),
            "sl": scrollCommand(.left),
            "sr": scrollCommand(.right),
            "camera": FunctionerHandler(
                validate: { functioner in
                    let value = functioner.value.lowercased()
                    guard !functioner.isQuoted, value == "true" || value == "false" else {
                        return "Use 'camera: true' to open or 'camera: false' to close the camera preview."
                    }
                    return nil
                },
                execute: { value in
                    if value.lowercased() == "false" {
                        CameraWindowManager.shared.close()
                        return "Camera window closed."
                    }
                    return CameraWindowManager.shared.open()
                }
            ),
            "click": mouseClickCommand(.leftClick),
            "rc": mouseClickCommand(.rightClick),
            "mc": mouseClickCommand(.middleClick),
            "lc": mouseClickCommand(.longClick),
            "dc": mouseClickCommand(.doubleClick),
            "type": FunctionerHandler(
                validate: { functioner in
                    guard functioner.isQuoted else {
                        return "Put the text to type in quotes."
                    }
                    return nil
                },
                execute: { value in
                    await FloatingCursorController.shared.typeText(value)
                }
            ),
            "com": FunctionerHandler(
                validate: { functioner in
                    guard functioner.isQuoted, ShortcutSequence(functioner.value) != nil else {
                        return "Use 'com' with key names, '+' for simultaneous keys, spaces for separate presses, and brackets for held keys."
                    }
                    return nil
                },
                execute: { value in
                    await FloatingCursorController.shared.performShortcutSequence(value)
                }
            ),
            "xy": FunctionerHandler(
                validate: { functioner in
                    guard functioner.isQuoted else {
                        return "Put the x and y values for 'xy' in quotes."
                    }
                    guard parseCoordinatePair(functioner.value) != nil else {
                        return "Enter exactly two finite coordinates for 'xy', separated by a space."
                    }
                    return nil
                },
                execute: { value in
                    guard let coordinates = parseCoordinatePair(value) else {
                        return "Invalid x and y coordinates."
                    }
                    return await moveCursor(coordinates.x, coordinates.y)
                }
            )
        ]
    }
}
