import AppKit

/// Renders the app's own window to PNG files so the visual checks can be run
/// against real pixels. Only used when the app is started with `--capture`.
enum Capture {
    static func run(pad: Pad, window: NSWindow, into folder: URL) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var steps: [(String, () -> Void)] = []

        steps.append(("1-editor", {
            pad.language = .chinese
            pad.theme = .paper
            pad.chaptersVisible = false
            pad.overlay = .none
        }))
        steps.append(("2-chapters", {
            pad.chaptersVisible = true
        }))
        steps.append(("3-people", {
            pad.overlay = .writingAids
            if let first = pad.people.first { pad.openPerson(first.id) }
        }))
        steps.append(("4-text", {
            pad.overlay = .text
        }))
        steps.append(("focus", {
            pad.overlay = .none
            pad.focusMode = true
            pad.theme = .graphite
        }))
        steps.append(("5-narrow", {
            pad.focusMode = false
            pad.language = .english
            pad.theme = .parchment
            pad.overlay = .none
            window.setContentSize(NSSize(width: 760, height: 520))
        }))
        steps.append(("6-text-narrow", {
            pad.overlay = .text
        }))
        steps.append(("7-books", {
            window.setContentSize(NSSize(width: 1120, height: 760))
            pad.overlay = .books
        }))
        steps.append(("8-empty", {
            pad.overlay = .none
            if let other = pad.books.last(where: { $0.id != pad.book?.id }) { pad.openBook(other.id) }
        }))
        steps.append(("9-renaming", {
            if let first = pad.books.first { pad.openBook(first.id) }
            pad.overlay = .writingAids
            pad.renaming = pad.people.first?.id
        }))
        steps.append(("10-deleting", {
            pad.renaming = nil
            pad.deleting = pad.chapters.first?.id
        }))
        steps.append(("11-problem", {
            pad.deleting = nil
            pad.show(.couldNotSave) {}
        }))

        var delay = 0.9
        for (name, change) in steps {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                change()
            }
            delay += 0.5
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                write(window: window, to: folder.appendingPathComponent(name + ".png"))
            }
            delay += 0.4
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + delay + 0.4) {
            let buttons = [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton]
            let hidden = buttons.allSatisfy { window.standardWindowButton($0)?.isHidden ?? true }
            let report = "traffic lights hidden: \(hidden)\n"
            try? report.write(to: folder.appendingPathComponent("window.txt"), atomically: true, encoding: .utf8)
            NSApp.terminate(nil)
        }
    }

    private static func write(window: NSWindow, to url: URL) {
        guard let frame = window.contentView?.superview ?? window.contentView else { return }
        frame.displayIfNeeded()
        guard let rep = frame.bitmapImageRepForCachingDisplay(in: frame.bounds) else { return }
        frame.cacheDisplay(in: frame.bounds, to: rep)
        guard let data = rep.representation(using: .png, properties: [:]) else { return }
        try? data.write(to: url)
    }
}
