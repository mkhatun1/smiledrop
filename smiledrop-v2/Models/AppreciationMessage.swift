import Foundation

struct AppreciationMessage: Identifiable {
    let id: String
    let smileDropID: String
    let senderID: String
    let senderSmileName: String
    let senderCountry: String
    let message: String
    let isRead: Bool
    let createdAt: Date?
}
