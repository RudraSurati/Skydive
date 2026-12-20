import AppKit
import SwiftUI

struct DraggableCursorView: View {
    let coreSize: CGFloat
    @ObservedObject var controller: FloatingCursorController

    var body: some View {
        ExactCenterCoreShape()
            .fill(
                LinearGradient(
                    colors: [
                        controller.activeTheme.cursorTopColor,
                        controller.activeTheme.cursorBottomColor
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .overlay(
                ExactCenterCoreShape()
                    .stroke(Color.white, lineWidth: 0.6)
            )
            .frame(width: coreSize, height: coreSize)
            .shadow(
                color: controller.activeTheme.cursorBottomColor.opacity(0.35),
                radius: 2.5,
                y: 1.5
            )
            .contentShape(ExactCenterCoreShape())
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .global)
                    .onChanged { _ in
                        FloatingCursorController.shared.setAttachedToCloud(false)
                        if let window = NSApp.windows.first(where: { $0 is UnrestrictedOverlayPanel }),
                           let event = NSApp.currentEvent {
                            window.performDrag(with: event)
                        }
                    }
            )
    }
}
