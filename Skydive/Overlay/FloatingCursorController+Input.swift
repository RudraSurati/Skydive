import AppKit
import CoreGraphics

extension FloatingCursorController {
    func performShortcutSequence(_ value: String) async -> String {
        guard let sequence = ShortcutSequence(value) else {
            return "Invalid keyboard command."
        }
        guard AppPermissions.canPostEvents else {
            return "Accessibility permission is required to send keyboard commands."
        }

        switch ShortcutEventBuilder.events(for: sequence) {
        case .failure(let error):
            return error.errorDescription ?? "Couldn't create the keyboard events."
        case .success(let events):
            guard await InputTargetTracker.shared.prepareKeyboardTarget(at: cursorEventPoint()) != nil else {
                return "Couldn't find another app to send the keyboard command to."
            }
            await Task.yield()
            for event in events {
                SyntheticEventSource.stamp(event)
                event.post(tap: .cghidEventTap)
            }
        }

        return "Performed keyboard command."
    }

    func typeText(_ text: String) async -> String {
        guard AppPermissions.canPostEvents else {
            return "Accessibility permission is required to type text."
        }
        guard await InputTargetTracker.shared.prepareKeyboardTarget(at: cursorEventPoint()) != nil else {
            return "Couldn't find another app to send the text to."
        }
        await Task.yield()
        guard KeyboardTextEventSender.send(text) else {
            return "Couldn't create keyboard events for the text."
        }
        return "Typed \(text.count) characters."
    }

    private func clickAtCursor() async -> String {
        await performMouseClick(
            button: .left,
            downType: .leftMouseDown,
            upType: .leftMouseUp,
            holdDurationNanoseconds: 0,
            resultLabel: "Clicked"
        )
    }

    func performMouseAction(_ action: FunctionerMouseAction) async -> String {
        switch action {
        case .leftClick:
            return await clickAtCursor()
        case .rightClick:
            return await performMouseClick(
                button: .right,
                downType: .rightMouseDown,
                upType: .rightMouseUp,
                holdDurationNanoseconds: 0,
                resultLabel: "Right-clicked"
            )
        case .middleClick:
            return await performMouseClick(
                button: .center,
                downType: .otherMouseDown,
                upType: .otherMouseUp,
                holdDurationNanoseconds: 0,
                resultLabel: "Middle-clicked"
            )
        case .longClick:
            return await performMouseClick(
                button: .left,
                downType: .leftMouseDown,
                upType: .leftMouseUp,
                holdDurationNanoseconds: 1_000_000_000,
                resultLabel: "Long-clicked"
            )
        case .doubleClick:
            return await performMouseClick(
                button: .left,
                downType: .leftMouseDown,
                upType: .leftMouseUp,
                clickCount: 2,
                holdDurationNanoseconds: 0,
                resultLabel: "Double-clicked"
            )
        }
    }

    private func performMouseClick(
        button: CGMouseButton,
        downType: CGEventType,
        upType: CGEventType,
        clickCount: Int = 1,
        holdDurationNanoseconds: UInt64,
        resultLabel: String
    ) async -> String {
        guard !isPassingThroughClick else {
            return "A mouse click is already in progress."
        }

        guard let cursor = cursorEventTarget() else {
            return "The cursor isn't ready to click."
        }

        guard AppPermissions.canPostEvents else {
            return "Accessibility permission is required to send a mouse click."
        }

        guard (1...2).contains(clickCount) else {
            return "Unsupported click count."
        }

        guard SyntheticEventSource.hid != nil else {
            return "Couldn't create a mouse event source."
        }

        guard let physicalCursorPosition = SyntheticEventSource.currentPointerLocation() else {
            return "Couldn't read the physical cursor position."
        }

        let panel = cursor.panel
        let clickPoint = cursor.point

        // Bring the window under the virtual cursor forward first so the click
        // is delivered to that window instead of being spent on activation.
        await InputTargetTracker.shared.prepareMouseTarget(at: clickPoint)
        guard !isPassingThroughClick else {
            return "A mouse click is already in progress."
        }

        let panelWasIgnoringMouseEvents = panel.ignoresMouseEvents
        let mainWindowWasIgnoringMouseEvents = mainWindow?.ignoresMouseEvents
        let displayIDs = SyntheticEventSource.displayIDs(covering: [physicalCursorPosition, clickPoint])
        isPassingThroughClick = true
        panel.ignoresMouseEvents = true
        mainWindow?.ignoresMouseEvents = true
        let hiddenDisplayIDs = SyntheticEventSource.hideCursor(on: displayIDs)
        defer {
            SyntheticEventSource.warpPointer(to: physicalCursorPosition)
            SyntheticEventSource.showCursor(on: hiddenDisplayIDs)
            panel.ignoresMouseEvents = panelWasIgnoringMouseEvents
            if let mainWindowWasIgnoringMouseEvents {
                mainWindow?.ignoresMouseEvents = mainWindowWasIgnoringMouseEvents
            }
            isPassingThroughClick = false
        }

        // Put the physical pointer on the click target and let WindowServer
        // apply the pass-through flags before posting the button events.
        SyntheticEventSource.warpPointer(to: clickPoint)
        _ = SyntheticEventSource.postMouseMoved(to: clickPoint)
        try? await Task.sleep(nanoseconds: Self.overlayPassThroughSettleNanoseconds)

        for clickIndex in 1...clickCount {
            guard let mouseDown = SyntheticEventSource.mouseEvent(
                type: downType,
                at: clickPoint,
                button: button,
                clickState: clickIndex
            ),
            let mouseUp = SyntheticEventSource.mouseEvent(
                type: upType,
                at: clickPoint,
                button: button,
                clickState: clickIndex
            ) else {
                return "Couldn't create the mouse button event."
            }

            SyntheticEventSource.stamp(mouseDown)
            mouseDown.post(tap: .cghidEventTap)
            if holdDurationNanoseconds > 0 {
                // Long click is defined by how long the button stays down.
                try? await Task.sleep(nanoseconds: holdDurationNanoseconds)
            }
            SyntheticEventSource.stamp(mouseUp)
            mouseUp.post(tap: .cghidEventTap)
        }

        if let position = currentCursorCenter {
            return "\(resultLabel) at (\(Int(round(position.x))), \(Int(round(position.y))))."
        }
        return "\(resultLabel) at the cursor position."
    }

