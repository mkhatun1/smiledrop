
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

        print("🚀 Calling Firebase sendKindness")//adding debug print
        
        let result = try await functions
            .httpsCallable("sendKindness")
            .call([
                "message": message,
                "isCustom": isCustom
            ])
        
        print("✅ Firebase sendKindness returned:", result.data)// adding debug print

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

    
    func deleteAccount() async throws -> [String: Any] {
        let result = try await functions
            .httpsCallable("deleteAccount")
            .call()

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

}
