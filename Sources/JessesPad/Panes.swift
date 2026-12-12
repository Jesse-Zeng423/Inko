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

    var selection: Namespace.ID? = nil
    @Environment(\.motion) private var motion
    @State private var hovering = false

    var body: some View {
        Group {
            if pad.deleting == item.id {
                DeleteLine(name: item.name, confirm: remove) { pad.deleting = nil }
            } else if pad.renaming == item.id {
                NameField(name: item.name, placeholder: namePrompt,
                          commit: { rename($0) }, cancel: { pad.renaming = nil })
            } else {
                HStack(spacing: 2) {
                    Button(action: select) {
                        Text(item.name)
                            .font(active ? UIType.rowStrong : UIType.row)
                            .foregroundStyle(active || hovering ? theme.primary : theme.secondary)
                            .lineLimit(1).truncationMode(.tail)
                            .frame(maxWidth: .infinity, minHeight: 33, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(item.name)
                    .accessibilityAddTraits(active ? [.isSelected] : [])
                    Menu { actions } label: {
                        Image(systemName: "ellipsis").frame(width: 20, height: 24)
                    }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                        .accessibilityLabel(lang("Actions for \(item.name)", "「\(item.name)」的操作"))
                        .opacity(hovering || active ? 1 : 0)
                }
                .padding(.horizontal, 10)
                .background {
                    if active {
                        if let selection {
                            RoundedRectangle(cornerRadius: 7).fill(theme.selected)
                                .matchedGeometryEffect(id: "current", in: selection)
                        } else { RoundedRectangle(cornerRadius: 7).fill(theme.selected) }
                    } else if hovering { RoundedRectangle(cornerRadius: 7).fill(theme.hover) }
                }
                .onHover { hovering = $0 }
                .animation(motion ? .easeOut(duration: 0.1) : nil, value: hovering)
            }
        }
        .frame(minHeight: 33)
        .padding(.horizontal, 3)
        .contextMenu { actions }
    }

    @ViewBuilder private var actions: some View {
        Button(lang("Rename", "重命名")) { pad.deleting = nil; pad.renaming = item.id }
        Button(lang("Delete", "删除"), role: .destructive) { pad.renaming = nil; pad.deleting = item.id }
    }
}

struct BookSidebar: View {
    @Environment(\.padTheme) private var theme
    @Environment(\.interfaceLanguage) private var lang
    @ObservedObject var pad: Pad

    @Namespace private var selection
    @Environment(\.motion) private var motion

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Spacer()
                IconAction(symbol: "sidebar.left", label: lang("Focus mode", "专注模式") + "  ⌃⌘S") {
                    pad.overlay = .none
                    pad.focusMode = true
                }
            }.frame(height: 38)
            destination(pad.book?.name ?? lang("Books", "书架"), icon: "book.closed",
                        selected: pad.overlay == .books, label: lang("Books", "书架")) {
                pad.overlay = pad.overlay == .books ? .none : .books
            }.padding(.bottom, 18)
            HStack {
                Button {
                    if pad.overlay != .none { pad.chaptersVisible = true; pad.overlay = .none }
                    else { pad.chaptersVisible.toggle() }
                    pad.rememberNow()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold))
                            .rotationEffect(.degrees(pad.chaptersVisible ? 90 : 0))
                        Text(pad.story.script == true ? lang("Scenes","场次") : lang("Chapters", "章节")).font(.system(size: 12, weight: .medium))
                    }.foregroundStyle(theme.secondary).padding(6)
                }.buttonStyle(InkoButton())
                Spacer()
                IconAction(symbol:"list.bullet",label:pad.story.script == true ? lang("Organize scenes","场次管理") : lang("Organize chapters","章节管理")) {
                    if pad.flush() { pad.tool = .outline }
                }
                IconAction(symbol: "plus", label: (pad.story.script == true ? lang("New scene","新建场次") : lang("New chapter", "新建章节")) + "  ⌘N") {
                    pad.overlay = .none
                    pad.chaptersVisible = true
                    pad.newChapter()
                }
            }.padding(.horizontal, 4).padding(.bottom, 4)
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 0) {
                        if pad.chaptersVisible {
                            ForEach(Array(pad.chapters.enumerated()), id: \.element.id) { i, item in
                                if let volume = pad.story.volume[item.id], i == 0 || pad.story.volume[pad.chapters[i-1].id] != volume {
                                    VolumeTitle(pad:pad,title:volume).id(volume + item.id)
                                }
                                ItemRow(pad: pad, item: item, active: item.id == pad.chapterID && pad.overlay == .none,
                                        namePrompt: lang("Name this chapter", "章节标题"),
                                        select: {
                                            let current = pad.chapters.firstIndex { $0.id == pad.chapterID } ?? i
                                            withAnimation(motion && abs(current - i) <= 5 ? .easeOut(duration: 0.16) : nil) {
                                                if pad.chapterID != item.id { pad.selectChapter(item.id) }
                                                pad.overlay = .none
                                            }
                                        },
                                        rename: { pad.renameChapter(item.id, to: $0) },
                                        remove: { pad.deleteChapter(item.id) }, selection: selection)
                                    .padding(.vertical, 1)
                                    .contentShape(Rectangle())
                                    .background {
                                        GeometryReader { geo in
                                            Color.clear.preference(key: ChapterFrames.self,
                                                value: [item.id: geo.frame(in: .named("chapterList"))])
                                        }
                                    }
                                    .id(item.id).transition(.opacity.combined(with: .offset(y: -5)))
                            }
                        }
                    }
                    .animation(motion ? .easeOut(duration: 0.18) : nil, value: pad.chapters.count)
                }
                .coordinateSpace(name: "chapterList")
                .modifier(ChapterDrag(pad: pad, proxy: proxy))
                .onChange(of: pad.chapterID, initial: true) { _, id in
                    if let id { proxy.scrollTo(id) }
                }
            }
            if !pad.lightweightMode {
                destination(lang("Writing aids","辅助功能"), icon:"person.2", selected:pad.overlay == .writingAids) {
                    pad.toggleWritingAids()
                }.help("⌘2")
            }
            Rule().padding(.vertical, 9).padding(.horizontal, 8)
            destination(lang("Settings", "设置"), icon: "slider.horizontal.3", selected: pad.overlay == .text) {
                (NSApp.delegate as? PadDelegate)?.showText()
            }.help("⌘,")
        }
        .animation(motion ? .easeOut(duration: 0.18) : nil, value: pad.chaptersVisible)
        .padding(.horizontal, 10).padding(.bottom, 12)
        .background(theme.rail)
    }

    private func destination(_ title: String, icon: String, selected: Bool, label: String? = nil,
                             perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            HStack(spacing: 8) {
                InkoGlyph(symbol:icon)
                    .frame(width: 17)
                    .accessibilityHidden(true)
                Text(title).font(selected ? UIType.rowStrong : UIType.row).lineLimit(1)
                Spacer(minLength: 0)
            }
            .foregroundStyle(selected ? theme.strong : theme.secondary)
            .padding(.horizontal, 8)
            .frame(height: 32)
            .background(selected ? theme.selected : Color.clear, in: RoundedRectangle(cornerRadius: 7))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label ?? title)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }
}

