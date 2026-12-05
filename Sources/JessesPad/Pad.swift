import AppKit
import SwiftUI

enum Overlay: Equatable { case none, books, text, writingAids, ploto }

/// The whole app state. One object, no layers underneath it.
final class Pad: ObservableObject {
    let store: Store
    private let defaults: UserDefaults

    @Published private(set) var books: [NamedItem] = []
    @Published private(set) var book: BookFile?
    @Published private(set) var chapterID: String?
    @Published private(set) var personID: String?
    @Published private(set) var chapterDocument: Document?
    @Published private(set) var personDocument: Document?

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
            if lightweightMode && (overlay == .writingAids || overlay == .ploto) { overlay = .none }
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
        didSet { defaults.set(theme.rawValue, forKey: "colorTheme") }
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
        language = defaults.string(forKey: "interfaceLanguage").flatMap(InterfaceLanguage.init(rawValue:)) ?? .english
        theme = defaults.string(forKey: "colorTheme").flatMap(PadTheme.init(rawValue:)) ?? .ink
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
                _ = try? store.makeChapter(in: &made, named: "Chapter 1")
                library.books = [NamedItem(id: made.id, name: made.name)]
                library.lastOpened = LastOpened(book: made.id, chapter: made.chapters.first?.id,
                                                person: nil, cursor: 0,
                                                chaptersVisible: true)
                try? store.saveLibrary(library)
            }
        }
        books = library.books
        chaptersVisible = library.lastOpened.chaptersVisible

        let wanted = library.lastOpened.book ?? books.first?.id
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
        chapterDocument?.save()
        chapterID = id
        cursor = location
        openingCursor = location
        if let id {
            chapterDocument = document(at: store.chapterURL(book: book.id, chapter: id), id: id)
        } else {
            chapterDocument = nil
        }
        rememberSoon()
    }

    func newChapter() {
        guard var current = book else { return }
        let name = "Chapter \(current.chapters.count + 1)"
        chapterDocument?.save()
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
        guard var current = book else { return }
        store.remove(store.chapterURL(book: current.id, chapter: id))
        current.chapters.removeAll { $0.id == id }
        book = current
        try? store.saveBook(current)
        if chapterID == id {
            chapterDocument = nil
            selectChapter(current.chapters.first?.id)
        }
        deleting = nil
    }

    // MARK: - People

    func openPerson(_ id: String?) {
        guard let book else { return }
        personDocument?.save()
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
        let name = "Person \(current.people.count + 1)"
        personDocument?.save()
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
        if personID == id { personDocument?.save() }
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
        saveEverything()
        guard var made = try? store.makeBook(named: "Book \(books.count + 1)") else {
            show(.couldNotSave) { [weak self] in self?.newBook() }; return
        }
        _ = try? store.makeChapter(in: &made, named: "Chapter 1")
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
        saveEverything()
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
        if let index = books.firstIndex(where: { $0.id == id }) { books[index].name = trimmed }
        if var current = book, current.id == id {
            current.name = trimmed
            book = current
            try? store.saveBook(current)
        } else if var other = try? store.loadBook(id) {
            other.name = trimmed
            try? store.saveBook(other)
        }
        renaming = nil
        rememberNow()
    }

    func deleteBook(_ id: String) {
        store.remove(store.bookDirectory(id))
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

    // MARK: - Saving

    func saveEverything() {
        chapterDocument?.save()
        personDocument?.save()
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
        try? store.saveLibrary(library)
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
        book = current
        try? store.saveBook(current)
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
