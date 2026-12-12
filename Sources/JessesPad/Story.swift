import SwiftUI

struct StoryRecord: Identifiable, Codable, Equatable {
    var id = UUID()
    var text: String
    var start: String
    var payoff: String?
    var awareness: [String: String]?
}

struct StoryData: Codable, Equatable {
    var script: Bool?
    var author = ""
    var synopsis = ""
    var cover = 0
    var resume: [String: String] = [:]
    var volume: [String: String] = [:]
    var aliases: [String: String] = [:]
    var threads: [StoryRecord] = []
    var facts: [StoryRecord] = []
    var plans: [String: ChapterPlan] = [:]
    var bin: [RemovedChapter] = []
}

struct RemovedChapter: Identifiable, Codable, Equatable {
    var item: NamedItem
    var index: Int
    var archived: Bool
    var id: String { item.id }
}

extension BookFile {
    var story: StoryData {
        get { details ?? StoryData() }
        set { details = newValue }
    }
    mutating func bindPlans() {
        for (number, plan) in writingAids?.plans ?? [:] where number > 0 && number <= chapters.count {
            story.plans[chapters[number - 1].id] = plan
        }
    }
    mutating func arrange(_ newOrder: [NamedItem]) {
        bindPlans()
        var pending = (writingAids?.plans ?? [:]).filter { $0.key > chapters.count }
        chapters = newOrder
        for (i, chapter) in chapters.enumerated() {
            if let plan = story.plans[chapter.id] {
                if let displaced = pending[i + 1] {
                    var n = chapters.count + 1
                    while pending[n] != nil { n += 1 }
                    pending[n] = displaced
                }
                pending[i + 1] = plan
            }
        }
        if writingAids != nil { writingAids?.plans = pending }
        bindPlans()
    }
}

enum ToolPage: String, Identifiable {
    case history, outline, card
    var id: String { rawValue }
}

