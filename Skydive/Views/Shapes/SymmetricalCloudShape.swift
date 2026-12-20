import SwiftUI

struct SymmetricalCloudShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        let center = CGPoint(x: w * 0.5, y: h * 0.5)
        var path = Path()

        path.addEllipse(in: CGRect(
            x: center.x - w * 0.28,
            y: center.y - h * 0.28,
            width: w * 0.56,
            height: h * 0.56
        ))

        let lobeCount = 6
        let orbitRadius = w * 0.24
        let lobeRadius = w * 0.22
        for i in 0..<lobeCount {
            let angle = (Double(i) * (360.0 / Double(lobeCount)) - 90.0) * .pi / 180.0
            let cx = center.x + CGFloat(cos(angle)) * orbitRadius
            let cy = center.y + CGFloat(sin(angle)) * orbitRadius
            path.addEllipse(in: CGRect(
                x: cx - lobeRadius,
                y: cy - lobeRadius,
                width: lobeRadius * 2,
                height: lobeRadius * 2
            ))
        }

        return path
    }
}
