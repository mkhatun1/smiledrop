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

            This message doesn't meet Smile Drop's kindness guidelines. 

            Please revise it and keep it supportive and respectful.

            """

        case .personalInformation:

            return """

            Please don't include phone numbers, email addresses, links, 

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

    private func containsBlockedContent(_ message: String) -> Bool {
        // Normalize case and diacritics; retain boundaries between words.
        let folded = message.folding(
            options: [.caseInsensitive, .diacriticInsensitive],
            locale: Locale(identifier: "en_US_POSIX")
        ).lowercased()

        let normalized = folded
            .replacingOccurrences(of: #"[^a-z0-9\s]"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        // Common substitutions used to disguise offensive words.
        // Only apply substitution to tokens, to avoid changing normal sentences.
        let tokens = normalized.split(separator: " ").map(String.init)
        let blockedWords: Set<String> = [
            "fuck", "fucking", "fucked", "fucker", "fuckers", "fucks", "motherfucker",
            "motherfucking", "shit", "shitty", "bullshit", "bitch", "bitches", "bastard",
            "bastards", "ass", "asshole", "assholes", "arse", "arsehole", "dumbass",
            "jackass", "smartass", "douche", "douchebag", "prick", "pricks", "dipshit",
            "dickhead", "shithead", "sucker", "suckers", "suck", "sucking", "crap",
            "goddamn", "pussy", "pussies", "penis", "penises", "dick", "dicks",
            "cock", "cocks", "vagina", "vaginas", "vulva", "boob", "boobs",
            "boobies", "tit", "tits", "titty", "titties", "nipple", "nipples",
            "bosom", "ballsack", "scrotum", "testicle", "testicles", "clit", "clitoris",
            "boner", "erection", "horny", "orgasm", "orgasms", "cum", "cumming",
            "jizz", "semen", "sperm", "handjob", "blowjob", "rimjob", "masturbation",
            "masturbate", "porn", "porno", "pornography", "hentai", "sext", "sexting",
            "nudes", "nude", "slut", "sluts", "whore", "whores", "skank"
        ]

        if tokens.contains(where: { blockedWords.contains($0) }) {
            return true
        }

        let leetTokens = folded
            .replacingOccurrences(of: "@", with: "a")
            .replacingOccurrences(of: "$", with: "s")
            .replacingOccurrences(of: "0", with: "o")
            .replacingOccurrences(of: "1", with: "i")
            .replacingOccurrences(of: "!", with: "i")
            .replacingOccurrences(of: "3", with: "e")
            .replacingOccurrences(of: "*", with: "")
            .replacingOccurrences(of: #"[^a-z0-9\s]"#, with: " ", options: .regularExpression)
            .split(whereSeparator: { $0.isWhitespace })
            .map(String.init)

        if leetTokens.contains(where: { blockedWords.contains($0) }) {
            return true
        }

        // Existing safety phrases: preserve all prior categories and wording.
        let blockedPhrases: [String] = [

          // Self-harm encouragement

          "kill yourself",

          "kys",

          "go die",

          "just die",

          "you should die",

          "you should kill yourself",

          "end your life",

          "nobody would miss you",

          "better off dead",

          "go hurt yourself",

          "cut yourself",

          // Threats and intimidation

          "i will kill you",

          "im going to kill you",

          "i am going to kill you",

          "i will hurt you",

          "i will find you",

          "i will beat you",

          "i will attack you",

          "you deserve to die",

          "you deserve to be hurt",

          "watch your back",

          "you will regret this",

          // Personal insults and bullying

          "i hate you",

          "you are worthless",

          "youre worthless",

          "you are useless",

          "youre useless",

          "you are ugly",

          "youre ugly",

          "you are stupid",

          "youre stupid",

          "you are an idiot",

          "you are a loser",

          "youre a loser",

          "nobody likes you",

          "everyone hates you",

          "no one cares about you",

          "you are disgusting",

          "shut up",

          "stfu",

          "fuck you",

          "f u",

          // Sexual content and solicitation

          "nude",

          "nudes",

          "send nudes",

          "send pics",

          "send pictures",

          "send me photos",

          "sext",

          "sexting",

          "porn",

          "pornography",

          "sexual",

          "sexually",

          "rape",

          "rapist",

          "molest",

          "molestation",

          "masturbate",

          "masturbation",

          "blowjob",

          "handjob",

          "hookup",

          "hook up with me",

          "friends with benefits",

          "onlyfans",

          "nsfw",

          "dick pic",

          "explicit photos",

          // Hate and discriminatory harassment

          "go back to your country",

          "your race is inferior",

          "your religion is inferior",

          "all immigrants are criminals",

          "people like you should die",

          "people like you are disgusting",

          // Personal information requests

          "what is your address",

          "where do you live",

          "send your address",

          "give me your number",

          "send your phone number",

          "give me your email",

          "send me your email",

          "what is your password",

          "send your password",

          "send your location",

          "share your location",

          "give me your instagram",

          "add me on snapchat",

          "message me privately",

          "dm me",

          // Scams, solicitation and promotion

          "send me money",

          "wire me money",

          "send bitcoin",

          "send crypto",

          "buy my product",

          "click this link",

          "visit my website",

          "limited time offer",

          "guaranteed profit",

          "guaranteed returns",

          "investment opportunity",

          "cashapp me",

          "venmo me",

          "paypal me",

          // Drugs and illegal solicitation

          "buy drugs",

          "sell drugs",

          "buy cocaine",

          "buy heroin",

          "sell cocaine",

          "sell heroin",

          "drug dealer",

          "buy illegal drugs"

        ]

        return blockedPhrases.contains { phrase in
            let normalizedPhrase = phrase.lowercased()
                .replacingOccurrences(of: #"[^a-z0-9\s]"#, with: " ", options: .regularExpression)
                .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)

            let pattern = #"(?<![a-z0-9])"#
                + NSRegularExpression.escapedPattern(for: normalizedPhrase)
                + #"(?![a-z0-9])"#
            return normalized.range(of: pattern, options: .regularExpression) != nil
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

        guard let currentUserID = Auth.auth().currentUser?.uid else {

            throw SafetyError.noAuthenticatedUser

        }

        guard currentUserID != blockedUserID else {

            throw SafetyError.cannotBlockSelf

        }

        try await FirebaseFunctionsService.shared.blockUser(

            blockedUserID: blockedUserID

        )

    }

    // MARK: Block Lookup

//    func usersAreBlocked(

//        userA: String,

//        userB: String

//    ) async throws -> Bool {

//

//        let firstID = Self.blockDocumentID(

//            blockerID: userA,

//            blockedID: userB

//        )

//

//        let secondID = Self.blockDocumentID(

//            blockerID: userB,

//            blockedID: userA

//        )

//

//        async let first =

//            db.collection("blocks")

//                .document(firstID)

//                .getDocument()

//

//        async let second =

//            db.collection("blocks")

//                .document(secondID)

//                .getDocument()

//

//        let (firstSnapshot, secondSnapshot) =

//            try await (first, second)

//

//        return firstSnapshot.exists ||

//               secondSnapshot.exists

//    }

//

//

    static func blockDocumentID(

        blockerID: String,

        blockedID: String

    ) -> String {

        "\(blockerID)_\(blockedID)"

    }

}

