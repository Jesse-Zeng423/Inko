import AppKit
import SwiftUI

struct BooksOverlay: View {
    @Environment(\.padTheme) private var theme
    @Environment(\.interfaceLanguage) private var lang
    @ObservedObject var pad: Pad

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                PaneHeading(title: lang("BOOKS", "书架"))
                Rule()
                ForEach(pad.books) { item in
                    ItemRow(pad: pad, item: item, active: item.id == pad.book?.id,
                            namePrompt: lang("Name this book", "书名"),
                            select: { pad.openBook(item.id) },
                            rename: { pad.renameBook(item.id, to: $0) },
                            remove: { pad.deleteBook(item.id) })
                    Rule()
                }
                TextAction(lang("New book", "新建书籍")) { pad.newBook() }
                    .padding(.horizontal, 14)
                    .padding(.top, 14)
            }
            .frame(maxWidth: 420, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .scrollContentBackground(.hidden)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.canvas)
    }
}

struct TextOverlay: View {
    @Environment(\.padTheme) private var theme
    @Environment(\.interfaceLanguage) private var lang
    @ObservedObject var pad: Pad
    @State private var showsAidsHelp = false

    var body: some View {
        GeometryReader { available in
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Text(lang("Settings", "设置"))
                        .font(.system(size: 28, weight: .medium))
                        .foregroundStyle(theme.strong)
                        .accessibilityAddTraits(.isHeader)
                    if available.size.width >= 770 {
                        HStack(alignment: .top, spacing: 28) {
                            VStack(alignment: .leading, spacing: 23) {
                                typography
                                appearance
                                interface
                            }
                            .frame(width: 392)
                            specimen
                        }
                    } else {
                        typography
                        specimen
                        appearance
                        interface
                    }
                }
                .padding(.horizontal, 25)
                .padding(.vertical, 25)
                .frame(maxWidth: 900)
                .frame(maxWidth: .infinity)
            }
        }
        .background(theme.canvas)
    }

    private var typography: some View {
        VStack(alignment: .leading, spacing: 4) {
            sectionTitle(lang("Typography", "排版"))
            row(lang("Typeface", "字体")) {
                choices(WritingFont.allCases, selected: $pad.style.font, label: {
                    $0 == .sans ? lang("Source Han Sans", "思源黑体") : lang("Source Han Serif", "思源宋体")
                })
            }
            row(lang("Size", "字号")) { sizeControl }
            row(lang("Line spacing", "行距")) { spacingControl }
        }
    }

    private var appearance: some View {
        VStack(alignment: .leading, spacing: 4) {
            sectionTitle(lang("Appearance", "外观"))
            row(lang("Theme", "主题")) { themePicker }
        }
    }

    private var interface: some View {
        VStack(alignment: .leading, spacing: 4) {
            sectionTitle(lang("Interface", "界面"))
            row(lang("Language", "语言")) {
                choices(InterfaceLanguage.allCases, selected: $pad.language, label: { $0.label },
                        accessibility: { $0.name })
            }
            row(lang("Lightweight mode", "轻量模式")) {
                HStack(spacing: 1) { lightweightControl; aidsHelp }
            }
        }
    }

    private var specimen: some View {
        VStack(alignment: .leading, spacing: 13) {
            sectionTitle(lang("Preview", "预览"))
            Rule()
            WritingSpecimen(style: pad.style, theme: theme)
                .frame(maxWidth: 545, alignment: .leading)
                .accessibilityIdentifier("typographyPreview")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 15, weight: .medium))
            .foregroundStyle(theme.strong)
            .accessibilityAddTraits(.isHeader)
    }

    private func row<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 0) {
            Rule()
            HStack(spacing: 0) {
                Text(title)
                    .font(UIType.row)
                    .foregroundStyle(theme.secondary)
                    .frame(width: 100, alignment: .leading)
                content()
                Spacer(minLength: 0)
            }
            .frame(minHeight: 49)
        }
    }

    private var lightweightControl: some View {
        Toggle(isOn: $pad.lightweightMode) {
            Text(lang("Hide writing aids", "隐藏写作辅助功能"))
                .font(UIType.row)
                .foregroundStyle(theme.primary)
        }
        .toggleStyle(.checkbox)
        .padding(.leading, 2)
        .accessibilityHint(lang("Saved notes and plans stay with the book.", "已保存的笔记和规划仍保留在书中。"))
    }

    private var aidsHelp: some View {
        IconAction(symbol: "questionmark.circle", label: lang("About writing aids", "写作辅助功能说明")) {
            showsAidsHelp.toggle()
        }
        .popover(isPresented: $showsAidsHelp, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 9) {
                Text(lang("Writing aids", "写作辅助功能")).font(.headline)
                Text(lang("Inko contains the character tree and Ploto. Keep character notes, relationships and groups in the tree. In Ploto, jot down what should happen in a chapter and mark it for review. Lightweight mode hides Inko in the sidebar. Your book keeps its notes.",
                          "Inko 包括人物树和 Ploto。人物树用来记人物资料、建立关系和分组；Ploto 用来记下每章的打算、情节和复审事项。轻量模式会隐藏侧栏里的 Inko 分组，笔记仍保存在书里。"))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(16)
            .frame(width: 320, alignment: .leading)
        }
    }

    private var sizeControl: some View {
        HStack(spacing: 8) {
            NumericSetting(value: pad.style.fontSize, limits: WritingStyle.sizeRange,
                           label: lang("Font size", "字号"), unit: lang("pt", "磅"), change: pad.setFontSize)
            TextAction(lang("Reset", "恢复默认"), accessibility: lang("Reset font size", "恢复默认字号")) {
                pad.resetFontSize()
            }
            .disabled(pad.style.fontSize == Int(WritingSize.defaultSize.points))
            .opacity(pad.style.fontSize == Int(WritingSize.defaultSize.points) ? 0.45 : 1)
        }
    }

    private var spacingControl: some View {
        VStack(alignment: .leading, spacing: 2) {
            NumericSetting(value: pad.style.lineSpacingPercent, limits: WritingStyle.lineSpacingRange,
                           label: lang("Line spacing percent", "行距百分比"), unit: "%", change: pad.setLineSpacing)
            HStack(spacing: 15) {
                ForEach(WritingLineSpace.allCases, id: \.self) { preset in
                    let label = preset == .tight ? lang("Tight", "紧凑")
                        : preset == .calm ? lang("Calm", "适中") : lang("Open", "宽松")
                    let selected = pad.style.lineSpacingPercent == Int((preset.multiple * 100).rounded())
                    TextAction(label, strong: selected) { pad.selectLineSpacing(preset) }
                        .accessibilityAddTraits(selected ? [.isSelected] : [])
                }
            }
        }
        .padding(.vertical, 6)
    }

    private var themePicker: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6, alignment: .leading), count: 3),
                  alignment: .leading, spacing: 5) {
            ForEach(PadTheme.allCases, id: \.self) { option in
                Button { pad.theme = option } label: {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(option.canvas)
                            .overlay { Circle().strokeBorder(option.activeLine, lineWidth: 1) }
                            .frame(width: 13, height: 13)
                            .accessibilityHidden(true)
                        Text(option.name(lang))
                            .font(UIType.note)
                            .foregroundStyle(option == theme ? theme.strong : theme.secondary)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 5)
                    .frame(height: 31)
                    .overlay(alignment: .bottom) { if option == theme { Rule(strong: true) } }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(option.name(lang))
                .accessibilityAddTraits(option == theme ? [.isSelected] : [])
            }
        }
        .frame(maxWidth: 425)
        .padding(.vertical, 8)
    }

    private func choices<Value: Hashable>(_ values: [Value], selected: Binding<Value>,
                                         label: @escaping (Value) -> String,
                                         accessibility: ((Value) -> String)? = nil) -> some View {
        HStack(spacing: 13) {
            ForEach(values, id: \.self) { value in
                let current = selected.wrappedValue == value
                Button { selected.wrappedValue = value } label: {
                    Text(label(value))
                        .font(UIType.control)
                        .foregroundStyle(current ? theme.strong : theme.secondary)
                        .frame(height: 34)
                        .overlay(alignment: .bottom) {
                            if current { Rule() }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(accessibility?(value) ?? label(value))
                .accessibilityAddTraits(current ? [.isSelected] : [])
            }
        }
    }
}

private struct NumericSetting: View {
    @Environment(\.padTheme) private var theme
    @Environment(\.interfaceLanguage) private var lang
    let value: Int
    let limits: ClosedRange<Int>
    let label: String
    let unit: String
    let change: (Int) -> Void
    @State private var draft = ""
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 6) {
            adjust("−", to: value - 1, name: lang("Decrease", "减小"))
            TextField("", text: $draft)
                .textFieldStyle(.plain)
                .font(UIType.control.monospacedDigit())
                .multilineTextAlignment(.trailing)
                .foregroundStyle(theme.primary)
                .frame(width: 30)
                .padding(.vertical, 4)
                .overlay(alignment: .bottom) { Rule() }
                .focused($focused)
                .accessibilityLabel(label)
                .accessibilityHint(lang("Enter a value from \(limits.lowerBound) to \(limits.upperBound).",
                                        "请输入 \(limits.lowerBound) 到 \(limits.upperBound) 之间的值。"))
                .onAppear { draft = String(value) }
                .onChange(of: value) { _, next in draft = String(next) }
                .onChange(of: focused) { _, active in if !active { commit() } }
                .onSubmit { commit() }
            Text(unit).font(UIType.note).foregroundStyle(theme.secondary).accessibilityHidden(true)
            adjust("+", to: value + 1, name: lang("Increase", "增大"))
        }
    }

    private func commit() {
        let requested = Int(draft.trimmingCharacters(in: .whitespacesAndNewlines)) ?? value
        let result = min(limits.upperBound, max(limits.lowerBound, requested))
        draft = String(result)
        change(result)
    }

    private func adjust(_ symbol: String, to target: Int, name: String) -> some View {
        Button { change(target) } label: {
            Text(symbol).font(.system(size: 16))
                .foregroundStyle(limits.contains(target) ? theme.primary : theme.placeholder)
                .frame(width: 24, height: 26)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!limits.contains(target))
        .accessibilityLabel("\(name) \(label)")
    }
}

