//
//  SafetyService.swift
//  smiledrop-v2
//
//  Created by Mahfuza Khatun on 8/19/26.
//

import Foundation
import FirebaseAuth
import FirebaseFirestore

// MARK: - Report Reasons

enum ReportReason: String, CaseIterable, Identifiable {
    case harassment = "Harassment or bullying"
    case hate = "Hateful or discriminatory content"
    case sexual = "Sexual or inappropriate content"
    case threat = "Threatening or unsafe content"
    case spam = "Spam or scam"
    case personalInformation = "Sharing personal information"
    case other = "Other"

    var id: String { rawValue }
}


// MARK: - Safety Error

enum SafetyError: LocalizedError {
    case emptyMessage
    case messageTooLong
    case objectionableContent
    case personalInformation
    case noAuthenticatedUser
    case cannotBlockSelf

    var errorDescription: String? {
        switch self {

        case .emptyMessage:
            return "Please enter a kindness message."

        case .messageTooLong:
            return "Your message must be 200 characters or fewer."

        case .objectionableContent:
            return """
            This message doesn't meet Smile Drop's kindness guidelines. \
            Please revise it and keep it supportive and respectful.
            """

        case .personalInformation:
            return """
            Please don't include phone numbers, email addresses, links, \
            social media handles, or other contact information.
            """

        case .noAuthenticatedUser:
            return "Please sign in again."

        case .cannotBlockSelf:
            return "You cannot block your own account."
        }
    }
}


// MARK: - Safety Service

final class SafetyService {

    static let shared = SafetyService()

    private let db = Firestore.firestore()

    private init() {}

    // MARK: Message Validation

    func validateKindnessMessage(_ text: String) throws -> String {

        let cleanMessage = text.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        guard !cleanMessage.isEmpty else {
            throw SafetyError.emptyMessage
        }

        guard cleanMessage.count <= 200 else {
            throw SafetyError.messageTooLong
        }

        if containsPersonalContactInformation(cleanMessage) {
            throw SafetyError.personalInformation
        }

        if containsBlockedContent(cleanMessage) {
            throw SafetyError.objectionableContent
        }

        return cleanMessage
    }


    // MARK: Personal Information Filter

    private func containsPersonalContactInformation(
        _ message: String
    ) -> Bool {

        // URLs, email addresses and phone numbers.
        if let detector = try? NSDataDetector(
            types:
                NSTextCheckingResult.CheckingType.link.rawValue |
                NSTextCheckingResult.CheckingType.phoneNumber.rawValue
        ) {

            let range = NSRange(
                message.startIndex..<message.endIndex,
                in: message
            )

            if detector.firstMatch(
                in: message,
                options: [],
                range: range
            ) != nil {
                return true
            }
        }

        // Social-media handles.
        let handlePattern = #"(?<!\w)@[A-Za-z0-9._]{2,}"#

        if message.range(
            of: handlePattern,
            options: .regularExpression
        ) != nil {
            return true
        }

        return false
    }


    // MARK: Objectionable Content Filter

    private func containsBlockedContent(
        _ message: String
    ) -> Bool {

        let normalized = message
            .lowercased()
            .replacingOccurrences(
                of: #"[^a-z0-9\s]"#,
                with: " ",
                options: .regularExpression
            )
            .replacingOccurrences(
                of: #"\s+"#,
                with: " ",
                options: .regularExpression
            )

        /*
         Smile Drop is intentionally stricter than a normal messaging app.
         The purpose is encouragement, not unrestricted communication.
        */

        let blockedPhrases = [
            "kill yourself",
            "kys",
            "go die",
            "i will kill you",
            "i'm going to kill you",
            "im going to kill you",
            "i hate you",
            "you are worthless",
            "you're worthless",
            "youre worthless",
            "you are ugly",
            "you're ugly",
            "youre ugly",
            "you are stupid",
            "you're stupid",
            "youre stupid",
            "you are an idiot",
            "nude",
            "nudes",
            "send pics",
            "send pictures",
            "sexual",
            "porn",
            "rape"
        ]

        return blockedPhrases.contains {
            normalized.contains($0)
        }
    }


    // MARK: Reporting

    func reportSmileDrop(
        smileDrop: SmileDropMessage,
        reason: ReportReason
    ) async throws {

        guard let reporterID =
                Auth.auth().currentUser?.uid
        else {
            throw SafetyError.noAuthenticatedUser
        }

        let reportReference =
            db.collection("reports").document()

        try await reportReference.setData([
            "reporterID": reporterID,
            "reportedUserID": smileDrop.senderID,
            "smileDropID": smileDrop.id,
            "message": smileDrop.message,
            "reason": reason.rawValue,
            "status": "pending",
            "createdAt": FieldValue.serverTimestamp()
        ])
    }


    // MARK: Blocking

    func blockUser(
        blockedUserID: String
    ) async throws {

        guard let blockerID =
                Auth.auth().currentUser?.uid
        else {
            throw SafetyError.noAuthenticatedUser
        }

        guard blockerID != blockedUserID else {
            throw SafetyError.cannotBlockSelf
        }

        let blockID =
            Self.blockDocumentID(
                blockerID: blockerID,
                blockedID: blockedUserID
            )

        try await db.collection("blocks")
            .document(blockID)
            .setData([
                "blockerID": blockerID,
                "blockedID": blockedUserID,
                "createdAt": FieldValue.serverTimestamp()
            ])
    }


    // MARK: Block Lookup

    func usersAreBlocked(
        userA: String,
        userB: String
    ) async throws -> Bool {

        let firstID = Self.blockDocumentID(
            blockerID: userA,
            blockedID: userB
        )

        let secondID = Self.blockDocumentID(
            blockerID: userB,
            blockedID: userA
        )

        async let first =
            db.collection("blocks")
                .document(firstID)
                .getDocument()

        async let second =
            db.collection("blocks")
                .document(secondID)
                .getDocument()

        let (firstSnapshot, secondSnapshot) =
            try await (first, second)

        return firstSnapshot.exists ||
               secondSnapshot.exists
    }


    static func blockDocumentID(
        blockerID: String,
        blockedID: String
    ) -> String {

        "\(blockerID)_\(blockedID)"
    }
}
