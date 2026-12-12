import AppKit
import SwiftUI

enum PadTheme: String, CaseIterable {
    case paper, parchment, mist, sage, rose, graphite, midnight, cocoa, pine, plum, ink, night

    func name(_ lang: InterfaceLanguage) -> String {
        switch self {
        case .night: lang("Late night", "深夜")
        case .sage: lang("Sage", "鼠尾草")
        case .rose: lang("Rose", "灰玫瑰")
        case .graphite: lang("Graphite", "石墨")
        case .ink: lang("Ink", "墨黑")
        case .paper: lang("Paper", "白纸")
        case .parchment: lang("Parchment", "暖纸")
        case .mist: lang("Mist", "薄雾")
        case .midnight: lang("Midnight", "深海")
        case .pine: lang("Pine", "松林")
        case .plum: lang("Plum", "暮紫")
        case .cocoa: lang("Cocoa", "可可")
        }
    }

    private var colors: (background: UInt32, text: UInt32, muted: UInt32, accent: UInt32) {
        switch self {
        case .night:     (0x1D1C1A, 0xD2CCC1, 0x9D978D, 0xC1AA87)
        case .sage:      (0xF1F4EF, 0x313B32, 0x516452, 0x42614A)
        case .rose:      (0xFAF4F3, 0x403536, 0x72595C, 0x85545C)
        case .graphite:  (0x232426, 0xDCDEDF, 0xACADB3, 0xC6CBD3)
        case .ink:       (0x000000, 0xFFFFFF, 0xA9A9A9, 0xFFFFFF)
        case .paper:     (0xFCFCFA, 0x292A28, 0x60645F, 0x426656)
        case .parchment: (0xF7F3EA, 0x3B3027, 0x6E5946, 0x795634)
        case .mist:      (0xF3F5F6, 0x25363D, 0x4E636D, 0x356577)
        case .midnight:  (0x19212B, 0xE7EDF7, 0xA7B6CC, 0xAED0F6)
        case .pine:      (0x162520, 0xE5EEE6, 0xA2BAAC, 0xB6DEBF)
        case .plum:      (0x28212C, 0xF0E7F0, 0xBDAABB, 0xE4BDDF)
        case .cocoa:     (0x28231F, 0xF4E8DF, 0xC3ADA0, 0xE4BD9F)
        }
    }

    var isDark: Bool { self != .paper && self != .parchment && self != .mist && self != .sage && self != .rose }
    var appearance: NSAppearance? { NSAppearance(named: isDark ? .darkAqua : .aqua) }
    var canvasNS: NSColor { self == .ink ? .black : color(colors.background) }
    var primaryNS: NSColor { self == .ink ? .white : color(colors.text) }
    var secondaryNS: NSColor { color(colors.muted) }
    var accentNS: NSColor { self == .ink ? .white : color(colors.accent) }
    var caretNS: NSColor { blend(accentNS, isDark ? 0.56 : 0.76) }
    var selectionNS: NSColor { self == .ink ? .white : blend(accentNS, 0.24) }
    var selectedTextNS: NSColor { self == .ink ? .black : primaryNS }

    var canvas: Color { Color(nsColor: canvasNS) }
    var primary: Color { Color(nsColor: primaryNS) }
    var strong: Color { primary }
    var secondary: Color { Color(nsColor: secondaryNS) }
    var placeholder: Color { Color(nsColor: placeholderNS) }
    var placeholderNS: NSColor { blend(secondaryNS, 0.8) }
    var rail: Color { isDark ? Color(nsColor: blend(.black, 0.18)) : Color(nsColor: blend(accentNS, 0.065)) }
    var hover: Color { primary.opacity(isDark ? 0.07 : 0.045) }
    var selected: Color { activeLine.opacity(isDark ? 0.15 : 0.12) }
    var quietLine: Color { primary.opacity(0.10) }
    var activeLine: Color { Color(nsColor: accentNS) }

    private func blend(_ foreground: NSColor, _ fraction: CGFloat) -> NSColor {
        canvasNS.usingColorSpace(.sRGB)?.blended(withFraction: fraction, of: foreground) ?? foreground
    }

    private func color(_ hex: UInt32) -> NSColor {
        NSColor(srgbRed: CGFloat((hex >> 16) & 255) / 255,
                green: CGFloat((hex >> 8) & 255) / 255,
                blue: CGFloat(hex & 255) / 255, alpha: 1)
    }
}

private struct PadThemeKey: EnvironmentKey {
    static let defaultValue = PadTheme.ink
}

extension EnvironmentValues {
    var padTheme: PadTheme {
        get { self[PadThemeKey.self] }
        set { self[PadThemeKey.self] = newValue }
    }
}


struct Rule: View {
    @Environment(\.padTheme) private var theme
    var vertical = false
    var strong = false
    var body: some View {
        let color = strong ? theme.activeLine : theme.quietLine
        let thickness: CGFloat = strong ? 2 : 1
        Rectangle()
            .fill(color)
            .frame(width: vertical ? thickness : nil, height: vertical ? nil : thickness)
            .accessibilityHidden(true)
    }
}


struct TextAction: View {
    @Environment(\.padTheme) private var theme
    private let title: String
    private let strong: Bool
    private let accessibility: String?
    private let font: Font
    private let tracking: CGFloat
    private let action: () -> Void
    @State private var hovering = false

