import SwiftUI
import XCTest

@testable import JessesPad

final class ReviewTests: XCTestCase {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    lazy var store = Store(root: root)
    lazy var defaults = UserDefaults(suiteName: root.lastPathComponent)!
    lazy var pad = Pad(store: store, defaults: defaults)
    override func tearDown() {
        defaults.removePersistentDomain(forName: root.lastPathComponent)
        try? FileManager.default.removeItem(at: root)
    }
    func testLock() throws {
        let lease = try XCTUnwrap(LibraryLock(root))
        withExtendedLifetime(lease) { XCTAssertNil(LibraryLock(root)) }
    }
    func testArchivePlanningAndOrder() throws {
        let first = try XCTUnwrap(pad.chapterID)
        pad.newChapter()
        let second = try XCTUnwrap(pad.chapterID)
        pad.editWritingAids { $0.plans[1] = ChapterPlan(goal: "x", needsReview: true) }
        pad.move([second], before: first)
        XCTAssertEqual(pad.writingAids.plans[2]?.goal, "x")
        pad.retire([first], archived: true)
        XCTAssertNil(pad.writingAids.plans[2])
        pad.restore(first)
        XCTAssertEqual(pad.writingAids.plans[2]?.goal, "x")
        pad.saveEverything()
        XCTAssertEqual(Pad(store: store, defaults: defaults).writingAids.plans[2]?.needsReview, true)
    }
    func testBackupAndIndexRepair() throws {
        let doc = try XCTUnwrap(pad.chapterDocument)
        doc.touched { "中文 ABC" }
        pad.saveEverything()
        let dest = root.appendingPathExtension("backup")
        defer { try? FileManager.default.removeItem(at: dest) }
        try FileManager.default.createDirectory(at: dest, withIntermediateDirectories: true)
        XCTAssertThrowsError(try store.backup(to: root))
        let copy = Store(root: try store.backup(to: dest))
        XCTAssertEqual(Pad(store: copy, defaults: defaults).chapterDocument?.text, doc.text)
        try Data("{".utf8).write(to: store.libraryURL)
        try Data("{".utf8).write(to: store.bookURL(pad.book!.id))
        XCTAssertEqual(Pad(store: store, defaults: defaults).chapterDocument?.text, doc.text)
    }
    func testNoOverwriteEvenWithSameTimestamp() throws {
        let doc = try XCTUnwrap(pad.chapterDocument)
        let stamp = store.modified(doc.url)!
        try "external".write(to: doc.url, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.modificationDate: stamp], ofItemAtPath: doc.url.path)
        doc.touched { "local" }
        pad.newChapter()
        XCTAssertEqual(pad.chapterID, doc.id)
        XCTAssertEqual(pad.issue, .changedElsewhere)
        XCTAssertEqual(store.readText(at: doc.url).text, "external")
        XCTAssertEqual(store.readText(at: store.draft(doc.url)).text, "local")
        pad.tryAgain()
        XCTAssertEqual(store.readText(at: doc.url).text, "local")
        XCTAssertTrue(store.snapshots(doc.url).contains { store.readText(at: $0).text == "external" })
    }
    func testSplitMergeRestore() throws {
        let doc = try XCTUnwrap(pad.chapterDocument)
        doc.touched { "雨🌧后" }
        pad.split(at: 3)
        XCTAssertEqual(pad.chapterDocument?.text, "后")
        pad.selectChapter(doc.id)
        pad.mergeNext()
        XCTAssertEqual(pad.chapterDocument?.text, "雨🌧\n\n后")
        XCTAssertEqual(pad.story.bin.count, 1)
        XCTAssertTrue(pad.replaceBody("新稿"))
        XCTAssertTrue(store.snapshots(doc.url).contains { store.readText(at: $0).text == "雨🌧\n\n后" })
    }
    func testBookBin() throws {
        let original = try XCTUnwrap(pad.book)
        pad.deleteBook(original.id)
        pad.restoreBook(original)
        pad.openBook(original.id)
        XCTAssertEqual(pad.chapterID, original.chapters.first?.id)
    }
    func testRecoveryAndRetention() throws {
        let doc = try XCTUnwrap(pad.chapterDocument)
        try store.writeAtomically(Data("draft".utf8), to: store.draft(doc.url))
        pad.selectChapter(doc.id)
        XCTAssertTrue(pad.recovery)
        for n in 1...66 { try store.snapshot(String(n), at: doc.url, force: true) }
        XCTAssertEqual(store.snapshots(doc.url).count, 60)
    }
    func testMillionCharactersAndMentions() throws {
        let body = String(repeating: "雨落在屋檐上。", count: 150000) + "陈青"
        pad.chapterDocument?.touched { body }
        pad.saveEverything()
        XCTAssertEqual(Mention.search(["陈青"], book: pad.book!, store: store).count, 1)
        XCTAssertEqual(Pad(store: store, defaults: defaults).chapterDocument?.text, body)
    }
    @MainActor func testFocusIsDisplayOnly() throws {
        let (scroll, text) = WritingView.makeTextView()
        scroll.frame = NSRect(x: 0, y: 0, width: 580, height: 360)
        text.string = "早晨。车来了！\n次日"
        text.setSelectedRange(NSRange(location: 4, length: 0))
        var style = WritingStyle()
        style.highlight = 2
        style.typewriter = 45
        style.indent = 2
        text.flow = style
        text.followInput()
        XCTAssertEqual(text.focusRange(2), NSRange(location: 3, length: 4))
        XCTAssertEqual(style.paragraphStyle.firstLineHeadIndent, 28)
        XCTAssertEqual(text.string, "早晨。车来了！\n次日")
        text.setSelectedRange(NSRange(location: 1, length: 2))
        XCTAssertNil(text.focusRange(1))
    }
    @MainActor func testToolsLayout() throws {
        pad.language = .chinese
        pad.newPerson()
        pad.renamePerson(pad.personID!, to: "林默")
        pad.overlay = .none
        pad.cardID = pad.personID
        pad.chapterDocument?.touched { "你好，林默。" }
        pad.saveEverything()
        pad.updateStory { $0.threads = [StoryRecord(text: "旧信", start: pad.chapterID!)] }
        for page in [ToolPage.history, .outline, .card] {
            let view = NSHostingView(rootView: ToolsView(pad: pad, page: page).environment(\.padTheme, pad.theme))
            let win = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 650, height: 490), styleMask: [.titled], backing: .buffered,
                defer: false)
            win.contentView = view
            RunLoop.main.run(until: Date().addingTimeInterval(0.16))
            view.layoutSubtreeIfNeeded()
            XCTAssertGreaterThan(view.fittingSize.width, 300)
            if let path = ProcessInfo.processInfo.environment["INKO_PREVIEWS"] {
                let rep = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
                view.cacheDisplay(in: view.bounds, to: rep)
                try rep.representation(using: .png, properties: [:])?.write(
                    to: URL(fileURLWithPath: path).appendingPathComponent(page.rawValue + ".png"))
            }
        }
    }
}

