import SwiftUI

struct ModePicker: View {
    @ObservedObject var pad: Pad
    var body: some View {
        let lang = pad.language
        let script = pad.story.script == true
        Menu {
            Picker(
                "",
                selection: Binding(
                    get: { script },
                    set: { value in
                        guard pad.flush() else { return }
                        pad.updateStory { $0.script = value }
                    })
            ) {
                Text(lang("Novel", "小说")).tag(false)
                Text(lang("Screenplay", "剧本")).tag(true)
            }.pickerStyle(.inline)
        } label: {
            Text(script ? lang("Screenplay", "剧本") : lang("Novel", "小说")).font(UIType.note)
        }.menuStyle(.borderlessButton).fixedSize().foregroundStyle(pad.theme.secondary)
            .help(lang("Format for this book", "切换本书的写作格式"))
    }
}

enum ScriptLine {
    static let labels = ["场景", "动作", "旁白", "Scene", "Action", "Narrator"]
    // Colons and punctuation in a delivery note are not part of the name.
    static func separator(_ line: String) -> String.Index? {
        var depth = 0
        for i in line.indices {
            switch line[i] {
            case "（", "(": depth += 1
            case "）", ")": depth = max(0, depth - 1)
            case "：", ":": if depth == 0 { return i }
            default: break
            }
        }
        return nil
    }

    static func speaker(_ label: String) -> String {
        String(label.prefix { $0 != "（" && $0 != "(" }).trimmingCharacters(in: .whitespaces)
    }

    static func isDirection(_ line: String) -> Bool {
        line.hasPrefix("△") || (line.first == "（" && line.last == "）") || (line.first == "(" && line.last == ")")
    }

    static func sameLabel(_ a: String, _ b: String) -> Bool {
        if a == b { return true }
        guard let i = labels.firstIndex(of: a), let j = labels.firstIndex(of: b) else { return false }
        return i % 3 == j % 3
    }

    static func prefix(_ line: String) -> String? {
        if line.drop(while: { $0.isWhitespace }).first == "△" || line.first == "（" || line.first == "(" { return nil }
        guard let stop = ScriptLine.separator(line) else { return nil }
        if stop != line.startIndex, line[line.index(before: stop)].isNumber,
            line[line.index(after: stop)...].first?.isNumber == true
        {
            return nil
        }
        let name = String(line[..<stop]).trimmingCharacters(in: .whitespaces)
        let base = speaker(name)
        guard !base.isEmpty, base.count <= 36, !base.contains(where: { "。！？.?!，,「」“”".contains($0) }) else {
            return nil
        }
        return name
    }
    static func next(_ line: String, names: [String], chinese: Bool, replyAfterNarration: String? = nil) -> String? {
        guard let label = prefix(line), let end = ScriptLine.separator(line) else { return nil }
        let colon = chinese ? "：" : ": "
        if label == "旁白" || label == "Narrator" {
            return (replyAfterNarration ?? (chinese ? "旁白" : "Narrator")) + colon
        }
        guard !line[line.index(after: end)...].trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
        if labels.contains(label) { return nil }
        let name = ScriptLine.speaker(label)
        guard names.count == 2, names.contains(name), let other = names.first(where: { $0 != name }) else {
            return nil
        }
        return other + colon
    }
}

struct ScriptBar: View {
    @ObservedObject var pad: Pad
    var lang: InterfaceLanguage { pad.language }
    var body: some View {
        HStack(spacing: 14) {
            Button(lang("Scene", "场景")) { pad.editor?.setCue(lang("Scene", "场景")) }.buttonStyle(InkoButton())
            Button(lang("Stage direction", "舞台提示")) { pad.editor?.runCue(.action) }
                .buttonStyle(InkoButton())
                .help(lang("Describe what happens on a separate line, e.g. △ June closes the door.",
                           "另起一行描述画面，例如 △ 陈青轻轻关上门。"))
            Button(lang("Narrator", "旁白")) { pad.editor?.setCue(lang("Narrator", "旁白")) }.buttonStyle(InkoButton())
            Menu {
                ForEach(pad.lightweightMode ? [] : pad.people) { person in
                    Button(pad.displayName(person)) { pad.editor?.setCue(person.name) }
                }
                if !pad.lightweightMode {
                    Divider()
                    Button(lang("New character…", "新建人物…")) { pad.newPerson() }
                }
                Button(lang("Enter name…", "手动填写…")) { pad.editor?.setCue(lang("Name", "人物"), selectName: true) }
            } label: {
                Text(lang("Dialogue", "对白"))
            }.menuStyle(.borderlessButton).fixedSize()
            Button(lang("Delivery", "语气")) { pad.editor?.delivery() }.buttonStyle(InkoButton())
            Spacer()
            ScriptKeysButton(pad: pad)
        }.font(UIType.note).foregroundStyle(pad.theme.secondary)
    }
}

