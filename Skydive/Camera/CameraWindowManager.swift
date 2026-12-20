import AppKit
import SwiftUI

final class CameraWindowManager {
    static let shared = CameraWindowManager()

    private var window: NSWindow?
    private var model: CameraPreviewModel?

    func open() -> String {
        if let window {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return "Camera window is already open."
        }

        guard let screen = NSScreen.main else {
            return "Couldn't find a screen for the camera window."
        }

        let visibleFrame = screen.visibleFrame
        let desiredArea = visibleFrame.width * visibleFrame.height * 0.45
        let baseWidth = min(
            sqrt(desiredArea * 4 / 3),
            visibleFrame.width * 0.9,
            visibleFrame.height * 0.9 * 4 / 3
        )
        // Wider and shorter than before: 40% wider than the base width and
        // a 16:9 shape instead of 4:3, still capped to the visible frame.
        let width = min(
            baseWidth * 1.4,
            visibleFrame.width * 0.9,
            visibleFrame.height * 0.9 * 16 / 9
        )
        let size = NSSize(width: width, height: width * 9 / 16)
        let frame = NSRect(
            x: visibleFrame.midX - size.width / 2,
            y: visibleFrame.midY - size.height / 2,
            width: size.width,
            height: size.height
        )

        let model = CameraPreviewModel()
        let cameraWindow = CameraPreviewPanel(
            contentRect: frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        cameraWindow.isOpaque = false
        cameraWindow.backgroundColor = .clear
        cameraWindow.hasShadow = true
        cameraWindow.isMovableByWindowBackground = true
        cameraWindow.isReleasedWhenClosed = false
        cameraWindow.level = .floating
        cameraWindow.collectionBehavior = [.canJoinAllSpaces]
        cameraWindow.contentView = NSHostingView(
            rootView: CameraPreviewWindowView(model: model) { [weak self] in
                self?.close()
            }
        )
        cameraWindow.setFrame(frame, display: true)
        self.model = model
        self.window = cameraWindow
        cameraWindow.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        model.start()
        return "Camera window opened."
    }

    func close() {
        model?.stop()
        model = nil
        window?.close()
        window = nil
    }
}