/// A read-only TextKit specimen with the same paragraph attributes as the editor.
private struct WritingSpecimen: NSViewRepresentable {
    let style: WritingStyle
    let theme: PadTheme

    func makeNSView(context: Context) -> NSTextView {
        let view = NSTextView(usingTextLayoutManager: false)
        view.isEditable = false
        view.isSelectable = false
        view.drawsBackground = false
        view.textContainerInset = .zero
        view.textContainer?.lineFragmentPadding = 0
        view.textContainer?.widthTracksTextView = false
        view.setAccessibilityLabel(WritingStyle.previewText)
        return view
    }

    func updateNSView(_ view: NSTextView, context: Context) {
        let sample = NSAttributedString(string: WritingStyle.previewText, attributes: style.attributes(for: theme))
        if view.textStorage?.isEqual(to: sample) != true {
            view.textStorage?.setAttributedString(sample)
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView view: NSTextView, context: Context) -> CGSize? {
        guard let width = proposal.width, width.isFinite, width > 0,
              let container = view.textContainer, let layout = view.layoutManager else { return nil }
        container.containerSize = NSSize(width: width, height: .greatestFiniteMagnitude)
        layout.ensureLayout(for: container)
        return CGSize(width: width, height: ceil(layout.usedRect(for: container).height))
    }
}
