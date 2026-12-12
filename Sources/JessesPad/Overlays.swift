import AppKit
import SwiftUI

struct BooksOverlay: View {
    @ObservedObject var pad: Pad
    @State private var revision = 0
    @State private var grid = true
    @State private var editing: BookFile?
    @State private var bin = false
    private var lang: InterfaceLanguage { pad.language }
    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:22) {
                HStack {
                    Text(lang("Books","书架")).font(.system(size:24,weight:.medium))
                    Spacer()
                    IconAction(symbol:grid ? "list.bullet" : "square.grid.2x2",label:lang("Change view","切换视图")) { grid.toggle() }
                    IconAction(symbol:"trash",label:lang("Recently deleted","回收站")) { bin.toggle() }
                    IconAction(symbol:"plus",label:lang("New book","新建书籍")) { bin = false; pad.newBook() }
                }
                if bin {
                    Text(lang("Recently deleted","回收站")).font(.headline)
                    ForEach(pad.store.files(pad.store.root.appendingPathComponent("DeletedBooks")),id:\.self) { url in
                        if let book = try? JSONDecoder().decode(BookFile.self,from: Data(contentsOf:url.appendingPathComponent("book.json"))) {
                            HStack {
                                Text(book.name)
                                Spacer()
                                Button(lang("Restore","恢复")) { pad.restoreBook(book) }
                            }
                        }
                    }
                } else {
                    LazyVGrid(columns:grid ? [GridItem(.adaptive(minimum:138,maximum:164),spacing:24)] : [GridItem(.flexible())],
                              alignment:.leading,spacing:grid ? 24 : 22) {
                        ForEach(pad.books) { item in
                            if pad.renaming == item.id || pad.deleting == item.id {
                                ItemRow(pad:pad,item:item,active:false,namePrompt:lang("Title","书名"),select:{},
                                    rename:{ pad.renameBook(item.id,to:$0) },remove:{pad.deleteBook(item.id)})
                            } else {
                                ShelfItem(pad:pad,item:item,grid:grid,edit:{ editing = $0 }).id(revision.description + item.id)
                            }
                        }
                    }
                }
            }.padding(30).frame(maxWidth:grid ? 1160 : 960,alignment:.leading).frame(maxWidth:.infinity)
        }.foregroundStyle(pad.theme.primary)
        .sheet(item:$editing,onDismiss:{revision += 1}) { book in
            CoverForm(pad:pad,book:book)
        }
    }
}

extension BookFile: Identifiable {}
// The ring and beak reproduce the final "o" on the original Inko icon.
struct InkoBird: Shape {
    func path(in rect:CGRect) -> Path {
        var path = Path()
        path.addEllipse(in:CGRect(x:13,y:19,width:20,height:20))
        path.move(to:CGPoint(x:22,y:7))
        path.addCurve(to:CGPoint(x:42,y:5),control1:CGPoint(x:26,y:-2),control2:CGPoint(x:38,y:-2))
        path.addQuadCurve(to:CGPoint(x:47,y:9),control:CGPoint(x:46,y:6))
        path.addQuadCurve(to:CGPoint(x:40,y:15),control:CGPoint(x:38,y:8))
        path.addCurve(to:CGPoint(x:45,y:29),control1:CGPoint(x:43,y:19),control2:CGPoint(x:45,y:24))
        path.addCurve(to:CGPoint(x:23,y:51),control1:CGPoint(x:45,y:41),control2:CGPoint(x:35,y:51))
        path.addCurve(to:CGPoint(x:1,y:29),control1:CGPoint(x:11,y:51),control2:CGPoint(x:1,y:41))
        path.addCurve(to:CGPoint(x:22,y:7),control1:CGPoint(x:1,y:17),control2:CGPoint(x:10,y:7))
        path.closeSubpath()
        return path.applying(CGAffineTransform(a:rect.width/48,b:0,c:0,d:rect.height/52,tx:rect.minX,ty:rect.minY))
    }
}

private extension PadTheme {
    var jackets:[Color] {
        let base = accentNS.usingColorSpace(.sRGB) ?? accentNS
        let pigments:[NSColor] = [accentNS, .init(srgbRed:0.65,green:0.33,blue:0.24,alpha:1),
            .init(srgbRed:0.20,green:0.30,blue:0.46,alpha:1),.init(srgbRed:0.54,green:0.33,blue:0.48,alpha:1),
            .init(srgbRed:0.73,green:0.52,blue:0.27,alpha:1),primaryNS]
        return pigments.enumerated().map { index,pigment in
            let tint = base.blended(withFraction:index == 5 ? 0.88 : 0.64,of:pigment) ?? base
            return Color(nsColor: tint.blended(withFraction:isDark ? 0.54 : 0.17,of:isDark ? canvasNS : .black) ?? tint)
        }
    }
}

