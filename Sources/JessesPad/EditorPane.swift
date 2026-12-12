import SwiftUI

struct EditorPane: View {
    @Environment(\.padTheme) private var theme
    @Environment(\.interfaceLanguage) private var lang
    @Environment(\.motion) private var motion
    @ObservedObject var pad: Pad

    var body: some View {
        VStack(spacing: 0) {
            if let chapter = pad.chapterDocument {
                GeometryReader { space in
                    // The title, its line, and the body all sit on the same margin.
                    let margin = max(24, (space.size.width - WritingStyle.columnWidth) / 2) + 5
                    VStack(spacing: 0) {
                        ChapterTitle(pad: pad)
                            .padding(.horizontal, margin)
                            .padding(.top, 24)
                            .padding(.bottom, 10)
                        if pad.story.script == true {
                            ScriptBar(pad:pad).padding(.horizontal,margin).padding(.bottom,6)
                        }
                        WritingView(keys:pad.scriptKeys,script:pad.story.script == true, speakers:pad.lightweightMode ? [] : pad.people.map(\.name), visible: pad.overlay == .none, motionEnabled: motion, documentID: chapter.id + String(pad.generation),
                                    openingText: chapter.text,
                                    openingCursor: pad.openingCursor,
                                    style: pad.style, topInset: 12,
                                    onEdit: { provider in
                                        chapter.touched(by: provider)
                                    },
                                    onCursor: { pad.noteCursor($0) })
                            .accessibilityLabel(lang("Chapter", "章节正文"))
                        ChapterStatus(pad:pad,document: chapter, countEnabled: pad.showCount)
                            .id(chapter.id).padding(.horizontal, margin).padding(.bottom, 12)
                    }
                    .frame(width: space.size.width, height: space.size.height)
                }
            } else {
                VStack(alignment: .leading, spacing: 14) {
                    Text(lang("Nothing here yet.", "这里还没有内容。"))
                        .font(UIType.row)
                        .foregroundStyle(theme.placeholder)
                    TextAction(lang("New chapter", "新建章节")) { pad.newChapter() }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(theme.canvas)
    }
}

/// The chapter's name, editable where it is read.
struct ChapterTitle: View {
    @Environment(\.padTheme) private var theme
    @Environment(\.interfaceLanguage) private var lang
    @ObservedObject var pad: Pad
    @State private var draft = ""
    @FocusState private var focused: Bool

    var body: some View {
        ZStack(alignment: .leading) {
            if draft.isEmpty {
                Text(pad.story.script == true ? lang("Scene title","场次标题") : lang("Name this chapter", "章节标题")).foregroundStyle(theme.placeholder)
            }
            TextField("", text: $draft)
                .textFieldStyle(.plain)
                .focused($focused)
                .onSubmit { commit() }
                .accessibilityLabel(pad.story.script == true ? lang("Scene title","场次标题") : lang("Name this chapter", "章节标题"))
        }
        .font(.system(size: 22, weight: .medium))
        .foregroundStyle(theme.strong)
        .onAppear { draft = pad.chapterName }
        .onChange(of: pad.chapterID) { _, _ in draft = pad.chapterName }
        .onChange(of: pad.chapterName) { _, name in if !focused { draft = name } }
        .onChange(of: focused) { _, now in if !now { commit() } }
    }

    private func commit() {
        guard let id = pad.chapterID else { return }
        let trimmed = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { draft = pad.chapterName; return }
        if trimmed != pad.chapterName { pad.renameChapter(id, to: trimmed) }
    }
}

private struct ChapterStatus: View {
    @Environment(\.interfaceLanguage) var lang
    @Environment(\.padTheme) var theme
    @Environment(\.motion) var motion
    let pad: Pad
    let document: Document
    let countEnabled: Bool
    @State private var revision = 0
    @State private var count = 0
    private enum Status { case idle, pending, saved, failed }
    @State private var status = Status.idle

    var body: some View {
        HStack {
            if countEnabled {
                Text(lang("\(count.formatted()) characters", "\(count.formatted()) 字"))
                    .monospacedDigit().help(lang("Excludes whitespace", "不计空格和换行"))
            }
            Spacer()
            Button { pad.saveEverything(confirm:true) } label: {
                HStack(spacing:5) {
                    switch status {
                    case .failed: Label(lang("Not saved","未保存"),systemImage:"exclamationmark.triangle").foregroundStyle(.red)
                    case .saved: Label(lang("Saved","已保存"),systemImage:"checkmark")
                    case .pending: Label(lang("Unsaved","待保存"),systemImage:"circle.fill")
                    case .idle: Image(systemName:"checkmark.circle")
                    }
                }.frame(minWidth:28,minHeight:18)
            }.buttonStyle(.plain).help(lang("Save now  ⌘S · Autosaves after a pause and every 5 seconds while writing","立即保存  ⌘S · 停笔后自动保存，连续写作时每 5 秒保存"))
        }
        .font(UIType.note).foregroundStyle(theme.secondary).frame(height: 18)
        .animation(motion ? .easeOut(duration: 0.12) : nil, value: status)
        .onReceive(document.didStartEditing) { status = .pending }
        .onReceive(document.saveFailed) { status = .failed }
        .onReceive(document.didSave) { revision += 1; status = .saved }
        .task(id: "\(revision)-\(countEnabled)") {
            if countEnabled {
                let snapshot = document.text
                let result: Int
                if snapshot.utf8.count < 16384 {
                    result = snapshot.reduce(into: 0) { if !$1.isWhitespace { $0 += 1 } }
                } else {
                    result = await Task.detached(priority: .utility) {
                    snapshot.reduce(into: 0) { if !$1.isWhitespace { $0 += 1 } }
                    }.value
                }
                guard !Task.isCancelled else { return }
                count = result
            }
            if status == .saved {
                try? await Task.sleep(for: .seconds(1))
                if !Task.isCancelled && status == .saved { status = .idle }
            }
        }
    }
}
