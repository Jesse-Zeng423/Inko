import Darwin
import Foundation

final class LibraryLock {
    private var fd: Int32
    init?(_ root: URL) {
        try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        fd = open(root.appendingPathComponent(".inko-lock").path, O_CREAT | O_RDWR | O_NOFOLLOW, 0o600)
        guard fd >= 0 else { return nil }
        guard flock(fd, LOCK_EX | LOCK_NB) == 0 else {
            close(fd)
            fd = -1
            return nil
        }
    }
    deinit { if fd >= 0 { close(fd) } }
}

extension Store {
    func files(_ folder: URL) -> [URL] {
        ((try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles])) ?? [])
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
    }
    func vault(_ url: URL) -> URL {
        root.appendingPathComponent("History").appendingPathComponent(url.deletingPathExtension().lastPathComponent)
    }
    func snapshots(_ url: URL) -> [URL] { files(vault(url)).filter { $0.pathExtension == "md" } }
    func draft(_ url: URL) -> URL { vault(url).appendingPathComponent("pending.txt") }

    func snapshot(_ text: String, at url: URL, force: Bool = false) throws {
        let entries = snapshots(url)
        if let last = entries.first, !force, let date = modified(last), Date().timeIntervalSince(date) < 300 {
            return
        }
        let file = vault(url).appendingPathComponent("\(Int(Date().timeIntervalSince1970 * 1000))-\(UUID()).md")
        try writeAtomically(Data(text.utf8), to: file)
        var size = text.utf8.count
        for (i, item) in entries.enumerated() {
            size += (try? item.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            if i >= 59 || size > 32 * 1024 * 1024 { try? FileManager.default.removeItem(at: item) }
        }
    }

    func backup(to directory: URL) throws -> URL {
        let dir = directory.resolvingSymlinksInPath().standardizedFileURL
        let base = root.resolvingSymlinksInPath().standardizedFileURL.path
        guard dir.path != base, !dir.path.hasPrefix(base + "/") else { throw PadError.couldNotSave }
        let fm = FileManager.default
        let tmp = dir.appendingPathComponent(".inko-" + UUID().uuidString)
        let name = "Inko-" + ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "-")
        let target = dir.appendingPathComponent(name + "-" + String(UUID().uuidString.prefix(5)))
        try fm.createDirectory(at: tmp, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: tmp) }
        for item in try fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)
        where item.lastPathComponent != ".inko-lock" {
            try fm.copyItem(at: item, to: tmp.appendingPathComponent(item.lastPathComponent))
        }
        let copy = Store(root: tmp)
        let index = try JSONDecoder().decode(LibraryFile.self, from: Data(contentsOf: copy.libraryURL))
        for item in index.books {
            let book = try copy.loadBook(item.id)
            for chapter in book.chapters {
                _ = try String(contentsOf: copy.chapterURL(book: item.id, chapter: chapter.id), encoding: .utf8)
            }
        }
        try fm.moveItem(at: tmp, to: target)
        return target
    }

    func recoverBook(_ id: String) throws -> BookFile {
        guard !id.contains("/"), !id.hasPrefix(".") else { throw PadError.couldNotOpenBook }
        let directory = bookDirectory(id)
        func items(_ folder: String) -> [NamedItem] {
            files(directory.appendingPathComponent(folder)).filter { $0.pathExtension == "md" }.map {
                let name = $0.deletingPathExtension().lastPathComponent
                return NamedItem(id: name, name: name)
            }
        }
        let chapters = items("chapters")
        let people = items("people")
        guard !chapters.isEmpty || !people.isEmpty else { throw PadError.couldNotOpenBook }
        return BookFile(id: id, name: id, chapters: chapters, people: people)
    }
}