private struct BookJacket: View {
    let title:String
    let story:StoryData
    let theme:PadTheme
    let ink:Color
    @Environment(\.motion) var motion
    @State private var raised = false
    var body:some View {
        let shape = UnevenRoundedRectangle(topLeadingRadius:3,bottomLeadingRadius:3,bottomTrailingRadius:7,topTrailingRadius:7)
        VStack(spacing:0) {
            Text(title).font(.system(size:19,weight:.medium,design:.serif))
                .multilineTextAlignment(.center).lineSpacing(3).lineLimit(3).minimumScaleFactor(0.76)
                .padding(.top,33).padding(.horizontal,13)
            if !story.author.isEmpty {
                Text(story.author).font(.system(size:11)).lineLimit(1).opacity(0.82).padding(.top,12).padding(.horizontal,12)
            }
            Spacer(minLength:6)
            InkoBird().fill(style:FillStyle(eoFill:true)).frame(width:17,height:18)
                .opacity(0.9).padding(.bottom,19)
        }.padding(.leading,7)
            .frame(maxWidth:.infinity,minHeight:194,maxHeight:194)
            .foregroundStyle(Color(white:0.97))
            .background(ink)
            .overlay {
                LinearGradient(colors:[.white.opacity(raised ? 0.10 : 0.045),.clear,.black.opacity(0.09)],startPoint:.topLeading,endPoint:.bottomTrailing)
            }
            .overlay(alignment:.leading) {
                LinearGradient(stops:[.init(color:.black.opacity(0.22),location:0),
                    .init(color:.white.opacity(0.085),location:0.32),.init(color:.clear,location:0.63),
                    .init(color:.black.opacity(0.20),location:0.78),.init(color:.white.opacity(0.065),location:0.91),
                    .init(color:.clear,location:1)],startPoint:.leading,endPoint:.trailing).frame(width:13)
            }
            .clipShape(shape)
            .overlay(shape.strokeBorder(.white.opacity(0.105),lineWidth:0.7))
            .background(shape.fill(Color(white:0.85)).padding(.leading,3).padding(.trailing,2).offset(y:2))
            .background(shape.fill(ink).offset(y:3))
            .shadow(color:.black.opacity(theme.isDark ? 0.32 : 0.14),radius:raised ? 8 : 3,x:0,y:raised ? 6 : 3)
            .offset(y:raised && motion ? -4 : 0)
            .animation(motion ? .easeOut(duration:0.17) : nil,value:raised)
            .onHover { raised = $0 }
    }
}

private struct ShelfItem: View {
    @ObservedObject var pad:Pad
    let item: NamedItem
    let grid: Bool
    let edit: (BookFile) -> Void
    @State private var loaded: BookFile?
    @State private var count = ""
    @State private var modified = ""
    private var lang: InterfaceLanguage { pad.language }
    var body: some View {
        let book = pad.book?.id == item.id ? pad.book : loaded
        let story = book?.story ?? StoryData()
        let inks = pad.theme.jackets
        let index = inks.indices.contains(story.cover) ? story.cover : 0
        VStack(alignment:.leading,spacing:10) {
            Button { pad.openBook(item.id) } label: {
                if grid {
                    BookJacket(title:item.name,story:story,theme:pad.theme,ink:inks[index])
                } else {
                    HStack {
                        RoundedRectangle(cornerRadius:2).fill(inks[index]).frame(width:18,height:25)
                        Text(item.name).font(.headline)
                        Text(story.author).foregroundStyle(.secondary)
                        Spacer()
                    }.contentShape(Rectangle())
                }
            }.buttonStyle(.plain)
            HStack {
                if let book {
                    let unit = story.script == true ? lang(" scenes"," 场") : lang(" ch"," 章")
                    Text("\(book.chapters.count)" + unit + " · " + count + lang(grid ? "" : " chars"," 字"))
                        .monospacedDigit().lineLimit(1).minimumScaleFactor(0.8)
                }
                Spacer()
                Menu {
                    Button(lang("Edit cover","编辑封面")) { if let book { edit(book) } }
                    Button(lang("Rename","重命名")) { pad.renaming = item.id }
                    Button(lang("Delete","删除"),role:.destructive) { pad.deleting = item.id }
                } label:{ Image(systemName:"ellipsis") }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
            }.font(.caption)
            if !grid && !story.synopsis.isEmpty { Text(story.synopsis).lineLimit(2).font(.caption) }
            if !grid { Text(modified).font(.caption).foregroundStyle(pad.theme.secondary) }
        }.help([item.name,story.author,story.synopsis,modified].filter { !$0.isEmpty }.joined(separator:"\n")).task(id:item.id) {
            let store = pad.store
            let id = item.id
            guard let data = try? store.loadBook(id) else { return }
            loaded = data
            let stats = await Task.detached(priority:.utility) {
                var total = 0
                var last = store.modified(store.bookURL(id)) ?? .distantPast
                for chapter in data.chapters {
                    let result = store.readText(at:store.chapterURL(book:id,chapter:chapter.id))
                    total += result.text.reduce(into:0) { if !$1.isWhitespace { $0 += 1 } }
                    last = max(last,result.stamp ?? .distantPast)
                }
                return (total,last)
            }.value
            count = stats.0.formatted()
            modified = stats.1.formatted(date:.abbreviated,time:.shortened)
        }
    }
}

