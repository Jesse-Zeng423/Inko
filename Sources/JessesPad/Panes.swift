import SwiftUI

/// One line in a list. It can be read, renamed in place, or asked about before deleting.
struct ItemRow: View {
    @Environment(\.padTheme) private var theme
    @Environment(\.interfaceLanguage) private var lang
    @ObservedObject var pad: Pad
    let item: NamedItem
    let active: Bool
    let namePrompt: String
    let select: () -> Void
    let rename: (String) -> Void
    let remove: () -> Void

    @State private var hovering = false

    var body: some View {
        Group {
            if pad.deleting == item.id {
                DeleteLine(name: item.name, confirm: remove) { pad.deleting = nil }
            } else if pad.renaming == item.id {
                NameField(name: item.name, placeholder: namePrompt,
                          commit: { rename($0) }, cancel: { pad.renaming = nil })
            } else {
                HStack(spacing: 8) {
                    Rectangle()
                        .fill(active ? theme.activeLine : Color.clear)
                        .frame(width: 2, height: 15)
                        .accessibilityHidden(true)
                    Text(item.name)
                        .font(active ? UIType.rowStrong : UIType.row)
                        .foregroundStyle(active ? theme.strong : (hovering ? theme.primary : theme.secondary))
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 6)
                .contentShape(Rectangle())
                .onHover { hovering = $0 }
                .onTapGesture(perform: select)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(active ? [.isButton, .isSelected] : .isButton)
            }
        }
        .padding(.horizontal, 14)
        .contextMenu {
            Button(lang("Rename", "重命名")) { pad.deleting = nil; pad.renaming = item.id }
            Button(lang("Delete", "删除")) { pad.renaming = nil; pad.deleting = item.id }
        }
    }
}

struct BookSidebar: View {
    @Environment(\.padTheme) private var theme
    @Environment(\.interfaceLanguage) private var lang
    @ObservedObject var pad: Pad

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            destination(pad.book?.name ?? lang("Books", "书架"), icon: "chevron.down",
                        selected: pad.overlay == .books, label: lang("Books", "书架")) {
                pad.overlay = pad.overlay == .books ? .none : .books
            }
            .padding(.bottom, 13)
            Rule()

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 2) {
                        destination(lang("Chapters", "章节"), icon: pad.chaptersVisible ? "chevron.down" : "chevron.right",
                                    selected: false) {
                            if pad.overlay != .none {
                                pad.chaptersVisible = true
                                pad.overlay = .none
                            } else {
                                pad.chaptersVisible.toggle()
                            }
                            pad.rememberNow()
                        }
                        IconAction(symbol: "plus", label: lang("New chapter", "新建章节")) {
                            pad.overlay = .none
                            pad.chaptersVisible = true
                            pad.newChapter()
                        }
                    }
                    .padding(.top, 9)
                    if pad.chaptersVisible {
                        ForEach(pad.chapters) { item in
                            ItemRow(pad: pad, item: item, active: item.id == pad.chapterID && pad.overlay == .none,
                                    namePrompt: lang("Name this chapter", "章节标题"),
                                    select: {
                                        if pad.chapterID != item.id { pad.selectChapter(item.id) }
                                        pad.overlay = .none
                                    },
                                    rename: { pad.renameChapter(item.id, to: $0) },
                                    remove: { pad.deleteChapter(item.id) })
                        }
                    }
                    if !pad.lightweightMode {
                        Rule().padding(.top, 14).padding(.bottom, 12)
                        Text("Inko")
                            .font(UIType.heading)
                            .foregroundStyle(theme.secondary)
                            .accessibilityAddTraits(.isHeader)
                            .padding(.horizontal, 10)
                            .padding(.bottom, 5)
                        destination(lang("Character tree", "人物树"), icon: "person.2",
                                    selected: pad.overlay == .writingAids) { pad.showCharacters() }
                        destination("Ploto", icon: "note.text", selected: pad.overlay == .ploto) {
                            pad.overlay = .ploto
                        }
                    }
                }
            }
            Rule()
            destination(lang("Settings", "设置"), icon: "gearshape", selected: pad.overlay == .text) {
                pad.overlay = .text
            }
            .padding(.top, 7)
        }
        .padding(.horizontal, 11)
        .padding(.top, 4)
        .padding(.bottom, 10)
        .background(theme.canvas)
    }

    private func destination(_ title: String, icon: String, selected: Bool, label: String? = nil,
                             perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 11))
                    .frame(width: 17)
                    .accessibilityHidden(true)
                Text(title).font(selected ? UIType.rowStrong : UIType.row).lineLimit(1)
                Spacer(minLength: 0)
            }
            .foregroundStyle(selected ? theme.strong : theme.secondary)
            .padding(.horizontal, 8)
            .frame(height: 32)
            .background(selected ? theme.quietLine : Color.clear, in: RoundedRectangle(cornerRadius: 4))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label ?? title)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }
}