extension ReviewTests {
    @MainActor func testReviewLibraryAndSettings() throws {
        guard let sample = ProcessInfo.processInfo.environment["INKO_SAMPLE"] else {
            throw XCTSkip("Set INKO_SAMPLE to the packaged Sample directory for release verification.")
        }
        try FileManager.default.copyItem(at: URL(fileURLWithPath: sample), to: root)
        pad.language = .chinese
        pad.animations = false
        XCTAssertEqual(pad.book?.name, "最后一箱")
        XCTAssertEqual(pad.story.facts.count, 0)
        XCTAssertTrue(pad.writingAids.plans.isEmpty)
        XCTAssertEqual(pad.people.count, 2)
        XCTAssertEqual(pad.story.threads.count, 0)
        XCTAssertEqual(pad.books.count, 2)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1120, height: 760), styleMask: [.titled, .fullSizeContentView],
            backing: .buffered, defer: false)
        window.identifier = NSUserInterfaceItemIdentifier("manuscript")
        let view = NSHostingView(rootView: RootView(pad: pad))
        view.sizingOptions = []
        window.contentView = view
        func render(_ name: String) throws {
            RunLoop.main.run(until: Date().addingTimeInterval(0.35))
            let host = try XCTUnwrap(window.contentView)
            host.layoutSubtreeIfNeeded()
            if let path = ProcessInfo.processInfo.environment["INKO_PREVIEWS"] {
                let rep = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
                host.cacheDisplay(in: host.bounds, to: rep)
                try rep.representation(using: .png, properties: [:])?.write(
                    to: URL(fileURLWithPath: path).appendingPathComponent(name + ".png"))
            }
        }
        try render("Script")
        pad.showCharacters()
        try render("Aids")
        pad.overlay = .none
        try render("Desk")
        let editor = try XCTUnwrap(PadDelegate.firstWritingView(in: view))
        let body = editor.string
        XCTAssertTrue(body.contains("陈青"))
        let range = (body as NSString).range(of: "陈青")
        editor.setSelectedRange(range)
        XCTAssertEqual(pad.selectionText, "陈青")
        pad.cardID = "person-1-0"
        pad.pinned = true
        try render("Pinned")
        pad.pinned = false
        editor.setSelectedRange(NSRange(location: 4, length: 0))
        pad.style.highlight = 1
        pad.style.indent = 2
        pad.style.typewriter = 45
        pad.theme = .night
        try render("Night")
        XCTAssertEqual(editor.string, body)
        XCTAssertEqual(editor.selectedRange().location, 4)
        pad.theme = .paper
        pad.overlay = .books
        try render("Shelf")
        let titles = ["小城的雨","星期三","去往海边的车","合租","冬日来信","The Last Train","末班船","一卷胶片","楼上的猫","散步的人","转角的花店","北窗","夏天结束以前","白夜","明天见","回家","明信片","门口的树","排练","海岸线"]
        for (i,title) in titles.enumerated() {
            pad.newBook()
            pad.renameBook(try XCTUnwrap(pad.book?.id),to:title)
            pad.updateStory { $0.cover = (i+2)%6; $0.script = i%4 == 0 }
        }
        try render("FullShelf")
        pad.theme = .midnight
        try render("DarkShelf")
        pad.theme = .paper
        pad.overlay = .none
        pad.openBook(pad.books[0].id)
        pad.style = WritingStyle()
        try render("Novel")
        let settings = NSHostingView(rootView: SettingsHost(pad: pad))
        settings.sizingOptions = []
        window.contentView = settings
        window.setContentSize(NSSize(width: 900, height: 620))
        try render("Preferences")
        pad.style.typewriter = 0
        let sampleView = NSHostingView(rootView: TextOverlay(pad: pad, initialPage: 3)
            .environment(\.padTheme, pad.theme).environment(\.interfaceLanguage, pad.language))
        sampleView.sizingOptions = []
        window.contentView = sampleView
        try render("TypingOff")
        pad.style.typewriter = 35
        try render("Typewriter")
        let sampleEditor = try XCTUnwrap(PadDelegate.firstWritingView(in: sampleView))
        let before = pad.chapterDocument?.text
        let clip = try XCTUnwrap(sampleEditor.enclosingScrollView?.contentView)
        func verifyLine(_ ratio:CGFloat) throws {
            let layout = try XCTUnwrap(sampleEditor.layoutManager)
            let index = sampleEditor.selectedRange().location
            let line = layout.lineFragmentRect(forGlyphAt:layout.glyphIndexForCharacter(at:index),effectiveRange:nil)
            let position = line.midY + sampleEditor.textContainerOrigin.y - clip.bounds.minY
            XCTAssertEqual(position, clip.bounds.height*ratio,accuracy:2)
        }
        try verifyLine(0.35)
        let origin = clip.bounds.minY
        pad.style.typewriter = 45
        try render("TypewriterMiddle")
        try verifyLine(0.45)
        pad.style.typewriter = 55
        try render("TypewriterLow")
        try verifyLine(0.55)
        XCTAssertNotEqual(origin,clip.bounds.minY)
        sampleEditor.insertText("试写", replacementRange:sampleEditor.selectedRange())
        XCTAssertTrue(sampleEditor.string.contains("试写"))
        for _ in 0..<8 {
            sampleEditor.insertNewline(nil)
            for char in "落日照在墙上。" { sampleEditor.insertText(String(char),replacementRange:sampleEditor.selectedRange()) }
            RunLoop.main.run(until:Date().addingTimeInterval(0.025))
            try verifyLine(0.55)
            let pos = clip.bounds.minY
            sampleEditor.deleteBackward(nil)
            RunLoop.main.run(until:Date().addingTimeInterval(0.025))
            try verifyLine(0.55)
            XCTAssertEqual(clip.bounds.minY,pos,accuracy:1)
        }
        XCTAssertEqual(before, pad.chapterDocument?.text)
        let keys = NSHostingView(rootView:ScriptKeysPanel(pad:pad).background(Color(nsColor:.windowBackgroundColor)))
        window.contentView = keys
        window.setContentSize(keys.fittingSize)
        try render("Keys")
        let trial = try XCTUnwrap(PadDelegate.firstWritingView(in:keys))
        XCTAssertTrue(trial.string.hasSuffix("我知道。"))
        let original = pad.chapterDocument?.text
        trial.insertTab(nil)
        XCTAssertTrue(trial.string.hasSuffix("陈禾："))
        trial.deleteBackward(nil)
        XCTAssertTrue(trial.string.hasSuffix("我知道。\n"))
        trial.insertNewline(nil)
        trial.insertNewline(nil)
        trial.insertNewline(nil)
        XCTAssertTrue(trial.string.hasSuffix("---\n\n"))
        try render("Divider")
        XCTAssertEqual(original, pad.chapterDocument?.text)
    }
}

