import AppKit
import SwiftUI

enum Overlay: Equatable { case none, books, text, writingAids }

/// The whole app state. One object, no layers underneath it.
final class Pad: ObservableObject {
    @Published var tool: ToolPage?
    @Published var generation = 0
    @Published var cardID: String?
    @Published var pinned = false
    @Published var lastRemoved: String?
    @Published var recovery = false
    let store: Store

    @discardableResult func commit(_ next: BookFile) -> Bool {
        let original = book
        do {
            try store.saveBook(next)
            book = next
            return true
        } catch {
            show(.couldNotSave) { [weak self] in
                guard let self, self.book == original else { return }
                _ = self.commit(next)
            }
            return false
        }
    }
    func flush() -> Bool {
        guard chapterDocument?.save() != false else { return false }
        return personDocument?.save() != false
    }

    private let defaults: UserDefaults
    @Published var scriptKeys = ScriptKeys() {
        didSet { defaults.set(try? JSONEncoder().encode(scriptKeys), forKey:"scriptKeys.v1") }
    }

    @Published private(set) var books: [NamedItem] = []
    @Published private(set) var book: BookFile?
    @Published private(set) var chapterID: String?
    @Published private(set) var personID: String?
    @Published private(set) var chapterDocument: Document?
    @Published private(set) var personDocument: Document?

    @Published var welcome = false
    @Published var focusMode = false
    @Published var sidebarWidth: Double = 216 {
        didSet { defaults.set(sidebarWidth, forKey: "sidebarWidth") }
    }
    @Published var showInitials = true {
        didSet { defaults.set(showInitials, forKey: "showInitials") }
    }
    @Published var showCount = true {
        didSet { defaults.set(showCount, forKey: "showCount") }
    }
    @Published var animations = true {
        didSet { defaults.set(animations, forKey: "animations") }
    }
    @Published var followsSystem = false {
        didSet {
            defaults.set(followsSystem, forKey:"followsSystem")
            if oldValue && !followsSystem, let manual = defaults.string(forKey:"colorTheme").flatMap(PadTheme.init(rawValue:)) {
                theme = manual
            }
        }
    }
    func syncAppearance(_ appearance: NSAppearance) {
        guard followsSystem else { return }
        theme = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? .graphite : .paper
    }

    @Published var chaptersVisible = true
    @Published var overlay: Overlay = .none {
        willSet {
            guard newValue != overlay else { return }
            chapterDocument?.save()
            personDocument?.save()
            openingCursor = cursor
        }
    }

    @Published var lightweightMode = false {
        didSet {
            defaults.set(lightweightMode, forKey: "lightweightMode")
            if lightweightMode { pinned = false }
            if lightweightMode && overlay == .writingAids { overlay = .none }
        }
    }

    @Published var renaming: String?
    @Published var deleting: String?

    @Published private(set) var issue: PadError?
    var problem: String? { issue?.message(language) }

    @Published var language: InterfaceLanguage = .english {
        didSet { defaults.set(language.rawValue, forKey: "interfaceLanguage") }
    }

    @Published var theme: PadTheme = .ink {
        didSet {
            // A system appearance notification must never overwrite the author's palette.
            if !followsSystem { defaults.set(theme.rawValue, forKey:"colorTheme") }
        }
    }
    private var retry: (() -> Void)?

    @Published var style = WritingStyle() {
        didSet { if style != oldValue { saveStyle() } }
    }

    private var cursor: Int?
    private(set) var openingCursor: Int?
    private var stateTimer: Timer?

    init(store: Store = Store(root: Store.defaultRoot), defaults: UserDefaults = .standard) {
        self.store = store
        self.defaults = defaults
        if let data = defaults.data(forKey:"scriptKeys.v1"), let saved = try? JSONDecoder().decode(ScriptKeys.self,from:data) {
            scriptKeys = saved
        }
        language = defaults.string(forKey: "interfaceLanguage").flatMap(InterfaceLanguage.init(rawValue:)) ?? .english
        theme = defaults.string(forKey: "colorTheme").flatMap(PadTheme.init(rawValue:)) ?? .paper
        sidebarWidth = min(300, max(184, defaults.object(forKey: "sidebarWidth") as? Double ?? 216))
        animations = defaults.object(forKey: "animations") as? Bool ?? true
        showInitials = defaults.object(forKey: "showInitials") as? Bool ?? true
        showCount = defaults.object(forKey: "showCount") as? Bool ?? true
        followsSystem = defaults.bool(forKey: "followsSystem")
        lightweightMode = defaults.bool(forKey: "lightweightMode")
        loadStyle()
        open()
    }

