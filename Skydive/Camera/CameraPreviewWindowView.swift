import AppKit
import SwiftUI

struct CameraPreviewWindowView: View {
    @ObservedObject var model: CameraPreviewModel
    let close: () -> Void

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Group {
                if let errorMessage = model.errorMessage {
                    ContentUnavailableView(
                        "Camera Unavailable",
                        systemImage: "video.slash",
                        description: Text(errorMessage)
                    )
                } else {
                    CameraPreview(session: model.session)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.black)

            CameraWindowDragSurface()

            Button(action: close) {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 28, height: 28)
                    .background(.black.opacity(0.55), in: Circle())
                    .overlay(Circle().strokeBorder(.white.opacity(0.35), lineWidth: 0.8))
            }
            .buttonStyle(.plain)
            .help("Close camera")
            .padding(12)
        }
        .frame(minWidth: 320, minHeight: 240)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(.white.opacity(0.35), lineWidth: 1)
                .allowsHitTesting(false)
        }
    }
}

struct CameraWindowDragSurface: NSViewRepresentable {
    func makeNSView(context: Context) -> CameraWindowDragView {
        CameraWindowDragView()
    }

    func updateNSView(_ nsView: CameraWindowDragView, context: Context) {}
}

final class CameraWindowDragView: NSView {
    override func mouseDown(with event: NSEvent) {
        window?.performDrag(with: event)
    }
}
