import SwiftUI

struct PlotoView: View {
    @Environment(\.interfaceLanguage) private var lang
    @Environment(\.padTheme) private var theme
    @ObservedObject var pad: Pad
    @State private var draft: PlanDraft?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("Ploto")
                        .font(.system(size: 27, weight: .medium))
                        .foregroundStyle(theme.strong)
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    TextAction(lang("New note", "新建笔记"), strong: true) { add() }
                }
                .padding(.bottom, 20)
                Rule()
                if pad.writingAids.plans.isEmpty {
                    Text(lang("No chapter notes yet.", "还没有章节笔记。"))
                        .font(UIType.row)
                        .foregroundStyle(theme.secondary)
                        .padding(.vertical, 17)
                }
                ForEach(pad.writingAids.plans.keys.sorted(), id: \.self) { chapter in
                    if let plan = pad.writingAids.plans[chapter] { noteRow(chapter, plan) }
                }
            }
            .padding(.horizontal, 30)
            .padding(.vertical, 25)
            .frame(maxWidth: 670)
            .frame(maxWidth: .infinity)
        }
        .sheet(item: $draft) { entry in
            ChapterNoteEditor(pad: pad, draft: entry)
                .environment(\.interfaceLanguage, lang)
                .environment(\.padTheme, theme)
        }
    }

    private func add() {
        let current = (pad.chapters.firstIndex(where: { $0.id == pad.chapterID }) ?? 0) + 1
        let first = (current...WritingAids.chapterLimit).first { pad.writingAids.plans[$0] == nil } ?? current
        draft = PlanDraft(chapter: String(first))
    }

    private func noteRow(_ chapter: Int, _ plan: ChapterPlan) -> some View {
        VStack(spacing: 0) {
            Button {
                draft = PlanDraft(chapter: String(chapter), original: chapter, plan: plan)
            } label: {
                HStack(alignment: .firstTextBaseline, spacing: 15) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(chapterTitle(chapter)).font(UIType.rowStrong).foregroundStyle(theme.primary)
                        if !plan.goal.isEmpty {
                            Text(plan.goal).font(UIType.row).foregroundStyle(theme.secondary)
                                .lineLimit(3).multilineTextAlignment(.leading)
                        }
                    }
                    Spacer(minLength: 0)
                    if plan.needsReview {
                        Text(lang("Needs review", "待复审")).font(UIType.note).foregroundStyle(theme.secondary)
                    }
                }
                .padding(.vertical, 13)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Rule()
        }
    }

    private func chapterTitle(_ chapter: Int) -> String {
        let label = lang("Chapter \(chapter)", "第 \(chapter) 章")
        guard pad.chapters.indices.contains(chapter - 1) else { return label }
        let name = pad.chapters[chapter - 1].name
        return name == "Chapter \(chapter)" ? label : "\(label) · \(name)"
    }
}

private struct PlanDraft: Identifiable {
    let id = UUID()
    var chapter: String
    var original: Int? = nil
    var plan = ChapterPlan()
}

private struct ChapterNoteEditor: View {
    @Environment(\.interfaceLanguage) private var lang
    @Environment(\.padTheme) private var theme
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var pad: Pad
    @State var draft: PlanDraft
    @State private var confirmingDelete = false

    private var chapter: Int? { Int(draft.chapter.trimmingCharacters(in: .whitespacesAndNewlines)) }
    private var duplicate: Bool {
        guard let chapter, chapter != draft.original else { return false }
        return pad.writingAids.plans[chapter] != nil
    }
    private var validChapter: Bool { chapter.map(WritingAids.allowsChapter) == true }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            AidHeading(title: lang("Chapter note", "章节笔记"))
            HStack {
                Text(lang("Chapter", "章节编号")).font(UIType.row).foregroundStyle(theme.secondary)
                TextField("", text: $draft.chapter)
                    .frame(width: 60)
                    .accessibilityLabel(lang("Chapter number", "章节编号"))
            }
            if duplicate || !validChapter {
                Text(duplicate ? lang("This chapter already has a note.", "这一章已有笔记。")
                     : lang("Enter a chapter number from 1 to 9,999.", "请输入 1 到 9999 之间的章节编号。"))
                    .font(UIType.note).foregroundStyle(theme.secondary)
            }
            TextEditor(text: $draft.plan.goal)
                .font(UIType.row)
                .foregroundStyle(theme.primary)
                .scrollContentBackground(.hidden)
                .frame(height: 120)
                .overlay { Rectangle().strokeBorder(theme.quietLine) }
                .accessibilityLabel(lang("Note", "笔记"))
            Toggle(lang("Needs review", "需要复审"), isOn: $draft.plan.needsReview).toggleStyle(.checkbox)
            if let problem = pad.problem { Text(problem).font(UIType.note).foregroundStyle(theme.secondary) }
            HStack {
                if draft.original != nil {
                    Button(lang("Delete", "删除"), role: .destructive) { confirmingDelete = true }
                }
                Spacer()
                Button(lang("Cancel", "取消")) { dismiss() }.keyboardShortcut(.cancelAction)
                Button(lang("Save", "保存")) { save() }
                    .disabled(!validChapter || duplicate || draft.plan.isEmpty)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(22)
        .frame(width: 390)
        .background(theme.canvas)
        .confirmationDialog(lang("Delete this note?", "删除这条笔记？"), isPresented: $confirmingDelete,
                            titleVisibility: .visible) {
            Button(lang("Delete", "删除"), role: .destructive) {
                if let original = draft.original, pad.editWritingAids({ $0.plans.removeValue(forKey: original) }) {
                    dismiss()
                }
            }
            Button(lang("Cancel", "取消"), role: .cancel) {}
        }
    }

    private func save() {
        guard let chapter, validChapter, !duplicate, !draft.plan.isEmpty else { return }
        let entry = draft
        if pad.editWritingAids({ aids in
            if let original = entry.original { aids.plans.removeValue(forKey: original) }
            aids.plans[chapter] = entry.plan
        }) { dismiss() }
    }
}
