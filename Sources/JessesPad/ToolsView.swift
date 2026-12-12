import SwiftUI

struct ToolsView: View {
    @ObservedObject var pad: Pad
    let page: ToolPage
    @Environment(\.dismiss) var dismiss
    private var lang: InterfaceLanguage { pad.language }
    private var title: String {
        switch page {
        case .history: lang("History", "历史版本")
        case .outline: pad.story.script == true ? lang("Organize scenes", "场次管理") : lang("Organize chapters", "章节管理")
        case .card: lang("Character", "人物速查")
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text(title).font(.system(size: 20, weight: .medium))
                Spacer()
                IconAction(symbol: "xmark", label: lang("Close", "关闭")) { dismiss() }.keyboardShortcut(
                    .cancelAction)
            }
            if let issue = pad.problem { Text(issue).foregroundStyle(.red) }
            switch page {
            case .card: QuickCard(pad: pad)
            case .outline: OutlineView(pad: pad)
            case .history: HistoryView(pad: pad)
            }
        }.padding(24).frame(width: page == .card ? 410 : 650)
            .foregroundStyle(pad.theme.primary).background(pad.theme.canvas)
    }
}

struct QuickCard: View {
    @ObservedObject var pad: Pad
    private var lang: InterfaceLanguage { pad.language }
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let book = pad.book, !pad.people.isEmpty {
                Picker("", selection: Binding(get: { pad.cardID ?? "" }, set: { pad.cardID = $0 })) {
                    ForEach(pad.people) { Text(pad.displayName($0)).tag($0.id) }
                }.labelsHidden()
                if let id = pad.cardID {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 12) {
                            Text(pad.store.readText(at: pad.store.personURL(book: book.id, person: id)).text)
                                .textSelection(.enabled).lineSpacing(5)
                            ForEach(pad.writingAids.links.filter { $0.kind == .relationship && $0.members.contains(id) }) { link in
                                Rule()
                                Text(link.name).font(.headline)
                                Text(
                                    pad.people.filter { link.members.contains($0.id) && $0.id != id }.map(\.name)
                                        .joined(separator: " · "))
                            }
                        }.frame(maxWidth: .infinity, alignment: .leading)
                    }.frame(minHeight: 100, maxHeight: 230)
                    HStack {
                        Button(pad.pinned ? lang("Unpin", "取消固定") : lang("Pin", "固定在侧边")) {
                            (NSApp.delegate as? PadDelegate)?.closeCard()
                            pad.pinned.toggle()
                            if pad.pinned { pad.overlay = .none }
                            pad.tool = nil
                        }
                        Button(lang("Full profile", "人物档案")) {
                            pad.tool = nil
                            (NSApp.delegate as? PadDelegate)?.closeCard()
                            pad.showCharacters()
                            pad.openPerson(id)
                        }
                    }
                }
            } else {
                Button(lang("Add character", "新建人物")) {
                    pad.tool = nil
                    (NSApp.delegate as? PadDelegate)?.closeCard()
                    pad.newPerson()
                }
            }
        }
    }
}

struct SplitButton: View {
    @ObservedObject var pad: Pad
    var body: some View {
        Button(pad.language("Split at cursor", "从光标处拆分")) {
            guard let editor = pad.editor, !editor.hasMarkedText(), let id = pad.chapterID else { return }
            pad.split(at: editor.selectedRange().location)
            if pad.chapterID != id {
                pad.tool = nil
                pad.overlay = .none
            }
        }
    }
}

