import SwiftUI

enum InterfaceLanguage: String, CaseIterable {
    case english = "en"
    case chinese = "zh-Hans"

    var label: String { self == .english ? "EN" : "中文" }
    var name: String { self == .english ? "English" : "简体中文" }

    func callAsFunction(_ english: String, _ chinese: String) -> String {
        self == .chinese ? chinese : english
    }
}

private struct InterfaceLanguageKey: EnvironmentKey {
    static let defaultValue = InterfaceLanguage.english
}

extension EnvironmentValues {
    var interfaceLanguage: InterfaceLanguage {
        get { self[InterfaceLanguageKey.self] }
        set { self[InterfaceLanguageKey.self] = newValue }
    }
}
