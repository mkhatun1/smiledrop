
import Foundation
import FirebaseFunctions

final class FirebaseFunctionsService {

    static let shared = FirebaseFunctionsService()

    private let functions: Functions

    private init() {
        functions = Functions.functions(region: "us-central1")


    #if DEBUG && !PRODUCTION_TEST
    #if targetEnvironment(simulator)
    functions.useEmulator(
        withHost: "127.0.0.1",
        port: 5001
    )
    #else
    functions.useEmulator(
        withHost: "192.168.0.62",
        port: 5001
    )
    #endif
    #endif

    }

    func sendKindness(
        message: String,
        isCustom: Bool
    ) async throws -> [String: Any] {

//        print("🚀 Calling Firebase sendKindness")//adding debug print
        
        let result = try await functions
            .httpsCallable("sendKindness")
            .call([
                "message": message,
                "isCustom": isCustom
            ])
        
//        print("✅ Firebase sendKindness returned:", result.data)// adding debug print

        guard let response = result.data as? [String: Any] else {
            throw NSError(
                domain: "SmileDrop",
                code: -1,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "Invalid response from Firebase."
                ]
            )
        }

        return response
    }

    func createSmileRequest(
        feeling: String
    ) async throws -> [String: Any] {

        let result = try await functions
            .httpsCallable("createSmileRequest")
            .call([
                "feeling": feeling
            ])

        guard let response = result.data as? [String: Any] else {
            throw NSError(
                domain: "SmileDrop",
                code: -1,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "Invalid response from Firebase."
                ]
            )
        }

        return response
    }
  
    
    func confirmAge(dateOfBirth: String) async throws {

        let result = try await functions
            .httpsCallable("confirmAge")
            .call([
                "dateOfBirth": dateOfBirth
            ])

        guard let response = result.data as? [String: Any],
              response["success"] as? Bool == true,
              response["ageEligible"] as? Bool == true else {

            throw NSError(
                domain: "SmileDrop",
                code: 20,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "Unable to confirm your age."
                ]
            )
        }
    }
    
    func checkAgeEligibility() async throws -> Bool {

        let result = try await functions
            .httpsCallable("checkAgeEligibility")
            .call()

        guard let response = result.data as? [String: Any],
              let eligible = response["ageEligible"] as? Bool else {

            throw NSError(
                domain: "SmileDrop",
                code: 21,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "Unable to check your age eligibility."
                ]
            )
        }

        return eligible
    }
    
    
    func saveProfile(
        smileName: String,
        country: String
    ) async throws -> [String: Any] {

        let result = try await functions
            .httpsCallable("saveProfile")
            .call([
                "smileName": smileName,
                "country": country
            ])

        guard let response = result.data as? [String: Any] else {
            throw NSError(
                domain: "SmileDrop",
                code: -1,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "Invalid profile response from Firebase."
                ]
            )
        }

        return response
    }

    
    func deleteAccount(
        feedback: AccountDeletionFeedback? = nil
    ) async throws -> [String: Any] {

        let appVersion = Bundle.main.object(
            forInfoDictionaryKey: "CFBundleShortVersionString"
        ) as? String ?? "Unknown"

        let buildNumber = Bundle.main.object(
            forInfoDictionaryKey: "CFBundleVersion"
        ) as? String ?? "Unknown"

        let result = try await functions
            .httpsCallable("deleteAccount")
            .call([
                "reason": feedback?.reason ?? "Not provided",
                "additionalDetails": feedback?.additionalDetails ?? "",
                "appVersion": appVersion,
                "buildNumber": buildNumber
            ])

        guard let response = result.data as? [String: Any] else {
            throw NSError(
                domain: "SmileDrop",
                code: -1,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "Invalid account deletion response."
                ]
            )
        }

        return response
    }
    
    
    func reportSmileDrop(
        smileDropID: String,
        reason: String
    ) async throws {

        let result = try await functions
            .httpsCallable("reportSmileDrop")
            .call([
                "smileDropID": smileDropID,
                "reason": reason
            ])

        guard let response = result.data as? [String: Any],
              response["success"] as? Bool == true else {

            throw NSError(
                domain: "SmileDrop",
                code: -1,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "Unable to confirm that the report was submitted."
                ]
            )
        }
    }
    
    func blockUser(blockedUserID: String) async throws {
        let result = try await functions
            .httpsCallable("blockUser")
            .call([
                "blockedUserID": blockedUserID
            ])

        guard let response = result.data as? [String: Any],
              response["success"] as? Bool == true else {
            throw NSError(
                domain: "SmileDrop",
                code: -1,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "Unable to confirm that the user was blocked."
                ]
            )
        }
    }

    func signInWithSmileName(
        smileName: String,
        password: String
    ) async throws -> String {

        let result = try await functions
            .httpsCallable("signInWithSmileName")
            .call([
                "smileName": smileName,
                "password": password
            ])

        guard let response = result.data as? [String: Any],
              response["success"] as? Bool == true,
              let customToken = response["customToken"] as? String,
              !customToken.isEmpty else {

            throw NSError(
                domain: "SmileDrop",
                code: 30,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "Unable to sign in. Please try again."
                ]
            )
        }

        return customToken
    }

    
}
