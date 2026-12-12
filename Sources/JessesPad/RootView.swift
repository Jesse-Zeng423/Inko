import SwiftUI
import UniformTypeIdentifiers

struct RootView: View {
    @ObservedObject var pad: Pad

    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var initialWidth: Double?
    private var motion: Bool { pad.animations && !reduced }
    private var hidden: Bool { pad.focusMode && pad.overlay == .none }

    var body: some View {
        GeometryReader { geo in
            let limit = min(300, max(184, geo.size.width - 510))
            let width = min(limit, pad.sidebarWidth)
            HStack(spacing: 0) {
                BookSidebar(pad: pad)
                    .frame(width: width)
                    .frame(width: hidden ? 0 : width, alignment: .leading)
                    .clipped().accessibilityHidden(hidden)
                    .overlay(alignment: .trailing) {
                        if !hidden {
                            Color.clear.frame(width: 6).contentShape(Rectangle())
                                .onHover { if $0 { NSCursor.resizeLeftRight.push() } else { NSCursor.pop() } }
                                .gesture(DragGesture(coordinateSpace: .global).onChanged { drag in
                                    if initialWidth == nil { initialWidth = width }
                                    pad.sidebarWidth = min(limit, max(184, (initialWidth ?? width) + drag.translation.width))
                                }.onEnded { _ in initialWidth = nil })
                        }
                    }
                VStack(spacing: 0) {
                    HStack {
                        if hidden { Spacer().frame(width: 72) }
                        if pad.overlay != .none {
                            IconAction(symbol: "chevron.left", label: pad.language("Back to writing", "返回写作") + "  Esc") {
                                pad.overlay = .none
                            }
                        }
                        if pad.overlay == .none && !hidden {
                            ModePicker(pad:pad)
                        }
                        if hidden {
                            IconAction(symbol: "sidebar.left", label: pad.language("Show sidebar", "显示侧栏") + "  ⌃⌘S") {
                                pad.focusMode = false
                            }
                        }
                        Spacer()
                    }.padding(.horizontal, 14).frame(height: 38)
                    ProblemLine(pad: pad)
                    if pad.recovery {
                        Button(pad.language("Review unsaved draft","查看上次未保存的草稿")) { pad.tool = .history }
                    }
                    if let id = pad.lastRemoved {
                        Button(pad.language("Undo removal","撤销移除")) { pad.restore(id) }
                            .task(id:id) {
                                try? await Task.sleep(for:.seconds(5))
                                if !Task.isCancelled && pad.lastRemoved == id { pad.lastRemoved = nil }
                            }
                    }
                    ZStack {
                        if !pad.welcome {
                            HStack(spacing:0) {
                                EditorPane(pad: pad)
                                if pad.pinned && !pad.lightweightMode && !hidden {
                                    QuickCard(pad:pad).padding(18).frame(width:226).frame(maxHeight:.infinity,alignment:.topLeading).background(pad.theme.rail)
                                }
                            }
                                .opacity(pad.overlay == .none ? 1 : 0)
                                .allowsHitTesting(pad.overlay == .none)
                                .accessibilityHidden(pad.overlay != .none)
                        }
                        Group {
                            switch pad.overlay {
                            case .none: EmptyView()
                            case .books: BooksOverlay(pad: pad)
                            case .text: TextOverlay(pad: pad)
                            case .writingAids: CharacterTree(pad: pad).id(pad.book?.id)
                            }
                        }
                        .transition(.opacity.combined(with: .offset(y: motion ? 5 : 0)))
                    }
                    .animation(motion ? .easeOut(duration: 0.18) : nil, value: pad.overlay)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .animation(motion ? .easeInOut(duration: 0.24) : nil, value: hidden)
        }
        .background(pad.theme.canvas)
        .sheet(isPresented: $pad.welcome, onDismiss: {
            if pad.overlay == .none { (NSApp.delegate as? PadDelegate)?.focusWriting() }
        }) { Welcome(pad: pad) }
        .sheet(item:$pad.tool,onDismiss:{ (NSApp.delegate as? PadDelegate)?.focusWriting() }) { tool in
            ToolsView(pad:pad,page:tool)
        }
        .tint(pad.theme.activeLine)
        .environment(\.padTheme, pad.theme)
        .environment(\.motion, motion)
        .environment(\.interfaceLanguage, pad.language)
        .environment(\.locale, Locale(identifier: pad.language.rawValue))
        .environment(\.colorScheme, pad.theme.isDark ? .dark : .light)
        .animation(motion ? .easeInOut(duration: 0.25) : nil, value: pad.theme)
        .onExitCommand {
            if pad.overlay == .none { pad.focusMode = false } else { pad.overlay = .none }
        }
    }
}

/// Renaming happens in place: a line of text turns into a line you can type into.
struct NameField: View {
    @Environment(\.padTheme) private var theme
    let placeholder: String
    @State private var draft: String
    private let commit: (String) -> Void
    private let cancel: () -> Void
    @FocusState private var focused: Bool
    @State private var abandoned = false

    init(name: String, placeholder: String, commit: @escaping (String) -> Void, cancel: @escaping () -> Void) {
        _draft = State(initialValue: name)
        self.placeholder = placeholder
        self.commit = commit
        self.cancel = cancel
    }

    var body: some View {
        ZStack(alignment: .leading) {
            if draft.isEmpty {
                Text(placeholder).foregroundStyle(theme.placeholder)
            }
            TextField("", text: $draft)
                .textFieldStyle(.plain)
                .focused($focused)
                .onSubmit { commit(draft) }
                .accessibilityLabel(placeholder)
        }
        .font(UIType.row)
        .foregroundStyle(theme.strong)
        .onAppear { focused = true }
        .onChange(of: focused) { _, now in if !now && !abandoned { commit(draft) } }
        .onExitCommand { abandoned = true; cancel() }
    }
}

/// Errors are one short line of text with one thing to do about them.
struct ProblemLine: View {
    @Environment(\.padTheme) private var theme
    @Environment(\.interfaceLanguage) private var lang
    @ObservedObject var pad: Pad

    var body: some View {
        if let problem = pad.problem {
            VStack(spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 16) {
                    Text(problem)
                        .font(UIType.note)
                        .foregroundStyle(theme.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    TextAction(lang("Try again", "重试"), strong: true) { pad.tryAgain() }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 10)
                Rule()
            }
        }
    }
}

/// A short confirmation, in place, naming what is about to go.
struct DeleteLine: View {
    @Environment(\.padTheme) private var theme
    @Environment(\.interfaceLanguage) private var lang
    let name: String
    let confirm: () -> Void
    let keep: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(lang("Delete “\(name)”?", "删除「\(name)」？"))
                .font(UIType.note)
                .foregroundStyle(theme.primary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 18) {
                TextAction(lang("Delete", "删除"), strong: true, action: confirm)
                TextAction(lang("Keep", "保留"), action: keep)
            }
        }
        .padding(.vertical, 8)
    }
}

