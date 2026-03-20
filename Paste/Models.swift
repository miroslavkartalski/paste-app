import Foundation

struct Pinboard: Identifiable, Codable, Equatable {
    let id: UUID
    var name: String
    var color: String?
    var createdAt: Date

    enum CodingKeys: String, CodingKey {
        case id, name, color
        case createdAt = "created_at"
    }
}

struct Clip: Identifiable, Codable, Equatable {
    let id: UUID
    var content: String
    var type: ClipType
    var title: String?
    var pinned: Bool
    var createdAt: Date

    enum ClipType: String, Codable {
        case text, url, code

        var icon: String {
            switch self {
            case .text: return "doc.text"
            case .url: return "link"
            case .code: return "chevron.left.forwardslash.chevron.right"
            }
        }

        var label: String {
            switch self {
            case .text: return "Text"
            case .url: return "Link"
            case .code: return "Code"
            }
        }
    }

    var sourceApp: String?
    var sourceAppName: String?

    enum CodingKeys: String, CodingKey {
        case id, content, type, title, pinned
        case createdAt = "created_at"
        case sourceApp = "source_app"
        case sourceAppName = "source_app_name"
    }
}
