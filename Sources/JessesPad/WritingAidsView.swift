import SwiftUI

struct AidHeading: View {
    @Environment(\.padTheme) private var theme
    let title: String

    var body: some View {
        Text(title)
            .font(.system(size: 15, weight: .medium))
            .foregroundStyle(theme.strong)
            .accessibilityAddTraits(.isHeader)
    }
}

struct CharacterTree: View {
    @Environment(\.interfaceLanguage) private var lang
    @Environment(\.padTheme) private var theme
    @ObservedObject var pad: Pad
    @State private var linkDraft: CastLink?
    @State private var pendingRemoval: CastLink?

    private var orderedLinks: [CastLink] {
        pad.writingAids.links.sorted { first, second in
            if first.kind != second.kind { return first.kind == .relationship }
            return first.name.localizedStandardCompare(second.name) == .orderedAscending
        }
    }

    var body: some View {
        HStack(spacing: 0) {
            personList.frame(width: 196)
            Rule(vertical: true)
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if let person = pad.people.first(where: { $0.id == pad.personID }),
                       let note = pad.personDocument {
                        profile(person, note)
                        Rule()
                    }
                    linkSection(.relationship, title: lang("Relationships", "人物关系"))
                    Rule()
                    linkSection(.group, title: lang("Groups", "团体"))
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .sheet(item: $linkDraft) { draft in
            CastLinkEditor(pad: pad, draft: draft)
                .environment(\.padTheme, theme)
                .environment(\.interfaceLanguage, lang)
        }
        .confirmationDialog(lang("Remove this link?", "删除这条记录？"),
                            isPresented: Binding(get: { pendingRemoval != nil },
                                                 set: { if !$0 { pendingRemoval = nil } }),
                            titleVisibility: .visible, presenting: pendingRemoval) { link in
            Button(lang("Delete", "删除"), role: .destructive) {
                pad.editWritingAids { $0.links.removeAll { $0.id == link.id } }
            }
            Button(lang("Cancel", "取消"), role: .cancel) {}
        }
    }

    private var personList: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                AidHeading(title: lang("Characters", "人物"))
                Spacer(minLength: 4)
                IconAction(symbol: "plus", label: lang("Add character", "新建人物")) { pad.newPerson() }
            }
            .padding(.leading, 16)
            .padding(.trailing, 10)
            ScrollView {
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(pad.people) { person in
                        ItemRow(pad: pad, item: person, active: person.id == pad.personID,
                                namePrompt: lang("Character name", "人物名字"),
                                select: { pad.openPerson(person.id) },
                                rename: { pad.renamePerson(person.id, to: $0) },
                                remove: { pad.deletePerson(person.id) })
                    }
                }
                .padding(.top, 4)
            }
        }
        .padding(.top, 15)
    }

    private func profile(_ person: NamedItem, _ note: Document) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                AidHeading(title: person.name)
                Spacer(minLength: 12)
                TextAction(lang("Rename", "重命名")) { pad.renaming = person.id }
            }
            Text(lang("Character notes", "人物资料"))
                .font(UIType.note)
                .foregroundStyle(theme.secondary)
            Rule()
            WritingView(documentID: note.id, openingText: note.text, style: pad.style, topInset: 8,
                        sideInset: 0, onEdit: { note.touched(by: $0) })
                .frame(height: 135)
                .accessibilityLabel(lang("Character notes", "人物资料"))
        }
    }

    private func linkSection(_ kind: CastLink.Kind, title: String) -> some View {
        let links = orderedLinks.filter { $0.kind == kind }
        let isGroup = kind == .group
        let add = isGroup ? lang("New group", "新建团体") : lang("New relationship", "新建关系")
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                AidHeading(title: title)
                Spacer()
                TextAction(add, strong: true) {
                    linkDraft = CastLink(kind: kind, name: "", members: [])
                }
                .disabled(pad.people.count < 2)
            }
            if links.isEmpty {
                Text(pad.people.count < 2 ? lang("Add at least two characters first.", "先创建至少两个人物。")
                     : isGroup ? lang("No groups yet.", "还没有团体。")
                     : lang("No relationships yet.", "还没有人物关系。"))
                    .font(UIType.note)
                    .foregroundStyle(theme.secondary)
            }
            ForEach(links) { link in
                VStack(alignment: .leading, spacing: 9) {
                    HStack {
                        Text(link.name).font(UIType.rowStrong).foregroundStyle(theme.primary)
                        Spacer()
                        Menu {
                            Button(lang("Edit", "编辑")) { linkDraft = link }
                            Button(lang("Delete", "删除"), role: .destructive) { pendingRemoval = link }
                        } label: { Image(systemName: "ellipsis").foregroundStyle(theme.secondary) }
                        .menuStyle(.borderlessButton)
                        .fixedSize()
                        .accessibilityLabel(lang("Actions for \(link.name)", "「\(link.name)」的操作"))
                    }
                    if isGroup {
                        ForEach(memberNames(link)) { member in
                            HStack(spacing: 7) {
                                Image(systemName: "arrow.turn.down.right")
                                    .font(.system(size: 9))
                                    .foregroundStyle(theme.secondary)
                                    .accessibilityHidden(true)
                                memberButton(member)
                            }
                            .padding(.leading, 8)
                        }
                    } else {
                        HStack(spacing: 9) {
                            ForEach(Array(memberNames(link).enumerated()), id: \.element.id) { index, member in
                                if index > 0 { Rule().frame(width: 18) }
                                memberButton(member)
                            }
                        }
                    }
                    Rule()
                }
            }
        }
    }

    private func memberNames(_ link: CastLink) -> [NamedItem] {
        link.members.compactMap { id in pad.people.first { $0.id == id } }
    }

    private func memberButton(_ member: NamedItem) -> some View {
        TextAction(member.name, strong: member.id == pad.personID) { pad.openPerson(member.id) }
    }
}