private struct Welcome: View {
    @ObservedObject var pad: Pad
    @State private var failed = false
    var body: some View {
        let lang = pad.language
        VStack(spacing: 18) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 90, height: 90)
            if failed { Text(lang("Choose a UTF-8 Markdown file.", "请选择 UTF-8 编码的 Markdown 文件。")) }
            Button(lang("Create your first book", "创建第一本书")) {
                pad.welcome = false
                pad.overlay = .books
                pad.renaming = pad.book?.id
            }.keyboardShortcut(.defaultAction)
            Button(lang("Open a Markdown copy…", "打开已有 Markdown 副本…")) {
                let panel = NSOpenPanel()
                panel.allowedContentTypes = ["md", "markdown"].compactMap { UTType(filenameExtension: $0) }
                guard panel.runModal() == .OK, let url = panel.url else { return }
                guard let text = try? String(contentsOf: url, encoding: .utf8),
                      let chapter = pad.chapterDocument, chapter.text.isEmpty else {
                    failed = true
                    return
                }
                chapter.touched { text }
                guard chapter.save() else { pad.welcome = false; return }
                pad.renameChapter(chapter.id, to: url.deletingPathExtension().lastPathComponent)
                pad.selectChapter(chapter.id)
                pad.welcome = false
            }
        }.padding(38).frame(minWidth: 360)
    }
}
