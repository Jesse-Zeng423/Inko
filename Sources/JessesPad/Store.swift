import Foundation

/// Everything on disk. Text stays UTF-8 Markdown; only names, order, and the
/// last-open place live in small JSON files.
///
///   Jesse's Pad Library/
///     library.json
///     books/<book-id>/book.json
///     books/<book-id>/chapters/<chapter-id>.md
///     books/<book-id>/people/<person-id>.md
struct Store {
    let root: URL

    static var defaultRoot: URL {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser
        return documents.appendingPathComponent("Jesse's Pad Library", isDirectory: true)
    }

    private var fm: FileManager { .default }

    var libraryURL: URL { root.appendingPathComponent("library.json") }
    func bookDirectory(_ book: String) -> URL {
        root.appendingPathComponent("books", isDirectory: true).appendingPathComponent(book, isDirectory: true)
    }
    func bookURL(_ book: String) -> URL { bookDirectory(book).appendingPathComponent("book.json") }
    func chapterURL(book: String, chapter: String) -> URL {
        bookDirectory(book).appendingPathComponent("chapters", isDirectory: true).appendingPathComponent(chapter + ".md")
    }
    func personURL(book: String, person: String) -> URL {
        bookDirectory(book).appendingPathComponent("people", isDirectory: true).appendingPathComponent(person + ".md")
    }

    // MARK: - JSON

    func validID(_ id:String) -> Bool {
        !id.isEmpty && !id.hasPrefix(".") && !id.contains("/") && !id.contains("\0")
    }
    func validItems(_ items:[NamedItem]) -> Bool {
        Set(items.map(\.id)).count == items.count && items.allSatisfy { validID($0.id) }
    }
    private func mirror(_ url:URL) -> URL { url.appendingPathExtension("previous") }

    func loadLibrary() -> LibraryFile {
        if let data = try? Data(contentsOf: libraryURL),
           let file = try? JSONDecoder().decode(LibraryFile.self, from: data), validItems(file.books) { return file }
        if let data = try? Data(contentsOf:mirror(libraryURL)),
           let index = try? JSONDecoder().decode(LibraryFile.self,from:data), validItems(index.books) {
            return index
        }
        let books = files(root.appendingPathComponent("books")).compactMap { url -> NamedItem? in
            guard let book = try? loadBook(url.lastPathComponent) else { return nil }
            return NamedItem(id: book.id, name: book.name)
        }
        return LibraryFile(books: books)
    }

    func saveLibrary(_ file: LibraryFile) throws {
        try writeJSON(file, to: libraryURL)
    }

    func loadBook(_ id: String) throws -> BookFile {
        guard validID(id) else { throw PadError.couldNotOpenBook }
        for url in [bookURL(id),mirror(bookURL(id))] {
            if let data = try? Data(contentsOf:url),
               let file = try? JSONDecoder().decode(BookFile.self,from:data), file.id == id,
               validItems(file.chapters), validItems(file.people), validItems(file.story.bin.map(\.item)) {
                return file
            }
        }
        return try recoverBook(id)
    }

    func saveBook(_ file: BookFile) throws {
        try writeJSON(file, to: bookURL(file.id))
    }

    private func writeJSON<T: Codable>(_ value: T, to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(value) else { throw PadError.couldNotSave }
        if let old = try? Data(contentsOf: url), (try? JSONDecoder().decode(T.self,from:old)) == nil {
            try writeAtomically(old, to: url.appendingPathExtension(UUID().uuidString + ".corrupt"))
        }
        try writeAtomically(data, to: url)
        // The committed index is authoritative. Mirror it for startup repair.
        try? writeAtomically(data,to:mirror(url))
    }

    // MARK: - Markdown

    /// Reads a Markdown file and the moment it was last written, so a later save
    /// can tell whether something else changed it first.
    func readText(at url: URL) -> (text: String, stamp: Date?) {
        guard let data = try? Data(contentsOf: url), let text = String(data: data, encoding: .utf8) else {
            return ("", modified(url))
        }
        return (text, modified(url))
    }

    @discardableResult
    func writeText(_ text: String, to url: URL, expecting stamp: Date?) throws -> Date? {
        if let stamp, modified(url) != stamp {
            throw PadError.changedElsewhere
        }
        guard let data = text.data(using: .utf8) else { throw PadError.couldNotSave }
        try writeAtomically(data, to: url)
        return modified(url)
    }

    func modified(_ url: URL) -> Date? {
        (try? fm.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date
    }

    // MARK: - Atomic replacement

    func writeAtomically(_ data: Data, to url: URL) throws {
        let directory = url.deletingLastPathComponent()
        do {
            try fm.createDirectory(at: directory, withIntermediateDirectories: true)
            let temporary = directory.appendingPathComponent(".\(UUID().uuidString).writing")
            defer { try? fm.removeItem(at: temporary) }
            try data.write(to: temporary, options: .atomic)
            if fm.fileExists(atPath: url.path) {
                _ = try fm.replaceItemAt(url, withItemAt: temporary)
            } else {
                try fm.moveItem(at: temporary, to: url)
            }
        } catch {
            throw PadError.couldNotSave
        }
    }

    func remove(_ url: URL) {
        do {
            try fm.trashItem(at: url, resultingItemURL: nil)
        } catch {
            // On volumes without Trash, keep a recoverable copy in the library.
            let recovery = root.appendingPathComponent("Recovered", isDirectory: true)
            let name = UUID().uuidString + "-" + url.lastPathComponent
            try? fm.createDirectory(at: recovery, withIntermediateDirectories: true)
            try? fm.moveItem(at: url, to: recovery.appendingPathComponent(name))
        }
    }

    // MARK: - Making things

    func makeBook(named name: String) throws -> BookFile {
        let book = BookFile(id: newID("book"), name: name)
        try fm.createDirectory(at: bookDirectory(book.id).appendingPathComponent("chapters"), withIntermediateDirectories: true)
        try fm.createDirectory(at: bookDirectory(book.id).appendingPathComponent("people"), withIntermediateDirectories: true)
        try saveBook(book)
        return book
    }

    func makeChapter(in book: inout BookFile, named name: String) throws -> NamedItem {
        let item = NamedItem(id: newID("chapter"), name: name)
        try writeText("", to: chapterURL(book: book.id, chapter: item.id), expecting: nil)
        book.chapters.append(item)
        try saveBook(book)
        return item
    }

    func makePerson(in book: inout BookFile, named name: String) throws -> NamedItem {
        let item = NamedItem(id: newID("person"), name: name)
        try writeText("", to: personURL(book: book.id, person: item.id), expecting: nil)
        book.people.append(item)
        try saveBook(book)
        return item
    }
}
