import AppKit
import SwiftUI

/// The writing surface. An AppKit text view so Chinese input, undo, selection,
/// find, and very long chapters behave the way they do everywhere else on the Mac.
struct WritingView: NSViewRepresentable {
    @Environment(\.padTheme) private var theme
    @Environment(\.interfaceLanguage) private var lang
    var preview = false
    var trial = false
    var keys = ScriptKeys()
    var script = false
    var speakers: [String] = []
    var visible = true
    var motionEnabled = false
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
        scroll.drawsBackground = false
        scroll.borderType = .noBorder
        textView.useTheme(.ink)
        return (scroll, textView)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let (scroll, textView) = WritingView.makeTextView()
        if preview || trial { textView.layoutManager?.allowsNonContiguousLayout = false }
        textView.delegate = context.coordinator
        textView.keys = keys
        textView.screenwriting = script
        textView.speakers = speakers
        textView.chinese = lang == .chinese
        textView.flow = sideInset == 0 ? nil : style
        textView.topInset = topInset
        textView.minimumSideInset = sideInset
        context.coordinator.textView = textView
        context.coordinator.load(documentID: documentID, text: openingText, cursor: openingCursor, style: style, theme: theme)
        scroll.isHidden = !visible
        if trial {
            DispatchQueue.main.async { [weak textView] in
                guard let textView else { return }
                textView.window?.makeFirstResponder(textView)
                textView.scrollRangeToVisible(textView.selectedRange())
            }
        }
        if preview {
            let index = (openingText as NSString).range(of:"Made in Japan").location
            textView.setSelectedRange(NSRange(location:index == NSNotFound ? 0 : index,length:0))
            DispatchQueue.main.async { [weak textView] in textView?.followInput() }
        }
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard let textView = context.coordinator.textView else { return }
        let coordinator = context.coordinator
        if visible && ((preview && coordinator.style != style) || coordinator.style?.typewriter != style.typewriter) {
            DispatchQueue.main.asyncAfter(deadline:.now() + 0.04) { [weak textView] in
                guard let textView else { return }
                if (textView.flow?.typewriter ?? 0) > 0 { textView.followInput() }
                else { textView.scrollRangeToVisible(textView.selectedRange()) }
            }
        }
        if coordinator.parent.script != script { coordinator.style = nil }
        if !visible && coordinator.parent.visible {
            coordinator.hiddenAnchor = textView.readingAnchor()
        }
        let returning = visible && !coordinator.parent.visible
        if !visible && scroll.window?.firstResponder === textView {
            scroll.window?.makeFirstResponder(nil)
        }
        scroll.isHidden = !visible
        // Never let an old composition publish into the next chapter.
        if textView.hasMarkedText(), context.coordinator.documentID != documentID {
            textView.unmarkText()
        }
        context.coordinator.parent = self
        textView.keys = keys
        textView.screenwriting = script
        textView.speakers = speakers
        textView.chinese = lang == .chinese
        textView.flow = sideInset == 0 ? nil : style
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
            // Settings has its own small TextKit sample. Reflow the manuscript once on return.
            if visible { context.coordinator.apply(style, theme: theme) }
        case .nothing:
            break
        }
        if returning, let anchor = coordinator.hiddenAnchor {
            coordinator.hiddenAnchor = nil
            DispatchQueue.main.async { [weak coordinator] in
                guard let coordinator, coordinator.documentID == documentID, coordinator.parent.visible else { return }
                coordinator.textView?.restoreReadingAnchor(anchor)
            }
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
        var hiddenAnchor: PadTextView.Anchor?
        var documentID: String?
        var style: WritingStyle?
        var editedStart: Int?
        var styleWaiting: (style: WritingStyle, theme: PadTheme)?

        init(_ parent: WritingView) { self.parent = parent }

        func load(documentID: String, text: String, cursor: Int?, style: WritingStyle, theme: PadTheme = .ink) {
            guard let textView else { return }
            if self.documentID != nil && parent.motionEnabled {
                let fade = CATransition()
                fade.type = .fade
                fade.duration = 0.12
                textView.enclosingScrollView?.layer?.add(fade, forKey: "chapter")
            }
            hiddenAnchor = nil
            self.documentID = documentID
            editedStart = nil
            textView.resetInputState()
            textView.string = text
            self.style = nil
            apply(style, theme: theme)
            let length = (textView.string as NSString).length
            let location = min(max(cursor ?? 0, 0), length)
            textView.setSelectedRange(NSRange(location: location, length: 0))
            textView.scrollRangeToVisible(NSRange(location: location, length: 0))
            if !parent.preview { textView.requestFollow() }
            textView.undoManager?.removeAllActions()
            textView.needsDisplay = true
        }

        func apply(_ style: WritingStyle, theme: PadTheme = .ink) {
            guard let textView, let storage = textView.textStorage else { return }
            styleWaiting = nil
            let anchor = self.style == nil || (style.typewriter ?? 0) > 0 ? nil : textView.readingAnchor()
            if self.style != style || textView.theme != theme {
                if textView.theme != theme { textView.useTheme(theme) }
                textView.insertionPointColor = style.caret(theme)
                let attributes = parent.script ? textView.scriptAttributes(style) : style.attributes(for: theme)
                storage.setAttributes(attributes, range: NSRange(location: 0, length: storage.length))
                textView.defaultParagraphStyle = attributes[.paragraphStyle] as? NSParagraphStyle
                textView.typingAttributes = attributes
                if parent.script { textView.styleScript(NSRange(location:0,length:storage.length)) }
            }
            self.style = style
            textView.restoreReadingAnchor(anchor)
            textView.needsDisplay = true
        }

        func textView(_ textView:NSTextView, shouldChangeTextIn affectedCharRange:NSRange, replacementString:String?) -> Bool {
            if parent.script { editedStart = affectedCharRange.location }
            return true
        }

        func textDidChange(_ notification: Notification) {
            guard let textView else { return }
            defer { editedStart = nil }
            if parent.script && !textView.hasMarkedText() {
                let (_,row,_) = textView.currentLine()
                let start = min(editedStart ?? row.location, row.location)
                textView.styleScript(NSRange(location:start,length:NSMaxRange(row)-start))
                if let style = textView.flow { textView.typingAttributes = textView.scriptAttributes(style) }
            }
            if !textView.hasMarkedText() {
                parent.onEdit { textView.string }
                textView.requestFollow()
            }
            if !textView.hasMarkedText(), let waiting = styleWaiting {
                styleWaiting = nil
                apply(waiting.style, theme: waiting.theme)
            }
        }

        func textViewDidChangeSelection(_ notification: Notification) {
            guard let textView else { return }
            parent.onCursor(textView.selectedRange().location)
            if (textView.flow?.highlight ?? 0) > 0 { textView.needsDisplay = true }
        }
    }
}

