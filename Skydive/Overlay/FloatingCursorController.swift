import AppKit
import Combine
import QuartzCore
import SwiftUI

final class FloatingCursorController: ObservableObject {
    static let shared = FloatingCursorController()

    /// Time for WindowServer to apply overlay pass-through and pointer movement before synthetic input is posted.
    static let overlayPassThroughSettleNanoseconds: UInt64 = 50_000_000
    /// How long the Option-click pass-through stays active after posting the click.
    static let optionClickReleaseNanoseconds: UInt64 = 300_000_000

    @Published var activeTheme = CustomGradientTheme()

    private(set) var cursorPanel: UnrestrictedOverlayPanel?
    private var coreSize: CGFloat = 36
    private var isCurrentlyAttached = false
    private var isOptionPressed = false
    var isPassingThroughClick = false
    private var cloudCenterInWindow: NSPoint?
    private var localModifierMonitor: Any?
    private var globalModifierMonitor: Any?

    weak var mainWindow: NSWindow?
    var onCursorDragged: ((CGPoint) -> Void)?

    var currentCloudCenter: CGPoint? {
        guard let window = mainWindow,
              let screen = window.screen ?? NSScreen.main,
              let cloudCenterInWindow else { return nil }

        let screenPoint = window.convertPoint(toScreen: cloudCenterInWindow)
        return CGPoint(
            x: screenPoint.x - screen.frame.minX,
            y: screen.frame.maxY - screenPoint.y
        )
    }

    func updateCloudCenterInWindow(_ center: NSPoint) {
        cloudCenterInWindow = center
    }

    var currentCursorCenter: CGPoint? {
        guard let panel = cursorPanel, let screen = mainWindow?.screen ?? NSScreen.main else { return nil }
        let x = panel.frame.midX - screen.frame.minX
        let y = screen.frame.maxY - panel.frame.midY
        return CGPoint(x: x, y: y)
    }

