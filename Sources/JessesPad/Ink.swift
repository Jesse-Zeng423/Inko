import AppKit
import SwiftUI

enum PadTheme: String, CaseIterable {
    case ink, paper, parchment, mist, midnight, pine, plum, cocoa

    func name(_ lang: InterfaceLanguage) -> String {
        switch self {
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
        case .ink:       (0x000000, 0xFFFFFF, 0xA9A9A9, 0xFFFFFF)
        case .paper:     (0xFAF9F6, 0x242321, 0x625F59, 0x3C3934)
        case .parchment: (0xF2E8D6, 0x3B3027, 0x6E5946, 0x795634)
        case .mist:      (0xEAF0F2, 0x25363D, 0x4E636D, 0x356577)
        case .midnight:  (0x141D2B, 0xE7EDF7, 0xA7B6CC, 0xAED0F6)
        case .pine:      (0x162520, 0xE5EEE6, 0xA2BAAC, 0xB6DEBF)
        case .plum:      (0x28212C, 0xF0E7F0, 0xBDAABB, 0xE4BDDF)
        case .cocoa:     (0x2C231F, 0xF4E8DF, 0xC3ADA0, 0xE4BD9F)
        }
    }

    var isDark: Bool { self != .paper && self != .parchment && self != .mist }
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
    var quietLine: Color { Color(nsColor: blend(primaryNS, 0.16)) }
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

/// A single straight line. The only shape the interface draws.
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

/// Text that behaves as an action. No fill, no border, no shape.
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
                .foregroundStyle(strong || hovering ? theme.strong : theme.secondary)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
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
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .regular))
                .foregroundStyle(selected ? theme.strong : theme.secondary)
                .frame(width: 36, height: 32)
                .contentShape(Rectangle())
                .overlay(alignment: .bottom) {
                    if selected { Rule(strong: true).frame(width: 16) }
                }
        }
        .buttonStyle(.plain)
        .help(label)
        .accessibilityLabel(label)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }
}