/// The writing column and insertion point for the plain text editor.
final class PadTextView: NSTextView {
    var screenwriting = false {
        didSet {
            if screenwriting != oldValue {
                resetInputState()
                layoutManager?.allowsNonContiguousLayout = !screenwriting
            }
        }
    }
    var speakers:[String] = []
    var chinese = true
    var keys = ScriptKeys()

    override func menu(for event: NSEvent) -> NSMenu? {
        let native = super.menu(for: event)
        guard screenwriting, !hasMarkedText() else { return native }
        let point = convert(event.locationInWindow, from: nil)
        let offset = characterIndexForInsertion(at: point)
        guard offset <= (string as NSString).length else { return native }
        let (_, range, body) = scriptRow(at: offset)
        guard let cue = ScriptLine.prefix(body) else { return native }
        let name = ScriptLine.speaker(cue)
        guard !ScriptLine.labels.contains(name) else { return native }
        let menu = (native?.copy() as? NSMenu) ?? NSMenu()
        let title = chinese ? (cue == name ? "添加语气" : "编辑语气") : (cue == name ? "Add delivery" : "Edit delivery")
        let item = NSMenuItem(title: title + " · " + name, action: #selector(editDelivery(_:)), keyEquivalent: "")
        item.target = self
        item.representedObject = range.location
        menu.insertItem(.separator(), at: 0)
        menu.insertItem(item, at: 0)
        return menu
    }

    @objc private func editDelivery(_ item: NSMenuItem) {
        if let offset = item.representedObject as? Int { delivery(at: offset) }
    }

    override func keyDown(with event:NSEvent) {
        if flow != nil, event.keyCode == 36, !hasMarkedText(), event.modifierFlags.intersection([.shift,.option,.control,.command]) == .shift {
            enterRun = nil
            super.insertNewline(nil)
            return
        }
        if screenwriting, !hasMarkedText(),
           let key = ScriptKeys.chord(event), let action = keys.action(key) {
            // A mapped shortcut must not fall through to a second Tab handler,
            // a focus traversal, or a literal Option character.
            if !event.isARepeat { runCue(action) }
            return
        }
        super.keyDown(with:event)
    }
    override func insertTab(_ sender:Any?) {
        if screenwriting, !hasMarkedText(), let action = keys.action("Tab") {
            runCue(action)
            return
        }
        super.insertTab(sender)
    }
    override func insertBacktab(_ sender:Any?) {
        if screenwriting, !hasMarkedText(), let action = keys.action("⇧Tab") {
            runCue(action)
            return
        }
        super.insertBacktab(sender)
    }
    override func deleteBackward(_ sender:Any?) {
        if !deleteCue() { super.deleteBackward(sender) }
    }

    private var enterRun:(position:Int, count:Int, cue:String)?
    private var pendingFollow:DispatchWorkItem?
    func resetInputState() {
        enterRun = nil
        pendingFollow?.cancel()
        pendingFollow = nil
    }
    override func didChangeText() {
        enterRun = nil
        super.didChangeText()
    }
    override func insertNewline(_ sender:Any?) {
        guard (screenwriting || flow != nil), !hasMarkedText(),selectedRange().length == 0,
              NSApp.currentEvent?.modifierFlags.contains(.shift) != true else {
            enterRun = nil
            super.insertNewline(sender)
            return
        }
        if insideDirection {
            setSelectedRange(NSRange(location: selectedRange().location + 1, length: 0))
        }
        let selection = selectedRange()
        let source = string as NSString
        let prior = enterRun
        let consecutive = prior?.position == selection.location
        if consecutive, let prior, prior.count == 2, selection.location >= 2,
           source.substring(with:NSRange(location:selection.location-2,length:2)) == "\n\n" {
            breakUndoCoalescing()
            insertText("---\n\n",replacementRange:selection)
            breakUndoCoalescing()
            enterRun = nil
            return
        }
        var target = selection
        var cue = ""
        if consecutive, let prior, !prior.cue.isEmpty, selection.location >= prior.cue.utf16.count {
            let r = NSRange(location:selection.location-prior.cue.utf16.count,length:prior.cue.utf16.count)
            if source.substring(with:r) == prior.cue { target = r }
        } else if screenwriting, keys.autoReturn {
            let (_,range,body) = currentLine()
            if selection.location == NSMaxRange(range) {
                let cast = sceneCast(source, range)
                cue = ScriptLine.next(body, names: cast.pair, chinese: chinese,
                                      replyAfterNarration: cast.narrationReply) ?? ""
            }
        }
        if target == selection && cue.isEmpty { super.insertNewline(sender) }
        else { insertText("\n"+cue,replacementRange:target) }
        enterRun = (selectedRange().location, consecutive ? 2 : 1, cue)
    }

    func requestFollow() {
        guard (flow?.typewriter ?? 0) > 0, !hasMarkedText(), selectedRange().length == 0 else { return }
        pendingFollow?.cancel()
        let selection = selectedRange()
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.selectedRange() == selection, self.enclosingScrollView?.isHidden == false else { return }
            self.followInput()
        }
        pendingFollow = work
        DispatchQueue.main.async(execute:work)
    }
    var flow: WritingStyle? {
        didSet {
            if flow?.typewriter != oldValue?.typewriter { adjustInsets() }
        }
    }

