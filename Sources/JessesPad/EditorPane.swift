import SwiftUI

struct EditorPane: View {
    @Environment(\.padTheme) private var theme
    @Environment(\.interfaceLanguage) private var lang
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
                            .padding(.top, 30)
                            .padding(.bottom, 10)
                        Rule().padding(.horizontal, margin)
                        WritingView(documentID: chapter.id,
                                    openingText: chapter.text,
                                    openingCursor: pad.openingCursor,
                                    style: pad.style,
                                    onEdit: { provider in chapter.touched(by: provider) },
                                    onCursor: { pad.noteCursor($0) })
                            .accessibilityLabel(lang("Chapter", "章节正文"))
                    }
                    .frame(width: space.size.width, height: space.size.height)
                }
            } else if !pad.chaptersVisible {
                // With the chapter pane open, the same two lines are already there.
                VStack(alignment: .leading, spacing: 14) {
                    Text(lang("Nothing here yet.", "这里还没有内容。"))
                        .font(UIType.row)
                        .foregroundStyle(theme.placeholder)
                    TextAction(lang("New chapter", "新建章节")) { pad.newChapter() }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Color.clear.frame(maxWidth: .infinity, maxHeight: .infinity)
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
                Text(lang("Name this chapter", "章节标题")).foregroundStyle(theme.placeholder)
            }
            TextField("", text: $draft)
                .textFieldStyle(.plain)
                .focused($focused)
                .onSubmit { commit() }
                .accessibilityLabel(lang("Name this chapter", "章节标题"))
        }
        .font(.system(size: 15, weight: .medium))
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