extension PadTextView {
    func currentLine() -> (NSString, NSRange, String) {
        scriptRow(at: selectedRange().location)
    }

    func scriptRow(at offset: Int) -> (NSString, NSRange, String) {
        let source = string as NSString
        let line = source.paragraphRange(
            for: NSRange(location: min(max(0, offset), source.length), length: 0))
        let body = source.substring(with: line).trimmingCharacters(in: .newlines)
        return (source, NSRange(location: line.location, length: body.utf16.count), body)
    }

    func setCue(_ name: String, selectName: Bool = false) {
        guard screenwriting, !hasMarkedText() else { return }
        window?.makeFirstResponder(self)
        let (_, range, body) = currentLine()
        guard NSMaxRange(selectedRange()) <= NSMaxRange(range) else { return }
        var target = NSRange(location: range.location, length: 0)
        var replacement = name + (chinese ? "：" : ": ")
        if let label = ScriptLine.prefix(body), let stop = ScriptLine.separator(body) {
            let current = ScriptLine.speaker(label)
            let nameRange = (body as NSString).range(of: current)
            if ScriptLine.sameLabel(current, name) {
                if selectName { setSelectedRange(NSRange(location: range.location + nameRange.location, length: nameRange.length)) }
                return
            }
            if (ScriptLine.labels + speakers + ["人物", "Name"]).contains(current) {
                if !ScriptLine.labels.contains(current) && !ScriptLine.labels.contains(name) {
                    // Reassign the line without erasing the writer's delivery note.
                    target = NSRange(location: range.location + nameRange.location, length: nameRange.length)
                    replacement = name
                } else if label != current {
                    target.location = NSMaxRange(range)
                    replacement = "\n" + replacement
                } else {
                    target.length = body[...stop].utf16.count
                    if body[body.index(after: stop)...].first == " " { target.length += 1 }
                }
            }
        } else if ScriptLine.isDirection(body) {
            target.location = NSMaxRange(range)
            replacement = "\n" + replacement
        }
        insertText(replacement, replacementRange: target)
        if selectName {
            setSelectedRange(NSRange(location: target.location + (replacement.hasPrefix("\n") ? 1 : 0), length: name.utf16.count))
        }
    }

    func delivery(at location: Int? = nil) {
        guard screenwriting, !hasMarkedText() else { return }
        let selection = selectedRange()
        let offset = location ?? selection.location
        let (source, range, body) = scriptRow(at: offset)
        guard location != nil || NSMaxRange(selection) <= NSMaxRange(source.paragraphRange(
            for: NSRange(location: range.location, length: 0))),
            let cue = ScriptLine.prefix(body), !ScriptLine.labels.contains(ScriptLine.speaker(cue)),
            let stop = ScriptLine.separator(body) else { return }
        window?.makeFirstResponder(self)
        let head = body[..<stop]
        if let open = head.firstIndex(where: { $0 == "（" || $0 == "(" }) {
            let start = head.index(after: open)
            let close: Character = head[open] == "（" ? "）" : ")"
            let end = head[start...].lastIndex(of: close) ?? head.endIndex
            let note = NSRange(start..<end, in: body)
            setSelectedRange(NSRange(location: range.location + note.location, length: note.length))
            return
        }
        let point = range.location + head.prefix(while: { $0.isWhitespace }).utf16.count + cue.utf16.count
        setSelectedRange(NSRange(location: point, length: 0))
        insertText(chinese ? "（）" : "()", replacementRange: NSRange(location: point, length: 0))
        setSelectedRange(NSRange(location: point + 1, length: 0))
    }