    // MARK: - Opening

    private func open() {
        var library = store.loadLibrary()
        if library.books.isEmpty {
            if let first = try? store.makeBook(named: "Book 1") {
                var made = first
                _ = try? store.makeChapter(in: &made, named: language("Chapter 1", "第 1 章"))
                library.books = [NamedItem(id: made.id, name: made.name)]
                library.lastOpened = LastOpened(book: made.id, chapter: made.chapters.first?.id,
                                                person: nil, cursor: 0,
                                                chaptersVisible: true)
                try? store.saveLibrary(library)
            }
        }
        books = library.books
        chaptersVisible = library.lastOpened.chaptersVisible

        let wanted = library.lastOpened.book.flatMap { id in books.first { $0.id == id }?.id } ?? books.first?.id
        guard let wanted, let loaded = try? store.loadBook(wanted) else {
            if let fallback = books.first?.id, let loaded = try? store.loadBook(fallback) {
                book = loaded
                selectChapter(loaded.chapters.first?.id, cursor: nil)
            } else {
                show(.couldNotOpenBook) { [weak self] in self?.open() }
            }
            return
        }
        book = loaded
        let chapter = library.lastOpened.chapter.flatMap { id in loaded.chapters.first(where: { $0.id == id })?.id }
            ?? loaded.chapters.first?.id
        selectChapter(chapter, cursor: library.lastOpened.cursor)
        if let person = library.lastOpened.person, loaded.people.contains(where: { $0.id == person }) {
            openPerson(person)
        }
    }

    // MARK: - Chapters

    var chapters: [NamedItem] { book?.chapters ?? [] }
    var people: [NamedItem] { book?.people ?? [] }

    var chapterName: String {
        chapters.first(where: { $0.id == chapterID })?.name ?? ""
    }

    func selectChapter(_ id: String?, cursor location: Int? = 0) {
        guard let book else { return }
        guard chapterDocument?.save() != false else { return }
        recovery = false
        chapterID = id
        cursor = location
        openingCursor = location
        if let id {
            chapterDocument = document(at: store.chapterURL(book: book.id, chapter: id), id: id)
            if let doc = chapterDocument, !FileManager.default.isReadableFile(atPath:doc.url.path) { show(.couldNotOpenBook) { [weak self] in self?.selectChapter(id) } }
            if let doc = chapterDocument, let pending = try? String(contentsOf: store.draft(doc.url), encoding: .utf8),
               pending != doc.text { recovery = true }
        } else {
            chapterDocument = nil
        }
        rememberSoon()
    }

    func newChapter() {
        guard var current = book else { return }
        let name = story.script == true ? language("Scene \(current.chapters.count + 1)", "第 \(current.chapters.count + 1) 场") : language("Chapter \(current.chapters.count + 1)", "第 \(current.chapters.count + 1) 章")
        guard flush() else { return }
        guard let item = try? store.makeChapter(in: &current, named: name) else {
            show(.couldNotSave) { [weak self] in self?.newChapter() }; return
        }
        book = current
        selectChapter(item.id)
    }

    func renameChapter(_ id: String, to name: String) {
        rename(id: id, to: name, in: \.chapters)
    }

    func deleteChapter(_ id: String) {
        retire([id], archived: false)
    }

    // MARK: - People

    func openPerson(_ id: String?) {
        guard let book else { return }
        guard flush() else { return }
        personID = id
        if let id {
            personDocument = document(at: store.personURL(book: book.id, person: id), id: id)
        } else {
            personDocument = nil
        }
        rememberSoon()
    }

    func newPerson() {
        guard !lightweightMode, var current = book else { return }
        let name = language("Person \(current.people.count + 1)", "人物 \(current.people.count + 1)")
        guard flush() else { return }
        guard let item = try? store.makePerson(in: &current, named: name) else {
            show(.couldNotSave) { [weak self] in self?.newPerson() }; return
        }
        book = current
        overlay = .writingAids
        openPerson(item.id)
        renaming = item.id
    }

