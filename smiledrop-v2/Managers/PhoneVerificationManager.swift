//
//  PhoneVerificationManager.swift
//  smiledrop-v2
//
//  Created by Mahfuza Khatun on 11/24/26.
//


import SwiftUI
import FirebaseAuth
import PhoneNumberKit

@MainActor
final class PhoneVerificationManager: ObservableObject {

    @Published private(set) var isSendingCode = false
    @Published private(set) var isVerifying = false
    @Published private(set) var codeSent = false

    private var verificationID: String?
    private var verificationUserID: String?

    func sendVerificationCode(
        phoneNumber: String
    ) async throws {

        guard !isSendingCode, !isVerifying else { return }

        guard let user = Auth.auth().currentUser,
              user.isEmailVerified else {
            throw NSError(
                domain: "SmileDrop",
                code: 1,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "Please verify your email first."
                ]
            )
        }

        isSendingCode = true
        codeSent = false
        verificationID = nil
        verificationUserID = nil

        defer {
            isSendingCode = false
        }

        let id = try await PhoneAuthProvider.provider()
            .verifyPhoneNumber(
                phoneNumber,
                uiDelegate: nil
            )

        guard Auth.auth().currentUser?.uid == user.uid else {
            throw NSError(
                domain: "SmileDrop",
                code: 2,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "Your account session has changed."
                ]
            )
        }

        verificationID = id
        verificationUserID = user.uid
        codeSent = true
    }

    func verifyCode(
        _ code: String
    ) async throws {

        guard !isVerifying, !isSendingCode else { return }

        guard let verificationID,
              let user = Auth.auth().currentUser,
              user.uid == verificationUserID else {

            throw NSError(
                domain: "SmileDrop",
                code: 3,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "Please request a new verification code."
                ]
            )
        }

        isVerifying = true

        defer {
            isVerifying = false
        }

        let credential = PhoneAuthProvider.provider()
            .credential(
                withVerificationID: verificationID,
                verificationCode: code
            )

        // Link to the existing email/password account.
        // Do not create a separate Firebase user.

        _ = try await user.link(with: credential)

        self.verificationID = nil
        self.verificationUserID = nil
        self.codeSent = false
    }
}