extension ReviewTests {
    func testMissingIndicesFallBackToMarkdown() throws {
        let doc = try XCTUnwrap(pad.chapterDocument)
        doc.touched { "从 Markdown 恢复。" }
        pad.saveEverything()
        for index in [store.libraryURL, store.bookURL(pad.book!.id)] {
            try FileManager.default.removeItem(at: index)
            try FileManager.default.removeItem(at: index.appendingPathExtension("previous"))
        }
        let recovered = Pad(store: store, defaults: defaults)
        XCTAssertEqual(recovered.chapterDocument?.text, "从 Markdown 恢复。")
    }
    func testHundredsOfChapterSwitches() throws {
        var book = try XCTUnwrap(pad.book)
        for n in 1...200 {
            let id = "chapter-load-\(n)"
            let item = NamedItem(id: id, name: "第 \(n) 章")
            try store.writeText(item.name, to: store.chapterURL(book: book.id, chapter: id), expecting: nil)
            book.chapters.append(item)
        }
        XCTAssertTrue(pad.commit(book))
        for chapter in book.chapters.dropFirst().reversed() {
            pad.selectChapter(chapter.id)
            XCTAssertEqual(pad.chapterDocument?.text, chapter.name)
        }
    }
    func testUnavailableStorageRetainsUnsavedEdits() throws {
        let doc = try XCTUnwrap(pad.chapterDocument)
        try Data([0]).write(to: root.appendingPathComponent("History"))
        doc.touched { "未落盘" }
        XCTAssertFalse(pad.flush())
        XCTAssertEqual(pad.issue, .couldNotSave)
        XCTAssertEqual(doc.text, "未落盘")
        try FileManager.default.removeItem(at: root.appendingPathComponent("History"))
        pad.tryAgain()
        XCTAssertEqual(store.readText(at: doc.url).text, "未落盘")
    }
    func testSameNameDistinctProfiles() throws {
        for _ in 0..<2 {
            pad.newPerson()
            pad.renamePerson(pad.personID!, to: "林默")
        }
        XCTAssertNotEqual(pad.displayName(pad.people[0]), pad.displayName(pad.people[1]))
    }
}

