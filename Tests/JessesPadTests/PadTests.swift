import XCTest
@testable import JessesPad

final class PadTests: XCTestCase {
    var root: URL!
    var store: Store!
    var defaults: UserDefaults!
    var suite: String!

    override func setUpWithError() throws {
        root = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("pad-tests-" + UUID().uuidString)
        store = Store(root: root)
        suite = "pad-tests-" + UUID().uuidString
        defaults = UserDefaults(suiteName: suite)
    }

    override func tearDownWithError() throws {
        defaults.removePersistentDomain(forName: suite)
        try? FileManager.default.removeItem(at: root)
    }

    private func makePad() -> Pad { Pad(store: store, defaults: defaults) }

    func testFirstRunOpensStraightIntoAChapter() {
        let pad = makePad()
        XCTAssertNotNil(pad.book)
        XCTAssertEqual(pad.chapters.count, 1)
        XCTAssertNotNil(pad.chapterDocument)
        XCTAssertEqual(pad.overlay, .none)          // no dashboard, no welcome
        XCTAssertTrue(pad.chaptersVisible)
        XCTAssertFalse(pad.lightweightMode)
    }

    func testNewChapterIsMadeAndOpened() {
        let pad = makePad()
        pad.newChapter()
        XCTAssertEqual(pad.chapters.count, 2)
        XCTAssertEqual(pad.chapterID, pad.chapters.last?.id)
        let url = store.chapterURL(book: pad.book!.id, chapter: pad.chapterID!)
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
    }

    func testNewPersonOpensAnEmptyFreeFormNote() {
        let pad = makePad()
        pad.newPerson()
        XCTAssertEqual(pad.people.count, 1)
        XCTAssertEqual(pad.personID, pad.people.first?.id)
        XCTAssertNotNil(pad.personDocument)
        XCTAssertEqual(pad.personDocument?.text, "")
        XCTAssertEqual(pad.overlay, .writingAids)
    }

