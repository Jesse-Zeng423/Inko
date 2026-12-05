import XCTest
@testable import JessesPad

final class StoreTests: XCTestCase {
    var root: URL!
    var store: Store!

    override func setUpWithError() throws {
        root = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("pad-tests-" + UUID().uuidString)
        store = Store(root: root)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
    }

    func testChapterTextIsPlainUTF8Markdown() throws {
        var book = try store.makeBook(named: "夜灯")
        let chapter = try store.makeChapter(in: &book, named: "第一章")
        let url = store.chapterURL(book: book.id, chapter: chapter.id)
        let writing = "雨落在窗沿上。\n「你来了？」她问。\n\nShe kept writing. 🌧️\n"
        try store.writeText(writing, to: url, expecting: store.modified(url))

        let raw = try Data(contentsOf: url)
        XCTAssertEqual(String(data: raw, encoding: .utf8), writing)
        XCTAssertEqual(url.pathExtension, "md")
    }

    func testMarkdownExportPreservesOrderAndLeavesPrivateNotesOut() throws {
        var book = try store.makeBook(named: "夜灯")
        let first = try store.makeChapter(in: &book, named: "第一章")
        let last = try store.makeChapter(in: &book, named: "第二章")
        let person = try store.makePerson(in: &book, named: "私密人物资料")
        let firstURL = store.chapterURL(book: book.id, chapter: first.id)
        let lastURL = store.chapterURL(book: book.id, chapter: last.id)
        try store.writeText("你好。\nHello.", to: firstURL, expecting: nil)
        try store.writeText("**完**", to: lastURL, expecting: nil)
        try store.writeText("内部人物笔记", to: store.personURL(book: book.id, person: person.id), expecting: nil)
        book.writingAids = WritingAids()
        book.writingAids?.plans[1] = ChapterPlan(goal: "内部复审说明", needsReview: true)

        let chapter = try MarkdownExport(book: book, chapters: [last], scope: .chapter, store: store)
        XCTAssertEqual(chapter.filename, "第二章.md")
        XCTAssertEqual(chapter.text, "# 第二章\n\n**完**")
        let manuscript = try MarkdownExport(book: book, chapters: book.chapters, scope: .book, store: store)
        XCTAssertEqual(manuscript.text, "# 夜灯\n\n## 第一章\n\n你好。\nHello.\n\n## 第二章\n\n**完**")
        let exported = root.appendingPathExtension("md")
        defer { try? FileManager.default.removeItem(at: exported) }
        try manuscript.write(to: exported, outside: root)
        XCTAssertEqual(try String(contentsOf: exported, encoding: .utf8), manuscript.text)
        XCTAssertThrowsError(try manuscript.write(to: firstURL, outside: root))
        XCTAssertEqual(try String(contentsOf: firstURL, encoding: .utf8), "你好。\nHello.")
        try FileManager.default.removeItem(at: lastURL)
        XCTAssertThrowsError(try MarkdownExport(book: book, chapters: book.chapters, scope: .book, store: store))
    }