    func adjustInsets() {
        guard let scroll = enclosingScrollView else { return }
        let ratio = CGFloat(flow?.typewriter ?? 0) / 100
        let height = scroll.contentView.bounds.height
        // Keep scroll limits stable when moving the target between 35%, 45% and 55%.
        let margin = ratio > 0 ? height * 0.65 : 0
        let desired = NSEdgeInsets(top:margin,left:0,bottom:margin,right:0)
        if abs(scroll.contentInsets.top - desired.top) > 0.5 || abs(scroll.contentInsets.bottom - desired.bottom) > 0.5 {
            scroll.automaticallyAdjustsContentInsets = false
            scroll.contentInsets = desired
        }
    }

    func followInput() {
        guard let target = flow?.typewriter, target > 0, !hasMarkedText(), selectedRange().length == 0,
              let layout = layoutManager, let scroll = enclosingScrollView else { return }
        adjustInsets()
        let location = selectedRange().location
        if !screenwriting && !layout.allowsNonContiguousLayout, let container = textContainer { layout.ensureLayout(for:container) }
        else if let length = textStorage?.length, length > 0 {
            layout.ensureLayout(forCharacterRange:NSRange(location:min(length-1,location),length:1))
        }
        let line: NSRect
        if location == textStorage?.length, layout.extraLineFragmentTextContainer != nil {
            line = layout.extraLineFragmentRect
        } else if let length = textStorage?.length, length > 0 {
            line = layout.lineFragmentRect(forGlyphAt: layout.glyphIndexForCharacter(at: min(location,length-1)), effectiveRange: nil)
        } else { return }
        let y = line.midY + textContainerOrigin.y - scroll.contentView.bounds.height * CGFloat(target) / 100
        let clip = scroll.contentView
        // One synchronous, pixel-aligned scroll after TextKit finishes editing.
        // Animating bounds lets multiple keystrokes fight AppKit's caret reveal.
        let scale = window?.backingScaleFactor ?? 2
        let aligned = (y * scale).rounded() / scale
        if abs(clip.bounds.minY - aligned) > 1 {
            clip.scroll(to:NSPoint(x:clip.bounds.minX,y:aligned))
            scroll.reflectScrolledClipView(clip)
        }
    }

