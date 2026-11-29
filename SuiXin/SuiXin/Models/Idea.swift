import Foundation
import SwiftData

@Model
final class Idea {
    @Attribute(.unique) var id: UUID
    var body: String
    var createdAt: Date
    var updatedAt: Date

    init(body: String, now: Date) {
        id = UUID()
        self.body = body
        createdAt = now
        updatedAt = now
    }

    @MainActor
    static func save(_ text: String, editing idea: Idea? = nil, in context: ModelContext) throws {
        let now = Date.now
        if let idea {
            idea.body = text
            idea.updatedAt = now
        } else {
            context.insert(Idea(body: text, now: now))
        }

        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }
}
