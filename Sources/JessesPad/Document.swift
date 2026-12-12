import Foundation
import Combine

/// One open Markdown file. Text is held here, not published, so typing never
/// pushes anything back into the text view and never disturbs a composition.
final class Document: ObservableObject {
    let didStartEditing = PassthroughSubject<Void, Never>()
    let saveFailed = PassthroughSubject<Void, Never>()
    let didSave = PassthroughSubject<Void, Never>()
    let id: String
    let url: URL
    private(set) var text: String
    private var savedText: String
    private var provider: (() -> String)?
    private var stamp: Date?
    private let store: Store
    private var checkpoint: Timer?
    private var timer: Timer?
    private var report: (PadError) -> Void

    /// Autosave waits this long after the last keystroke.
    static var maximumDelay: TimeInterval = 5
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
        if let pending = try? String(contentsOf:store.draft(url),encoding:.utf8), pending != read.text,
           store.snapshots(url).first.map({store.readText(at:$0).text}) != pending {
            do { try store.snapshot(pending,at:url,force:true) }
            catch { report(.couldNotSave) }
        }
    }

    /// The text view keeps the writing; we only pull a snapshot when it is time to
    /// save. Nothing is read or written on every keystroke.
    func touched(by provider: @escaping () -> String) {
        if self.provider == nil {
            didStartEditing.send()
            // A continuous burst must reach the actual Markdown file, too.
            let pulse = Timer(timeInterval: Document.maximumDelay, repeats: false) { [weak self] _ in
                self?.save()
            }
            RunLoop.main.add(pulse, forMode: .common)
            checkpoint = pulse
        }
        self.provider = provider
        timer?.invalidate()
        let next = Timer(timeInterval: Document.quiet, repeats: false) { [weak self] _ in
            self?.save()
        }
        RunLoop.main.add(next, forMode: .common)
        timer = next
    }

    @discardableResult
    func save(confirm: Bool = false) -> Bool {
        let hadEdits = provider != nil
        timer?.invalidate()
        timer = nil
        checkpoint?.invalidate()
        checkpoint = nil
        if let provider { text = provider() }
        provider = nil
        guard !text.utf8.elementsEqual(savedText.utf8) else {
            if let draft = try? String(contentsOf: store.draft(url), encoding:.utf8), draft == text {
                try? FileManager.default.removeItem(at:store.draft(url))
            }
            if hadEdits || confirm { didSave.send() }
            return true
        }
        do {
            try store.writeAtomically(Data(text.utf8), to: store.draft(url))
            guard let disk = try? String(contentsOf: url, encoding: .utf8), disk.utf8.elementsEqual(savedText.utf8)
            else { throw PadError.changedElsewhere }
            if !savedText.isEmpty { try store.snapshot(savedText, at: url) }
            stamp = try store.writeText(text, to: url, expecting: stamp)
            try? FileManager.default.removeItem(at: store.draft(url))
            savedText = text
            didSave.send()
            return true
        } catch let error as PadError {
            saveFailed.send()
            report(error)
            return false
        } catch {
            saveFailed.send()
            report(.couldNotSave)
            return false
        }
    }

    /// Used after the writer asks to try again: take the text as it stands now.
    func forgetDiskStamp() {
        if !FileManager.default.fileExists(atPath:url.path) {
            do {
                try Data().write(to:url,options:.withoutOverwriting)
                savedText = ""
                stamp = store.modified(url)
            } catch { report(.couldNotSave) }
            return
        }
        guard let other = try? String(contentsOf: url, encoding: .utf8) else { return }
        do {
            try store.snapshot(other, at: url, force: true)
            savedText = other
            stamp = store.modified(url)
        } catch { report(.couldNotSave) }
    }

    deinit { checkpoint?.invalidate(); timer?.invalidate() }
}