    func styleScript(_ range: NSRange) {
        guard let storage = textStorage, let style = flow, !hasMarkedText(), range.length > 0 else { return }
        // The change may begin at the previous paragraph's final character.
        // All styling offsets must start at the actual paragraph boundary.
        guard range.location < storage.length else { return }
        let text = storage.string as NSString
        let limit = range.location + min(range.length,storage.length-range.location)
        let base = scriptAttributes(style)
        storage.beginEditing()
        defer { storage.endEditing() }
        var i = range.location
        while i < limit {
            let row = text.paragraphRange(for: NSRange(location: i, length: 0))
            guard row.length > 0, NSMaxRange(row) <= storage.length, NSMaxRange(row) > i else { break }
            let line = text.substring(with: row)
            storage.setAttributes(base, range: row)
            if let cue = ScriptLine.prefix(line), let stop = ScriptLine.separator(line) {
                let scene = cue == "场景" || cue == "Scene"
                let size = CGFloat(style.fontSize)
                let markLength = line[...stop].utf16.count
                guard markLength > 0, markLength <= row.length else { break }
                let mark = NSRange(location: row.location, length: scene ? row.length : markLength)
                storage.addAttribute(.foregroundColor, value: theme.accentNS, range: mark)
                if !ScriptLine.labels.contains(cue) {
                    // Spacing belongs to the colon glyph only, never the saved text.
                    storage.addAttribute(
                        .kern, value: size * 0.55, range: NSRange(location: row.location + markLength - 1, length: 1))
                    let p = style.paragraphStyle.mutableCopy() as! NSMutableParagraphStyle
                    p.firstLineHeadIndent = 0
                    p.headIndent = size * 2
                    storage.addAttribute(.paragraphStyle, value: p, range: row)
                }
            }
            i = NSMaxRange(row)
        }
    }

    func scriptAttributes(_ style: WritingStyle) -> [NSAttributedString.Key: Any] {
        var plain = style
        plain.indent = 0
        return plain.attributes(for: theme)
    }

    // Only remove a complete, recognized cue at its boundary. A normal word or
    // an unfinished IME composition must continue to use AppKit deletion.
    func deleteCue() -> Bool {
        guard screenwriting, !hasMarkedText(), selectedRange().length == 0 else { return false }
        let (source, range, line) = currentLine()
        if line.hasPrefix("△") {
            let length = line.hasPrefix("△ ") ? 2 : 1
            guard selectedRange().location == range.location + length else { return false }
            insertText("", replacementRange: NSRange(location: range.location, length: length))
            return true
        }
        if (line == "（）" || line == "()") && selectedRange().location == range.location + 1 {
            insertText("", replacementRange: range)
            return true
        }
        guard let label = ScriptLine.prefix(line), let stop = ScriptLine.separator(line)
        else { return false }
        let length = line[...stop].utf16.count
        let at = selectedRange().location - range.location
        guard at == length || (at == length + 1 && line[line.index(after: stop)...].first == " ") else {
            return false
        }
        guard
            ScriptLine.labels.contains(label) || speakers.contains(label) || ["Name", "人物"].contains(label)
                || sceneCast(source, NSRange(location: range.location, length: 0)).recent.contains(label)
        else { return false }
        breakUndoCoalescing()
        insertText("", replacementRange: NSRange(location: range.location, length: at))
        breakUndoCoalescing()
        return true
    }

}

struct SceneCast {
    var recent: [String] = []
    var roster: [String] = []
    var pair: [String] {
        if recent.count == 2 { return recent }
        return recent.count == 1 && roster.count == 2 ? roster : []
    }
    var narrationReply: String? {
        if recent.count >= 2 { return recent[1] }
        if recent.count == 1 && roster.count == 2 { return roster[1] }
        return recent.first
    }
    var order: [String] {
        guard let last = recent.first else { return roster }
        let others = roster.filter { !recent.contains($0) }
        if recent.count == 1 { return others + [last] }
        return Array(recent.dropFirst()) + [last] + others
    }
}

extension PadTextView {
    // Look backward only, never crossing a scene heading or indexing the whole manuscript.
    func sceneCast(_ text: NSString, _ current: NSRange) -> SceneCast {
        var cast = SceneCast()
        var end = NSMaxRange(current)
        let limit = max(0, end - 24000)
        for _ in 0..<120 {
            guard end > limit else { break }
            let range = text.paragraphRange(for: NSRange(location: end - 1, length: 0))
            let start = range.location
            guard start < end, start >= limit else { break }
            let line = text.substring(with: NSRange(location: start, length: end - start)).trimmingCharacters(
                in: .newlines)
            end = start
            guard let label = ScriptLine.prefix(line) else { continue }
            if ["场景", "Scene"].contains(label) { break }
            guard !ScriptLine.labels.contains(label), let stop = ScriptLine.separator(line),
                !line[line.index(after: stop)...].trimmingCharacters(in: .whitespaces).isEmpty
            else { continue }
            let name = ScriptLine.speaker(label)
            if !name.isEmpty, !["人物", "Name"].contains(name), !cast.recent.contains(name) {
                cast.recent.append(name)
            }
        }
        cast.roster = cast.recent
        for name in speakers where !name.isEmpty && !cast.roster.contains(name) { cast.roster.append(name) }
        return cast
    }

    // A standalone direction is separate from a speaker's inline delivery note.
    var insideDirection: Bool {
        guard screenwriting, !hasMarkedText(), selectedRange().length == 0 else { return false }
        let (_, range, line) = currentLine()
        return selectedRange().location + 1 == NSMaxRange(range)
            && !line.hasPrefix("△") && ScriptLine.isDirection(line)
    }

