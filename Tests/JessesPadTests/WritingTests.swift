import AppKit
import CoreText
import XCTest
@testable import JessesPad

/// These exercise the text view the way the Pinyin input method drives it:
/// marked text goes in, candidates change it, and one commit ends it.
final class WritingTests: XCTestCase {
    var window: NSWindow!
    var textView: PadTextView!

    override func setUpWithError() throws {
        let (scroll, text) = WritingView.makeTextView()
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 700, height: 500),
                          styleMask: [.titled], backing: .buffered, defer: false)
        scroll.frame = window.contentLayoutRect
        window.contentView?.addSubview(scroll)
        window.makeFirstResponder(text)
        textView = text
    }

    override func tearDownWithError() throws {
        window = nil
        textView = nil
    }

    private let nothing = NSRange(location: NSNotFound, length: 0)

    func testRefreshLeavesTheTextAloneWhileComposing() {
        typealias C = WritingView.Coordinator
        XCTAssertEqual(C.decide(composing: true, showing: "a", wanted: "b", styleChanged: true), .leaveAlone)
        XCTAssertEqual(C.decide(composing: true, showing: "a", wanted: "a", styleChanged: false), .leaveAlone)
        XCTAssertEqual(C.decide(composing: false, showing: "a", wanted: "b", styleChanged: false), .load)
        XCTAssertEqual(C.decide(composing: false, showing: nil, wanted: "a", styleChanged: false), .load)
        XCTAssertEqual(C.decide(composing: false, showing: "a", wanted: "a", styleChanged: true), .restyle)
        XCTAssertEqual(C.decide(composing: false, showing: "a", wanted: "a", styleChanged: false), .nothing)
    }

    func testMarkedTextStaysVisibleAndTheCaretDoesNotJump() {
        textView.string = "开头。"
        textView.setSelectedRange(NSRange(location: 3, length: 0))

        textView.setMarkedText("ni", selectedRange: NSRange(location: 2, length: 0), replacementRange: nothing)
        XCTAssertTrue(textView.hasMarkedText())
        XCTAssertEqual(textView.string, "开头。ni")
        XCTAssertEqual(textView.markedRange(), NSRange(location: 3, length: 2))
        XCTAssertEqual(textView.selectedRange().location, 5)

        textView.setMarkedText("nihao", selectedRange: NSRange(location: 5, length: 0), replacementRange: nothing)
        XCTAssertTrue(textView.hasMarkedText())
        XCTAssertEqual(textView.string, "开头。nihao")
        XCTAssertEqual(textView.markedRange(), NSRange(location: 3, length: 5))
    }

    func testSavingDuringCompositionDoesNotDisturbIt() throws {
        let root = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("pad-" + UUID().uuidString)
        let store = Store(root: root)
        defer { try? FileManager.default.removeItem(at: root) }
        let url = root.appendingPathComponent("chapter.md")
        try store.writeText("", to: url, expecting: nil)
        let document = Document(id: "chapter", url: url, store: store)

        textView.string = "已经写好的一段。"
        textView.setSelectedRange(NSRange(location: 8, length: 0))
        textView.setMarkedText("xiezuo", selectedRange: NSRange(location: 6, length: 0), replacementRange: nothing)

        let markedBefore = textView.markedRange()
        let selectionBefore = textView.selectedRange()

        document.touched { [weak textView] in textView?.string ?? "" }
        XCTAssertTrue(document.save())              // an autosave lands mid-composition

        XCTAssertTrue(textView.hasMarkedText())
        XCTAssertEqual(textView.markedRange(), markedBefore)
        XCTAssertEqual(textView.selectedRange(), selectionBefore)
        XCTAssertEqual(textView.string, "已经写好的一段。xiezuo")

        // Choosing a candidate still ends the composition normally.
        textView.insertText("写作", replacementRange: textView.markedRange())
        XCTAssertFalse(textView.hasMarkedText())
        XCTAssertEqual(textView.string, "已经写好的一段。写作")
    }

    func testChoosingALaterCandidateReplacesOnlyTheComposition() {
        textView.string = "他说："
        textView.setSelectedRange(NSRange(location: 3, length: 0))
        textView.setMarkedText("zhege", selectedRange: NSRange(location: 5, length: 0), replacementRange: nothing)
        textView.insertText("这个", replacementRange: textView.markedRange())   // not the first candidate
        XCTAssertEqual(textView.string, "他说：这个")
        XCTAssertEqual(textView.selectedRange().location, 5)
    }

    func testOneUndoTakesBackAWholeComposition() {
        textView.string = "开头。"
        textView.setSelectedRange(NSRange(location: 3, length: 0))
        textView.setMarkedText("ni", selectedRange: NSRange(location: 2, length: 0), replacementRange: nothing)
        textView.setMarkedText("nihao", selectedRange: NSRange(location: 5, length: 0), replacementRange: nothing)
        textView.insertText("你好", replacementRange: textView.markedRange())
        XCTAssertEqual(textView.string, "开头。你好")

        textView.undoManager?.undo()
        XCTAssertEqual(textView.string, "开头。")
        XCTAssertFalse(textView.hasMarkedText())

        textView.undoManager?.redo()
        XCTAssertEqual(textView.string, "开头。你好")
    }

    func testChinesePunctuationAndMixedTextAreKeptExactly() {
        let written = "林默 opened the door，然后停了下来。\n“你来了？”她问。\n𠀀 rare, 🌧️ emoji\n"
        textView.insertText(written, replacementRange: nothing)
        XCTAssertEqual(textView.string, written)
        XCTAssertFalse(textView.isAutomaticQuoteSubstitutionEnabled)
        XCTAssertFalse(textView.isAutomaticDashSubstitutionEnabled)
        XCTAssertFalse(textView.isAutomaticTextReplacementEnabled)
        XCTAssertFalse(textView.isRichText)
    }

    func testTheEditorIsBlackAndWhiteOnly() {
        XCTAssertEqual(textView.insertionPointColor, PadTheme.ink.caretNS)
        XCTAssertNotEqual(textView.insertionPointColor, NSColor.white)
        let selection = textView.selectedTextAttributes
        XCTAssertEqual(selection[.backgroundColor] as? NSColor, NSColor.white)
        XCTAssertEqual(selection[.foregroundColor] as? NSColor, NSColor.black)
        for colour in [PadTheme.ink.primaryNS, PadTheme.ink.secondaryNS, PadTheme.ink.placeholderNS, PadTheme.ink.accentNS] {
            let rgb = colour.usingColorSpace(.sRGB)!
            XCTAssertEqual(rgb.redComponent, rgb.greenComponent, accuracy: 0.001)
            XCTAssertEqual(rgb.greenComponent, rgb.blueComponent, accuracy: 0.001)
        }
    }

    func testThemeTextAndSelectionStayLegible() throws {
        func luminance(_ color: NSColor) throws -> Double {
            let rgb = try XCTUnwrap(color.usingColorSpace(.sRGB))
            func linear(_ channel: Double) -> Double {
                channel <= 0.04045 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * linear(rgb.redComponent) + 0.7152 * linear(rgb.greenComponent)
                + 0.0722 * linear(rgb.blueComponent)
        }
        func contrast(_ first: NSColor, _ second: NSColor) throws -> Double {
            let a = try luminance(first)
            let b = try luminance(second)
            return (max(a, b) + 0.05) / (min(a, b) + 0.05)
        }
        for theme in PadTheme.allCases {
            XCTAssertGreaterThanOrEqual(try contrast(theme.primaryNS, theme.canvasNS), 7, theme.rawValue)
            XCTAssertGreaterThanOrEqual(try contrast(theme.secondaryNS, theme.canvasNS), 4.5, theme.rawValue)
            XCTAssertGreaterThanOrEqual(try contrast(theme.selectedTextNS, theme.selectionNS), 4.5, theme.rawValue)
            XCTAssertGreaterThanOrEqual(try contrast(theme.caretNS, theme.canvasNS), 3, theme.rawValue)
        }
    }

    func testTwoHundredThousandCharactersStayEditable() {
        let long = String(repeating: "雨落在窗沿上。", count: 30_000)
        textView.string = long
        XCTAssertEqual((textView.string as NSString).length, (long as NSString).length)

        textView.setSelectedRange(NSRange(location: 100_000, length: 0))
        textView.insertText("插入。", replacementRange: nothing)
        XCTAssertEqual(textView.selectedRange().location, 100_003)
        XCTAssertEqual((textView.string as NSString).length, (long as NSString).length + 3)
    }

    func testStyleIsAppliedToEveryCharacterWithoutChangingIt() {
        let style = WritingStyle(font: .serif, size: .large, lineSpace: .open)
        textView.string = "雨落在窗沿上。She kept writing."
        let storage = textView.textStorage!
        storage.setAttributes(style.attributes, range: NSRange(location: 0, length: storage.length))

        XCTAssertEqual(textView.string, "雨落在窗沿上。She kept writing.")
        let font = storage.attribute(.font, at: 0, effectiveRange: nil) as? NSFont
        XCTAssertEqual(font?.pointSize, 21)
        let paragraph = storage.attribute(.paragraphStyle, at: 0, effectiveRange: nil) as? NSParagraphStyle
        XCTAssertEqual(paragraph?.lineHeightMultiple ?? 0, 1.95, accuracy: 0.001)
    }

    func testBundledFontsCoverMixedChineseAndEnglish() {
        for (face, name) in [(WritingFont.sans, "SourceHanSansCN-Regular"), (.serif, "SourceHanSerifCN-Regular")] {
            let font = face.nsFont(size: 18)
            XCTAssertEqual(font.fontName, name)
            let sample = "她写下 After the Rain, 2026.".utf16
            var glyphs = [CGGlyph](repeating: 0, count: sample.count)
            XCTAssertTrue(CTFontGetGlyphsForCharacters(font, Array(sample), &glyphs, glyphs.count))
        }
    }

    func testCaretTracksGlyphBaselineWithOpenLineSpacing() throws {
        let style = WritingStyle(font: .serif, size: .large, lineSpace: .open)
        let storage = try XCTUnwrap(textView.textStorage)
        let layout = try XCTUnwrap(textView.layoutManager)
        let container = try XCTUnwrap(textView.textContainer)
        storage.setAttributedString(NSAttributedString(string: "雨后 After the Rain\n灯亮了。", attributes: style.attributes))
        layout.ensureLayout(for: container)

        for index in [0, 5, storage.length - 1, storage.length] {
            textView.setSelectedRange(NSRange(location: index, length: 0))
            textView.typingAttributes = style.attributes
            let glyph = layout.glyphIndexForCharacter(at: min(index, storage.length - 1))
            let line = layout.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil).offsetBy(dx: 0, dy: textView.textContainerOrigin.y)
            let baseline = line.minY + layout.location(forGlyphAt: glyph).y
            let caret = textView.insertionCaret(in: line)
            XCTAssertEqual(caret.width, 1)
            XCTAssertEqual(caret.maxY, ceil(baseline + style.size.points * 0.12), accuracy: 1)
            XCTAssertLessThan(caret.height, line.height)
        }
    }
}

