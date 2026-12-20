@preconcurrency import AVFoundation
import AppKit
import SwiftUI

final class CameraPreviewPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

struct CameraPreview: NSViewRepresentable {
    let session: AVCaptureSession

    func makeNSView(context: Context) -> CameraPreviewNSView {
        let view = CameraPreviewNSView()
        view.connect(to: session)
        return view
    }

    func updateNSView(_ nsView: CameraPreviewNSView, context: Context) {
        nsView.connect(to: session)
    }
}

final class CameraPreviewNSView: NSView {
    private var cameraLayer: AVCaptureVideoPreviewLayer?

    override func layout() {
        super.layout()
        cameraLayer?.frame = bounds
    }

    func connect(to session: AVCaptureSession) {
        wantsLayer = true
        if cameraLayer?.session !== session {
            let previewLayer = AVCaptureVideoPreviewLayer(session: session)
            previewLayer.videoGravity = .resizeAspectFill
            layer?.addSublayer(previewLayer)
            cameraLayer?.removeFromSuperlayer()
            cameraLayer = previewLayer
        }
        cameraLayer?.frame = bounds
    }
}