    func setup(
        coreSize: CGFloat,
        initialCenter: CGPoint,
        initialTheme: CustomGradientTheme,
        onCursorDragged: @escaping (CGPoint) -> Void
    ) {
        self.coreSize = coreSize
        self.activeTheme = initialTheme
        self.onCursorDragged = onCursorDragged

        if cursorPanel == nil {
            let cursorView = DraggableCursorView(coreSize: coreSize, controller: self)
            let panel = UnrestrictedOverlayPanel(
                contentRect: NSRect(x: 0, y: 0, width: coreSize, height: coreSize),
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = false
            panel.ignoresMouseEvents = false
            panel.isMovableByWindowBackground = true
            panel.level = .screenSaver
            panel.collectionBehavior = [.canJoinAllSpaces]
            panel.contentView = NSHostingView(rootView: cursorView)
            panel.orderFrontRegardless()

            NotificationCenter.default.addObserver(
                forName: NSWindow.didMoveNotification,
                object: panel,
                queue: .main
            ) { [weak self] _ in
                guard let self, !self.isCurrentlyAttached else { return }
                if let center = self.currentCursorCenter {
                    self.onCursorDragged?(center)
                }
            }

            self.cursorPanel = panel
        }

        installOptionClickMonitoring()
        moveCursor(toTopLeftPoint: initialCenter, animated: false)
        setAttachedToCloud(true)
    }

    private func installOptionClickMonitoring() {
        guard globalModifierMonitor == nil else { return }

        if !CGPreflightListenEventAccess() && !CGRequestListenEventAccess() {
            NSLog("Skydive needs Input Monitoring permission to detect the Option key globally.")
        }

        globalModifierMonitor = NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            let flags = event.modifierFlags
            Task { @MainActor [weak self] in
                self?.handleModifierChange(flags)
            }
        }

        localModifierMonitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            let flags = event.modifierFlags
            Task { @MainActor [weak self] in
                self?.handleModifierChange(flags)
            }
            return event
        }
    }

    private func handleModifierChange(_ flags: NSEvent.ModifierFlags) {
        let optionIsPressed = flags.contains(.option)
        let wasOptionPressed = isOptionPressed
        isOptionPressed = optionIsPressed

        if optionIsPressed, !wasOptionPressed, !isCurrentlyAttached {
            clickThroughAtCursor()
        }
    }

    private func clickThroughAtCursor() {
        guard !isPassingThroughClick,
              let cursor = cursorEventTarget() else { return }

        guard AppPermissions.canPostEvents else {
            NSLog("Skydive needs Accessibility permission to click through to the button.")
            return
        }

        guard SyntheticEventSource.hid != nil,
              let physicalCursorPosition = SyntheticEventSource.currentPointerLocation() else {
            NSLog("Skydive could not read the pointer position for the click-through.")
            return
        }

        let panel = cursor.panel
        let clickPoint = cursor.point
        let displayIDs = SyntheticEventSource.displayIDs(covering: [physicalCursorPosition, clickPoint])
        let panelWasIgnoringMouseEvents = panel.ignoresMouseEvents
        let mainWindowWasIgnoringMouseEvents = mainWindow?.ignoresMouseEvents

        isPassingThroughClick = true
        panel.ignoresMouseEvents = true
        mainWindow?.ignoresMouseEvents = true

        Task { @MainActor [weak self, weak panel] in
            var hiddenDisplayIDs: [CGDirectDisplayID] = []
            defer {
                SyntheticEventSource.warpPointer(to: physicalCursorPosition)
                SyntheticEventSource.showCursor(on: hiddenDisplayIDs)
                panel?.ignoresMouseEvents = panelWasIgnoringMouseEvents
                if let mainWindowWasIgnoringMouseEvents {
                    self?.mainWindow?.ignoresMouseEvents = mainWindowWasIgnoringMouseEvents
                }
                self?.isPassingThroughClick = false
            }

            await InputTargetTracker.shared.prepareMouseTarget(at: clickPoint)

            guard let mouseDown = SyntheticEventSource.mouseEvent(
                type: .leftMouseDown,
                at: clickPoint,
                button: .left,
                clickState: 1,
                flags: .maskAlternate
            ),
            let mouseUp = SyntheticEventSource.mouseEvent(
                type: .leftMouseUp,
                at: clickPoint,
                button: .left,
                clickState: 1,
                flags: .maskAlternate
            ) else {
                NSLog("Skydive could not create the click event.")
                return
            }

            hiddenDisplayIDs = SyntheticEventSource.hideCursor(on: displayIDs)
            SyntheticEventSource.warpPointer(to: clickPoint)
            _ = SyntheticEventSource.postMouseMoved(to: clickPoint, flags: .maskAlternate)

            do {
                try await Task.sleep(nanoseconds: Self.overlayPassThroughSettleNanoseconds)
            } catch {
                return
            }

            SyntheticEventSource.stamp(mouseDown)
            mouseDown.post(tap: .cghidEventTap)
            SyntheticEventSource.stamp(mouseUp)
            mouseUp.post(tap: .cghidEventTap)

            do {
                try await Task.sleep(nanoseconds: Self.optionClickReleaseNanoseconds)
            } catch {
                return
            }
        }
    }

    func updateTheme(_ theme: CustomGradientTheme) {
        activeTheme = theme
    }

    func setAttachedToCloud(_ attach: Bool) {
        guard let main = mainWindow, let panel = cursorPanel else { return }

        if attach && !isCurrentlyAttached {
            main.addChildWindow(panel, ordered: .above)
            panel.level = .screenSaver
            isCurrentlyAttached = true
        } else if !attach && isCurrentlyAttached {
            main.removeChildWindow(panel)
            panel.level = .screenSaver
            panel.orderFrontRegardless()
            isCurrentlyAttached = false
        }
    }

    func moveCursor(toTopLeftPoint point: CGPoint, animated: Bool, completion: (() -> Void)? = nil) {
        guard let panel = cursorPanel, let screen = mainWindow?.screen ?? NSScreen.main else {
            completion?()
            return
        }

        let screenOriginX = screen.frame.minX
        let screenTopY = screen.frame.maxY
        let originX = screenOriginX + point.x - (coreSize / 2.0)
        let originY = screenTopY - point.y - (coreSize / 2.0)
        let targetFrame = NSRect(x: originX, y: originY, width: coreSize, height: coreSize)

        if animated {
            NSAnimationContext.runAnimationGroup({ context in
                context.duration = 0.28
                context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                panel.animator().setFrame(targetFrame, display: true)
            }, completionHandler: {
                completion?()
            })
        } else {
            panel.setFrame(targetFrame, display: true)
            completion?()
        }

        panel.orderFrontRegardless()
    }
}