extension ReviewTests {
    func testVolumeAndScriptPersist() throws {
        let first = try XCTUnwrap(pad.chapterID)
        pad.newChapter()
        let second = try XCTUnwrap(pad.chapterID)
        pad.updateStory { $0.volume = [first:"春",second:"春"]; $0.script = true }
        pad.renameVolume("春", to:"  夏 ")
        pad.renameVolume("夏", to:" ")
        pad.saveEverything()
        let saved = Pad(store:store,defaults:defaults)
        XCTAssertEqual(saved.story.volume,[first:"夏",second:"夏"])
        XCTAssertEqual(saved.story.script,true)
    }

    @MainActor func testScriptKeyboard() {
        let (scroll,editor) = WritingView.makeTextView()
        defer { withExtendedLifetime(scroll) {} }
        editor.screenwriting = true
        editor.speakers = ["陈青","陈禾"]
        func write(_ text:String) { editor.insertText(text,replacementRange:editor.selectedRange()) }
        write("陈青")
        editor.insertTab(nil)
        write("你好。")
        editor.insertNewline(nil)
        XCTAssertEqual(editor.string,"陈青：你好。\n陈禾：")
        editor.setCue("场景")
        write("厨房")
        editor.insertNewline(nil)
        XCTAssertTrue(editor.string.hasSuffix("场景：厨房\n"))
        write("\n时间是10:30")
        editor.setCue("旁白")
        XCTAssertTrue(editor.string.hasSuffix("旁白：时间是10:30"))
        XCTAssertNil(ScriptLine.next("Sam: Hi", names:["Sam","Amy","Joe"],chinese:false))
        XCTAssertEqual(ScriptLine.next("Sam (quietly): Hi", names:["Sam","Amy"],chinese:false),"Amy: ")
    }

