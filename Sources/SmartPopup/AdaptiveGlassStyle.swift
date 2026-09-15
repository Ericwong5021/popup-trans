import AppKit
import SwiftUI

enum AdaptiveGlassSurfaceRole {
    case action
    case composer
    case compactResult

    var cornerRadius: CGFloat {
        switch self {
        case .action:
            11
        case .composer, .compactResult:
            14
        }
    }

    var strokeOpacity: Double {
        switch self {
        case .action:
            0.16
        case .composer:
            0.14
        case .compactResult:
            0.12
        }
    }

    var strokeWidth: CGFloat {
        switch self {
        case .action, .composer:
            0.7
        case .compactResult:
            1
        }
    }

    var shadow: (opacity: Double, radius: CGFloat, y: CGFloat) {
        switch self {
        case .action:
            (0.18, 7, 2)
        case .composer:
            (0.2, 10, 3)
        case .compactResult:
            (0, 0, 0)
        }
    }
}

enum AdaptiveGlassButtonRole {
    case secondary
    case primary
}

@MainActor
enum AdaptiveGlass {
    static func panelContent<Content: View>(
        rootView: Content,
        role: AdaptiveGlassSurfaceRole
    ) -> NSView {
        let hostingView = NSHostingView(rootView: rootView)
        if #available(macOS 26.0, *) {
            let glassView = NSGlassEffectView()
            glassView.style = .regular
            glassView.cornerRadius = role.cornerRadius
            glassView.contentView = hostingView
            return glassView
        }
        return hostingView
    }
}

struct AdaptiveGlassContainer<Content: View>: View {
    let spacing: CGFloat
    @ViewBuilder let content: Content

    var body: some View {
        if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) {
                content
            }
        } else {
            content
        }
    }
}

private struct AdaptiveGlassSurfaceModifier: ViewModifier {
    let role: AdaptiveGlassSurfaceRole

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            content
                .clipShape(shape)
        } else {
            content
                .background(.regularMaterial, in: shape)
                .overlay {
                    shape.stroke(
                        Color.primary.opacity(role.strokeOpacity),
                        lineWidth: role.strokeWidth
                    )
                }
                .shadow(
                    color: .black.opacity(role.shadow.opacity),
                    radius: role.shadow.radius,
                    y: role.shadow.y
                )
        }
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: role.cornerRadius, style: .continuous)
    }
}

extension View {
    func adaptiveGlassSurface(_ role: AdaptiveGlassSurfaceRole) -> some View {
        modifier(AdaptiveGlassSurfaceModifier(role: role))
    }

    @ViewBuilder
    func adaptiveGlassButtonStyle(_ role: AdaptiveGlassButtonRole) -> some View {
        if #available(macOS 26.0, *) {
            switch role {
            case .secondary:
                buttonStyle(.glass)
            case .primary:
                buttonStyle(.glassProminent)
            }
        } else {
            switch role {
            case .secondary:
                buttonStyle(.bordered)
            case .primary:
                buttonStyle(.borderedProminent)
            }
        }
    }
}