    init(_ title: String, strong: Bool = false, accessibility: String? = nil,
         font: Font = UIType.control, tracking: CGFloat = 0, action: @escaping () -> Void) {
        self.title = title
        self.strong = strong
        self.accessibility = accessibility
        self.font = font
        self.tracking = tracking
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(font)
                .tracking(tracking)
                .padding(.horizontal, 5).padding(.vertical, 4)
                .foregroundStyle(strong || hovering ? theme.strong : theme.secondary)
                .contentShape(Rectangle())
        }
        .buttonStyle(InkoButton())
        .onHover { hovering = $0 }
        .accessibilityLabel(accessibility ?? title)
    }
}

/// A native vector symbol with a generous hit area and a text alternative.
struct IconAction: View {
    @Environment(\.padTheme) private var theme
    let symbol: String
    let label: String
    var selected = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            InkoGlyph(symbol:symbol)
                .foregroundStyle(selected ? theme.strong : theme.secondary)
                .frame(width: 28, height: 28)
                .contentShape(Rectangle())
                .overlay(alignment: .bottom) {
                    if selected { Rule(strong: true).frame(width: 16) }
                }
        }
        .buttonStyle(InkoButton())
        .help(label)
        .accessibilityLabel(label)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }
}

private struct MotionKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    var motion: Bool {
        get { self[MotionKey.self] }
        set { self[MotionKey.self] = newValue }
    }
}

struct InkoButton: ButtonStyle {
    @Environment(\.motion) var motion
    @Environment(\.padTheme) var theme
    @State private var hovered = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? theme.selected : hovered ? theme.hover : .clear,
                        in: RoundedRectangle(cornerRadius: 6))
            .scaleEffect(configuration.isPressed && motion ? 0.97 : 1)
            .animation(motion ? .easeOut(duration: 0.08) : nil, value: configuration.isPressed)
            .animation(motion ? .easeOut(duration: 0.10) : nil, value: hovered)
            .onHover { hovered = $0 }
    }
}

/// Single-weight line icons, drawn in a common 20-point grid.
struct InkoGlyph: View {
    let symbol: String
    var body: some View {
        if ["book.closed","list.dash","slider.horizontal.3","bookmark","sidebar.left","clock","list.bullet","plus","person","person.2"].contains(symbol) {
            Path { p in
                func line(_ ax:CGFloat,_ ay:CGFloat,_ bx:CGFloat,_ by:CGFloat) {
                    p.move(to:CGPoint(x:ax,y:ay)); p.addLine(to:CGPoint(x:bx,y:by))
                }
                func circle(_ x:CGFloat,_ y:CGFloat,_ r:CGFloat) {
                    p.addEllipse(in:CGRect(x:x-r,y:y-r,width:r*2,height:r*2))
                }
                switch symbol {
                case "book.closed":
                    p.addRoundedRect(in:CGRect(x:4,y:2,width:12,height:16),cornerSize:CGSize(width:1.6,height:1.6))
                    line(7,2,7,18)
                case "bookmark":
                    p.move(to:CGPoint(x:5,y:2.5))
                    for point in [CGPoint(x:15,y:2.5),CGPoint(x:15,y:17.5),CGPoint(x:10,y:14),CGPoint(x:5,y:17.5)] { p.addLine(to:point) }
                    p.closeSubpath()
                case "sidebar.left":
                    p.addRoundedRect(in:CGRect(x:2,y:3.5,width:16,height:13),cornerSize:CGSize(width:2,height:2))
                    line(7,4,7,16)
                case "slider.horizontal.3":
                    line(2,6,10,6); circle(12,6,2); line(14,6,18,6)
                    line(2,14,6,14); circle(8,14,2); line(10,14,18,14)
                case "clock":
                    circle(10,10,7.6); line(10,5.5,10,10); line(10,10,13,12)
                case "list.dash":
                    line(4,3,4,7); line(4,13,4,17); circle(4,10,2.5)
                    line(10,6,17,6); line(10,14,15,14)
                case "list.bullet":
                    line(3,5,17,5); line(3,10,17,10); line(3,15,13,15)
                case "plus": line(3,10,17,10); line(10,3,10,17)
                default:
                    let x: CGFloat = symbol == "person" ? 10 : 7
                    circle(x,6,3.1)
                    p.move(to:CGPoint(x:x-5.5,y:16.5))
                    p.addCurve(to:CGPoint(x:x+5.5,y:16.5),control1:CGPoint(x:x-5.5,y:10.2),control2:CGPoint(x:x+5.5,y:10.2))
                    if symbol == "person.2" {
                        p.move(to:CGPoint(x:13,y:3))
                        p.addCurve(to:CGPoint(x:13,y:9),control1:CGPoint(x:17,y:3),control2:CGPoint(x:17,y:9))
                        p.move(to:CGPoint(x:14,y:12))
                        p.addQuadCurve(to:CGPoint(x:18,y:16.5),control:CGPoint(x:18,y:12.5))
                    }
                }
            }.stroke(style:StrokeStyle(lineWidth:1.4,lineCap:.round,lineJoin:.round))
                .frame(width:20,height:20).scaleEffect(0.83).frame(width:17,height:17)
        } else {
            Image(systemName:symbol).font(.system(size:14,weight:.regular))
        }
    }
}