extension Pad {
    var story: StoryData { book?.story ?? StoryData() }
    var editor: PadTextView? {
        guard let view = NSApp.windows.first(where: { $0.identifier?.rawValue == "manuscript" })?.contentView else {
            return nil
        }
        return PadDelegate.firstWritingView(in: view)
    }
    var selectionText: String {
        guard let editor, editor.selectedRange().length > 0 else { return "" }
        return (editor.string as NSString).substring(with: editor.selectedRange())
    }
    func updateStory(_ change: (inout StoryData) -> Void) {
        guard var next = book else { return }
        change(&next.story)
        _ = commit(next)
    }
    func move(_ ids: Set<String>, before target: String?) {
        guard var next = book, !ids.isEmpty, !ids.contains(target ?? "") else { return }
        let moving = chapters.filter { ids.contains($0.id) }
        var order = chapters.filter { !ids.contains($0.id) }
        order.insert(contentsOf: moving, at: order.firstIndex { $0.id == target } ?? order.count)
        next.arrange(order)
        _ = commit(next)
    }
    func retire(_ ids: Set<String>, archived: Bool) {
        guard var next = book, flush() else { return }
        let fm = FileManager.default
        var moved: [(URL, URL)] = []
        do {
            for (i, item) in chapters.enumerated() where ids.contains(item.id) {
                let src = store.chapterURL(book: next.id, chapter: item.id)
                let dest = store.bookDirectory(next.id).appendingPathComponent("Removed").appendingPathComponent(
                    src.lastPathComponent)
                try fm.createDirectory(at: dest.deletingLastPathComponent(), withIntermediateDirectories: true)
                try fm.moveItem(at: src, to: dest)
                moved.append((src, dest))
                next.story.bin.append(RemovedChapter(item: item, index: i, archived: archived))
            }
            next.arrange(chapters.filter { !ids.contains($0.id) })
            guard commit(next) else { throw PadError.couldNotSave }
            if ids.contains(chapterID ?? "") { selectChapter(next.chapters.first?.id) }
            deleting = nil
            lastRemoved = moved.last?.0.deletingPathExtension().lastPathComponent
        } catch {
            for pair in moved { try? fm.moveItem(at: pair.1, to: pair.0) }
            show(.couldNotSave) { [weak self] in self?.retire(ids, archived: archived) }
        }
    }
    func restore(_ id: String) {
        guard var next = book, let removed = story.bin.first(where: { $0.id == id }) else { return }
        let dst = store.chapterURL(book: next.id, chapter: id)
        let src = store.bookDirectory(next.id).appendingPathComponent("Removed").appendingPathComponent(
            dst.lastPathComponent)
        do {
            try FileManager.default.moveItem(at: src, to: dst)
            var order = chapters
            order.insert(removed.item, at: min(removed.index, order.count))
            next.story.bin.removeAll { $0.id == id }
            next.arrange(order)
            if !commit(next) {
                try? FileManager.default.moveItem(at: dst, to: src)
                show(.couldNotSave) { [weak self] in self?.restore(id) }
                return
            }
            lastRemoved = nil
            selectChapter(id)
        } catch { show(.couldNotSave) { [weak self] in self?.restore(id) } }
    }
    func insert(at index: Int, content: String = "") -> String? {
        guard var next = book, flush() else { return nil }
        let item = NamedItem(id: newID("chapter"), name: language("Untitled", "未命名章节"))
        var order = chapters
        order.insert(item, at: min(max(0, index), order.count))
        next.arrange(order)
        do {
            try store.writeText(content, to: store.chapterURL(book: next.id, chapter: item.id), expecting: nil)
            return commit(next) ? item.id : nil
        } catch {
            show(.couldNotSave) {}
            return nil
        }
    }
    @discardableResult func replaceBody(_ text: String) -> Bool {
        guard let doc = chapterDocument, flush() else { return false }
        do { try store.snapshot(doc.text, at: doc.url, force: true) } catch {
            show(.couldNotSave) {}
            return false
        }
        doc.touched { text }
        guard doc.save() else { return false }
        generation += 1
        selectChapter(doc.id)
        return true
    }
    func split(at offset: Int) {
        guard flush(), let doc = chapterDocument, let index = chapters.firstIndex(where: { $0.id == chapterID }),
            offset > 0, offset < doc.text.utf16.count,
            let point = Range(NSRange(location: offset, length: 0), in: doc.text)?.lowerBound
        else { return }
        let body = doc.text
        if let id = insert(at: index + 1, content: String(body[point...])), replaceBody(String(body[..<point])) {
            selectChapter(id)
        }
    }
    func mergeNext() {
        guard flush(), let book, let doc = chapterDocument,
            let i = chapters.firstIndex(where: { $0.id == chapterID }), i + 1 < chapters.count
        else { return }
        let id = chapters[i + 1].id
        guard let text = try? String(contentsOf: store.chapterURL(book: book.id, chapter: id), encoding: .utf8)
        else {
            show(.couldNotOpenBook) {}
            return
        }
        if replaceBody(doc.text + "\n\n" + text) { retire([id], archived: true) }
    }
    func renameVolume(_ old: String,to new: String) {
        let label = new.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !label.isEmpty, label != old else { return }
        updateStory { story in
            for (id,volume) in story.volume where volume == old { story.volume[id] = label }
        }
    }

    func displayName(_ person: NamedItem) -> String {
        let peers = people.filter { $0.name == person.name }
        guard peers.count > 1, let index = peers.firstIndex(where: { $0.id == person.id }) else {
            return person.name
        }
        return person.name + " · " + String(index + 1)
    }

    func showCard() {
        guard !lightweightMode, overlay == .none, flush() else { return }
        let query = selectionText.trimmingCharacters(in: .whitespacesAndNewlines)
        let matches = people.filter { person in
            person.name == query
                || (!query.isEmpty
                    && (story.aliases[person.id] ?? "").components(separatedBy: CharacterSet(charactersIn: ",，"))
                        .map { $0.trimmingCharacters(in: .whitespaces) }.contains(query))
        }
        cardID =
            matches.first(where: { $0.id == personID })?.id ?? matches.first?.id ?? personID ?? people.first?.id
        if !query.isEmpty, let editor, let delegate = NSApp.delegate as? PadDelegate {
            delegate.showCharacterPopover(in: editor)
        } else {
            tool = .card
        }
    }
}