private struct CastLinkEditor: View {
    @Environment(\.interfaceLanguage) private var lang
    @Environment(\.padTheme) private var theme
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var pad: Pad
    @State var draft: CastLink

    private var isGroup: Bool { draft.kind == .group }
    private var name: String { draft.name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var canSave: Bool { !name.isEmpty && (isGroup ? draft.members.count >= 2 : draft.members.count == 2) }

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            AidHeading(title: isGroup ? lang("Group", "团体") : lang("Relationship", "人物关系"))
            TextField(isGroup ? lang("Group name", "团体名称") : lang("Relationship name", "关系名称"), text: $draft.name)
            Text(isGroup ? lang("Choose at least two characters.", "选择至少两个人物。")
                 : lang("Choose two characters.", "选择两个人物。"))
                .font(UIType.note).foregroundStyle(theme.secondary)
            ScrollView {
                VStack(alignment: .leading, spacing: 9) {
                    ForEach(pad.people) { person in
                        Toggle(person.name, isOn: Binding(
                            get: { draft.members.contains(person.id) },
                            set: { checked in
                                if checked { draft.members.append(person.id) }
                                else { draft.members.removeAll { $0 == person.id } }
                            }))
                        .toggleStyle(.checkbox)
                        .disabled(!isGroup && draft.members.count == 2 && !draft.members.contains(person.id))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(height: 150)
            if let problem = pad.problem {
                Text(problem).font(UIType.note).foregroundStyle(theme.secondary)
            }
            HStack {
                Spacer()
                Button(lang("Cancel", "取消")) { dismiss() }.keyboardShortcut(.cancelAction)
                Button(lang("Save", "保存")) {
                    var link = draft
                    link.name = name
                    if pad.editWritingAids({ aids in
                        if let index = aids.links.firstIndex(where: { $0.id == link.id }) { aids.links[index] = link }
                        else { aids.links.append(link) }
                    }) { dismiss() }
                }
                .disabled(!canSave)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 380)
        .background(theme.canvas)
    }
}
