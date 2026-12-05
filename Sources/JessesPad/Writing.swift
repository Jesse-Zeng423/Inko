import AppKit
import CoreText

enum WritingFont: String, CaseIterable, Codable {
    case sans, serif

    var label: String { self == .sans ? "Source Han Sans" : "Source Han Serif" }

    private var postScriptName: String {
        self == .sans ? "SourceHanSansCN-Regular" : "SourceHanSerifCN-Regular"
    }

    private static let registered: Void = {
        let bundle = Bundle.main.url(forResource: "JessesPad_JessesPad", withExtension: "bundle")
            .flatMap(Bundle.init(url:)) ?? Bundle.module
        for face in allCases {
            if let url = bundle.url(forResource: face.postScriptName, withExtension: "otf", subdirectory: "Fonts") {
                CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
            }
        }
    }()

    init(from decoder: Decoder) throws {
        let stored = try decoder.singleValueContainer().decode(String.self)
        self = stored == "song" || stored == "wenKai" || stored == "serif" ? .serif : .sans
    }

    func nsFont(size: CGFloat) -> NSFont {
        _ = Self.registered
        return NSFont(name: postScriptName, size: size) ?? NSFont.systemFont(ofSize: size)
    }
}

enum WritingSize: String, CaseIterable, Codable {
    // Keep the original raw values so saved text settings still decode.
    case twelve, fourteen, small, medium, large, twentyFour, twentyEight, thirtyTwo

    static let defaultSize: Self = .fourteen

    func moved(by step: Int) -> Self {
        let sizes = Self.allCases
        let index = sizes.firstIndex(of: self) ?? 0
        return sizes[min(max(index + step, 0), sizes.count - 1)]
    }
    var points: CGFloat {
        switch self {
        case .twelve: return 12
        case .fourteen: return 14
        case .small: return 16
        case .medium: return 18
        case .large: return 21
        case .twentyFour: return 24
        case .twentyEight: return 28
        case .thirtyTwo: return 32
        }
    }
}

enum WritingLineSpace: String, CaseIterable, Codable {
    case tight, calm, open
    var label: String {
        switch self {
        case .tight: return "Tight"
        case .calm: return "Calm"
        case .open: return "Open"
        }
    }
    var multiple: CGFloat {
        switch self {
        case .tight: return 1.45
        case .calm: return 1.70
        case .open: return 1.95
        }
    }
}

struct WritingStyle: Codable, Equatable {
    var font: WritingFont = .sans
    var size: WritingSize = .defaultSize
    var lineSpace: WritingLineSpace = .calm
    var customSize: Int? = nil
    var customLineSpacing: Int? = nil

    static let sizeRange = 10...48
    static let lineSpacingRange = 110...240

    var fontSize: Int { customSize.map { min(Self.sizeRange.upperBound, max(Self.sizeRange.lowerBound, $0)) } ?? Int(size.points) }
    var lineSpacingPercent: Int {
        customLineSpacing.map { min(Self.lineSpacingRange.upperBound, max(Self.lineSpacingRange.lowerBound, $0)) }
            ?? Int((lineSpace.multiple * 100).rounded())
    }

    static let previewText = """
    回家的路上，雨又下了起来。我在便利店门口等了一会儿，顺手打开手机里的备忘录。昨天留下的那一行还在，标题是 First Draft，下面只有几个零散的句子。我删掉了最开头的那句，重新读了一遍，觉得剩下的已经足够说清楚了。雨小了一些，我把手机收进口袋，继续往家走。
    """

    var nsFont: NSFont { font.nsFont(size: CGFloat(fontSize)) }
    static let columnWidth: CGFloat = 700

    var paragraphStyle: NSParagraphStyle {
        let style = NSMutableParagraphStyle()
        style.lineHeightMultiple = CGFloat(lineSpacingPercent) / 100
        style.lineBreakMode = .byWordWrapping
        style.baseWritingDirection = .natural
        return style
    }

    var attributes: [NSAttributedString.Key: Any] { attributes(for: .ink) }

    func attributes(for theme: PadTheme) -> [NSAttributedString.Key: Any] {
        [.font: nsFont, .paragraphStyle: paragraphStyle, .foregroundColor: theme.primaryNS]
    }
}
