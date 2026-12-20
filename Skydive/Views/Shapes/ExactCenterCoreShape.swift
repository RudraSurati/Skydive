import SwiftUI

struct ExactCenterCoreShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        let topLeft = CGPoint(x: w * 0.06, y: h * 0.10)
        let rightMid = CGPoint(x: w * 0.96, y: h * 0.34)
        let bottom = CGPoint(x: w * 0.32, y: h * 0.96)
        var path = Path()

        let startMid = CGPoint(x: (topLeft.x + rightMid.x) / 2, y: (topLeft.y + rightMid.y) / 2)
        path.move(to: startMid)
        path.addArc(tangent1End: rightMid, tangent2End: bottom, radius: w * 0.17)
        path.addArc(tangent1End: bottom, tangent2End: topLeft, radius: w * 0.16)
        path.addArc(tangent1End: topLeft, tangent2End: rightMid, radius: w * 0.18)
        path.closeSubpath()

        return path
    }
}
