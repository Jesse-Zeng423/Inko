import SwiftUI

enum CueAction: String, CaseIterable {
    case reply, previous, same, scene, action, narrator, delivery
    var standard: String {
        switch self {
        case .reply: "Tab"
        case .previous: "⇧Tab"
        case .same: "⌥D"
        case .scene: "⌥1"
        case .action: "⌥2"
        case .narrator: "⌥3"
        case .delivery: "⌥4"
        }
    }
    func title(_ lang: InterfaceLanguage) -> String {
        switch self {
        case .reply: lang("Reply / complete name", "换人对白 / 补全人名")
        case .previous: lang("Previous speaker", "反向切换人物")
        case .same: lang("Continue last speaker", "上一人继续说")
        case .scene: lang("Scene", "场景")
        case .action: lang("Stage direction", "舞台提示")
        case .narrator: lang("Narrator", "旁白")
        case .delivery: lang("Delivery", "语气")
        }
    }
}

struct ScriptKeys: Codable, Equatable {
    var custom: [String: String] = [:]
    var autoReturn = true
    subscript(action: CueAction) -> String {
        get { custom[action.rawValue] ?? action.standard }
        set { custom[action.rawValue] = newValue }
    }
    func action(_ key: String) -> CueAction? {
        guard !key.isEmpty else { return nil }
        return CueAction.allCases.first { self[$0] == key }
    }
    static func chord(_ event: NSEvent) -> String? {
        let mods = event.modifierFlags.intersection([.command, .shift, .option, .control])
        if event.keyCode == 48 && (mods.isEmpty || mods == .shift) { return mods.isEmpty ? "Tab" : "⇧Tab" }
        guard !mods.contains(.command), !mods.intersection([.option, .control]).isEmpty,
            let key = event.characters(byApplyingModifiers: [])?.uppercased(), key.count == 1,
            "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789".contains(key)
        else { return nil }
        return (mods.contains(.control) ? "⌃" : "") + (mods.contains(.option) ? "⌥" : "")
            + (mods.contains(.shift) ? "⇧" : "") + key
    }
}

struct ScriptKeysButton: View {
    @ObservedObject var pad: Pad
    var labeled = false
    @State private var show = false
    var body: some View {
        let title = pad.language("Screenplay shortcuts", "剧本快捷键")
        Button {
            show.toggle()
        } label: {
            HStack {
                Image(systemName: "keyboard").frame(width: 23, height: 22)
                if labeled { Text(title) }
            }.contentShape(Rectangle())
        }.buttonStyle(.plain).help(title).accessibilityLabel(title)
            .sheet(isPresented: $show) { ScriptKeysPanel(pad: pad) }
    }
}