/// A guard on the one number that decides whether a very long chapter is usable.
final class LongChapterTests: XCTestCase {
    func testTypingAtTheEndOfATwoHundredThousandCharacterChapterStaysQuick() {
        let (scroll, textView) = WritingView.makeTextView()
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 700, height: 600),
                              styleMask: [.titled], backing: .buffered, defer: false)
        scroll.frame = window.contentLayoutRect
        window.contentView?.addSubview(scroll)
        window.makeFirstResponder(textView)
        textView.frame = NSRect(x: 0, y: 0, width: 700, height: 600)
        scroll.layoutSubtreeIfNeeded()

        textView.string = String(repeating: "雨落在窗沿上。", count: 30_000)
        let storage = textView.textStorage!
        storage.setAttributes(WritingStyle().attributes, range: NSRange(location: 0, length: storage.length))
        XCTAssertGreaterThan(storage.length, 200_000)

        textView.setSelectedRange(NSRange(location: storage.length, length: 0))
        let started = Date()
        for _ in 0..<40 {
            textView.insertText("字", replacementRange: NSRange(location: NSNotFound, length: 0))
        }
        let each = -started.timeIntervalSinceNow / 40
        XCTAssertLessThan(each, 0.025, "typing at the end costs \(Int(each * 1000)) ms a key")
    }
}