    @MainActor func testMixedFonts() throws {
        let sheet = NSImage(size:NSSize(width:790,height:510))
        sheet.lockFocus()
        NSColor.white.setFill()
        NSRect(origin:.zero,size:sheet.size).fill()
        for (i, face) in WritingFont.allCases.enumerated() {
            let font = face.nsFont(size:22)
            let chosen = CTFontCreateForString(font as CTFont,"搬" as CFString,CFRange(location:0,length:1))
            XCTAssertEqual(font.fontName, face.postScriptName)
            XCTAssertEqual(CTFontCopyPostScriptName(chosen) as String, face.han)
            let y = CGFloat(440-i*82)
            face.title(.chinese).draw(at:NSPoint(x:26,y:y+36),withAttributes:[.font:NSFont.systemFont(ofSize:13),.foregroundColor:NSColor.darkGray])
            "我翻过杯子，底下印着 Made in Japan。那是 1998 年的夏天。".draw(at:NSPoint(x:26,y:y),withAttributes:[.font:font,.foregroundColor:NSColor.black])
        }
        sheet.unlockFocus()
        if let path = ProcessInfo.processInfo.environment["INKO_PREVIEWS"] {
            let bitmap = try XCTUnwrap(NSBitmapImageRep(data:try XCTUnwrap(sheet.tiffRepresentation)))
            try bitmap.representation(using:.png,properties:[:])?.write(to: URL(fileURLWithPath:path).appendingPathComponent("Fonts.png"))
        }
    }
}

extension ReviewTests {
    @MainActor func testLocalDialoguePrediction() {
        let (scroll, editor) = WritingView.makeTextView()
        defer { withExtendedLifetime(scroll) {} }
        editor.screenwriting = true
        editor.speakers = ["陈青","陈禾","夏安","何芳"]
        func write(_ value:String) { editor.insertText(value,replacementRange:editor.selectedRange()) }
        write("夏安：再见。\n场景：厨房\n陈青：茶呢？\n动作：她坐下。\n陈禾（低声）：没了。")
        editor.insertTab(nil)
        XCTAssertTrue(editor.string.hasSuffix("没了。\n陈青："))
        editor.insertTab(nil)
        XCTAssertTrue(editor.string.hasSuffix("\n陈禾："))
        editor.insertBacktab(nil)
        XCTAssertTrue(editor.string.hasSuffix("\n陈青："))
        write("好。")
        editor.insertNewline(nil)
        XCTAssertTrue(editor.string.hasSuffix("好。\n陈禾："))
        write("嗯。\n夏安：我去买。")
        editor.insertNewline(nil)
        XCTAssertTrue(editor.string.hasSuffix("我去买。\n"))
        editor.insertTab(nil)
        XCTAssertTrue(editor.string.hasSuffix("\n陈禾："))
        editor.runCue(.same)
        XCTAssertTrue(editor.string.hasSuffix("\n夏安："))
        editor.runCue(.scene)
        write("门外")
        editor.insertNewline(nil)
        XCTAssertTrue(editor.string.hasSuffix("\n场景：门外\n"))
        write("转身。\n何")
        editor.insertTab(nil)
        XCTAssertTrue(editor.string.hasSuffix("\n何芳："))
        write("你好。")
        editor.keys.autoReturn = false
        editor.insertNewline(nil)
        XCTAssertTrue(editor.string.hasSuffix("你好。\n"))
        editor.setSelectedRange(NSRange(location:1,length:2))
        XCTAssertFalse(editor.runCue(.reply))
        editor.setSelectedRange(NSRange(location:1,length:0))
        XCTAssertFalse(editor.runCue(.reply))
    }