    func testRenamingKeepsTheSameFile() throws {
        let pad = makePad()
        let id = pad.chapterID!
        let url = store.chapterURL(book: pad.book!.id, chapter: id)
        pad.chapterDocument?.touched { "一些字" }
        pad.chapterDocument?.save()

        pad.renameChapter(id, to: "第一章 雨")
        XCTAssertEqual(pad.chapters.first?.name, "第一章 雨")
        XCTAssertEqual(pad.chapterID, id)
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), "一些字")
        XCTAssertEqual(try store.loadBook(pad.book!.id).chapters.first?.name, "第一章 雨")
    }

    func testRenamingAPersonAndABook() throws {
        let pad = makePad()
        pad.newPerson()
        pad.renamePerson(pad.personID!, to: "林默")
        XCTAssertEqual(pad.people.first?.name, "林默")

        pad.renameBook(pad.book!.id, to: "夜灯")
        XCTAssertEqual(pad.book?.name, "夜灯")
        XCTAssertEqual(pad.books.first?.name, "夜灯")
        XCTAssertEqual(try store.loadBook(pad.book!.id).name, "夜灯")
    }

    func testEmptyNameLeavesTheOldNameAlone() {
        let pad = makePad()
        let id = pad.chapterID!
        pad.renameChapter(id, to: "   ")
        XCTAssertEqual(pad.chapters.first?.name, "Chapter 1")
    }

    func testDeletingAChapterRemovesItsFileAndOpensAnother() {
        let pad = makePad()
        pad.newChapter()
        let doomed = pad.chapterID!
        let url = store.chapterURL(book: pad.book!.id, chapter: doomed)
        pad.deleteChapter(doomed)

        XCTAssertEqual(pad.chapters.count, 1)
        XCTAssertNotEqual(pad.chapterID, doomed)
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
        XCTAssertNil(pad.deleting)
    }

    func testDeletingAPersonClosesTheirNote() {
        let pad = makePad()
        pad.newPerson()
        let doomed = pad.personID!
        pad.deletePerson(doomed)
        XCTAssertTrue(pad.people.isEmpty)
        XCTAssertNil(pad.personID)
        XCTAssertNil(pad.personDocument)
    }

    func testDeletingABookMovesToAnother() {
        let pad = makePad()
        let first = pad.book!.id
        pad.newBook()
        XCTAssertEqual(pad.books.count, 2)
        pad.deleteBook(first)
        XCTAssertEqual(pad.books.count, 1)
        XCTAssertNotEqual(pad.book?.id, first)
    }

    func testLastBookChapterCursorAndPanesComeBack() {
        let first = makePad()
        first.newChapter()
        first.renameChapter(first.chapterID!, to: "第二章")
        let chapter = first.chapterID!
        first.chapterDocument?.touched { "雨落在窗沿上。" }
        first.newPerson()
        let person = first.personID!
        first.chaptersVisible = false
        first.noteCursor(4)
        first.saveEverything()

        let again = Pad(store: store, defaults: defaults)
        XCTAssertEqual(again.chapterID, chapter)
        XCTAssertEqual(again.chapters.count, 2)
        XCTAssertEqual(again.chapterDocument?.text, "雨落在窗沿上。")
        XCTAssertEqual(again.openingCursor, 4)
        XCTAssertEqual(again.personID, person)
        XCTAssertFalse(again.chaptersVisible)
        XCTAssertEqual(again.overlay, .none)
    }

    func testTextChoicesPersistAndMigrateLegacyFaces() throws {
        let pad = makePad()
        pad.style.size = .large
        pad.style.lineSpace = .open

        let again = Pad(store: store, defaults: defaults)
        XCTAssertEqual(again.style.size, .large)
        XCTAssertEqual(again.style.lineSpace, .open)

        for (legacy, expected): (String, WritingFont) in [("wenKai", .serif), ("song", .serif), ("clean", .sans), ("system", .sans)] {
            let stored = Data("""
            {"font":"\(legacy)","size":"small","lineSpace":"tight","width":"wide"}
            """.utf8)
            defaults.set(stored, forKey: "text")
            let migrated = Pad(store: store, defaults: defaults)
            XCTAssertEqual(migrated.style.font, expected)
            XCTAssertEqual(migrated.style.size, .small)
        }
    }

    func testLanguageAndThemePersistWithoutChangingMixedMarkdown() throws {
        let pad = makePad()
        let chapter = try XCTUnwrap(pad.chapterDocument)
        let original = "把 First Draft 留到明天。"
        chapter.touched { original }
        pad.saveEverything()

        pad.language = .chinese
        pad.theme = .mist
        pad.show(.couldNotSave) {}
        XCTAssertEqual(pad.problem, "保存失败。文字仍保留在编辑器里，请重试。")
        pad.language = .english
        XCTAssertEqual(pad.problem, "This could not be saved. Your text is still open. Try again.")
        pad.language = .chinese

        let restored = Pad(store: store, defaults: defaults)
        XCTAssertEqual(restored.language, .chinese)
        XCTAssertEqual(restored.theme, .mist)
        XCTAssertEqual(restored.chapterDocument?.text, original)
    }

    func testWritingAidsRoundTripAndLightweightModeKeepsBookData() throws {
        let pad = makePad()
        XCTAssertNil(try store.loadBook(XCTUnwrap(pad.book?.id)).writingAids)
        for _ in 0..<3 { pad.newPerson() }
        let members = pad.people.map(\.id)
        XCTAssertTrue(pad.editWritingAids {
            $0.links = [
                CastLink(kind: .relationship, name: "Siblings", members: Array(members.prefix(2))),
                CastLink(kind: .group, name: "Night shift", members: members)
            ]
            $0.plans[8] = ChapterPlan(goal: "她找到出口。", needsReview: true)
        })
        XCTAssertFalse(pad.editWritingAids {
            $0.links.append(CastLink(kind: .relationship, name: "Invalid", members: [members[0], "unknown"]))
        })
        pad.lightweightMode = true
        XCTAssertEqual(pad.overlay, .none)
        pad.toggleWritingAids()
        XCTAssertEqual(pad.overlay, .none)
        let reopened = makePad()
        XCTAssertTrue(reopened.lightweightMode)
        XCTAssertEqual(reopened.writingAids, pad.writingAids)
        reopened.lightweightMode = false
        reopened.deletePerson(members[0])
        XCTAssertEqual(reopened.writingAids.links.map(\.name), ["Night shift"])
        XCTAssertEqual(reopened.writingAids.links.first?.members, Array(members.dropFirst()))
        XCTAssertEqual(reopened.writingAids.plans[8]?.needsReview, true)
    }

    func testOlderPlotoEventsBecomeChapterNotes() throws {
        let old = Data("""
        {"links":[],"plans":{"2":{"goal":"Draft the letter","needsReview":true}},
         "points":{"2":{"intensity":90,"event":"She finds the letter"},
                   "5":{"intensity":20,"event":"The bridge closes"}},
         "tone":40}
        """.utf8)
        let aids = try JSONDecoder().decode(WritingAids.self, from: old)
        XCTAssertEqual(aids.plans[2]?.goal, "Draft the letter\n\nShe finds the letter")
        XCTAssertEqual(aids.plans[2]?.needsReview, true)
        XCTAssertEqual(aids.plans[5]?.goal, "The bridge closes")
        let updated = try JSONEncoder().encode(aids)
        XCTAssertEqual(try JSONDecoder().decode(WritingAids.self, from: updated), aids)
        XCTAssertFalse(String(decoding: updated, as: UTF8.self).contains("intensity"))
    }

    func testExactTypographyValuesPersistAndPresetsResetOverrides() {
        let pad = makePad()
        pad.setFontSize(27)
        pad.setLineSpacing(163)
        let reopened = makePad()
        XCTAssertEqual(reopened.style.nsFont.pointSize, 27)
        XCTAssertEqual(reopened.style.paragraphStyle.lineHeightMultiple, 1.63, accuracy: 0.001)
        reopened.selectLineSpacing(.open)
        reopened.resetFontSize()
        XCTAssertEqual(reopened.style.lineSpacingPercent, 195)
        XCTAssertEqual(reopened.style.fontSize, 14)
    }

    func testOpeningAnOverlaySnapshotsWritingBeforeReturning() {
        let pad = makePad()
        var draft = "未保存的 Draft"
        pad.chapterDocument?.touched { draft }
        pad.noteCursor(4)
        pad.toggleWritingAids()
        draft = ""
        pad.toggleWritingAids()
        pad.saveEverything()
        XCTAssertEqual(pad.chapterDocument?.text, "未保存的 Draft")
        XCTAssertEqual(pad.openingCursor, 4)
    }

    func testSwitchingChapterSavesTheOneBeingLeft() throws {
        let pad = makePad()
        let firstID = pad.chapterID!
        pad.chapterDocument?.touched { "第一章的字" }
        pad.newChapter()

        let url = store.chapterURL(book: pad.book!.id, chapter: firstID)
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), "第一章的字")
    }

    func testWritingChoicesCoverExactlyTheNamedOptions() {
        XCTAssertEqual(WritingFont.allCases.map(\.postScriptName), ["SourceHanSansCN-Regular", "SourceHanSerifCN-Regular", "Lora-Regular", "CrimsonPro-Regular", "InstrumentSans-Regular", "WorkSans-Regular"])
        XCTAssertEqual(WritingSize.allCases.map(\.points), [12, 14, 16, 18, 21, 24, 28, 32])
        XCTAssertEqual(WritingLineSpace.allCases.map(\.label), ["Tight", "Calm", "Open"])
        XCTAssertEqual(WritingLineSpace.allCases.map(\.multiple), [1.45, 1.70, 1.95])
        XCTAssertEqual(WritingStyle().size.points, 14)
        XCTAssertEqual(WritingStyle().lineSpace, .calm)
    }
}

extension PadTests {
    func testDeletingTheLastBookLeavesSomewhereToWrite() {
        let pad = makePad()
        pad.deleteBook(pad.book!.id)
        XCTAssertEqual(pad.books.count, 1)
        XCTAssertNotNil(pad.book)
        XCTAssertNotNil(pad.chapterDocument)
        XCTAssertEqual(pad.overlay, .none)
        XCTAssertNil(pad.renaming)
    }

    func testAProblemAlwaysOffersTheSameActionAgain() {
        let pad = makePad()
        var tried = 0
        pad.show(.couldNotSave) { tried += 1 }
        XCTAssertEqual(pad.problem, "This could not be saved. Your text is still open. Try again.")
        pad.tryAgain()
        XCTAssertEqual(tried, 1)
        XCTAssertNil(pad.problem)
    }
}