private struct CoverForm: View {
    @ObservedObject var pad:Pad
    @State var book:BookFile
    @Environment(\.dismiss) var dismiss
    var body:some View {
        let lang = pad.language
        let inks = pad.theme.jackets
        VStack(alignment:.leading,spacing:18) {
            Text(book.name).font(.title2)
            TextField(lang("Pen name","笔名"),text:$book.story.author)
            TextField(lang("Synopsis","一句话简介"),text:$book.story.synopsis,axis:.vertical).lineLimit(2...4)
            HStack {
                ForEach(inks.indices,id:\.self) { i in
                    Button { book.story.cover = i } label: {
                        Circle().fill(inks[i]).frame(width:28,height:28).overlay {
                            if book.story.cover == i { Image(systemName:"checkmark").foregroundStyle(.white) }
                        }
                    }.buttonStyle(.plain).accessibilityLabel(lang("Cover \(i+1)","封面 \(i+1)"))
                }
            }
            HStack {
                Spacer()
                Button(lang("Cancel","取消")) { dismiss() }
                Button(lang("Save","保存")) {
                    if pad.saveCover(book) { dismiss() }
                }.keyboardShortcut(.defaultAction)
            }
        }.padding(24).frame(width:380)
    }
}

struct TextOverlay: View {
    @Environment(\.padTheme) private var theme
    @Environment(\.interfaceLanguage) private var lang
    @ObservedObject var pad: Pad
    @State private var showsAidsHelp = false
    @State private var expanded = false
    @State private var page: Int
    init(pad: Pad, initialPage: Int = 1) {
        self.pad = pad
        _page = State(initialValue: initialPage)
    }
    @State private var backupMessage = ""
    private var pages: [String] {
        [lang("General","通用"),lang("Typography","排版"),lang("Appearance","外观"),lang("Writing","写作"),lang("Storage","存储")]
    }