    @MainActor func testShortcutRecordingAndDispatch() throws {
        let defaultsSet = ScriptKeys()
        XCTAssertEqual(Set(CueAction.allCases.map { defaultsSet[$0] }).count,CueAction.allCases.count)
        func event(_ modifiers:NSEvent.ModifierFlags) throws ->NSEvent {
            try XCTUnwrap(NSEvent.keyEvent(with:.keyDown,location:.zero,modifierFlags:modifiers,timestamp:0,windowNumber:0,context:nil,characters:"d",charactersIgnoringModifiers:"d",isARepeat:false,keyCode:2))
        }
        XCTAssertNil(ScriptKeys.chord(try event([])))
        XCTAssertNil(ScriptKeys.chord(try event(.command)))
        let custom = try event([.control,.option])
        XCTAssertEqual(ScriptKeys.chord(custom),"⌃⌥D")
        pad.scriptKeys[.reply] = "⌃⌥D"
        pad.scriptKeys.autoReturn = false
        let restored = Pad(store:store,defaults:defaults)
        XCTAssertNil(restored.scriptKeys.action("Tab"))
        XCTAssertFalse(restored.scriptKeys.autoReturn)
        let (scroll,editor) = WritingView.makeTextView()
        defer { withExtendedLifetime(scroll) {} }
        editor.screenwriting = true
        editor.chinese = false
        editor.keys = restored.scriptKeys
        editor.insertText("Sam: Hi\nAmy: Hi!",replacementRange:editor.selectedRange())
        editor.keyDown(with:custom)
        XCTAssertEqual(editor.string,"Sam: Hi\nAmy: Hi!\nSam: ")
    }
}

extension ReviewTests {
    func testSteadyTypingReachesMarkdownAndQuickSaveConfirms() throws {
        let doc = try XCTUnwrap(pad.chapterDocument)
        let delay = Document.maximumDelay
        Document.maximumDelay = 0.28
        defer { Document.maximumDelay = delay }
        var receipts = 0
        let listener = doc.didSave.sink { receipts += 1 }
        defer { listener.cancel() }
        doc.touched { "一" }
        RunLoop.main.run(until:Date().addingTimeInterval(0.08))
        XCTAssertEqual(receipts,0)
        doc.touched { "一二" }
        RunLoop.main.run(until:Date().addingTimeInterval(0.12))
        doc.touched { "一二三" }
        RunLoop.main.run(until:Date().addingTimeInterval(0.16))
        XCTAssertEqual(try String(contentsOf:doc.url,encoding:.utf8),"一二三")
        XCTAssertEqual(receipts,1)
        doc.touched { "立即存盘" }
        pad.saveEverything(confirm:true)
        XCTAssertEqual(try String(contentsOf:doc.url,encoding:.utf8),"立即存盘")
        pad.saveEverything(confirm:true)
        XCTAssertEqual(receipts,3)
    }

    @MainActor func testTripleReturnAndCueDeletion() throws {
        let (scroll,editor) = WritingView.makeTextView()
        defer { withExtendedLifetime(scroll) {} }
        editor.flow = WritingStyle()
        func write(_ value:String) { editor.insertText(value,replacementRange:editor.selectedRange()) }
        write("开头")
        for _ in 0..<3 { editor.insertNewline(nil) }
        XCTAssertEqual(editor.string,"开头\n\n---\n\n")
        write("粘贴\n\n\n不转换\n")
        XCTAssertTrue(editor.string.contains("粘贴\n\n\n不转换"))
        editor.screenwriting = true
        editor.speakers = ["阿青","阿禾"]
        write("阿青：带走吗？")
        for _ in 0..<3 { editor.insertNewline(nil) }
        XCTAssertTrue(editor.string.hasSuffix("带走吗？\n\n---\n\n"))
        write("阿青：不要。")
        let body = editor.string as NSString
        let marker = body.range(of:"阿青：",options:.backwards)
        editor.styleScript(marker)
        let kern = editor.textStorage?.attribute(.kern,at:NSMaxRange(marker)-1,effectiveRange:nil) as? NSNumber
        XCTAssertGreaterThan(kern?.doubleValue ?? 0,5)
        XCTAssertEqual(editor.string,body as String)
        editor.setSelectedRange(NSRange(location:NSMaxRange(marker),length:0))
        editor.deleteBackward(nil)
        XCTAssertEqual(editor.selectedRange().location,marker.location)
        XCTAssertTrue(editor.string.hasSuffix("\n不要。"))
        editor.setSelectedRange(NSRange(location:editor.string.utf16.count,length:0))
        write("\n时间是10:30")
        editor.deleteBackward(nil)
        XCTAssertTrue(editor.string.hasSuffix("时间是10:3"))
    }
}