    func testPersonNoteIsPlainUTF8Markdown() throws {
        var book = try store.makeBook(named: "夜灯")
        let person = try store.makePerson(in: &book, named: "林默")
        let url = store.personURL(book: book.id, person: person.id)
        try store.writeText("写小说的人。\n", to: url, expecting: store.modified(url))
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), "写小说的人。\n")
    }

    func testWriteLeavesNoTemporaryFilesBehind() throws {
        var book = try store.makeBook(named: "夜灯")
        let chapter = try store.makeChapter(in: &book, named: "第一章")
        let url = store.chapterURL(book: book.id, chapter: chapter.id)
        for round in 0..<5 {
            try store.writeText(String(repeating: "字", count: round * 100), to: url, expecting: store.modified(url))
        }
        let folder = url.deletingLastPathComponent()
        let files = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        XCTAssertEqual(files.sorted(), [chapter.id + ".md"])
    }

    func testSavingOneChapterLeavesTheOtherFileAlone() throws {
        var book = try store.makeBook(named: "夜灯")
        let first = try store.makeChapter(in: &book, named: "一")
        let second = try store.makeChapter(in: &book, named: "二")
        let secondURL = store.chapterURL(book: book.id, chapter: second.id)
        let before = store.modified(secondURL)

        let firstURL = store.chapterURL(book: book.id, chapter: first.id)
        try store.writeText("只改第一章。", to: firstURL, expecting: store.modified(firstURL))

        XCTAssertEqual(store.modified(secondURL), before)
        XCTAssertEqual(try String(contentsOf: secondURL, encoding: .utf8), "")
    }

    func testNewerContentOnDiskIsNotOverwritten() throws {
        var book = try store.makeBook(named: "夜灯")
        let chapter = try store.makeChapter(in: &book, named: "第一章")
        let url = store.chapterURL(book: book.id, chapter: chapter.id)
        let opened = store.modified(url)

        try "别的地方改过了。".write(to: url, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.modificationDate: Date().addingTimeInterval(30)],
                                              ofItemAtPath: url.path)

        XCTAssertThrowsError(try store.writeText("我的版本", to: url, expecting: opened)) { error in
            XCTAssertEqual(error as? PadError, .changedElsewhere)
        }
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), "别的地方改过了。")
    }

    func testLibraryAndBookFilesRoundTrip() throws {
        var book = try store.makeBook(named: "夜灯")
        _ = try store.makeChapter(in: &book, named: "第一章")
        _ = try store.makePerson(in: &book, named: "林默")
        try store.saveLibrary(LibraryFile(books: [NamedItem(id: book.id, name: book.name)],
                                          lastOpened: LastOpened(book: book.id, chapter: book.chapters.first?.id,
                                                                 person: nil, cursor: 7,
                                                                 chaptersVisible: false)))

        let library = store.loadLibrary()
        XCTAssertEqual(library.books.map(\.name), ["夜灯"])
        XCTAssertEqual(library.lastOpened.cursor, 7)
        XCTAssertFalse(library.lastOpened.chaptersVisible)

        let reloaded = try store.loadBook(book.id)
        XCTAssertEqual(reloaded.chapters.map(\.name), ["第一章"])
        XCTAssertEqual(reloaded.people.map(\.name), ["林默"])
    }

    func testMissingBookReportsSomethingTheWriterCanAct0n() {
        XCTAssertThrowsError(try store.loadBook("nothing")) { error in
            XCTAssertEqual(error as? PadError, .couldNotOpenBook)
            XCTAssertEqual((error as? PadError)?.sentence, "This book could not be opened. Choose it again.")
        }
    }
}

final class DocumentTests: XCTestCase {
    var root: URL!
    var store: Store!

    override func setUpWithError() throws {
        root = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("pad-tests-" + UUID().uuidString)
        store = Store(root: root)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
    }

    func testDebouncedSaveWritesWithoutAnyClick() throws {
        var book = try store.makeBook(named: "夜灯")
        let chapter = try store.makeChapter(in: &book, named: "第一章")
        let url = store.chapterURL(book: book.id, chapter: chapter.id)
        let document = Document(id: chapter.id, url: url, store: store)

        Document.quiet = 0.2
        defer { Document.quiet = 0.8 }
        document.touched { "写了一句话。" }

        let saved = expectation(description: "saved")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { saved.fulfill() }
        wait(for: [saved], timeout: 3)

        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), "写了一句话。")
    }

    func testFailedSaveKeepsTheTextAndReportsIt() throws {
        var book = try store.makeBook(named: "夜灯")
        let chapter = try store.makeChapter(in: &book, named: "第一章")
        let url = store.chapterURL(book: book.id, chapter: chapter.id)

        var reported: PadError?
        let document = Document(id: chapter.id, url: url, store: store) { reported = $0 }
        try "别处改过了".write(to: url, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.modificationDate: Date().addingTimeInterval(30)],
                                              ofItemAtPath: url.path)

        document.touched { "我写的" }
        XCTAssertFalse(document.save())
        XCTAssertEqual(reported, .changedElsewhere)
        XCTAssertEqual(document.text, "我写的")          // the writing is still here
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), "别处改过了")

        document.forgetDiskStamp()                        // "Try again"
        XCTAssertTrue(document.save())
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), "我写的")
    }

    func testTwoHundredThousandCharactersRoundTrip() throws {
        var book = try store.makeBook(named: "夜灯")
        let chapter = try store.makeChapter(in: &book, named: "长章")
        let url = store.chapterURL(book: book.id, chapter: chapter.id)
        let long = String(repeating: "雨落在窗沿上。", count: 30_000)   // 210,000 characters
        XCTAssertGreaterThan(long.count, 200_000)

        let document = Document(id: chapter.id, url: url, store: store)
        document.touched { long }
        XCTAssertTrue(document.save())

        let reopened = Document(id: chapter.id, url: url, store: store)
        XCTAssertEqual(reopened.text.count, long.count)
        XCTAssertEqual(reopened.text, long)
    }
}
