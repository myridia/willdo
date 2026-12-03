import Foundation

struct Document {
    let id: String
    var rev: String
    let type: String
    let doc: String
    var seq: Int64?
    var pending: Bool
    var deleted: Bool
    var updatedAt: Int64
}

struct NoteDocument: Codable {
    var type: String
    var schema: Int
    var title: String
    var content: String
    var updated_at: Int64?

    enum CodingKeys: String, CodingKey {
        case type
        case schema
        case title
        case content
        case updated_at
    }
}
