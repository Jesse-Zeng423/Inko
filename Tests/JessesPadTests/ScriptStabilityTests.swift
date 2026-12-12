import AppKit
import XCTest
@testable import JessesPad

final class ScriptStabilityTests: XCTestCase {
    @MainActor func testDrawRepeatedCueChangesAndReturn() throws {
        let (scroll,editor) = WritingView.makeTextView()
        let window = NSWindow(contentRect:NSRect(x:0,y:0,width:580,height:360),styleMask:[.titled],backing:.buffered,defer:false)
        window.contentView = scroll
        window.makeFirstResponder(editor)
        let names = ["林","林小雨","Jo"]
        let style = WritingStyle()
        let parent = WritingView(script:true,speakers:names,documentID:"test",openingText:"",style:style,onEdit:{ _ in })
        let coordinator = parent.makeCoordinator()
        editor.delegate = coordinator
        coordinator.textView = editor
        editor.screenwriting = true
        editor.speakers = names
        editor.flow = style
        defer { withExtendedLifetime((window,coordinator)) {} }
        let storage = try XCTUnwrap(editor.textStorage)
        let sample = "场景：窗前\n动作：风吹过。\n\n林小雨：说点什么。\n林：行。🙂"
        let prefix = String(repeating:sample + "\n",count:6)
        let body = prefix + sample
        let suffix = "\n\n旁白：又下雨了。"
        func start(_ trailing:String) {
            coordinator.load(documentID:"test",text:body + trailing,cursor:body.utf16.count,style:style,theme:.paper)
        }
        let rep = try XCTUnwrap(scroll.bitmapImageRepForCachingDisplay(in:scroll.bounds))
        func paint() {
            scroll.layoutSubtreeIfNeeded()
            scroll.cacheDisplay(in:scroll.bounds,to:rep)
        }
        func color(_ n:Int) -> NSColor? { storage.attribute(.foregroundColor,at:n,effectiveRange:nil) as? NSColor }
        let last = body.utf16.count
        let cue = last - "林：行。🙂".utf16.count
        for trailing in ["",suffix] {
            start(trailing)
            paint()
            XCTAssertEqual(color(cue),PadTheme.paper.accentNS)
            let attrs = storage.attributedSubstring(from:NSRange(location:0,length:last))
            editor.insertNewline(nil)
            paint()
            XCTAssertEqual(color(cue),PadTheme.paper.accentNS)
            XCTAssertEqual(color(cue+2),PadTheme.paper.primaryNS)
            XCTAssertTrue(attrs.isEqual(to:storage.attributedSubstring(from:NSRange(location:0,length:last))))
            XCTAssertEqual(editor.selectedRange(), NSRange(location:last+5,length:0))
            for i in 0..<36 {
                let offset = scroll.contentView.bounds.minY
                editor.insertTab(nil)
                paint()
                let expected = ["林：","Jo：","林小雨："][i%3]
                guard editor.string == body+"\n"+expected+trailing else { XCTFail("wrong cue \(i)");return }
                XCTAssertEqual(editor.selectedRange().location,last+1+expected.utf16.count)
                XCTAssertEqual(scroll.contentView.bounds.minY,offset,accuracy:1)
                XCTAssertEqual(color(cue),PadTheme.paper.accentNS)
            }
            editor.deleteBackward(nil)
            paint()
            XCTAssertEqual(editor.string,body+"\n"+trailing)
            XCTAssertEqual(editor.selectedRange().location,last+1)
            editor.deleteBackward(nil)
            paint()
            XCTAssertEqual(editor.string,body+trailing)
            XCTAssertEqual(editor.selectedRange().location,last)
            for _ in 0..<12 {
                editor.insertTab(nil)
                editor.deleteBackward(nil)
                editor.deleteBackward(nil)
                paint()
                XCTAssertEqual(editor.selectedRange().location,last)
            }
        }
    }