    func scrollAtCursor(direction: ScrollDirection, pixels: Int) async -> String {
        guard !isPassingThroughClick else {
            return "A mouse action is already in progress."
        }

        guard let cursor = cursorEventTarget() else {
            return "The cursor isn't ready to scroll."
        }

        guard AppPermissions.canPostEvents else {
            return "Accessibility permission is required to send a scroll event."
        }

        guard SyntheticEventSource.hid != nil else {
            return "Couldn't create a scroll event source."
        }

        guard let physicalCursorPosition = SyntheticEventSource.currentPointerLocation() else {
            return "Couldn't read the physical cursor position."
        }

        let panel = cursor.panel
        let point = cursor.point

        await InputTargetTracker.shared.prepareMouseTarget(at: point)
        guard !isPassingThroughClick else {
            return "A mouse action is already in progress."
        }

        let panelWasIgnoringMouseEvents = panel.ignoresMouseEvents
        let mainWindowWasIgnoringMouseEvents = mainWindow?.ignoresMouseEvents
        let displayIDs = SyntheticEventSource.displayIDs(covering: [physicalCursorPosition, point])
        isPassingThroughClick = true
        panel.ignoresMouseEvents = true
        mainWindow?.ignoresMouseEvents = true
        let hiddenDisplayIDs = SyntheticEventSource.hideCursor(on: displayIDs)
        defer {
            SyntheticEventSource.warpPointer(to: physicalCursorPosition)
            SyntheticEventSource.showCursor(on: hiddenDisplayIDs)
            panel.ignoresMouseEvents = panelWasIgnoringMouseEvents
            if let mainWindowWasIgnoringMouseEvents {
                mainWindow?.ignoresMouseEvents = mainWindowWasIgnoringMouseEvents
            }
            isPassingThroughClick = false
        }

        SyntheticEventSource.warpPointer(to: point)
        _ = SyntheticEventSource.postMouseMoved(to: point)
        try? await Task.sleep(nanoseconds: Self.overlayPassThroughSettleNanoseconds)

        var remainingPixels = pixels
        while remainingPixels > 0 {
            let chunk = min(remainingPixels, 10)
            let signedChunk = Int32(chunk)
            let verticalDelta: Int32
            let horizontalDelta: Int32

            switch direction {
            case .up:
                verticalDelta = signedChunk
                horizontalDelta = 0
            case .down:
                verticalDelta = -signedChunk
                horizontalDelta = 0
            case .left:
                verticalDelta = 0
                horizontalDelta = -signedChunk
            case .right:
                verticalDelta = 0
                horizontalDelta = signedChunk
            }

            guard let scrollEvent = SyntheticEventSource.scrollEvent(
                vertical: verticalDelta,
                horizontal: horizontalDelta,
                at: point
            ) else {
                return "Couldn't create the scroll event."
            }

            scrollEvent.post(tap: .cghidEventTap)
            remainingPixels -= chunk
        }

        let directionName: String
        switch direction {
        case .up: directionName = "up"
        case .down: directionName = "down"
        case .left: directionName = "left"
        case .right: directionName = "right"
        }
        return "Scrolled \(directionName) \(pixels)px."
    }

    /// Converts the floating cursor's on-screen center into Quartz global coordinates.
    func cursorEventTarget() -> (point: CGPoint, panel: UnrestrictedOverlayPanel)? {
        guard let panel = cursorPanel,
              let screen = panel.screen ?? mainWindow?.screen ?? NSScreen.main else {
            return nil
        }

        let primaryMaxY = NSScreen.screens.first?.frame.maxY ?? screen.frame.maxY
        let appKitPoint = CGPoint(x: panel.frame.midX, y: panel.frame.midY)
        let point = CGPoint(x: appKitPoint.x, y: primaryMaxY - appKitPoint.y)
        return (point, panel)
    }

    func cursorEventPoint() -> CGPoint? {
        cursorEventTarget()?.point
    }
}
