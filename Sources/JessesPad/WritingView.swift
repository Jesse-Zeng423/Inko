import AppKit
import SwiftUI

/// The writing surface. An AppKit text view so Chinese input, undo, selection,
/// find, and very long chapters behave the way they do everywhere else on the Mac.
struct WritingView: NSViewRepresentable {
    @Environment(\.padTheme) private var theme
    let documentID: String
    let openingText: String
    var openingCursor: Int? = nil
    let style: WritingStyle
    var topInset: CGFloat = 48
    var sideInset: CGFloat = 24
    var onEdit: (@escaping () -> String) -> Void
    var onCursor: (Int) -> Void = { _ in }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    /// The text view, set up once. Nothing here changes while writing happens.
    static func makeTextView() -> (NSScrollView, PadTextView) {
        // TextKit 1 with non-contiguous layout. Measured on a 210,000 character
        // chapter it is roughly eighty times quicker than TextKit 2 here.
        let textView = PadTextView(usingTextLayoutManager: false)
        textView.layoutManager?.allowsNonContiguousLayout = true
        let scroll = NSScrollView()

        textView.isRichText = false
        textView.allowsUndo = true
        textView.isEditable = true
        textView.isSelectable = true
        textView.drawsBackground = false
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isAutomaticTextCompletionEnabled = false
        textView.isContinuousSpellCheckingEnabled = false
        textView.isGrammarCheckingEnabled = false
        textView.usesFindBar = true
        textView.isIncrementalSearchingEnabled = true
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.minSize = NSSize(width: 0, height: 0)
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.autoresizingMask = [.width]
        textView.textContainer?.widthTracksTextView = true
        textView.textContainer?.containerSize = NSSize(width: 0, height: CGFloat.greatestFiniteMagnitude)

        scroll.documentView = textView
        scroll.hasVerticalScroller = true
        scroll.hasHorizontalScroller = false
        scroll.autohidesScrollers = true
        scroll.scrollerStyle = .overlay
        scroll.drawsBackground = true
        scroll.borderType = .noBorder
        textView.useTheme(.ink)
        return (scroll, textView)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let (scroll, textView) = WritingView.makeTextView()
        textView.delegate = context.coordinator
        textView.topInset = topInset
        textView.minimumSideInset = sideInset
        context.coordinator.textView = textView
        context.coordinator.load(documentID: documentID, text: openingText, cursor: openingCursor, style: style, theme: theme)
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard let textView = context.coordinator.textView else { return }
        context.coordinator.parent = self
        textView.topInset = topInset
        textView.minimumSideInset = sideInset

        switch Coordinator.decide(composing: textView.hasMarkedText(),
                                  showing: context.coordinator.documentID,
                                  wanted: documentID,
                                  styleChanged: context.coordinator.style != style || textView.theme != theme) {
        case .leaveAlone:
            context.coordinator.styleWaiting = (style, theme)
        case .load:
            context.coordinator.load(documentID: documentID, text: openingText, cursor: openingCursor, style: style, theme: theme)
        case .restyle:
            context.coordinator.apply(style, theme: theme)
        case .nothing:
            break
        }
    }

    /// What an update may do to the text view.
    enum Refresh: Equatable { case leaveAlone, load, restyle, nothing }

    final class Coordinator: NSObject, NSTextViewDelegate {
        /// While the input method is composing, the answer is always `leaveAlone`.
        static func decide(composing: Bool, showing: String?, wanted: String, styleChanged: Bool) -> Refresh {
            if composing { return .leaveAlone }
            if showing != wanted { return .load }
            return styleChanged ? .restyle : .nothing
        }

        var parent: WritingView
        weak var textView: PadTextView?
        var documentID: String?
        var style: WritingStyle?
        var styleWaiting: (style: WritingStyle, theme: PadTheme)?

        init(_ parent: WritingView) { self.parent = parent }

