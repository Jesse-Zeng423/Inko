import SwiftUI

struct RootView: View {
    @ObservedObject var pad: Pad

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: 26)
            HStack(spacing: 0) {
                BookSidebar(pad: pad).frame(width: 190)
                Rule(vertical: true)
                VStack(spacing: 0) {
                    ProblemLine(pad: pad)
                    switch pad.overlay {
                    case .none: EditorPane(pad: pad)
                    case .books: BooksOverlay(pad: pad)
                    case .text: TextOverlay(pad: pad)
                    case .writingAids: CharacterTree(pad: pad).id(pad.book?.id)
                    case .ploto: PlotoView(pad: pad).id(pad.book?.id)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(pad.theme.canvas)
        .tint(pad.theme.activeLine)
        .environment(\.padTheme, pad.theme)
        .environment(\.interfaceLanguage, pad.language)
        .environment(\.locale, Locale(identifier: pad.language.rawValue))
        .environment(\.colorScheme, pad.theme.isDark ? .dark : .light)
        .onExitCommand { pad.overlay = .none }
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
            Text(lang("Delete “\(name)”? This cannot be undone.", "删除「\(name)」？此操作无法撤销。"))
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

struct PaneHeading: View {
    @Environment(\.padTheme) private var theme
    let title: String
    var body: some View {
        Text(title)
            .font(UIType.heading)
            .tracking(UIType.headingTracking)
            .foregroundStyle(theme.secondary)
            .padding(.horizontal, 16)
            .padding(.top, 18)
            .padding(.bottom, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}