private struct VolumeTitle:View {
    @ObservedObject var pad:Pad
    let title:String
    @State private var editing = false
    @State private var hover = false
    var body: some View {
        Group {
            if editing {
                NameField(name:title,placeholder:pad.language("Volume name","卷名"),commit:{ value in
                    pad.renameVolume(title,to:value)
                    editing = false
                },cancel:{editing = false})
            } else {
                Button { editing = true } label: {
                    HStack {
                        Text(title).lineLimit(1)
                        Spacer()
                        Image(systemName:"pencil").opacity(hover ? 1 : 0.5)
                    }.contentShape(Rectangle())
                }.buttonStyle(.plain).help(pad.language("Rename volume","修改卷名"))
                .onHover { hover = $0 }
            }
        }.font(UIType.note).foregroundStyle(pad.theme.secondary)
            .padding(.horizontal,12).padding(.top,10).frame(minHeight:30)
    }
}

struct ChapterLanding: Equatable {
    let row: String?
    let below: Bool

    init(row: String?, y: CGFloat, height: CGFloat) {
        self.row = row
        below = row != nil && y >= height / 2
    }

    // A gap is identified by its next chapter, before removing the dragged row.
    func destination(in ids: [String], moving id: String) -> Int? {
        guard let source = ids.firstIndex(of: id) else { return nil }
        let gap: Int
        if let row {
            guard let index = ids.firstIndex(of: row) else { return nil }
            gap = index + (below ? 1 : 0)
        } else {
            gap = ids.count
        }
        return gap == source || gap == source + 1 ? nil : gap
    }
}

private struct ChapterFrames: PreferenceKey {
    static let defaultValue: [String: CGRect] = [:]
    static func reduce(value: inout [String: CGRect], nextValue: () -> [String: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { _, latest in latest })
    }
}

private struct ChapterDrag: ViewModifier {
    @ObservedObject var pad: Pad
    let proxy: ScrollViewProxy
    @Environment(\.padTheme) private var theme
    @Environment(\.motion) private var motion
    @State private var frames: [String: CGRect] = [:]
    @State private var size: CGSize = .zero
    @State private var drag: (id: String, point: CGPoint)?

