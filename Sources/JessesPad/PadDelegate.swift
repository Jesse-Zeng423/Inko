import AppKit
import UniformTypeIdentifiers
import Combine
import SwiftUI

public final class PadDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, NSMenuItemValidation {
    let pad = PadDelegate.makePad()

    /// `--library <folder>` keeps a capture or a trial run out of the real library.
    static func makePad() -> Pad {
        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "--library"), index + 1 < arguments.count {
            let root = URL(fileURLWithPath: arguments[index + 1])
            return Pad(store: Store(root: root), defaults: UserDefaults(suiteName: "JessesPadTrial") ?? .standard)
        }
        return Pad()
    }
    private var window: NSWindow!
    private var chaptersItem: NSMenuItem!
    private var peopleItem: NSMenuItem!
    private var languageObservation: AnyCancellable?
    private var themeObservation: AnyCancellable?
    private var lightweightObservation: AnyCancellable?
    private var overlayObservation: AnyCancellable?

    public override init() { super.init() }

    public func applicationDidFinishLaunching(_ notification: Notification) {
        buildMenu(pad.language, lightweight: pad.lightweightMode)
        buildWindow()
        languageObservation = pad.$language.dropFirst().removeDuplicates().sink { [weak self] language in
            guard let self else { return }
            self.buildMenu(language, lightweight: self.pad.lightweightMode)
        }
        lightweightObservation = pad.$lightweightMode.dropFirst().removeDuplicates().sink { [weak self] lightweight in
            guard let self else { return }
            self.buildMenu(self.pad.language, lightweight: lightweight)
        }
        overlayObservation = pad.$overlay.dropFirst().removeDuplicates().filter { $0 == .none }
            .receive(on: DispatchQueue.main).sink { [weak self] _ in self?.focusWriting() }
        themeObservation = pad.$theme.dropFirst().removeDuplicates().sink { [weak self] in self?.applyWindowTheme($0) }
        DispatchQueue.main.async { [weak self] in self?.focusWriting() }
        if let index = ProcessInfo.processInfo.arguments.firstIndex(of: "--capture"),
           index + 1 < ProcessInfo.processInfo.arguments.count {
            let folder = ProcessInfo.processInfo.arguments[index + 1]
            Capture.run(pad: pad, window: window, into: URL(fileURLWithPath: folder))
        }
    }

    public func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
    public func applicationWillTerminate(_ notification: Notification) { pad.saveEverything() }
    public func applicationDidResignActive(_ notification: Notification) { pad.saveEverything() }

    // MARK: - Window

    private func buildWindow() {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1120, height: 760),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                              backing: .buffered, defer: false)
        window.title = "Inko"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.backgroundColor = pad.theme.canvasNS
        window.appearance = pad.theme.appearance
        window.isMovableByWindowBackground = false
        window.contentMinSize = NSSize(width: 720, height: 460)
        window.isReleasedWhenClosed = false
        // The red, yellow, and green controls would be the only colour on screen.
        for button in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            window.standardWindowButton(button)?.isHidden = true
        }
        let host = NSHostingView(rootView: RootView(pad: pad))
        host.sizingOptions = []          // the window decides its size, never the layout
        host.wantsLayer = true
        host.layer?.backgroundColor = pad.theme.canvasNS.cgColor
        window.contentView = host
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        self.window = window
    }

    private func applyWindowTheme(_ theme: PadTheme) {
        window.appearance = theme.appearance
        window.backgroundColor = theme.canvasNS
        window.contentView?.layer?.backgroundColor = theme.canvasNS.cgColor
    }

    func focusWriting() {
        guard let content = window?.contentView, let text = Self.firstWritingView(in: content) else { return }
        window.makeFirstResponder(text)
    }

    static func firstWritingView(in view: NSView) -> PadTextView? {
        if let text = view as? PadTextView { return text }
        for child in view.subviews {
            if let found = firstWritingView(in: child) { return found }
        }
        return nil
    }

    // MARK: - Menu

    /// Tags let the two toggles be found again so their wording can follow the panes.
    static let chaptersTag = 101
    static let peopleTag = 102

    private func buildMenu(_ lang: InterfaceLanguage, lightweight: Bool) {
        let main = PadDelegate.makeMainMenu(target: self, language: lang, lightweight: lightweight)
        NSApp.mainMenu = main
        NSApp.windowsMenu = main.item(withTitle: lang("Window", "窗口"))?.submenu
        chaptersItem = main.item(withTitle: lang("View", "显示"))?.submenu?.item(withTag: PadDelegate.chaptersTag)
        peopleItem = main.item(withTitle: lang("View", "显示"))?.submenu?.item(withTag: PadDelegate.peopleTag)
    }

    static func makeMainMenu(target: AnyObject?, language lang: InterfaceLanguage = .english, lightweight: Bool = false) -> NSMenu {
        let main = NSMenu()

        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: lang("Settings", "设置"), action: #selector(showText), keyEquivalent: ",").target = target
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: lang("Hide Inko", "隐藏 Inko"), action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        let hideOthers = appMenu.addItem(withTitle: lang("Hide Others", "隐藏其他应用"), action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h")
        hideOthers.keyEquivalentModifierMask = [.command, .option]
        appMenu.addItem(withTitle: lang("Show All", "显示全部"), action: #selector(NSApplication.unhideAllApplications(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: lang("Quit Inko", "退出 Inko"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        main.addItem(appItem)

        let fileItem = NSMenuItem()
        let fileMenu = NSMenu(title: lang("File", "文件"))
        fileMenu.addItem(withTitle: lang("New chapter", "新建章节"), action: #selector(newChapter), keyEquivalent: "n").target = target
        let newBook = fileMenu.addItem(withTitle: lang("New book", "新建书籍"), action: #selector(newBook), keyEquivalent: "n")
        newBook.keyEquivalentModifierMask = [.command, .shift]
        newBook.target = target
        if !lightweight {
            fileMenu.addItem(withTitle: lang("New person", "新建人物"), action: #selector(newPerson), keyEquivalent: "").target = target
        }
        fileMenu.addItem(.separator())
        fileMenu.addItem(withTitle: lang("Save", "保存"), action: #selector(saveNow), keyEquivalent: "s").target = target
        let exportTitle = lang("Export Markdown", "导出 Markdown")
        let exportMenu = NSMenu(title: exportTitle)
        exportMenu.addItem(withTitle: lang("Current Chapter…", "当前章节…"), action: #selector(exportChapter), keyEquivalent: "").target = target
        exportMenu.addItem(withTitle: lang("Whole Book…", "整本正文…"), action: #selector(exportBook), keyEquivalent: "").target = target
        let exportItem = fileMenu.addItem(withTitle: exportTitle, action: nil, keyEquivalent: "")
        exportItem.submenu = exportMenu
        fileMenu.addItem(withTitle: lang("Open Manuscript Library", "打开文稿库"), action: #selector(revealLibrary), keyEquivalent: "").target = target
        fileMenu.addItem(.separator())
        fileMenu.addItem(withTitle: lang("Close", "关闭"), action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        fileItem.title = fileMenu.title
        fileItem.submenu = fileMenu
        main.addItem(fileItem)

        let editItem = NSMenuItem()
        let editMenu = NSMenu(title: lang("Edit", "编辑"))
        editMenu.addItem(withTitle: lang("Undo", "撤销"), action: NSSelectorFromString("undo:"), keyEquivalent: "z")
        let redo = editMenu.addItem(withTitle: lang("Redo", "重做"), action: NSSelectorFromString("redo:"), keyEquivalent: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: lang("Cut", "剪切"), action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: lang("Copy", "复制"), action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: lang("Paste", "粘贴"), action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: lang("Select All", "全选"), action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editMenu.addItem(.separator())
        let findItem = editMenu.addItem(withTitle: lang("Find", "查找"), action: nil, keyEquivalent: "")
        let findMenu = NSMenu(title: lang("Find", "查找"))
        for (title, key, tag, mask) in [(lang("Find…", "查找…"), "f", 1, NSEvent.ModifierFlags.command),
                                        (lang("Find Next", "查找下一个"), "g", 2, .command),
                                        (lang("Find Previous", "查找上一个"), "g", 3, [.command, .shift]),
                                        (lang("Use Selection for Find", "用所选文字查找"), "e", 7, .command)] {
            let item = findMenu.addItem(withTitle: title, action: NSSelectorFromString("performFindPanelAction:"), keyEquivalent: key)
            item.tag = tag
            item.keyEquivalentModifierMask = mask
        }
        findItem.submenu = findMenu
        let spellingItem = editMenu.addItem(withTitle: lang("Spelling", "拼写"), action: nil, keyEquivalent: "")
        let spellingMenu = NSMenu(title: lang("Spelling", "拼写"))
        spellingMenu.addItem(withTitle: lang("Show Spelling and Grammar", "显示拼写与语法"), action: NSSelectorFromString("showGuessPanel:"), keyEquivalent: ":")
        spellingMenu.addItem(withTitle: lang("Check Document Now", "立即检查文档"), action: NSSelectorFromString("checkSpelling:"), keyEquivalent: ";")
        spellingMenu.addItem(withTitle: lang("Check Spelling While Typing", "键入时检查拼写"), action: NSSelectorFromString("toggleContinuousSpellChecking:"), keyEquivalent: "")
        spellingItem.submenu = spellingMenu
        editItem.title = editMenu.title
        editItem.submenu = editMenu
        main.addItem(editItem)

        let viewItem = NSMenuItem()
        let viewMenu = NSMenu(title: lang("View", "显示"))
        viewMenu.delegate = target as? NSMenuDelegate
        let chapters = viewMenu.addItem(withTitle: lang("Hide chapters", "隐藏章节"), action: #selector(toggleChapters), keyEquivalent: "1")
        chapters.tag = chaptersTag
        chapters.target = target
        if !lightweight {
            let people = viewMenu.addItem(withTitle: lang("Show Character Tree", "显示人物树"), action: #selector(togglePeople), keyEquivalent: "2")
            people.tag = peopleTag
            people.target = target
            viewMenu.addItem(withTitle: "Ploto", action: #selector(showPloto), keyEquivalent: "3").target = target
        }
        viewMenu.addItem(.separator())
        viewMenu.addItem(withTitle: lang("Increase Font Size", "放大字号"), action: #selector(increaseFontSize), keyEquivalent: "=").target = target
        viewMenu.addItem(withTitle: lang("Decrease Font Size", "缩小字号"), action: #selector(decreaseFontSize), keyEquivalent: "-").target = target
        viewMenu.addItem(withTitle: lang("Reset Font Size", "恢复默认字号"), action: #selector(resetFontSize), keyEquivalent: "0").target = target
        viewMenu.addItem(.separator())
        let full = viewMenu.addItem(withTitle: lang("Enter Full Screen", "进入全屏"), action: #selector(NSWindow.toggleFullScreen(_:)), keyEquivalent: "f")
        full.keyEquivalentModifierMask = [.command, .control]
        viewItem.title = lang("View", "显示")
        viewItem.submenu = viewMenu
        main.addItem(viewItem)

        let windowItem = NSMenuItem()
        let windowMenu = NSMenu(title: lang("Window", "窗口"))
        windowMenu.addItem(withTitle: lang("Minimize", "最小化"), action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        windowMenu.addItem(withTitle: lang("Zoom", "缩放窗口"), action: #selector(NSWindow.performZoom(_:)), keyEquivalent: "")
        windowItem.title = lang("Window", "窗口")
        windowItem.submenu = windowMenu
        main.addItem(windowItem)
        return main
    }

    public func menuNeedsUpdate(_ menu: NSMenu) {
        let lang = pad.language
        chaptersItem?.title = pad.chaptersVisible ? lang("Hide chapters", "隐藏章节") : lang("Show chapters", "显示章节")
        peopleItem?.title = pad.overlay == .writingAids ? lang("Hide Character Tree", "隐藏人物树") : lang("Show Character Tree", "显示人物树")
    }

    // MARK: - Menu actions

    @objc func showText() { pad.overlay = pad.overlay == .text ? .none : .text }

    @objc func increaseFontSize() { pad.setFontSize(pad.style.fontSize + 1) }
    @objc func decreaseFontSize() { pad.setFontSize(pad.style.fontSize - 1) }
    @objc func resetFontSize() { pad.resetFontSize() }

    @objc func newChapter() {
        pad.overlay = .none
        pad.newChapter()
        DispatchQueue.main.async { [weak self] in self?.focusWriting() }
    }

    @objc func newBook() { pad.newBook() }
    @objc func newPerson() { pad.newPerson() }
    @objc func saveNow() { pad.saveEverything() }

    public func validateMenuItem(_ item: NSMenuItem) -> Bool {
        switch item.action {
        case #selector(exportChapter): return pad.chapterID != nil
        case #selector(exportBook): return pad.chapters.isEmpty == false
        default: return true
        }
    }

    @objc func exportChapter() { exportMarkdown(.chapter) }
    @objc func exportBook() { exportMarkdown(.book) }
    @objc func revealLibrary() {
        if !NSWorkspace.shared.open(pad.store.root) {
            showFileAlert(pad.language("Could not open the manuscript library.", "无法打开文稿库。"))
        }
    }

    private func exportMarkdown(_ scope: MarkdownExport.Scope) {
        guard let book = pad.book, let window else { return }
        let chapters = scope == .chapter ? book.chapters.filter { $0.id == pad.chapterID } : book.chapters
        guard !chapters.isEmpty else { return }
        if let current = pad.chapterDocument, chapters.contains(where: { $0.id == current.id }), !current.save() {
            return
        }

        let manuscript: MarkdownExport
        do {
            manuscript = try MarkdownExport(book: book, chapters: chapters, scope: scope, store: pad.store)
        } catch {
            showFileAlert(pad.language("Could not export. At least one chapter file could not be read.",
                                       "导出失败。至少有一个章节文件无法读取。"))
            return
        }

        let panel = NSSavePanel()
        let lang = pad.language
        panel.title = lang("Export Markdown", "导出 Markdown")
        panel.prompt = lang("Export", "导出")
        panel.nameFieldStringValue = manuscript.filename
        panel.allowedContentTypes = [UTType(filenameExtension: "md") ?? .plainText]
        panel.allowsOtherFileTypes = false
        panel.canCreateDirectories = true
        panel.isExtensionHidden = false
        panel.beginSheetModal(for: window) { [weak self] result in
            guard let self, result == .OK, let chosen = panel.url else { return }
            guard ["md", "markdown"].contains(chosen.pathExtension.lowercased()) else {
                self.showFileAlert(lang("Use the .md filename extension.", "请使用 .md 文件扩展名。"))
                return
            }
            do {
                try manuscript.write(to: chosen, outside: self.pad.store.root)
            } catch {
                self.showFileAlert(lang("Could not save the export. Choose a writable folder outside the manuscript library.",
                                        "导出文件保存失败。请选择文稿库之外可写入的文件夹。"))
            }
        }
    }

    private func showFileAlert(_ message: String) {
        guard let window else { return }
        let alert = NSAlert()
        alert.messageText = message
        alert.addButton(withTitle: pad.language("OK", "好"))
        alert.beginSheetModal(for: window)
    }

    @objc func toggleChapters() {
        pad.overlay = .none
        pad.chaptersVisible.toggle()
        pad.rememberNow()
    }

    @objc func togglePeople() { pad.toggleWritingAids() }
    @objc func showPloto() { if !pad.lightweightMode { pad.overlay = .ploto } }
}
