import AppKit
import CoreText

enum WritingFont: String, CaseIterable, Codable {
    case sans, serif, song = "loraSong", kai, modern, air

    var postScriptName:String {
        switch self {
        case .sans: "SourceHanSansCN-Regular"
        case .serif: "SourceHanSerifCN-Regular"
        case .song: "Lora-Regular"
        case .kai: "CrimsonPro-Regular"
        case .modern: "InstrumentSans-Regular"
        case .air: "WorkSans-Regular"
        }
    }

    var han:String {
        _ = Self.registered
        switch self {
        case .song: return NSFont(name:"STSongti-SC-Light",size:14) != nil ? "STSongti-SC-Light" : Self.serif.postScriptName
        case .kai: return NSFont(name:"STKaitiSC-Regular",size:14) != nil ? "STKaitiSC-Regular" : Self.serif.postScriptName
        case .modern: return "PingFangSC-Regular"
        case .air: return NSFont(name:"NotoSansCJKsc-DemiLight",size:14) != nil ? "NotoSansCJKsc-DemiLight" : "PingFangSC-Light"
        default: return postScriptName
        }
    }

    func title(_ lang:InterfaceLanguage)->String {
        let names = ["STSongti-SC-Light":lang("Songti Light","宋体 细"),"STKaitiSC-Regular":lang("Kaiti","楷体"),
                     "PingFangSC-Regular":lang("PingFang","苹方"),"PingFangSC-Light":lang("PingFang Light","苹方 细"),
                     "NotoSansCJKsc-DemiLight":lang("Noto Sans SC","Noto 黑体 细"),
                     Self.sans.postScriptName:lang("Source Han Sans","思源黑体"),
                     Self.serif.postScriptName:lang("Source Han Serif","思源宋体")]
        let base = names[han] ?? han
        switch self {
        case .modern: return base + "  ·  Instrument Sans"
        case .air: return base + "  ·  Work Sans"
        case .song: return base + "  ·  Lora"
        case .kai: return base + "  ·  Crimson Pro"
        default: return base
        }
    }
    var label:String { title(.english) }

    private static let registered: Void = {
        let bundle = Bundle.main.url(forResource: "JessesPad_JessesPad", withExtension: "bundle")
            .flatMap(Bundle.init(url:)) ?? Bundle.module
        for face in allCases {
            if let url = bundle.url(forResource: face.postScriptName, withExtension: face == .sans || face == .serif ? "otf" : "ttf", subdirectory: "Fonts") {
                CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
            }
        }
        let fm = FileManager.default
        let noto = fm.homeDirectoryForCurrentUser.appendingPathComponent("Library/Fonts/NotoSansCJKsc-DemiLight.otf")
        if fm.isReadableFile(atPath:noto.path) { CTFontManagerRegisterFontsForURL(noto as CFURL,.process,nil) }
        if NSFont(name:"STKaitiSC-Regular",size:14) == nil {
            let assets = URL(fileURLWithPath:"/System/Library/AssetsV2/com_apple_MobileAsset_Font8")
            for asset in (try? fm.contentsOfDirectory(at:assets,includingPropertiesForKeys:nil)) ?? [] {
                let kai = asset.appendingPathComponent("AssetData/Kaiti.ttc")
                if fm.isReadableFile(atPath:kai.path) {
                    CTFontManagerRegisterFontsForURL(kai as CFURL,.process,nil)
                    break
                }
            }
        }
    }()

    init(from decoder: Decoder) throws {
        let stored = try decoder.singleValueContainer().decode(String.self)
        self = Self(rawValue:stored) ?? (stored == "song" || stored == "wenKai" ? .serif : .sans)
    }

    func nsFont(size: CGFloat) -> NSFont {
        _ = Self.registered
        let latin = NSFont(name:postScriptName,size:size) ?? NSFont.systemFont(ofSize:size)
        guard han != postScriptName else { return latin }
        let descriptor = latin.fontDescriptor.addingAttributes([.cascadeList:[NSFontDescriptor(name:han,size:size)]])
        return NSFont(descriptor:descriptor,size:size) ?? latin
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

    var indent: Int?
    var typewriter: Int?
    var highlight: Int?
    var fade: Int?
    var tracking: Int?
    var paragraphGap: Int?
    var caretStrength: Int?
    var neutralCaret: Bool?

    static let sizeRange = 10...48
    static let lineSpacingRange = 110...240

    var fontSize: Int { customSize.map { min(Self.sizeRange.upperBound, max(Self.sizeRange.lowerBound, $0)) } ?? Int(size.points) }
    var lineSpacingPercent: Int {
        customLineSpacing.map { min(Self.lineSpacingRange.upperBound, max(Self.lineSpacingRange.lowerBound, $0)) }
            ?? Int((lineSpace.multiple * 100).rounded())
    }

    static let previewText = """
    搬家前一天，我和姐姐坐在厨房地板上，把柜子里的杯子一只只拿出来。她挑了只缺口的，说是小时候刷牙用的那只。
    我翻过来看，杯底印着 Made in Japan，旁边还有张没撕干净的价签。
    「这只去年才买。」我说。
    她看了看，还是把它包进了报纸里。
    """

    var nsFont: NSFont { font.nsFont(size: CGFloat(fontSize)) }
    static let columnWidth: CGFloat = 700

    var paragraphStyle: NSParagraphStyle {
        let style = NSMutableParagraphStyle()
        style.firstLineHeadIndent = CGFloat(min(4,max(0,indent ?? 0)) * fontSize)
        style.lineHeightMultiple = CGFloat(lineSpacingPercent) / 100
        style.paragraphSpacing = CGFloat(min(36, max(0, paragraphGap ?? 0)))
        style.lineBreakMode = .byWordWrapping
        style.baseWritingDirection = .natural
        return style
    }

    var attributes: [NSAttributedString.Key: Any] { attributes(for: .ink) }

    func attributes(for theme: PadTheme) -> [NSAttributedString.Key: Any] {
        var values: [NSAttributedString.Key: Any] = [.font: nsFont, .paragraphStyle: paragraphStyle, .foregroundColor: theme.primaryNS]
        if let tracking, tracking != 0 { values[.kern] = CGFloat(min(40, max(0, tracking))) / 10 }
        return values
    }

    func caret(_ theme: PadTheme) -> NSColor {
        let base = neutralCaret == true ? theme.primaryNS : theme.accentNS
        let amount = min(100, max(30, caretStrength ?? (theme.isDark ? 56 : 76)))
        return theme.canvasNS.usingColorSpace(.sRGB)?.blended(withFraction: CGFloat(amount) / 100, of: base) ?? theme.caretNS
    }
}