    @MainActor func testLongSceneReturnAndMidLineTab() throws {
        let (scroll,editor) = WritingView.makeTextView()
        let style = WritingStyle()
        let parent = WritingView(script:true,documentID:"scene",openingText:"",style:style,onEdit:{ _ in })
        let coordinator = parent.makeCoordinator()
        defer { withExtendedLifetime((scroll,coordinator)) {} }
        editor.delegate = coordinator
        coordinator.textView = editor
        editor.screenwriting = true
        editor.flow = style
        let scene = "场景：外景 · \(String(repeating:"海边🌊",count:20))"
        coordinator.load(documentID:"scene",text:scene,cursor:scene.utf16.count,style:style,theme:.paper)
        editor.insertNewline(nil)
        XCTAssertEqual(editor.string,scene+"\n")
        let storage = try XCTUnwrap(editor.textStorage)
        XCTAssertEqual(storage.attribute(.foregroundColor,at:0,effectiveRange:nil) as? NSColor,PadTheme.paper.accentNS)
        editor.insertText("下雨。",replacementRange:editor.selectedRange())
        XCTAssertEqual(storage.attribute(.foregroundColor,at:storage.length-1,effectiveRange:nil) as? NSColor,PadTheme.paper.primaryNS)
        for selection in [NSRange(location:1,length:0),NSRange(location:5,length:4)] {
            editor.setSelectedRange(selection)
            editor.insertTab(nil)
            editor.insertBacktab(nil)
            XCTAssertEqual(editor.selectedRange(),selection)
            XCTAssertEqual(editor.string,scene+"\n下雨。")
        }
    }

    @MainActor func testNarrationPredictionAndSceneBoundary() {
        let (scroll,editor) = WritingView.makeTextView()
        defer { withExtendedLifetime(scroll) {} }
        editor.screenwriting = true
        editor.speakers = ["林","李","何"]
        func check(_ body:String, _ expected:String) {
            editor.resetInputState()
            editor.string = body
            editor.setSelectedRange(NSRange(location:body.utf16.count,length:0))
            editor.insertNewline(nil)
            XCTAssertEqual(editor.string,body+"\n"+expected)
            XCTAssertEqual(editor.selectedRange().location,editor.string.utf16.count)
        }
        check("何：早。\n林：走吧。\n李：好。\n旁白：雨停了。","林：")
        check("林：走吧。\n李：好。\n场景：站台\n旁白：风很大。","旁白：")
        check("旁白：","旁白：")
        check("林：走吧。\n李：好。\n旁白：","林：")
        editor.insertNewline(nil)
        editor.insertNewline(nil)
        XCTAssertTrue(editor.string.hasSuffix("旁白：\n\n---\n\n"))
        editor.chinese = false
        check("A: Go.\nB: Sure.\nNarrator: They left.","A: ")
        editor.keys.autoReturn = false
        check("A: Go.\nB: Sure.\nNarrator: They left.","")
    }
}

extension ScriptStabilityTests {
    @MainActor func testRepeatedDeliveryKeepsNoteAndDialogue() {
        let (scroll, editor) = WritingView.makeTextView()
        defer { withExtendedLifetime(scroll) {} }
        editor.screenwriting = true
        editor.speakers = ["陈青", "陈禾", "June", "May"]
        func start(_ s: String) {
            editor.string = s
            editor.setSelectedRange(NSRange(location: s.utf16.count, length: 0))
        }
        start("陈青：我知道。")
        editor.delivery()
        editor.delivery()
        XCTAssertEqual(editor.string, "陈青（）：我知道。")
        editor.insertText("笑着，轻声🙂", replacementRange: editor.selectedRange())
        editor.delivery()
        editor.runCue(.delivery)
        XCTAssertEqual((editor.string as NSString).substring(with: editor.selectedRange()), "笑着，轻声🙂")
        editor.setCue("陈青")
        editor.setCue("陈禾")
        editor.setCue("陈禾")
        XCTAssertEqual(editor.string, "陈禾（笑着，轻声🙂）：我知道。")
        start("June (quietly: almost a whisper): Hi.")
        editor.delivery()
        editor.delivery()
        XCTAssertEqual((editor.string as NSString).substring(with: editor.selectedRange()), "quietly: almost a whisper")
        editor.setCue("May")
        XCTAssertEqual(editor.string, "May (quietly: almost a whisper): Hi.")
        start("旁白：门口很安静。")
        editor.delivery()
        editor.setCue("旁白")
        editor.runCue(.narrator)
        XCTAssertEqual(editor.string, "旁白：门口很安静。")
    }