    private func insertDirection() {
        window?.makeFirstResponder(self)
        let (_, range, line) = currentLine()
        let at = selectedRange()
        if NSMaxRange(at) > NSMaxRange(range) { return }
        if line.hasPrefix("△") {
            let length = line.hasPrefix("△ ") ? 2 : 1
            setSelectedRange(NSRange(location: range.location + length, length: range.length - length))
            return
        }
        if ScriptLine.isDirection(line) {
            setSelectedRange(NSRange(location: range.location + 1, length: range.length - 2))
            return
        }
        let wraps = at.length > 0 && at == range
        if at.length > 0 && !wraps { return }
        let blank = line.trimmingCharacters(in: .whitespaces).isEmpty
        let emptyCue = ScriptLine.prefix(line).map { label in
            (speakers + ScriptLine.labels + ["Name", "人物"]).contains(label)
                && ScriptLine.separator(line).map {
                    line[line.index(after: $0)...].trimmingCharacters(in: .whitespaces).isEmpty
                } == true
        } ?? false
        let legacy = ["动作", "Action"].contains(ScriptLine.prefix(line) ?? "")
        let replace = blank || wraps || emptyCue || legacy
        let target = replace ? range : NSRange(location: NSMaxRange(range), length: 0)
        let lead = replace ? "" : "\n"
        var body = wraps ? line : ""
        if legacy, let stop = ScriptLine.separator(line) {
            body = String(line[line.index(after: stop)...].drop(while: { $0.isWhitespace }))
        }
        let value = lead + "△ " + body
        breakUndoCoalescing()
        insertText(value, replacementRange: target)
        breakUndoCoalescing()
        let cursor = target.location + value.utf16.count
        if cursor <= (textStorage?.length ?? 0) {
            setSelectedRange(NSRange(location: cursor, length: 0))
            requestFollow()
        }
    }

    @discardableResult func runCue(_ action: CueAction) -> Bool {
        guard screenwriting, !hasMarkedText() else { return false }
        if action == .action {
            insertDirection()
            return true
        }
        if action == .delivery {
            delivery()
            return true
        }
        guard selectedRange().length == 0 else { return false }
        let (text, range, line) = currentLine()
        guard selectedRange().location == NSMaxRange(range) else { return false }
        let colon = chinese ? "：" : ": "
        let label = ScriptLine.prefix(line)
        let blank = line.trimmingCharacters(in: .whitespaces).isEmpty
        let cast = sceneCast(text, range)
        let emptyCue =
            label.map { (ScriptLine.labels + cast.roster + ["人物", "Name"]).contains($0) } == true
            && ScriptLine.separator(line).map {
                line[line.index(after: $0)...].trimmingCharacters(in: .whitespaces).isEmpty
            } == true
        var target = range
        var prefix = ""
        let cue: String
        switch action {
        case .scene: cue = chinese ? "场景" : "Scene"
        case .narrator: cue = chinese ? "旁白" : "Narrator"
        default:
            let order = cast.order
            if !blank, label == nil, action == .reply,
                let match = order.first(where: { $0.localizedCaseInsensitiveCompare(line) == .orderedSame })
                    ?? order.first(where: { $0.lowercased().hasPrefix(line.lowercased()) })
            {
                insertText(match + colon, replacementRange: range)
                return true
            }
            if action == .same, let last = cast.recent.first {
                cue = last
            } else if ["旁白","Narrator"].contains(label ?? ""), !emptyCue, action == .reply {
                cue = cast.narrationReply ?? (chinese ? "旁白" : "Narrator")
            } else if order.isEmpty {
                if line.isEmpty && range.location == 0 && action == .reply {
                    setCue(chinese ? "场景" : "Scene")
                    return true
                }
                cue = chinese ? "人物" : "Name"
            } else if emptyCue, let label, let i = order.firstIndex(of: label) {
                cue = order[(i + (action == .previous ? order.count - 1 : 1)) % order.count]
            } else if action == .previous {
                cue = order.last!
            } else {
                cue = order[0]
            }
        }
        if let label, ScriptLine.sameLabel(label, cue), action == .scene || action == .narrator || emptyCue {
            return true
        }
        if !blank && !emptyCue {
            target = selectedRange()
            prefix = "\n"
        }
        breakUndoCoalescing()
        insertText(prefix + cue + colon, replacementRange: target)
        breakUndoCoalescing()
        if ["人物", "Name"].contains(cue) {
            setSelectedRange(NSRange(location: target.location + prefix.utf16.count, length: cue.utf16.count))
        }
        return true
    }
}