struct OutlineView: View {
    @ObservedObject var pad: Pad
    @State private var chosen = Set<String>()
    @State private var volume = ""
    @State private var tab = 0
    @State private var merging = false
    var lang: InterfaceLanguage { pad.language }
    var body: some View {
        Picker("", selection: $tab) {
            Text(lang("Chapters", "章节")).tag(0)
            Text(lang("Archived", "归档")).tag(1)
            Text(lang("Recently deleted", "回收站")).tag(2)
        }.pickerStyle(.segmented).labelsHidden()
        if tab == 0 {
            List(selection: $chosen) {
                ForEach(pad.chapters) { item in
                    HStack {
                        Text(item.name)
                        Spacer()
                        Text(pad.story.volume[item.id] ?? "").foregroundStyle(.secondary)
                        Image(systemName: "line.3.horizontal").foregroundStyle(.secondary)
                    }.tag(item.id)
                }.onMove { indices, destination in
                    guard var next = pad.book else { return }
                    var order = pad.chapters
                    order.move(fromOffsets: indices, toOffset: destination)
                    next.arrange(order)
                    _ = pad.commit(next)
                }
            }.frame(height: 245).onAppear { if let id = pad.chapterID { chosen = [id] } }
            HStack {
                TextField(lang("Volume name", "卷名，留空取消分卷"), text: $volume)
                Button(lang("Assign volume", "分卷")) {
                    pad.updateStory { data in
                        for id in chosen { data.volume[id] = volume.isEmpty ? nil : volume }
                    }
                }
                Button(lang("Archive", "归档")) {
                    pad.retire(chosen, archived: true)
                    chosen.removeAll()
                }
            }.disabled(chosen.isEmpty)
            .onChange(of:chosen,initial:true) { _, ids in
                let titles = Set(ids.map { pad.story.volume[$0] ?? "" })
                volume = titles.count == 1 ? titles.first ?? "" : ""
            }
            HStack {
                Button(lang("Insert before", "前插一章")) { insert(0) }
                Button(lang("Insert after", "后插一章")) { insert(1) }
                Spacer()
                SplitButton(pad: pad).disabled(chosen.first != pad.chapterID)
                Button(lang("Merge with next", "与下一章合并")) { merging = true }
                    .disabled(chosen.first != pad.chapterID || pad.chapterID == pad.chapters.last?.id)
            }.disabled(chosen.count != 1)
                .confirmationDialog(
                    lang("Merge and archive the following chapter?", "合并正文并归档下一章？"), isPresented: $merging,
                    titleVisibility: .visible
                ) {
                    Button(lang("Merge", "合并")) { pad.mergeNext() }
                }
        } else {
            List(pad.story.bin.filter { $0.archived == (tab == 1) }) { removed in
                HStack {
                    Text(removed.item.name)
                    Spacer()
                    Button(lang("Restore", "恢复")) { pad.restore(removed.id) }
                }
            }.frame(height: 300)
        }
    }
    func insert(_ offset: Int) {
        if let index = pad.chapters.firstIndex(where: { chosen.contains($0.id) }),
            let id = pad.insert(at: index + offset)
        {
            pad.selectChapter(id)
            chosen = [id]
        }
    }
}

struct HistoryView: View {
    @ObservedObject var pad: Pad
    @State private var files: [URL] = []
    @State private var picked: URL?
    @State private var past = ""
    @State private var confirm = false
    private var lang: InterfaceLanguage { pad.language }
    var body: some View {
        if let doc = pad.chapterDocument {
            HStack {
                if !files.isEmpty {
                    Picker("", selection: $picked) {
                        ForEach(files, id: \.self) { file in
                            Text(
                                file.pathExtension == "txt"
                                    ? lang("Recovery draft", "意外中断的草稿")
                                    : (pad.store.modified(file) ?? Date()).formatted(
                                        date: .abbreviated, time: .standard)
                            ).tag(Optional(file))
                        }
                    }.labelsHidden().frame(maxWidth: 300)
                } else {
                    Text(lang("No snapshots yet", "尚未创建快照")).foregroundStyle(pad.theme.secondary)
                }
                Spacer()
                Button(lang("Snapshot now", "保存快照")) {
                    do {
                        try pad.store.snapshot(doc.text, at: doc.url, force: true)
                        refresh(doc)
                    } catch { pad.show(.couldNotSave) {} }
                }
            }
            .onAppear { refresh(doc) }
            .onChange(of: picked) { _, url in
                if let url { past = pad.store.readText(at: url).text }
            }
            HStack(alignment: .top, spacing: 16) {
                column(
                    lang("Earlier", "旧版"),
                    picked == nil
                        ? lang("Save a snapshot to compare it with future edits.", "保存第一份快照，之后可以在这里对照修改。") : past)
                Rule(vertical: true)
                column(lang("Current", "当前"), doc.text)
            }.frame(height: 310)
            HStack {
                Text(lang("Restore keeps a snapshot of your current text.", "恢复前会保留当前正文的快照。")).font(.caption)
                Spacer()
                Button(lang("Restore…", "恢复此版本…")) { confirm = true }.disabled(picked == nil || past == doc.text)
            }
            .confirmationDialog(
                lang("Restore this version?", "恢复此版本？"), isPresented: $confirm, titleVisibility: .visible
            ) {
                Button(lang("Restore", "恢复")) {
                    guard let picked, let body = try? String(contentsOf: picked, encoding: .utf8) else { return }
                    if pad.replaceBody(body) { pad.tool = nil }
                }
            }
        }
    }
    func column(_ label: String, _ body: String) -> some View {
        VStack(alignment: .leading) {
            Text(label).font(.headline)
            ScrollView {
                Text(body).lineSpacing(4).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
    func refresh(_ doc: Document) {
        files = pad.store.snapshots(doc.url)
        let pending = pad.store.draft(doc.url)
        if FileManager.default.fileExists(atPath: pending.path) { files.insert(pending, at: 0) }
        picked = files.first
    }
}