extension ReviewTests {
    @MainActor func testManuscriptFollowsOneLineWithoutDrift() throws {
        let body = String(repeating:"陈禾：我还以为你会留下它。\n陈青：没有。\n",count:450)
        var style = WritingStyle()
        style.typewriter = 45
        style.indent = 2
        let host = NSHostingView(rootView: WritingView(script:true,speakers:["陈青","陈禾"],documentID:"long",openingText:body,openingCursor:body.utf16.count,style:style,topInset:12,onEdit:{ _ in }))
        host.sizingOptions = []
        let window = NSWindow(contentRect:NSRect(x:0,y:0,width:700,height:430),styleMask:[.titled],backing:.buffered,defer:false)
        window.contentView = host
        RunLoop.main.run(until:Date().addingTimeInterval(0.1))
        let editor = try XCTUnwrap(PadDelegate.firstWritingView(in:host))
        let clip = try XCTUnwrap(editor.enclosingScrollView?.contentView)
        let layout = try XCTUnwrap(editor.layoutManager)
        func check(_ stage:String) {
            RunLoop.main.run(until:Date().addingTimeInterval(0.04))
            let line = layout.lineFragmentRect(forGlyphAt:layout.glyphIndexForCharacter(at:editor.selectedRange().location-1),effectiveRange:nil)
            XCTAssertEqual(line.midY+editor.textContainerOrigin.y-clip.bounds.minY,clip.bounds.height*0.45,accuracy:2,stage)
        }
        editor.insertTab(nil)
        check("cue")
        let start = clip.bounds.minY
        for character in "我知道。" {
            editor.insertText(String(character),replacementRange:editor.selectedRange())
            check("same line")
            XCTAssertEqual(clip.bounds.minY,start,accuracy:1)
        }
        editor.insertNewline(nil)
        check("return")
        let next = clip.bounds.minY
        editor.deleteBackward(nil)
        RunLoop.main.run(until:Date().addingTimeInterval(0.05))
        XCTAssertEqual(clip.bounds.minY,next,accuracy:2)
        XCTAssertEqual(editor.selectedRange().location,editor.string.utf16.count)
        XCTAssertTrue(editor.string.hasSuffix("我知道。\n"))
    }
}

extension ReviewTests {
    @MainActor func testFullPreferenceRoundTripAcrossBooksAndSystemAppearance() throws {
        pad.style = WritingStyle(font:.song,customSize:15,customLineSpacing:182,indent:1,typewriter:45,highlight:2,fade:34,tracking:5,paragraphGap:8,caretStrength:61,neutralCaret:true)
        pad.theme = .midnight
        pad.scriptKeys[.reply] = "⌥R"
        let original = try XCTUnwrap(pad.book?.id)
        pad.newBook()
        pad.updateStory { $0.script = true }
        pad.openBook(original)
        pad.followsSystem = true
        pad.syncAppearance(try XCTUnwrap(NSAppearance(named:.aqua)))
        XCTAssertEqual(pad.theme,.paper)
        pad.saveEverything()
        let restored = Pad(store:store,defaults:defaults)
        XCTAssertTrue(restored.followsSystem)
        restored.syncAppearance(try XCTUnwrap(NSAppearance(named:.darkAqua)))
        XCTAssertEqual(restored.theme,.graphite)
        restored.followsSystem = false
        XCTAssertEqual(restored.theme,.midnight)
        XCTAssertEqual(restored.style,pad.style)
        XCTAssertEqual(restored.scriptKeys,pad.scriptKeys)
    }
}