    func renamePerson(_ id: String, to name: String) {
        rename(id: id, to: name, in: \.people)
    }

    func deletePerson(_ id: String) {
        guard var current = book else { return }
        guard flush() else { return }
        current.people.removeAll { $0.id == id }
        current.writingAids?.removePerson(id)
        do {
            try store.saveBook(current)
        } catch {
            let bookID = current.id
            show(.couldNotSave) { [weak self] in
                guard let self, self.book?.id == bookID else { return }
                self.deletePerson(id)
            }
            return
        }
        book = current
        if personID == id {
            personDocument = nil
            openPerson(current.people.first?.id)
        }
        store.remove(store.personURL(book: current.id, person: id))
        deleting = nil
    }

    // MARK: - Writing aids

    var writingAids: WritingAids { book?.writingAids ?? WritingAids() }

    func toggleWritingAids() {
        guard !lightweightMode else { return }
        if overlay == .writingAids { overlay = .none }
        else { showCharacters() }
    }

    func showCharacters() {
        guard !lightweightMode else { return }
        overlay = .writingAids
        if personID == nil, let first = people.first { openPerson(first.id) }
    }

    @discardableResult
    func editWritingAids(_ change: @escaping (inout WritingAids) -> Void) -> Bool {
        guard !lightweightMode, var current = book else { return false }
        var aids = current.writingAids ?? WritingAids()
        change(&aids)
        let validPeople = Set(current.people.map(\.id))
        guard aids.links.allSatisfy({ link in
            let count = Set(link.members).count
            return count == link.members.count && Set(link.members).isSubset(of: validPeople)
                && (link.kind == .relationship ? count == 2 : count >= 2)
                && !link.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }), aids.plans.keys.allSatisfy(WritingAids.allowsChapter) else { return false }
        if aids == current.writingAids { return true }
        current.writingAids = aids
        for chapter in current.chapters { current.story.plans[chapter.id] = nil }
        current.bindPlans()
        do {
            try store.saveBook(current)
            book = current
            return true
        } catch {
            let bookID = current.id
            show(.couldNotSave) { [weak self] in
                guard let self, self.book?.id == bookID else { return }
                self.editWritingAids(change)
            }
            return false
        }
    }

    // MARK: - Books

    func newBook() {
        guard flush() else { return }
        rememberNow()
        pinned = false
        lastRemoved = nil
        guard var made = try? store.makeBook(named: language("Book \(books.count + 1)", "书籍 \(books.count + 1)")) else {
            show(.couldNotSave) { [weak self] in self?.newBook() }; return
        }
        _ = try? store.makeChapter(in: &made, named: language("Chapter 1", "第 1 章"))
        books.append(NamedItem(id: made.id, name: made.name))
        book = made
        personDocument = nil
        personID = nil
        selectChapter(made.chapters.first?.id)
        rememberNow()
        overlay = .books
        renaming = made.id
    }

    func openBook(_ id: String) {
        guard id != book?.id else { overlay = .none; return }
        guard flush() else { return }
        rememberNow()
        pinned = false
        lastRemoved = nil
        guard let loaded = try? store.loadBook(id) else {
            show(.couldNotOpenBook) { [weak self] in self?.openBook(id) }; return
        }
        book = loaded
        personID = nil
        personDocument = nil
        selectChapter(loaded.chapters.first?.id)
        overlay = .none
        rememberNow()
    }

    func renameBook(_ id: String, to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { renaming = nil; return }
        if var current = book, current.id == id {
            current.name = trimmed
            guard commit(current) else { return }
        } else if var other = try? store.loadBook(id) {
            other.name = trimmed
            do { try store.saveBook(other) } catch { show(.couldNotSave) {}; return }
        }
        if let index = books.firstIndex(where: { $0.id == id }) { books[index].name = trimmed }
        renaming = nil
        rememberNow()
    }

    func deleteBook(_ id: String) {
        guard flush() else { return }
        let bin = store.root.appendingPathComponent("DeletedBooks")
        do {
            try FileManager.default.createDirectory(at:bin,withIntermediateDirectories:true)
            try FileManager.default.moveItem(at:store.bookDirectory(id),to:bin.appendingPathComponent(id))
        } catch { show(.couldNotSave) {}; return }
        books.removeAll { $0.id == id }
        deleting = nil
        if book?.id == id {
            personID = nil
            personDocument = nil
            chapterDocument = nil
            chapterID = nil
            book = nil
            if let next = books.first?.id {
                openBook(next)
            } else {
                newBook()          // there is always somewhere to write
                overlay = .none
                renaming = nil
            }
        }
        rememberNow()
    }

