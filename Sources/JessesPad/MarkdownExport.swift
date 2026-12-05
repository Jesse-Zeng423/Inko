import Foundation

struct MarkdownExport {
    enum Scope { case chapter, book }
    let title: String
    let text: String

    init(book: BookFile, chapters: [NamedItem], scope: Scope, store: Store) throws {
        guard let first = chapters.first else { throw CocoaError(.fileReadNoSuchFile) }
        switch scope {
        case .chapter:
            title = first.name
            text = try Self.chapterText(first, book: book, level: "#", store: store)
        case .book:
            title = book.name
            let sections = try chapters.map { try Self.chapterText($0, book: book, level: "##", store: store) }
            text = ([Self.heading(book.name, level: "#")] + sections).joined(separator: "\n\n")
        }
    }

    var filename: String {
        let separators = CharacterSet.controlCharacters.union(CharacterSet(charactersIn: "/:\\"))
        let name = title.components(separatedBy: separators).joined(separator: " ")
            .trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ".")))
        return String((name.isEmpty ? "Manuscript" : name).prefix(100)) + ".md"
    }

    func write(to url: URL, outside library: URL) throws {
        let base = library.resolvingSymlinksInPath().standardizedFileURL.pathComponents
        let target = url.resolvingSymlinksInPath().standardizedFileURL.pathComponents
        let insideLibrary = target.count >= base.count && zip(base, target).allSatisfy {
            $0.caseInsensitiveCompare($1) == .orderedSame
        }
        guard !insideLibrary else { throw CocoaError(.fileWriteNoPermission) }
        try Data(text.utf8).write(to: url, options: .atomic)
    }

    private static func chapterText(_ chapter: NamedItem, book: BookFile, level: String, store: Store) throws -> String {
        let body = try String(contentsOf: store.chapterURL(book: book.id, chapter: chapter.id), encoding: .utf8)
        let header = heading(chapter.name, level: level)
        return body.isEmpty ? header : header + "\n\n" + body
    }

    private static func heading(_ title: String, level: String) -> String {
        let singleLine = title.components(separatedBy: .newlines).joined(separator: " ")
        let special = Set("\\`*_[]{}<>#!&")
        let literal = singleLine.map { special.contains($0) ? "\\" + String($0) : String($0) }.joined()
        return level + " " + literal
    }
}
