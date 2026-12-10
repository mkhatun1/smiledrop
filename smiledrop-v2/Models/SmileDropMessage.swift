import Foundation

struct SmileDropMessage: Identifiable {
    let id: String
    let senderID: String
    let senderSmileName: String
    let senderCountry: String
    let message: String
    let requestID: String
    let isRead: Bool
    let createdAt: Date?
    let isAutomatic: Bool
}