struct ScriptKeysPanel: View {
    @ObservedObject var pad: Pad
    @Environment(\.dismiss) private var dismiss
    @State private var trialID = 0
    @State private var recording: CueAction?
    @State private var warning = ""
    @State private var monitor: Any?
    var lang: InterfaceLanguage { pad.language }
    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            controls.frame(width: 322)
            Divider().padding(.horizontal, 20)
            sample.frame(width: 324)
        }.fixedSize(horizontal: false, vertical: true).padding(22)
            .environment(\.padTheme, pad.theme)
            .environment(\.interfaceLanguage, pad.language)
            .onDisappear { stop() }
    }

    private var sample: some View {
        let names = lang == .chinese ? ["陈青", "陈禾"] : ["June", "May"]
        let text = lang(
            "Scene: Kitchen, afternoon\n△ June sets down a cup.\n\nJune: Take this one?\nMay: It has a chip.\nJune: I know.",
            "场景：厨房 · 下午\n△ 陈青放下手里的杯子。\n\n陈青：这只带走吗？\n陈禾：杯口缺了一块。\n陈青：我知道。")
        var style = pad.style
        style.typewriter = 0
        style.highlight = 0
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(lang("Try shortcuts", "快捷键预览")).font(.headline)
                Spacer()
                Button(lang("Reset sample", "重置样稿")) {
                    stop()
                    trialID += 1
                }.buttonStyle(.link)
            }
            Text(lang("Try your keys here. Your manuscript stays unchanged.", "在这里试写，不会改动正文。")).font(.callout)
                .foregroundStyle(.secondary)
            WritingView(
                trial: true, keys: pad.scriptKeys, script: true, speakers: names, documentID: "keys-\(trialID)",
                openingText: text, openingCursor: text.utf16.count, style: style, topInset: 12, sideInset: 10,
                onEdit: { _ in }
            )
            .id(trialID).frame(minHeight: 265, maxHeight: .infinity)
            .background(pad.theme.canvas, in: RoundedRectangle(cornerRadius: 9))
            .overlay(RoundedRectangle(cornerRadius: 9).stroke(pad.theme.quietLine))
            .clipShape(RoundedRectangle(cornerRadius: 9))
            .accessibilityLabel(lang("Practice dialogue", "对白试写区"))
            let key = pad.scriptKeys[.reply]
            Text(
                key.isEmpty
                    ? lang("Set a reply key to try switching speakers.", "先给换人对白设置一个快捷键。")
                    : lang(
                        "At the end of the sample, press \(key) to cue May. Three Returns insert a divider.",
                        "在样稿末尾按 \(key) 接陈禾的台词。连续按三次回车插入分割线。")
            )
            .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            HStack {
                Spacer()
                Button(lang("Done", "完成")) {
                    stop()
                    dismiss()
                }.buttonStyle(.borderedProminent)
            }
        }
    }
    private var controls: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(lang("Screenplay shortcuts", "剧本快捷键")).font(.headline)
                Spacer()
                Button(lang("Reset", "恢复默认")) {
                    stop()
                    pad.scriptKeys = ScriptKeys()
                }.buttonStyle(.link)
            }
            Text(
                lang(
                    "Press a key label to change it. Shift-Return always starts a blank line.",
                    "点按键位即可改键。Shift 回车始终另起空行。")
            ).font(.callout).foregroundStyle(.secondary)
            Divider()
            ForEach(CueAction.allCases, id: \.self) { action in
                HStack {
                    Text(action.title(lang))
                    Spacer()
                    Button {
                        if recording == action { stop() } else { listen(action) }
                    } label: {
                        let key = pad.scriptKeys[action]
                        Text(recording == action ? lang("Press keys…", "按下新键…") : key.isEmpty ? "—" : key)
                            .monospaced().frame(width: 96)
                    }.tint(recording == action ? Color.accentColor : nil)
                }
            }
            Divider()
            Toggle(
                lang("Predict after dialogue and narration", "回车预测双人对白和旁白"), isOn: $pad.scriptKeys.autoReturn
            )
            .toggleStyle(.switch).controlSize(.small)
            Text(
                warning.isEmpty
                    ? (recording == nil
                        ? lang(
                            "Use the reply shortcut at line end. Repeat to cycle speakers.",
                            "行尾按换人键接下一句，再按可轮换人物。")
                        : lang(
                            "Tab, ⇧Tab, or ⌥ / ⌃ with a letter or number. Delete clears. Esc cancels.",
                            "按 Tab、⇧Tab 或 ⌥ / ⌃ 加字母或数字。Delete 清除，Esc 取消。")) : warning
            )
            .foregroundStyle(warning.isEmpty ? Color.secondary : .orange).font(.callout).fixedSize(
                horizontal: false, vertical: true)
        }
    }
    func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        recording = nil
        warning = ""
    }
    func listen(_ action: CueAction) {
        stop()
        recording = action
        let target = NSApp.keyWindow
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            guard
                event.window === target || event.window?.attachedSheet === target
                    || event.window?.sheetParent === target
            else {
                stop()
                return event
            }
            if event.keyCode == 53 {
                stop()
                return nil
            }
            if event.modifierFlags.contains(.command) {
                stop()
                return event
            }
            let clearing = [51, 117].contains(event.keyCode)
            guard let key = clearing ? "" : ScriptKeys.chord(event) else {
                warning = lang("Use Tab, ⇧Tab or ⌥ / ⌃ with a letter or digit.", "请用 Tab、⇧Tab，或 ⌥ / ⌃ 加字母或数字。")
                return nil
            }
            if let used = pad.scriptKeys.action(key), used != action {
                warning = lang("Already used by ", "该快捷键已用于") + used.title(lang)
                return nil
            }
            pad.scriptKeys[action] = key
            stop()
            return nil
        }
    }
}
