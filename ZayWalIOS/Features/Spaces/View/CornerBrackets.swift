import SwiftUI

/// Four rounded corner marks of a rectangle, like a camera viewfinder.
/// Sizes are fractions of the rectangle, so the marks scale while the frame animates.
struct CornerBrackets: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let side = min(rect.width, rect.height)
        let r = min(28, side * 0.22)
        let a = side * 0.24
        // top left
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + a))
        path.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.minY),
                    tangent2End: CGPoint(x: rect.minX + a, y: rect.minY), radius: r)
        path.addLine(to: CGPoint(x: rect.minX + a, y: rect.minY))
        // top right
        path.move(to: CGPoint(x: rect.maxX - a, y: rect.minY))
        path.addArc(tangent1End: CGPoint(x: rect.maxX, y: rect.minY),
                    tangent2End: CGPoint(x: rect.maxX, y: rect.minY + a), radius: r)
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + a))
        // bottom right
        path.move(to: CGPoint(x: rect.maxX, y: rect.maxY - a))
        path.addArc(tangent1End: CGPoint(x: rect.maxX, y: rect.maxY),
                    tangent2End: CGPoint(x: rect.maxX - a, y: rect.maxY), radius: r)
        path.addLine(to: CGPoint(x: rect.maxX - a, y: rect.maxY))
        // bottom left
        path.move(to: CGPoint(x: rect.minX + a, y: rect.maxY))
        path.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.maxY),
                    tangent2End: CGPoint(x: rect.minX, y: rect.maxY - a), radius: r)
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - a))
        return path
    }
}
