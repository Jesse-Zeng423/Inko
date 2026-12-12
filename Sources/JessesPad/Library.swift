import Foundation

struct NamedItem: Codable, Identifiable, Equatable {
    var id: String
    var name: String
}

struct LastOpened: Codable, Equatable {
    var book: String?
    var chapter: String?
    var person: String?
    var cursor: Int?
    var chaptersVisible: Bool = true
}

struct LibraryFile: Codable, Equatable {
    var books: [NamedItem] = []
    var lastOpened: LastOpened = LastOpened()
}

struct BookFile: Codable, Equatable {
    var id: String
    var name: String
    var chapters: [NamedItem] = []
    var people: [NamedItem] = []
    var details: StoryData?
    var writingAids: WritingAids? = nil
}

enum PadError: Error, Equatable {
    case couldNotSave
    case changedElsewhere
    case couldNotOpenBook

    /// One or two short sentences: what happened, and what to do.
    var sentence: String { message(.english) }

    func message(_ lang: InterfaceLanguage) -> String {
        switch self {
        case .couldNotSave: return lang("This could not be saved. Your text is still open. Try again.", "保存失败。文字仍保留在编辑器里，请重试。")
        case .changedElsewhere: return lang("File changed on disk. Retry archives the disk version before saving yours.", "磁盘文件已更改。重试会先将外部版本存入历史，再保存当前文字。")
        case .couldNotOpenBook: return lang("This book could not be opened. Choose it again.", "无法打开这本书，请重新选择。")
        }
    }
}

func newID(_ prefix: String) -> String {
    prefix + "-" + UUID().uuidString.lowercased().replacingOccurrences(of: "-", with: "").prefix(12)
}
