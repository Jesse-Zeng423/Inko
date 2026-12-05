import Foundation

/// One open Markdown file. Text is held here, not published, so typing never
/// pushes anything back into the text view and never disturbs a composition.
final class Document: ObservableObject {
    let id: String
    let url: URL
    private(set) var text: String
    private var savedText: String
    private var provider: (() -> String)?
    private var stamp: Date?
    private let store: Store
    private var timer: Timer?
    private var report: (PadError) -> Void

    /// Autosave waits this long after the last keystroke.
    static var quiet: TimeInterval = 0.8

    init(id: String, url: URL, store: Store, report: @escaping (PadError) -> Void = { _ in }) {
        self.id = id
        self.url = url
        self.store = store
        self.report = report
        let read = store.readText(at: url)
        self.text = read.text
        self.savedText = read.text
        self.stamp = read.stamp
    }

    /// The text view keeps the writing; we only pull a snapshot when it is time to
    /// save. Nothing is read or written on every keystroke.
    func touched(by provider: @escaping () -> String) {
        self.provider = provider
        timer?.invalidate()
        let next = Timer(timeInterval: Document.quiet, repeats: false) { [weak self] _ in
            self?.save()
        }
        RunLoop.main.add(next, forMode: .common)
        timer = next
    }

    @discardableResult
    func save() -> Bool {
        timer?.invalidate()
        timer = nil
        if let provider { text = provider() }
        provider = nil
        guard text != savedText else { return true }
        do {
            stamp = try store.writeText(text, to: url, expecting: stamp)
            savedText = text
            return true
        } catch let error as PadError {
            report(error)
            return false
        } catch {
            report(.couldNotSave)
            return false
        }
    }

    /// Used after the writer asks to try again: take the text as it stands now.
    func forgetDiskStamp() { stamp = store.modified(url) }
}