    func restoreBook(_ restored:BookFile) {
        guard store.validID(restored.id), !books.contains(where: { $0.id == restored.id }) else { return }
        do {
            let bin = store.root.appendingPathComponent("DeletedBooks")
            try FileManager.default.moveItem(at:bin.appendingPathComponent(restored.id),to:store.bookDirectory(restored.id))
            books.append(NamedItem(id:restored.id,name:restored.name))
            rememberNow()
        } catch { show(.couldNotSave) {} }
    }

    func saveCover(_ next:BookFile) -> Bool {
        if book?.id == next.id { return commit(next) }
        do {
            try store.saveBook(next)
            objectWillChange.send()
            return true
        } catch { show(.couldNotSave) {}; return false }
    }

    // MARK: - Saving

    func saveEverything(confirm: Bool = false) {
        chapterDocument?.save(confirm:confirm)
        personDocument?.save(confirm:confirm)
        rememberNow()
    }

    func noteCursor(_ location: Int) {
        guard cursor != location else { return }
        cursor = location
        rememberSoon()
    }

    private func rememberSoon() {
        stateTimer?.invalidate()
        let next = Timer(timeInterval: 1.5, repeats: false) { [weak self] _ in self?.rememberNow() }
        RunLoop.main.add(next, forMode: .common)
        stateTimer = next
    }

    func rememberNow() {
        stateTimer?.invalidate()
        stateTimer = nil
        var library = store.loadLibrary()
        library.books = books
        library.lastOpened = LastOpened(book: book?.id, chapter: chapterID, person: personID,
                                        cursor: cursor, chaptersVisible: chaptersVisible)
        do { try store.saveLibrary(library) } catch { show(.couldNotSave) { [weak self] in self?.rememberNow() } }
    }

    // MARK: - Problems

    func show(_ error: PadError, retry: @escaping () -> Void) {
        issue = error
        self.retry = retry
    }

    func tryAgain() {
        let action = retry
        issue = nil
        retry = nil
        action?()
    }

    // MARK: - Helpers

    private func document(at url: URL, id: String) -> Document {
        Document(id: id, url: url, store: store) { [weak self] error in
            guard let self else { return }
            let document = url == self.chapterDocument?.url ? self.chapterDocument : self.personDocument
            self.show(error) { [weak document] in
                document?.forgetDiskStamp()
                document?.save()
            }
        }
    }

    private func rename(id: String, to name: String, in list: WritableKeyPath<BookFile, [NamedItem]>) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard var current = book, !trimmed.isEmpty else { renaming = nil; return }
        guard let index = current[keyPath: list].firstIndex(where: { $0.id == id }) else { renaming = nil; return }
        current[keyPath: list][index].name = trimmed
        guard commit(current) else { return }
        renaming = nil
    }

    // MARK: - Text choices

    func resetFontSize() {
        var next = style
        next.size = .defaultSize
        next.customSize = nil
        if style != next { style = next }
    }

    func setFontSize(_ points: Int) {
        let clamped = min(WritingStyle.sizeRange.upperBound, max(WritingStyle.sizeRange.lowerBound, points))
        if style.fontSize != clamped { style.customSize = clamped }
    }

    func setLineSpacing(_ percent: Int) {
        let clamped = min(WritingStyle.lineSpacingRange.upperBound, max(WritingStyle.lineSpacingRange.lowerBound, percent))
        if style.lineSpacingPercent != clamped { style.customLineSpacing = clamped }
    }

    func selectLineSpacing(_ preset: WritingLineSpace) {
        var next = style
        next.lineSpace = preset
        next.customLineSpacing = nil
        if style != next { style = next }
    }

    private func loadStyle() {
        guard let data = defaults.data(forKey: "text"),
              let saved = try? JSONDecoder().decode(WritingStyle.self, from: data) else { return }
        style = saved
    }

    private func saveStyle() {
        if let data = try? JSONEncoder().encode(style) { defaults.set(data, forKey: "text") }
    }
}
