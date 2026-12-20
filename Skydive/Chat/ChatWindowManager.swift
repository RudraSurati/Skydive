import AppKit
import SwiftUI

/// Owns the small chat-style window, mirroring `CameraWindowManager`: a
/// borderless floating panel with the same close-button chrome. Content is
/// currently a placeholder (input + send at the bottom, no functionality).
final class ChatWindowManager {
    static let shared = ChatWindowManager()

    private var window: NSWindow?

    /// The control-bar button toggles the window open/closed.
    func toggle() {
        if window != nil {
            close()
        } else {
            open()
        }
    }

    func open() {
        if let window {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        guard let screen = NSScreen.main else { return }

        let visibleFrame = screen.visibleFrame
        // Long, elongated window (capped so it always fits the screen).
        let size = NSSize(
            width: 360,
            height: min(560, visibleFrame.height * 0.85)
        )
        let frame = NSRect(
            x: visibleFrame.midX - size.width / 2,
            y: visibleFrame.midY - size.height / 2,
            width: size.width,
            height: size.height
        )

        let chatWindow = CameraPreviewPanel(
            contentRect: frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        chatWindow.isOpaque = false
        chatWindow.backgroundColor = .clear
        chatWindow.hasShadow = true
        chatWindow.isMovableByWindowBackground = true
        chatWindow.isReleasedWhenClosed = false
        chatWindow.level = .floating
        chatWindow.collectionBehavior = [.canJoinAllSpaces]
        chatWindow.contentView = NSHostingView(
            rootView: ChatWindowView { [weak self] in
                self?.close()
            }
        )
        chatWindow.setFrame(frame, display: true)
        self.window = chatWindow
        chatWindow.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func close() {
        window?.close()
        window = nil
    }
}
