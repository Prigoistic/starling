import AppKit
import StarlingCore
import SwiftUI

enum Palette {
    static let card = Color(hex: 0x19191b)
    static let raised = Color(hex: 0x232325)
    static let primary = Color(hex: 0xededed)
    static let secondary = Color(hex: 0xa1a1a6)
    static let muted = Color(hex: 0x85858b)
    static let hairline = primary.opacity(0.08)
    static let attention = Color(hex: 0xe8915a)
}

extension AgentKind {
    var color: Color {
        switch self {
        case .claude: Color(hex: 0xe8915a)
        case .codex: Color(hex: 0x6cb8ff)
        case .cursor: Color(hex: 0xe07a9a)
        case .other: Palette.secondary
        }
    }
}

enum TextWeight {
    case regular, medium
}

extension Font {
    static func text(_ size: CGFloat, _ weight: TextWeight = .regular) -> Font {
        .system(size: size, weight: weight == .medium ? .medium : .regular)
    }

    static func figures(_ size: CGFloat) -> Font {
        .system(size: size, design: .monospaced)
    }

    static let icon = Font.system(size: 16, weight: .medium)

    static func lockClock(_ size: CGFloat) -> Font {
        let saved = UserDefaults(suiteName: "com.apple.loginwindow")?.double(forKey: "ClockFontWeight") ?? 0
        let weight = saved > 0 ? saved : 700
        let axis = NSNumber(value: 0x7767_6874 as UInt32)
        let base = NSFont.systemFont(ofSize: size)
        let font = NSFont(descriptor: base.fontDescriptor.addingAttributes([.variation: [axis: weight]]), size: size) ?? base
        return Font(font)
    }
}

enum Motion {
    static let quick = Animation.smooth(duration: 0.15)
    static let move = Animation.smooth(duration: 0.35)
}

struct QuietButton<S: Shape>: ButtonStyle {
    var shape: S
    var rest: Color = .clear
    var hover: Color = Palette.card

    func makeBody(configuration: Configuration) -> some View {
        Hoverable(configuration: configuration, style: self)
    }

    private struct Hoverable: View {
        let configuration: Configuration
        let style: QuietButton

        @State private var hovering = false

        var body: some View {
            configuration.label
                .background(style.shape.fill(hovering ? style.hover : style.rest))
                .contentShape(style.shape)
                .scaleEffect(configuration.isPressed ? 0.97 : 1)
                .onHover { hovering = $0 }
                .animation(Motion.quick, value: hovering)
                .animation(Motion.quick, value: configuration.isPressed)
        }
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double(hex >> 16 & 0xff) / 255, green: Double(hex >> 8 & 0xff) / 255, blue: Double(hex & 0xff) / 255)
    }
}
