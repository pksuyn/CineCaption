import SwiftUI

/// Design tokens for the app: colors, spacing and type sizes adapted from SEED Design.
enum StudioDesign {
    static let pageWidth: CGFloat = 1000
    static let pageInset: CGFloat = 24
    static let sectionGap: CGFloat = 24
    static let headingGap: CGFloat = 8
    static let bodyLineSpacing: CGFloat = 6
    static let sectionTitle = Font.system(size: 22, weight: .bold)
    static let brand = Color(red: 0.04, green: 0.39, blue: 0.96)
    static let canvas = Color(nsColor: .windowBackgroundColor)
    static let surface = Color(nsColor: .textBackgroundColor)
    static let subtle = Color.primary.opacity(0.045)
    static let border = Color.primary.opacity(0.12)
    // Separate interactive fills from passive section backgrounds.
    static let buttonNeutral = Color(
        nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                ? NSColor(white: 0.24, alpha: 1) : NSColor(red: 0.935, green: 0.945, blue: 0.96, alpha: 1)
        })
    static let positive = Color(
        nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                ? NSColor(red: 0.36, green: 0.85, blue: 0.57, alpha: 1)
                : NSColor(red: 0.12, green: 0.76, blue: 0.34, alpha: 1)
        })
    static let controlRadius: CGFloat = 10
    static let cardRadius: CGFloat = 16
}

/// Speech-bubble shape for chat messages.
struct ChatBubbleShape: Shape {
    var outgoing: Bool
    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height
        let r = min(20, h / 2)
        var p = Path()
        p.move(to: CGPoint(x: r, y: 0))
        p.addLine(to: CGPoint(x: w - r, y: 0))
        p.addQuadCurve(to: CGPoint(x: w, y: r), control: CGPoint(x: w, y: 0))
        p.addLine(to: CGPoint(x: w, y: h - 18))
        p.addCurve(
            to: CGPoint(x: w + 6, y: h), control1: CGPoint(x: w, y: h - 8), control2: CGPoint(x: w + 1, y: h - 3))
        p.addCurve(
            to: CGPoint(x: w - 10, y: h - 5), control1: CGPoint(x: w, y: h), control2: CGPoint(x: w - 6, y: h - 1))
        p.addQuadCurve(to: CGPoint(x: w - r, y: h), control: CGPoint(x: w - 14, y: h))
        p.addLine(to: CGPoint(x: r, y: h))
        p.addQuadCurve(to: CGPoint(x: 0, y: h - r), control: CGPoint(x: 0, y: h))
        p.addLine(to: CGPoint(x: 0, y: r))
        p.addQuadCurve(to: CGPoint(x: r, y: 0), control: CGPoint(x: 0, y: 0))
        p.closeSubpath()
        return outgoing ? p : p.applying(CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: w, ty: 0))
    }
}
