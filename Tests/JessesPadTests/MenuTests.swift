import AppKit
import XCTest
@testable import JessesPad

final class MenuTests: XCTestCase {
    var menu: NSMenu!

    override func setUpWithError() throws {
        menu = PadDelegate.makeMainMenu(target: nil)
    }

    private func item(_ title: String) -> NSMenuItem? {
        for top in menu.items {
            if let found = top.submenu?.items.first(where: { $0.title == title }) { return found }
            for middle in top.submenu?.items ?? [] {
                if let found = middle.submenu?.items.first(where: { $0.title == title }) { return found }
            }
        }
        return nil
    }

    private func shortcut(_ title: String) -> String? {
        guard let item = item(title) else { return nil }
        var keys = ""
        if item.keyEquivalentModifierMask.contains(.control) { keys += "^" }
        if item.keyEquivalentModifierMask.contains(.option) { keys += "~" }
        if item.keyEquivalentModifierMask.contains(.shift) { keys += "shift-" }
        if item.keyEquivalentModifierMask.contains(.command) { keys += "cmd-" }
        return keys + item.keyEquivalent
    }

    func testTheShortcutsTheSpecificationAsksFor() {
        XCTAssertEqual(shortcut("New chapter"), "cmd-n")
        XCTAssertEqual(shortcut("New book"), "shift-cmd-n")
        XCTAssertEqual(shortcut("Hide chapters"), "cmd-1")
        XCTAssertEqual(shortcut("Show Writing Aids"), "cmd-2")
        XCTAssertEqual(shortcut("Settings"), "cmd-,")
        XCTAssertEqual(shortcut("Save"), "cmd-s")
        XCTAssertEqual(shortcut("Undo"), "cmd-z")
        XCTAssertEqual(shortcut("Redo"), "shift-cmd-z")
        XCTAssertEqual(item("Undo")?.action, #selector(PadDelegate.undoEdit))
        XCTAssertEqual(item("Redo")?.action, #selector(PadDelegate.redoEdit))
    }

    func testChineseMenusKeepTheSameCommandsAndShortcuts() {
        menu = PadDelegate.makeMainMenu(target: nil, language: .chinese)
        XCTAssertNotNil(menu.item(withTitle: "文件"))
        XCTAssertEqual(shortcut("设置"), "cmd-,")
        XCTAssertEqual(shortcut("保存"), "cmd-s")
        XCTAssertEqual(shortcut("查找…"), "cmd-f")
    }

    func testLightweightMenusHideWritingAidCommands() {
        menu = PadDelegate.makeMainMenu(target: nil, lightweight: true)
        XCTAssertNil(item("Show Writing Aids"))
        XCTAssertNil(item("New person"))
        XCTAssertNil(item("Ploto"))
        XCTAssertEqual(shortcut("Settings"), "cmd-,")
    }

    func testNormalMacCommandsAreStillThere() {
        for title in ["Undo", "Redo", "Cut", "Copy", "Paste", "Select All",
                      "Find…", "Find Next", "Check Spelling While Typing",
                      "Minimize", "Zoom", "Enter Full Screen", "Close"] {
            XCTAssertNotNil(item(title), "\(title) is missing")
        }
    }

    func testThePaneTogglesCanBeFoundAgainToFollowTheirPanes() {
        let view = menu.item(withTitle: "View")?.submenu
        XCTAssertEqual(view?.item(withTag: PadDelegate.chaptersTag)?.title, "Hide chapters")
        XCTAssertEqual(view?.item(withTag: PadDelegate.peopleTag)?.title, "Show Writing Aids")
    }

    func testNothingOutOfScopeIsOfferedAnywhere() {
        var titles: [String] = []
        func walk(_ menu: NSMenu) {
            for item in menu.items {
                titles.append(item.title.lowercased())
                if let sub = item.submenu { walk(sub) }
            }
        }
        walk(menu)
        let forbidden = ["share", "sync", "account", "sign in", "preferences",
                         "statistics", "goal", "template", "timeline", "tag", "publish",
                         "workspace", "repository", "database", "metadata", "version history"]
        for word in forbidden {
            XCTAssertFalse(titles.contains { $0.contains(word) }, "\(word) should not be offered")
        }
    }
}
