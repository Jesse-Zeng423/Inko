import SwiftUI

struct Mention: Identifiable {
    let item: NamedItem
    let context: String
    let offset: Int
    let length: Int
    var id: String { item.id }
    static func search(_ names: [String], book: BookFile, store: Store) -> [Mention] {
        book.chapters.compactMap { item in
            let body = store.readText(at: store.chapterURL(book: book.id, chapter: item.id)).text
            guard
                let range = names.compactMap({ body.range(of: $0, options: .caseInsensitive) }).min(by: {
                    $0.lowerBound < $1.lowerBound
                })
            else { return nil }
            return Mention(
                item: item,
                context: String(body[..<range.lowerBound].suffix(28)) + body[range]
                    + body[range.upperBound...].prefix(42), offset: NSRange(range, in: body).location,
                length: NSRange(range, in: body).length)
        }
    }
}

struct NameMemory: View {
    @ObservedObject var pad: Pad
    let person: NamedItem
    @State private var hits: [Mention] = []
    @State private var alias = ""
    @State private var editing = false
    var lang: InterfaceLanguage { pad.language }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                AidHeading(title: lang("Mentions", "原文记忆"))
                Spacer()
                Button(editing ? lang("Save", "保存") : lang("Aliases", "别名")) {
                    if editing { pad.updateStory { $0.aliases[person.id] = alias } }
                    editing.toggle()
                }.buttonStyle(InkoButton()).foregroundStyle(pad.theme.secondary)
            }
            if editing {
                TextField(lang("Separate names with commas", "多个别名用逗号隔开"), text: $alias)
                    .onAppear { alias = pad.story.aliases[person.id] ?? "" }
                    .onSubmit {
                        pad.updateStory { $0.aliases[person.id] = alias }
                        editing = false
                    }
            }
            if hits.isEmpty { Text(lang("No mentions yet", "正文里还没有这个名字")).foregroundStyle(pad.theme.secondary) }
            if pad.people.filter({ $0.name == person.name }).count > 1 {
                Text(lang("Includes other characters with this name.", "包含同名人物的片段。")).font(.caption)
            }
            ForEach(hits) { hit in
                Button {
                    if pad.chapterID != hit.id { pad.selectChapter(hit.id, cursor: hit.offset) }
                    pad.overlay = .none
                    DispatchQueue.main.async {
                        guard let editor = pad.editor, pad.chapterID == hit.id else { return }
                        let range = NSRange(location: min(editor.string.utf16.count, hit.offset), length: 0)
                        editor.setSelectedRange(range)
                        editor.scrollRangeToVisible(range)
                        editor.showFindIndicator(
                            for: NSRange(
                                location: range.location,
                                length: min(hit.length, editor.string.utf16.count - range.location)))
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(hit.item.name).font(UIType.note).foregroundStyle(pad.theme.secondary)
                        Text(hit.context.replacingOccurrences(of: "\n", with: " ")).multilineTextAlignment(.leading)
                            .lineLimit(2)
                    }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 5).contentShape(
                        Rectangle())
                }.buttonStyle(InkoButton())
            }
        }.foregroundStyle(pad.theme.primary)
            .task(id: [person.name, pad.story.aliases[person.id] ?? ""]) {
                guard let book = pad.book else { return }
                let store = pad.store
                let names =
                    ([person.name]
                    + (pad.story.aliases[person.id] ?? "").components(separatedBy: CharacterSet(charactersIn: ",，")))
                    .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                let results = await Task.detached(priority: .utility) {
                    Mention.search(names, book: book, store: store)
                }.value
                if !Task.isCancelled { hits = results }
            }
    }
}
