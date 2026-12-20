import AppKit
import SwiftUI

struct CloudTrapView: View {
    let cloudSize: CGFloat
    let theme: CustomGradientTheme
    let onDragChanged: () -> Void
    let onCenterInWindowChanged: (NSPoint) -> Void

    var body: some View {
        ZStack {
            SymmetricalCloudShape()
                .fill(Color.white)
                .shadow(color: Color.white.opacity(0.6), radius: 2)

            SymmetricalCloudShape()
                .fill(
                    LinearGradient(
                        colors: [theme.boxTopColor, theme.boxBottomColor],
                        startPoint: UnitPoint(x: 0.68, y: 0.14),
                        endPoint: UnitPoint(x: 0.36, y: 0.90)
                    )
                )
                .padding(4.0)
                .blur(radius: 1.1)
        }
        .frame(width: cloudSize, height: cloudSize)
        .contentShape(Circle())
        .gesture(
            DragGesture(minimumDistance: 1, coordinateSpace: .global)
                .onChanged { _ in
                    onDragChanged()
                }
        )
        .background(
            CloudCenterReader(onCenterInWindowChanged: onCenterInWindowChanged)
        )
    }
}