    @MainActor func testStageDirectionUsesOneTriangle() {
        let (scroll, editor) = WritingView.makeTextView()
        defer { withExtendedLifetime(scroll) {} }
        editor.screenwriting = true
        editor.speakers = ["陈青","陈禾"]
        func write(_ s: String) { editor.insertText(s,replacementRange:editor.selectedRange()) }
        write("场景：厨房")
        editor.runCue(.scene)
        editor.insertNewline(nil)
        editor.runCue(.action)
        editor.runCue(.action)
        XCTAssertEqual(editor.string,"场景：厨房\n△ ")
        editor.deleteBackward(nil)
        XCTAssertEqual(editor.string,"场景：厨房\n")
        editor.runCue(.action)
        write("时钟显示 10:30。")
        editor.insertNewline(nil)
        XCTAssertEqual(editor.string,"场景：厨房\n△ 时钟显示 10:30。\n")
        write("陈青：我记得：")
        editor.runCue(.action)
        write("关门。")
        editor.runCue(.action)
        editor.runCue(.action)
        XCTAssertTrue(editor.string.hasSuffix("陈青：我记得：\n△ 关门。"))
        XCTAssertEqual((editor.string as NSString).substring(with:editor.selectedRange()),"关门。")
        XCTAssertNil(ScriptLine.prefix("（时钟显示 10:30。）"))
        editor.chinese = false
        editor.setSelectedRange(NSRange(location:editor.string.utf16.count,length:0))
        write("\nJune: ")
        editor.runCue(.action)
        editor.runCue(.action)
        XCTAssertTrue(editor.string.hasSuffix("\n△ "))
        write("She leaves.")
        editor.insertNewline(nil)
        XCTAssertTrue(editor.string.hasSuffix("\n△ She leaves.\n"))
    }

    func testChapterLanding() {
        let ids = ["a","b","c","d"]
        func gap(_ row: String?, _ y: CGFloat, _ moving: String) -> Int? {
            ChapterLanding(row: row, y: y, height: 40).destination(in: ids, moving: moving)
        }
        XCTAssertEqual(gap("a", 0, "d"), 0)
        XCTAssertEqual(gap("c", 19, "a"), 2)
        XCTAssertEqual(gap("c", 20, "a"), 3)
        XCTAssertEqual(gap("d", 39, "b"), 4)
        XCTAssertEqual(gap(nil, 0, "a"), 4)
        XCTAssertNil(gap("c", 1, "b"))
        XCTAssertNil(gap("a", 39, "b"))
        XCTAssertNil(gap("b", 39, "b"))
        XCTAssertNil(gap("missing", 0, "a"))
    }

    @MainActor func testDeliveryTargetsOnlyRequestedDialogue() {
        let (scroll, editor) = WritingView.makeTextView()
        defer { withExtendedLifetime(scroll) {} }
        editor.screenwriting = true
        editor.string = "甲：🙂\n乙：好。\n△ 钟声：三次"
        editor.setSelectedRange(NSRange(location: 2, length: 0))
        editor.delivery(at: 7)
        editor.insertText("轻声", replacementRange: editor.selectedRange())
        XCTAssertEqual(editor.string, "甲：🙂\n乙（轻声）：好。\n△ 钟声：三次")
        editor.setSelectedRange(NSRange(location: 0, length: 5))
        editor.delivery()
        XCTAssertEqual(editor.string, "甲（）：🙂\n乙（轻声）：好。\n△ 钟声：三次")
        let before = editor.string
        editor.delivery(at: before.utf16.count)
        XCTAssertEqual(editor.string, before)
        editor.string = "动作：走进房间。"
        editor.setSelectedRange(NSRange(location: 0, length: 0))
        editor.runCue(.action)
        XCTAssertEqual(editor.string, "△ 走进房间。")
        editor.string = "（关门。）"
        editor.setSelectedRange(NSRange(location: 0, length: 0))
        editor.runCue(.action)
        XCTAssertEqual(editor.string, "（关门。）")
    }
}