        func load(documentID: String, text: String, cursor: Int?, style: WritingStyle, theme: PadTheme = .ink) {
            guard let textView else { return }
            self.documentID = documentID
            textView.string = text
            self.style = nil
            apply(style, theme: theme)
            let length = (textView.string as NSString).length
            let location = min(max(cursor ?? 0, 0), length)
            textView.setSelectedRange(NSRange(location: location, length: 0))
            textView.scrollRangeToVisible(NSRange(location: location, length: 0))
            textView.undoManager?.removeAllActions()
            textView.needsDisplay = true
        }

        func apply(_ style: WritingStyle, theme: PadTheme = .ink) {
            guard let textView, let storage = textView.textStorage else { return }
            styleWaiting = nil
            if self.style != style || textView.theme != theme {
                if textView.theme != theme { textView.useTheme(theme) }
                let attributes = style.attributes(for: theme)
                storage.setAttributes(attributes, range: NSRange(location: 0, length: storage.length))
                textView.defaultParagraphStyle = style.paragraphStyle
                textView.typingAttributes = attributes
            }
            self.style = style
            textView.needsDisplay = true
        }

        func textDidChange(_ notification: Notification) {
            guard let textView else { return }
            parent.onEdit { textView.string }
            if !textView.hasMarkedText(), let waiting = styleWaiting {
                styleWaiting = nil
                apply(waiting.style, theme: waiting.theme)
            }
        }

        func textViewDidChangeSelection(_ notification: Notification) {
            guard let textView else { return }
            parent.onCursor(textView.selectedRange().location)
        }
    }
}

/// The writing column and insertion point for the plain text editor.
final class PadTextView: NSTextView {
    private(set) var theme: PadTheme = .ink

    func useTheme(_ theme: PadTheme) {
        self.theme = theme
        insertionPointColor = theme.caretNS
        selectedTextAttributes = [.backgroundColor: theme.selectionNS, .foregroundColor: theme.selectedTextNS]
        enclosingScrollView?.backgroundColor = theme.canvasNS
        enclosingScrollView?.scrollerKnobStyle = theme.isDark ? .light : .dark
        needsDisplay = true
    }
    var topInset: CGFloat = 48 { didSet { if topInset != oldValue { textContainerInset = NSSize(width: textContainerInset.width, height: topInset) } } }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        centreColumn()
    }

    var minimumSideInset: CGFloat = 24 { didSet { if minimumSideInset != oldValue { centreColumn() } } }

    private func centreColumn() {
        let side = max(minimumSideInset, (bounds.width - WritingStyle.columnWidth) / 2)
        guard abs(textContainerInset.width - side) > 0.5 else { return }
        textContainerInset = NSSize(width: side, height: topInset)
    }

    override func drawInsertionPoint(in rect: NSRect, color: NSColor, turnedOn: Bool) {
        guard turnedOn else {
            super.drawInsertionPoint(in: rect, color: color, turnedOn: false)
            return
        }
        let caret = insertionCaret(in: rect)
        color.setFill()
        NSBezierPath.fill(caret)
    }

    func insertionCaret(in rect: NSRect) -> NSRect {
        let font = typingAttributes[.font] as? NSFont ?? NSFont.systemFont(ofSize: WritingSize.defaultSize.points)
        var baseline = rect.minY + font.ascender
        if let layout = layoutManager {
            let origin = textContainerOrigin
            let length = textStorage?.length ?? 0
            let index = min(selectedRange().location, length)
            baseline = rect.minY + layout.defaultBaselineOffset(for: font)

            // The same insertion index can be on either side of a soft wrap.
            // The native caret rect identifies which laid-out line is active.
            for character in [index, index - 1] where character >= 0 && character < length {
                let glyph = layout.glyphIndexForCharacter(at: character)
                let line = layout.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil)
                let glyphBaseline = origin.y + line.minY + layout.location(forGlyphAt: glyph).y
                guard glyphBaseline > rect.minY, glyphBaseline < rect.maxY else { continue }
                baseline = glyphBaseline
                break
            }
        }

        // Give Latin caps and full-height Han glyphs a shared visual anchor.
        let top = max(rect.minY, floor(baseline - max(font.capHeight, font.pointSize * 0.78)))
        let bottom = min(rect.maxY, ceil(baseline + font.pointSize * 0.12))
        return NSRect(x: rect.minX, y: top, width: 1, height: max(0, bottom - top))
    }

}