    private func target(_ id: String, at point: CGPoint) -> (gap: Int, y: CGFloat)? {
        guard CGRect(origin: .zero, size: size).contains(point),
              let row = frames.min(by: { abs($0.value.midY - point.y) < abs($1.value.midY - point.y) })
        else { return nil }
        let rect = row.value
        let marker = ChapterLanding(row: row.key, y: point.y - rect.minY, height: rect.height)
        guard let gap = marker.destination(in: pad.chapters.map(\.id), moving: id) else { return nil }
        return (gap, marker.below ? rect.maxY : rect.minY)
    }

    private var edge: Int {
        guard let point = drag?.point, point.x >= 0, point.x < size.width else { return 0 }
        return point.y < 22 ? -1 : point.y > size.height - 22 ? 1 : 0
    }

    func body(content: Content) -> some View {
        content
            .onPreferenceChange(ChapterFrames.self) { frames = $0 }
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
            .contentShape(Rectangle())
            .background {
                ChapterMouse { start, point, released in
                    defer { if released { drag = nil } }
                    guard let id = drag?.id ?? frames.first(where: { $0.value.contains(start) })?.key,
                          pad.renaming != id, pad.deleting != id else { return }
                    if !released {
                        drag = (id, point)
                        return
                    }
                    guard let hit = target(id, at: point) else { return }
                    let ids = pad.chapters.map(\.id)
                    withAnimation(motion ? .easeOut(duration: 0.16) : nil) {
                        pad.move([id], before: hit.gap < ids.count ? ids[hit.gap] : nil)
                    }
                }
            }
            .overlay(alignment: .topLeading) {
                if let drag, let hit = target(drag.id, at: drag.point) {
                    Capsule().fill(theme.activeLine).frame(height: 2)
                        .overlay(alignment: .leading) { Circle().fill(theme.activeLine).frame(width: 6, height: 6) }
                        .padding(.horizontal, 6).offset(y: min(size.height - 3, max(3, hit.y)) - 1)
                        .allowsHitTesting(false)
                }
            }
            .task(id: edge) {
                let direction = edge
                guard direction != 0 else { return }
                while !Task.isCancelled {
                    do { try await Task.sleep(for: .milliseconds(170)) } catch { return }
                    let visible = pad.chapters.indices.filter { i in
                        guard let rect = frames[pad.chapters[i].id] else { return false }
                        return rect.midY > 0 && rect.midY < size.height
                    }
                    guard let index = direction < 0 ? visible.first : visible.last,
                          pad.chapters.indices.contains(index + direction) else { return }
                    proxy.scrollTo(pad.chapters[index + direction].id, anchor: direction < 0 ? .top : .bottom)
                }
            }
    }
}

// Observe the whole list so AppKit buttons keep their normal click and menu behaviour.
private struct ChapterMouse: NSViewRepresentable {
    let moved: (CGPoint, CGPoint, Bool) -> Void
    func makeNSView(context: Context) -> Tracker { Tracker() }
    func updateNSView(_ view: Tracker, context: Context) { view.moved = moved }
    static func dismantleNSView(_ view: Tracker, coordinator: ()) { view.stop() }

    final class Tracker: NSView {
        var moved: ((CGPoint, CGPoint, Bool) -> Void)?
        private var monitor: Any?
        private var start: CGPoint?
        private var tracking = false
        override var isFlipped: Bool { true }
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
        func stop() {
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = nil
            start = nil
            tracking = false
        }
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            stop()
            guard window != nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .leftMouseDragged, .leftMouseUp, .keyDown]) {
                [weak self] event in
                guard let self, event.window === self.window else { return event }
                if event.type == .keyDown {
                    if event.keyCode == 53, let origin = self.start, self.tracking {
                        self.moved?(origin, CGPoint(x: -1, y: -1), true)
                        self.start = nil
                        self.tracking = false
                        return nil
                    }
                    return event
                }
                let point = self.convert(event.locationInWindow, from: nil)
                if event.type == .leftMouseDown {
                    self.start = self.bounds.contains(point) && point.x < self.bounds.width - 32 ? point : nil
                    self.tracking = false
                } else if let origin = self.start {
                    if event.type == .leftMouseDragged && hypot(point.x - origin.x, point.y - origin.y) >= 5 {
                        self.tracking = true
                    }
                    let end = event.type == .leftMouseUp
                    if self.tracking { self.moved?(origin, point, end) }
                    if end { self.start = nil; self.tracking = false }
                }
                return event
            }
        }
    }
}