    var body: some View {
        VStack(spacing: 10) {
            Picker("",selection: $page) {
                ForEach(pages.indices, id: \.self) { i in Text(pages[i]).tag(i) }
            }.labelsHidden().pickerStyle(.segmented).frame(maxWidth: 475).padding(.top,16)
            GeometryReader { available in
            let sample = [1,2,3].contains(page)
            let wide = available.size.width >= 750 && sample
            HStack(alignment: .top, spacing: 24) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        Text(pages[page]).font(.system(size: 24, weight: .medium))
                            .foregroundStyle(theme.primary).accessibilityAddTraits(.isHeader)
                        if !wide && page == 3 { specimen }
                        else if !wide && sample {
                            DisclosureGroup(lang("Show sample", "展开样稿"), isExpanded: $expanded) {
                                specimen.padding(.top, 10)
                            }
                        }
                        switch page {
                        case 1: typography
                        case 2: appearance
                        case 3: writing
                        case 4: storage
                        default: interface
                        }
                    }.padding(.horizontal, 10).padding(.vertical, 18)
                }
                .id(page).frame(maxWidth: wide ? 400 : 540)
                if wide {
                    ScrollView {
                        specimen.padding(.vertical, 18).padding(.horizontal, 6)
                    }
                }
            }
            .padding(.horizontal, 24)
            .frame(maxWidth: wide ? 1020 : 540)
            .frame(maxWidth: .infinity)
        }
        }.foregroundStyle(theme.primary).background(theme.canvas)
    }

    private var storage: some View {
        VStack(alignment:.leading,spacing:16) {
            Text(pad.store.root.path).textSelection(.enabled).foregroundStyle(theme.secondary)
            Button(lang("Show in Finder","在访达中显示")) { NSWorkspace.shared.open(pad.store.root) }
            Rule()
            Button(lang("Version history…","历史版本…")) {
                (NSApp.delegate as? PadDelegate)?.history()
            }.disabled(pad.chapterDocument == nil).help("⌘5")
            Text(lang("Previous versions are kept every five minutes of changes. Up to 60 versions or 32 MB per document. Compare and restore the current document here.",
                      "有修改时每五分钟保留旧版，每份文稿最多 60 个版本或 32 MB。可在这里对照、恢复当前文稿。"))
            Button(lang("Back up library…","备份整个文稿库…")) {
                let panel = NSOpenPanel()
                panel.canChooseDirectories = true
                panel.canChooseFiles = false
                panel.canCreateDirectories = true
                guard panel.runModal() == .OK, let folder = panel.url, pad.flush() else { return }
                pad.rememberNow()
                do { backupMessage = try pad.store.backup(to: folder).path }
                catch { backupMessage = lang("Backup failed. Choose a writable folder outside the library.","备份失败，请选择文稿库外可写入的文件夹。") }
            }
            Text(backupMessage).font(.caption).textSelection(.enabled)
        }
    }

    private var writing: some View {
        VStack(alignment:.leading,spacing:14) {
            row(lang("Typewriter","打字机")) {
                Picker("",selection: Binding(get:{pad.style.typewriter ?? 0},set:{pad.style.typewriter = $0})) {
                    Text(lang("Off","关闭")).tag(0)
                    ForEach([35,45,55],id:\.self) { n in Text("\(n)%").tag(n) }
                }.labelsHidden().pickerStyle(.segmented)
            }
            row(lang("Focus","聚焦")) {
                Picker("",selection: Binding(get:{pad.style.highlight ?? 0},set:{pad.style.highlight = $0})) {
                    Text(lang("All","全文")).tag(0)
                    Text(lang("Paragraph","段落")).tag(1)
                    Text(lang("Sentence","句子")).tag(2)
                    Text(lang("Line","单行")).tag(3)
                }.labelsHidden()
            }
            row(lang("Dimming","淡化强度")) {
                Slider(value: Binding(get:{Double(pad.style.fade ?? 42)},set:{pad.style.fade = Int($0)}),in: 10...75)
                Text("\(pad.style.fade ?? 42)%").monospacedDigit().frame(width:48)
            }
            ScriptKeysButton(pad:pad, labeled:true)
            Text(lang("Scroll freely. Typing resumes line following. Selecting text temporarily removes dimming.","手动滚动时暂停跟随，输入时恢复。选中文字时暂时取消淡化。")).foregroundStyle(theme.secondary)
        }
    }

    private var typography: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                sectionTitle(lang("Presets", "预设"))
                Spacer()
                TextAction(lang("Reset typography", "重置排版")) {
                    let previous = pad.style
                    pad.style = WritingStyle(typewriter: previous.typewriter, highlight: previous.highlight, fade: previous.fade, caretStrength: previous.caretStrength, neutralCaret: previous.neutralCaret)
                }
            }
            HStack {
                ForEach(0..<4, id:\.self) { i in
                    Button([lang("Modern","现代"),lang("Fiction","小说"),lang("Edit","编辑"),lang("Read","阅读")][i]) {
                        var style = pad.style
                        style.font = [1,3].contains(i) ? .serif : .sans
                        style.customSize = [14,16,15,18][i]
                        style.customLineSpacing = [170,180,160,190][i]
                        style.indent = [0,2,0,2][i]
                        style.tracking = nil
                        style.paragraphGap = nil
                        pad.style = style
                    }
                }
            }.padding(.vertical,10)
            row(lang("Indent","首行缩进")) {
                NumericSetting(value: pad.style.indent ?? 0,limits: 0...4,label:lang("Indent","缩进"),unit:lang("em","字")) { pad.style.indent = $0 }
            }
            row(lang("Typeface", "字体")) {
                Picker("",selection:$pad.style.font) {
                    ForEach(WritingFont.allCases,id:\.self) { font in
                        Text(font.title(lang)).tag(font)
                    }
                }.labelsHidden().accessibilityLabel(lang("Typeface","字体"))
            }
            row(lang("Size", "字号")) { sizeControl }
            row(lang("Line spacing", "行距")) { spacingControl }
            row(lang("Tracking", "字间距")) {
                Slider(value: Binding(get: { Double(pad.style.tracking ?? 0) },
                                      set: { pad.style.tracking = Int($0.rounded()) }), in: 0...40)
                    .accessibilityLabel(lang("Tracking", "字间距"))
                Text(String(format: "%.1f pt", Double(pad.style.tracking ?? 0) / 10))
                    .monospacedDigit().frame(width: 54, alignment: .trailing)
            }
            row(lang("Paragraph", "段间距")) {
                NumericSetting(value: pad.style.paragraphGap ?? 0, limits: 0...36,
                               label: lang("Paragraph spacing", "段间距"), unit: "pt") { pad.style.paragraphGap = $0 }
            }
        }
    }

    private var appearance: some View {
        VStack(alignment: .leading, spacing: 4) {

            row(lang("Theme", "主题")) {
                Toggle(lang("Follow system", "跟随系统"), isOn: $pad.followsSystem)
                    .onChange(of: pad.followsSystem) { _, _ in pad.syncAppearance(NSApp.effectiveAppearance) }
            }
            themePicker
            row(lang("Caret", "光标颜色")) {
                choices([false, true], selected: Binding(get: { pad.style.neutralCaret ?? false },
                                                       set: { pad.style.neutralCaret = $0 }),
                        label: { $0 ? lang("Text", "正文色") : lang("Accent", "主题色") })
            }
            row(lang("Intensity", "光标强度")) {
                let strength = pad.style.caretStrength ?? (theme.isDark ? 56 : 76)
                Rectangle().fill(Color(nsColor: pad.style.caret(theme))).frame(width: 1, height: 16).padding(.trailing, 10)
                Slider(value: Binding(get: { Double(strength) }, set: { pad.style.caretStrength = Int($0.rounded()) }),
                       in: 30...100).accessibilityLabel(lang("Caret intensity", "光标强度"))
                Text("\(strength)%").monospacedDigit().frame(width: 48, alignment: .trailing)
            }
        }
    }

    private var interface: some View {
        VStack(alignment: .leading, spacing: 4) {

            row(lang("Language", "语言")) {
                choices(InterfaceLanguage.allCases, selected: $pad.language, label: { $0.label },
                        accessibility: { $0.name })
            }
            row(lang("Characters", "人物")) {
                Toggle(lang("Show initials", "显示姓名头像"), isOn: $pad.showInitials)
            }
            row(lang("Statistics", "统计")) {
                Toggle(lang("Character count", "显示字数"), isOn: $pad.showCount)
            }
            row(lang("Motion", "动态效果")) {
                Toggle(lang("Interface animations", "界面动画"), isOn: $pad.animations)
            }
            row(lang("Lightweight mode", "轻量模式")) {
                HStack(spacing: 1) { lightweightControl; aidsHelp }
            }
        }
    }

    private var specimen: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                Text(lang("Preview", "预览"))
                Spacer()
                Text("\(pad.style.fontSize) pt   ·   \(pad.style.lineSpacingPercent)%").monospacedDigit()
            }.font(UIType.note).foregroundStyle(theme.secondary)
            VStack(alignment: .leading, spacing: 22) {
                if page == 3 {
                    TypingSample(pad:pad)
                } else {
                Text(lang("Packing up", "搬家前一天")).font(.system(size: 22, weight: .medium))
                    .foregroundStyle(theme.primary)
                WritingSpecimen(style: pad.style, theme: theme)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("typographyPreview")
                }
            }
            .padding(24).frame(maxWidth: .infinity, minHeight: 340, alignment: .topLeading)
            .background(theme.canvas, in: RoundedRectangle(cornerRadius: 9))
            .overlay { RoundedRectangle(cornerRadius: 9).stroke(theme.quietLine) }
            .shadow(color: .black.opacity(0.045), radius: 4, y: 2)
        }
        .padding(16).background(theme.rail, in: RoundedRectangle(cornerRadius: 13))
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
                    .frame(width: 102, alignment: .leading)
                content().foregroundStyle(theme.primary)
                Spacer(minLength: 0)
            }
            .frame(minHeight: 49)
        }
    }

    private var lightweightControl: some View {
        Toggle(isOn: $pad.lightweightMode) {
            Text(lang("Hide writing aids", "隐藏辅助功能"))
                .font(UIType.row)
                .foregroundStyle(theme.primary)
        }
        .toggleStyle(.checkbox)
        .padding(.leading, 2)
        .accessibilityHint(lang("Saved notes and plans stay with the book.", "已保存的笔记和规划仍保留在书中。"))
    }

    private var aidsHelp: some View {
        IconAction(symbol: "questionmark.circle", label: lang("About writing aids", "辅助功能说明")) {
            showsAidsHelp.toggle()
        }
        .popover(isPresented: $showsAidsHelp, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 9) {
                Text(lang("Writing aids", "辅助功能")).font(.headline)
                Text(lang("Keep profiles and relationships together. Select a name to revisit its passages. Hiding this panel keeps your notes.",
                          "选中人物，就能查看资料、关系和原文中提到这个名字的段落。隐藏后资料仍会保留。"))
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
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 9), count: 4), spacing: 12) {
            ForEach(PadTheme.allCases, id: \.self) { option in
                let current = option == theme
                Button {
                    pad.followsSystem = false
                    pad.theme = option
                } label: {
                    VStack(spacing: 6) {
                        HStack(spacing: 7) {
                            VStack(spacing: 4) {
                                RoundedRectangle(cornerRadius: 2).fill(option.selected).frame(height: 7)
                                Capsule().fill(option.secondary.opacity(0.4)).frame(height: 2)
                                Spacer()
                            }.padding(.horizontal, 3).padding(.top, 10).frame(width: 22).background(option.rail)
                            VStack(alignment: .leading, spacing: 4) {
                                Capsule().fill(option.primary).frame(width: 18, height: 4)
                                ForEach(0..<3, id: \.self) { _ in
                                    Capsule().fill(option.secondary.opacity(0.6)).frame(height: 2)
                                }
                            }.padding(.trailing, 8)
                        }
                        .frame(height: 50).background(option.canvas).clipShape(RoundedRectangle(cornerRadius: 7))
                        .overlay { RoundedRectangle(cornerRadius: 7).strokeBorder(current ? theme.activeLine : theme.quietLine, lineWidth: current ? 2 : 1) }
                        .overlay(alignment: .topTrailing) {
                            if current {
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(option.primary, option.canvas).padding(4)
                            }
                        }
                        Text(option.name(lang)).font(UIType.note).foregroundStyle(current ? theme.primary : theme.secondary)
                    }
                }.buttonStyle(InkoButton()).accessibilityLabel(option.name(lang))
                    .accessibilityAddTraits(current ? [.isSelected] : [])
            }
        }.padding(.bottom, 12)
    }

    private func choices<Value: Hashable>(_ values: [Value], selected: Binding<Value>,
                                         label: @escaping (Value) -> String,
                                         accessibility: ((Value) -> String)? = nil) -> some View {
        HStack(spacing: 3) {
            ForEach(values, id: \.self) { value in
                let current = selected.wrappedValue == value
                Button { selected.wrappedValue = value } label: {
                    Text(label(value))
                        .font(UIType.control)
                        .foregroundStyle(current ? theme.strong : theme.secondary)
                        .padding(.horizontal, 8).frame(height: 28)
                        .background(current ? theme.selected : .clear, in: RoundedRectangle(cornerRadius: 6))
                        .contentShape(Rectangle())
                }
                .buttonStyle(InkoButton())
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
        .buttonStyle(InkoButton())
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

private struct TypingSample:View {
    @ObservedObject var pad:Pad
    var body:some View {
        VStack(alignment:.leading,spacing:12) {
            Text(pad.language("Try typing here. Changes stay in this sample.","在这里试打，不会改动正文。")).font(UIType.note).foregroundStyle(pad.theme.secondary)
            WritingView(preview:true,documentID:"preview",openingText:WritingStyle.previewText,style:pad.style,topInset:6,sideInset:6,onEdit:{ _ in })
                .frame(height:295).accessibilityLabel(pad.language("Typing preview","打字机预览"))
                .overlay(alignment:.leading) {
                    if let target = pad.style.typewriter,target > 0 {
                        GeometryReader { geo in
                            Capsule().fill(pad.theme.activeLine).frame(width:8,height:2)
                                .offset(x:-8,y:geo.size.height * CGFloat(target)/100)
                        }.allowsHitTesting(false)
                    }
                }
        }
    }
}
