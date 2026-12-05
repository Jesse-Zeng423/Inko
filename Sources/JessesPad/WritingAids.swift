import Foundation

struct WritingAids: Codable, Equatable {
    var links: [CastLink] = []
    var plans: [Int: ChapterPlan] = [:]

    private enum CodingKeys: String, CodingKey { case links, plans }
    private enum LegacyKeys: String, CodingKey { case points }
    private struct LegacyPoint: Decodable { let event: String }

    init() {}

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        links = try values.decodeIfPresent([CastLink].self, forKey: .links) ?? []
        plans = try values.decodeIfPresent([Int: ChapterPlan].self, forKey: .plans) ?? [:]
        let legacy = try decoder.container(keyedBy: LegacyKeys.self)
        let points = try legacy.decodeIfPresent([Int: LegacyPoint].self, forKey: .points) ?? [:]
        for (chapter, point) in points where !point.event.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            var plan = plans[chapter] ?? ChapterPlan()
            let goal = plan.goal.trimmingCharacters(in: .whitespacesAndNewlines)
            if goal != point.event.trimmingCharacters(in: .whitespacesAndNewlines) {
                plan.goal = goal.isEmpty ? point.event : plan.goal + "\n\n" + point.event
            }
            plans[chapter] = plan
        }
    }

    mutating func removePerson(_ id: String) {
        for index in links.indices { links[index].members.removeAll { $0 == id } }
        links.removeAll { $0.members.count < 2 }
    }

    static let chapterLimit = 9_999

    static func allowsChapter(_ chapter: Int) -> Bool { (1...chapterLimit).contains(chapter) }
}

struct CastLink: Codable, Equatable, Identifiable {
    enum Kind: String, Codable, CaseIterable { case relationship, group }
    var id = UUID()
    var kind: Kind
    var name: String
    var members: [String]
}

struct ChapterPlan: Codable, Equatable {
    var goal = ""
    var needsReview = false

    var isEmpty: Bool { goal.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !needsReview }
}