    func focusRange(_ mode: Int) -> NSRange? {
        let text = string as NSString
        let selection = selectedRange()
        guard text.length > 0, selection.length == 0, !hasMarkedText(), mode > 0 else { return nil }
        let pos = min(selection.location, text.length-1)
        if mode == 3, let layout = layoutManager {
            var glyphs = NSRange()
            _ = layout.lineFragmentRect(forGlyphAt: layout.glyphIndexForCharacter(at: pos), effectiveRange: &glyphs)
            return layout.characterRange(forGlyphRange:glyphs,actualGlyphRange:nil)
        }
        let paragraph = text.paragraphRange(for: NSRange(location:pos,length:0))
        guard mode == 2 else { return paragraph }
        let marks = CharacterSet(charactersIn:"。！？!?….\n")
        let before = text.rangeOfCharacter(from:marks,options:.backwards,range:NSRange(location:paragraph.location,length:pos-paragraph.location))
        let after = text.rangeOfCharacter(from:marks,options:[],range:NSRange(location:pos,length:NSMaxRange(paragraph)-pos))
        let start = before.location == NSNotFound ? paragraph.location : NSMaxRange(before)
        let end = after.location == NSNotFound ? NSMaxRange(paragraph) : NSMaxRange(after)
        return NSRange(location:start,length:end-start)
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        drawDividers(in:dirtyRect)
        guard let mode = flow?.highlight, let range = focusRange(mode), range.length > 0,
              let layout = layoutManager, let container = textContainer else { return }
        let rect = dirtyRect.intersection(visibleRect)
        guard !rect.isEmpty else { return }
        let path = NSBezierPath(rect: rect)
        path.windingRule = .evenOdd
        let glyphs = layout.glyphRange(forCharacterRange: range,actualCharacterRange:nil)
        let origin = textContainerOrigin
        layout.enumerateEnclosingRects(forGlyphRange:glyphs,withinSelectedGlyphRange:NSRange(location:NSNotFound,length:0),in:container) { box,_ in
            let cut = box.offsetBy(dx:origin.x,dy:origin.y).intersection(rect)
            if !cut.isEmpty { path.append(NSBezierPath(rect: cut)) }
        }
        theme.canvasNS.withAlphaComponent(CGFloat(flow?.fade ?? 42)/100).setFill()
        path.fill()
    }

