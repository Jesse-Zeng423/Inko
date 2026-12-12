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

    var body: some View {
        HStack(spacing: 0) {
            personList.frame(width: 174)
            Rule(vertical: true)
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if let person = pad.people.first(where: { $0.id == pad.personID }),
                        let note = pad.personDocument
                    {
                        profile(person, note)
                        relationships(person)
                        Rule()
                        NameMemory(pad: pad, person: person).id(person.id)
                    } else {
                        Button(lang("Add a character", "添加人物")) { pad.newPerson() }
                    }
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
        .confirmationDialog(
            lang("Remove this link?", "删除这条记录？"),
            isPresented: Binding(
                get: { pendingRemoval != nil },
                set: { if !$0 { pendingRemoval = nil } }),
            titleVisibility: .visible, presenting: pendingRemoval
        ) { link in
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
                        ItemRow(
                            pad: pad, item: person, active: person.id == pad.personID,
                            namePrompt: lang("Character name", "人物名字"),
                            select: { pad.openPerson(person.id) },
                            rename: { pad.renamePerson(person.id, to: $0) },
                            remove: { pad.deletePerson(person.id) })
                    }
                }
                .padding(.top, 4)
            }
            Rule()
            VStack(alignment: .leading, spacing: 12) {
                Button(lang("Quick character", "人物速查")) {
                    if pad.flush() {
                        pad.cardID = pad.personID ?? pad.people.first?.id
                        pad.tool = .card
                    }
                }.help("⌘J")
                Button(pad.story.script == true ? lang("Organize scenes", "场次管理") : lang("Organize chapters", "章节管理")) {
                    if pad.flush() { pad.tool = .outline }
                }
                SplitButton(pad: pad)
            }.buttonStyle(InkoButton()).font(UIType.note).padding(16)
        }
        .padding(.top, 15)
    }

    private func profile(_ person: NamedItem, _ note: Document) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                if pad.showInitials {
                    Text(String(person.name.prefix(1))).font(.system(size: 17, weight: .medium))
                        .foregroundStyle(theme.activeLine).frame(width: 42, height: 42)
                        .background(theme.selected, in: Circle()).accessibilityHidden(true)
                }
                Text(person.name).font(.system(size: 22, weight: .medium)).foregroundStyle(theme.primary)
                Spacer(minLength: 12)
                TextAction(lang("Rename", "重命名")) { pad.renaming = person.id }
            }
            WritingView(
                documentID: note.id, openingText: note.text, style: pad.style, topInset: 8,
                sideInset: 0, onEdit: { note.touched(by: $0) }
            )
            .frame(height: 78)
            .padding(6)
            .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(theme.quietLine) }
            .accessibilityLabel(lang("Character notes", "人物资料"))
        }
    }

    private func relationships(_ person: NamedItem) -> some View {
        let links = pad.writingAids.links.filter { $0.kind == .relationship && $0.members.contains(person.id) }
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                AidHeading(title: lang("Relationships", "人物关系"))
                Spacer()
                IconAction(symbol: "plus", label: lang("Add relationship", "添加关系")) {
                    linkDraft = CastLink(kind: .relationship, name: "", members: [person.id])
                }.disabled(pad.people.count < 2)
            }
            ForEach(links) { link in
                if let other = pad.people.first(where: { link.members.contains($0.id) && $0.id != person.id }) {
                    HStack(spacing: 14) {
                        Button(pad.displayName(other)) { pad.openPerson(other.id) }.buttonStyle(InkoButton())
                        Text(link.name).foregroundStyle(theme.secondary)
                        Spacer()
                        Menu {
                            Button(lang("Edit", "编辑")) { linkDraft = link }
                            Button(lang("Delete", "删除"), role: .destructive) { pendingRemoval = link }
                        } label: {
                            Image(systemName: "ellipsis")
                        }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                    }.foregroundStyle(theme.primary)
                }
            }
        }
    }
}

private struct CastLinkEditor: View {
    @Environment(\.interfaceLanguage) var lang
    @Environment(\.dismiss) var dismiss
    @ObservedObject var pad: Pad
    @State var draft: CastLink
    var body: some View {
        let id = pad.personID ?? ""
        VStack(alignment: .leading, spacing: 14) {
            Text(pad.people.first { $0.id == id }?.name ?? "").font(.title2)
            Picker(
                lang("With", "关联人物"),
                selection: Binding(
                    get: { draft.members.first { $0 != id } ?? "" }, set: { draft.members = [id, $0] })
            ) {
                Text(lang("Choose a character", "选择人物")).tag("")
                ForEach(pad.people.filter { $0.id != id }) { Text(pad.displayName($0)).tag($0.id) }
            }
            TextField(lang("Relationship", "关系，如同事、姐妹"), text: $draft.name)
            HStack {
                Spacer()
                Button(lang("Cancel", "取消")) { dismiss() }.keyboardShortcut(.cancelAction)
                Button(lang("Save", "保存")) {
                    let value = draft
                    if pad.editWritingAids({ aids in
                        if let i = aids.links.firstIndex(where: { $0.id == value.id }) {
                            aids.links[i] = value
                        } else {
                            aids.links.append(value)
                        }
                    }) {
                        dismiss()
                    }
                }.disabled(draft.members.count != 2 || draft.name.trimmingCharacters(in: .whitespaces).isEmpty)
                    .keyboardShortcut(.defaultAction)
            }
        }.padding(22).frame(width: 340)
    }
}
