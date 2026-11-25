//
//  PhoneVerificationView.swift
//  smiledrop-v2
//
//  Created by Mahfuza Khatun on 11/25/26.
//


import SwiftUI

struct PhoneVerificationView: View {

    @EnvironmentObject private var authManager: AuthManager
    @Environment(\.dismiss) private var dismiss

    @StateObject private var manager = PhoneVerificationManager()

    @State private var phoneNumber = ""
    @State private var verificationCode = ""
    @State private var errorMessage = ""
    @State private var showError = false

    var body: some View {

        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {

                    Image(systemName: "phone.badge.checkmark")
                        .font(.system(size: 55))
                        .foregroundStyle(.blue)

                    Text("Verify Your Phone Number")
                        .font(.title2.bold())

                    Text("Your phone number is private and will not be shared with other users.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)

                    TextField("+17025551234", text: $phoneNumber)
                        .keyboardType(.phonePad)
                        .textContentType(.telephoneNumber)
                        .padding()
                        .background(.ultraThinMaterial)
                        .cornerRadius(14)
                        .disabled(manager.codeSent || manager.isSendingCode)

                    if manager.codeSent {

                        TextField("Enter 6-digit code", text: $verificationCode)
                            .keyboardType(.numberPad)
                            .textContentType(.oneTimeCode)
                            .padding()
                            .background(.ultraThinMaterial)
                            .cornerRadius(14)

                        Button {
                            Task {
                                await verifyCode()
                            }
                        } label: {
                            Text(manager.isVerifying ? "Verifying..." : "Verify Phone Number")
                                .frame(maxWidth: .infinity)
                                .padding(6)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(
                            manager.isVerifying ||
                            manager.isSendingCode ||
                            verificationCode.count != 6
                        )

                    } else {

                        Button {
                            Task {
                                await sendCode()
                            }
                        } label: {
                            Text(manager.isSendingCode ? "Sending..." : "Send Verification Code")
                                .frame(maxWidth: .infinity)
                                .padding(6)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(
                            manager.isSendingCode ||
                            phoneNumber.isEmpty
                        )
                    }
                }
                .padding(24)
            }
            .navigationTitle("Phone Verification")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .disabled(manager.isSendingCode || manager.isVerifying)
                }
            }
            .alert("Phone Verification", isPresented: $showError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage)
            }
        }
    }

    private func sendCode() async {

        let number = phoneNumber
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard number.range(
            of: "^\\+[1-9][0-9]{6,14}$",
            options: .regularExpression
        ) != nil else {
            errorMessage = "Enter a valid phone number including the country code."
            showError = true
            return
        }

        do {
            verificationCode = ""
            try await manager.sendVerificationCode(phoneNumber: number)
        } catch {
            errorMessage = error.localizedDescription
            showError = true
        }
    }

    private func verifyCode() async {
        do {
            try await manager.verifyCode(verificationCode)
            try await authManager.refreshPhoneStatus()
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
            showError = true
        }
    }
}
