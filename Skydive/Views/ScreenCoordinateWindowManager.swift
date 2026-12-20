import AppKit
import SwiftUI

struct ScreenCoordinateWindowManager: NSViewRepresentable {
    let windowSize: NSSize
    let anchorWindowSize: NSSize
    let onCloudCenterMoved: (CGPoint) -> Void
    let onInitialCenterReady: (CGPoint) -> Void

    final class Coordinator {
        var didMoveObserver: NSObjectProtocol?
        var escapeMonitor: Any?
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        let coordinator = context.coordinator

        Task { @MainActor in
            guard let window = view.window else { return }

            window.styleMask = [.titled, .fullSizeContentView]
            window.titleVisibility = .hidden
            window.titlebarAppearsTransparent = true
            window.titlebarSeparatorStyle = .none
            window.toolbar = nil
            window.isOpaque = false
            window.backgroundColor = .clear
            window.hasShadow = false
            window.level = .floating
            window.collectionBehavior = [.canJoinAllSpaces]
            window.setContentSize(anchorWindowSize)

            if let screen = NSScreen.main {
                let visibleFrame = screen.visibleFrame
                window.setFrameOrigin(NSPoint(
                    x: visibleFrame.midX - window.frame.width / 2,
                    y: visibleFrame.maxY - window.frame.height
                ))
            } else {
                window.center()
            }

            let anchoredTopEdge = window.frame.maxY
            window.setContentSize(windowSize)
            window.minSize = windowSize
            window.maxSize = windowSize
            window.setFrameOrigin(NSPoint(
                x: window.frame.minX,
                y: anchoredTopEdge - window.frame.height
            ))

            hideTitleBarControls(in: window)
            DispatchQueue.main.async { [weak window] in
                guard let window else { return }
                hideTitleBarControls(in: window)
            }

            window.makeKeyAndOrderFront(nil)
            hideTitleBarControls(in: window)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak window] in
                guard let window else { return }
                hideTitleBarControls(in: window)
            }

            FloatingCursorController.shared.mainWindow = window

            Task { @MainActor in
                await Task.yield()
                if let initialCenter = FloatingCursorController.shared.currentCloudCenter {
                    onInitialCenterReady(initialCenter)
                }
            }

            coordinator.didMoveObserver = NotificationCenter.default.addObserver(
                forName: NSWindow.didMoveNotification,
                object: window,
                queue: .main
            ) { _ in
                if let updatedCenter = FloatingCursorController.shared.currentCloudCenter {
                    onCloudCenterMoved(updatedCenter)
                }
            }

            coordinator.escapeMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
                if event.keyCode == 53 { // Press Esc to quit
                    NSApplication.shared.terminate(nil)
                    return nil
                }
                return event
            }
        }

        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        guard let window = nsView.window else { return }
        hideTitleBarControls(in: window)
    }

    static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {
        if let observer = coordinator.didMoveObserver {
            NotificationCenter.default.removeObserver(observer)
            coordinator.didMoveObserver = nil
        }
        if let monitor = coordinator.escapeMonitor {
            NSEvent.removeMonitor(monitor)
            coordinator.escapeMonitor = nil
        }
    }
}

private func hideTitleBarControls(in window: NSWindow) {
    window.titleVisibility = .hidden
    window.titlebarAppearsTransparent = true
    window.titlebarSeparatorStyle = .none

    let buttons: [NSWindow.ButtonType] = [.closeButton, .miniaturizeButton, .zoomButton]
    for buttonType in buttons {
        guard let button = window.standardWindowButton(buttonType) else { continue }
        button.isHidden = true
        button.alphaValue = 0
        button.isEnabled = false
    }
}