    private func drawDividers(in rect:NSRect) {
        guard flow != nil, let layout = layoutManager, let container = textContainer, let storage = textStorage else { return }
        let origin = textContainerOrigin
        let glyphs = layout.glyphRange(forBoundingRect:rect.offsetBy(dx:-origin.x,dy:-origin.y),in:container)
        let text = storage.mutableString
        let chars = layout.characterRange(forGlyphRange:glyphs,actualGlyphRange:nil)
        guard chars.length > 0, NSMaxRange(chars) <= text.length else { return }
        var search = chars
        while search.length >= 3 {
            let match = text.range(of:"---",options:.literal,range:search)
            guard match.location != NSNotFound else { break }
            search = NSRange(location:NSMaxRange(match),length:NSMaxRange(chars)-NSMaxRange(match))
            guard match.location == 0 || text.character(at:match.location-1) == 10,
                  NSMaxRange(match) == text.length || text.character(at:NSMaxRange(match)) == 10,
                  NSIntersectionRange(selectedRange(),match).length == 0,
                  !(match.location...NSMaxRange(match)).contains(selectedRange().location) else { continue }
            let glyph = layout.glyphIndexForCharacter(at:match.location)
            let row = layout.lineFragmentRect(forGlyphAt:glyph,effectiveRange:nil).offsetBy(dx:origin.x,dy:origin.y)
            theme.canvasNS.setFill()
            NSBezierPath.fill(row)
            theme.secondaryNS.withAlphaComponent(0.54).setFill()
            let width = min(180,row.width * 0.46)
            NSBezierPath.fill(NSRect(x:bounds.midX-width/2,y:floor(row.midY),width:width,height:1))
        }
    }

    private let history = UndoManager()
    override var undoManager: UndoManager? { history }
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

    struct Anchor {
        let character: Int
        let offset: CGFloat
    }

    func readingAnchor() -> Anchor? {
        guard visibleRect.minY > 0, !hasMarkedText(), let layout = layoutManager,
              let container = textContainer, let storage = textStorage, storage.length > 0 else { return nil }
        // Non-contiguous TextKit can return an estimate on the first lookup.
        // Only accept a line that actually contains the top of the viewport.
        for _ in 0..<4 {
            let point = NSPoint(x: 0, y: max(0, visibleRect.minY - textContainerOrigin.y + 1))
            let index = layout.glyphIndex(for: point, in: container)
            guard index < layout.numberOfGlyphs else { return nil }
            let line = layout.lineFragmentRect(forGlyphAt: index, effectiveRange: nil)
            let top = visibleRect.minY - textContainerOrigin.y + 1
            if top >= line.minY && top < line.maxY {
                return Anchor(character: layout.characterIndexForGlyph(at: index),
                              offset: visibleRect.minY - line.minY - textContainerOrigin.y)
            }
            layout.ensureLayout(forBoundingRect: NSRect(origin: point, size: visibleRect.size), in: container)
        }
        return nil
    }

    func restoreReadingAnchor(_ anchor: Anchor?) {
        guard let anchor, anchor.character < (textStorage?.length ?? 0), let layout = layoutManager else { return }
        layout.ensureLayout(forCharacterRange: NSRange(location: anchor.character, length: 1))
        let index = layout.glyphIndexForCharacter(at: anchor.character)
        let line = layout.lineFragmentRect(forGlyphAt: index, effectiveRange: nil)
        scroll(NSPoint(x: 0, y: max(0, line.minY + textContainerOrigin.y + anchor.offset)))
    }

    override func setFrameSize(_ newSize: NSSize) {
        let oldWidth = min(bounds.width - 2 * minimumSideInset, WritingStyle.columnWidth)
        let newWidth = min(newSize.width - 2 * minimumSideInset, WritingStyle.columnWidth)
        let reflow = abs(oldWidth - newWidth) > 0.5
        let typing = (flow?.typewriter ?? 0) > 0
        let anchor = reflow && !typing ? readingAnchor() : nil
        super.setFrameSize(newSize)
        centreColumn()
        restoreReadingAnchor(anchor)
        if typing && reflow { requestFollow() }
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
