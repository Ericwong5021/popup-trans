import AppKit
import SwiftUI

enum AppBrand {
    static let name = "Cliky"
    static let tagline = "选中，即行动"
    static let configurationPath = "~/.cliky/setting.json"
    static let apiKeyEnvironmentName = "CLIKY_API_KEY"
    static let legacyClykoAPIKeyEnvironmentName = "CLYKO_API_KEY"
    static let legacySmartPopupAPIKeyEnvironmentName = "SMARTPOPUP_API_KEY"

    @MainActor
    static func statusBarImage() -> NSImage {
        if let url = Bundle.main.url(forResource: "ClikyTemplate", withExtension: "png"),
           let image = NSImage(contentsOf: url) {
            image.size = NSSize(width: 18, height: 18)
            image.isTemplate = true
            image.accessibilityDescription = name
            return image
        }
        return NSImage(systemSymbolName: "sparkles", accessibilityDescription: name) ?? NSImage()
    }
}

enum BrandStyle {
    static let accent = Color(red: 0.086, green: 0.549, blue: 0.490)
    static let accentDeep = Color(red: 0.086, green: 0.310, blue: 0.282)
    static let softAccent = Color(red: 0.749, green: 0.910, blue: 0.882)
    static let panel = Color(nsColor: .controlBackgroundColor)
}

struct ClikyMarkView: View {
    var size: CGFloat
    var color = BrandStyle.accent
    var starColor = Color.white

    var body: some View {
        ZStack {
            ClikyBubbleShape()
                .fill(color)
            ClikyStarShape()
                .fill(starColor)
                .frame(width: size * 0.31, height: size * 0.31)
                .offset(y: -size * 0.035)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

private struct ClikyBubbleShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let body = CGRect(
            x: rect.minX + rect.width * 0.06,
            y: rect.minY + rect.height * 0.16,
            width: rect.width * 0.88,
            height: rect.height * 0.60
        )
        path.addRoundedRect(
            in: body,
            cornerSize: CGSize(width: rect.width * 0.18, height: rect.width * 0.18)
        )
        path.move(to: CGPoint(x: rect.width * 0.36, y: rect.height * 0.70))
        path.addLine(to: CGPoint(x: rect.width * 0.42, y: rect.height * 0.88))
        path.addLine(to: CGPoint(x: rect.width * 0.53, y: rect.height * 0.72))
        path.closeSubpath()
        return path
    }
}

private struct ClikyStarShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        path.move(to: CGPoint(x: center.x, y: rect.minY))
        path.addCurve(
            to: CGPoint(x: rect.maxX, y: center.y),
            control1: CGPoint(x: center.x + rect.width * 0.04, y: center.y - rect.height * 0.18),
            control2: CGPoint(x: center.x + rect.width * 0.18, y: center.y - rect.height * 0.04)
        )
        path.addCurve(
            to: CGPoint(x: center.x, y: rect.maxY),
            control1: CGPoint(x: center.x + rect.width * 0.18, y: center.y + rect.height * 0.04),
            control2: CGPoint(x: center.x + rect.width * 0.04, y: center.y + rect.height * 0.18)
        )
        path.addCurve(
            to: CGPoint(x: rect.minX, y: center.y),
            control1: CGPoint(x: center.x - rect.width * 0.04, y: center.y + rect.height * 0.18),
            control2: CGPoint(x: center.x - rect.width * 0.18, y: center.y + rect.height * 0.04)
        )
        path.addCurve(
            to: CGPoint(x: center.x, y: rect.minY),
            control1: CGPoint(x: center.x - rect.width * 0.18, y: center.y - rect.height * 0.04),
            control2: CGPoint(x: center.x - rect.width * 0.04, y: center.y - rect.height * 0.18)
        )
        path.closeSubpath()
        return path
    }
}
