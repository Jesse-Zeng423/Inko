import XCTest
import SwiftUI
@testable import JessesPad

final class WorkspaceTests: XCTestCase {
    func testPreviousStyleAndNewOptions() throws {
        let json = #"{"font":"serif","size":"medium","lineSpace":"calm","customSize":17}"#
        var style = try JSONDecoder().decode(WritingStyle.self, from: Data(json.utf8))
        XCTAssertEqual(style.fontSize, 17)
        XCTAssertEqual(style.paragraphStyle.paragraphSpacing, 0)
        style.tracking = 12
        style.paragraphGap = 16
        style.neutralCaret = true
        style.caretStrength = 65
        XCTAssertEqual(style.attributes[.kern] as? CGFloat, 1.2)
        XCTAssertEqual(style.paragraphStyle.paragraphSpacing, 16)
        XCTAssertEqual(try JSONDecoder().decode(WritingStyle.self, from: JSONEncoder().encode(style)), style)
    }

    @MainActor func testWorkspace() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer {
            defaults.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: root)
        }
        let pad = Pad(store: Store(root: root), defaults: defaults)
        pad.animations = false
        pad.language = .chinese
        pad.renameBook(pad.book!.id, to: "夜灯")
        let first = pad.chapterID!
        pad.renameChapter(first, to: "第一章　雨")
        pad.chapterDocument?.touched { WritingStyle.previewText }
        pad.newChapter()
        pad.renameChapter(pad.chapterID!, to: "第二章　旧信")
        pad.newChapter()
        pad.renameChapter(pad.chapterID!, to: "第三章　灯下")
        pad.selectChapter(first)
        for name in ["沈嘉言", "林默"] {
            pad.newPerson()
            pad.renamePerson(pad.personID!, to: name)
        }
        pad.personDocument?.touched { "写小说的人，住在城南。习惯在深夜工作。" }
        let members = pad.people.map(\.id)
        pad.editWritingAids {
            $0.links = [CastLink(kind: .relationship, name: "旧同学", members: members)]
            $0.plans[1] = ChapterPlan(goal: "林默收到旧信，发现邮戳上的日期。", needsReview: true)
            $0.plans[2] = ChapterPlan(goal: "交代两个人最后一次见面的经过。")
        }
        pad.overlay = .none
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1120, height: 760),
                              styleMask: [.titled, .fullSizeContentView], backing: .buffered, defer: false)
        let view = NSHostingView(rootView: RootView(pad: pad))
        view.sizingOptions = []
        window.contentView = view
        func layout(_ name: String) throws {
            RunLoop.main.run(until: Date().addingTimeInterval(0.12))
            view.layoutSubtreeIfNeeded()
            if let path = ProcessInfo.processInfo.environment["INKO_PREVIEWS"] {
                let rep = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
                view.cacheDisplay(in: view.bounds, to: rep)
                try rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path).appendingPathComponent(name + ".png"))
            }
        }
        try layout("Writing")
        let editor = try XCTUnwrap(PadDelegate.firstWritingView(in: view))
        window.makeFirstResponder(editor)
        let original = editor.string
        editor.insertText("Test", replacementRange: NSRange(location: 0, length: 0))
        editor.setSelectedRange(NSRange(location: 1, length: 2))
        pad.overlay = .text
        try layout("Settings")
        pad.overlay = .writingAids
        try layout("Characters")
        pad.overlay = .none
        pad.theme = .graphite
        pad.focusMode = true
        try layout("FocusSelection")
        XCTAssertTrue(PadDelegate.firstWritingView(in: view) === editor)
        XCTAssertEqual(editor.selectedRange(), NSRange(location: 1, length: 2))
        editor.undoManager?.undo()
        XCTAssertEqual(editor.string, original)
        editor.setSelectedRange(NSRange(location: 0, length: 0))
        pad.saveEverything()
        try layout("Focus")
        pad.overlay = .books
        try layout("Books")
        pad.focusMode = false
        pad.overlay = .text
        pad.language = .english
        window.setContentSize(NSSize(width: 720, height: 460))
        try layout("Narrow")
        pad.overlay = .none
        let long = String(repeating: "雨落在窗沿上。After the rain.\n", count: 10_000)
        editor.insertText(long, replacementRange: NSRange(location: 0, length: 0))
        editor.scrollRangeToVisible(NSRange(location: 105_000, length: 0))
        RunLoop.main.run(until: Date().addingTimeInterval(0.15))
        let anchor = try XCTUnwrap(editor.readingAnchor())
        XCTAssertGreaterThan(anchor.character, 0)
        pad.overlay = .text
        RunLoop.main.run(until: Date().addingTimeInterval(0.15))
        pad.overlay = .none
        RunLoop.main.run(until: Date().addingTimeInterval(0.15))
        XCTAssertEqual(editor.readingAnchor()?.character, anchor.character)
        pad.focusMode = true
        RunLoop.main.run(until: Date().addingTimeInterval(0.15))
        let afterFocus = try XCTUnwrap(editor.readingAnchor())
        XCTAssertLessThan(abs(afterFocus.character - anchor.character), 80)
        pad.selectChapter(pad.chapters[1].id)
        RunLoop.main.run(until: Date().addingTimeInterval(0.15))
        XCTAssertEqual(editor.string, "")
        XCTAssertFalse(editor.undoManager?.canUndo ?? true)
        pad.selectChapter(first)
        RunLoop.main.run(until: Date().addingTimeInterval(0.15))
        XCTAssertEqual(editor.string, long + original)
        pad.saveEverything()
    }
}
