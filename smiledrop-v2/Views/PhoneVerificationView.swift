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
    @State private var selectedRegion = "US"
    
    @State private var resendAvailableAt = Date.distantPast

    private let resendCooldown: TimeInterval = 60

    private struct CountryOption: Identifiable {

        let id: String
        let name: String
        let dialingCode: String
    }

    private var countries: [CountryOption] {

        Locale.Region.isoRegions.compactMap { region in

            let code = region.identifier

            guard let name = Locale(identifier: "en_US")
                .localizedString(forRegionCode: code),

                  let dialingCode = PhoneNumberService.shared
                    .dialingCode(for: code)

            else {
                return nil
            }

            return CountryOption(
                id: code,
                name: name,
                dialingCode: dialingCode
            )

        }.sorted {
            $0.name < $1.name
        }
    }

    private var selectedDialingCode: String {

        PhoneNumberService.shared
            .dialingCode(for: selectedRegion) ?? "+1"
    }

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



                    VStack(alignment: .leading, spacing: 8) {

                        Text("Phone Number")
                            .font(.headline)

                        HStack(spacing: 10) {

                            // Country code dropdown

                            Menu {

                                ForEach(countries) { country in

                                    Button {

                                        selectedRegion = country.id

                                    } label: {

                                        Text(
                                            "\(countryFlag(for: country.id)) \(country.name) (\(country.dialingCode))"
                                        )
                                    }
                                }

                            } label: {

                                HStack(spacing: 6) {

                                    Text(countryFlag(for: selectedRegion))

                                    Text(selectedDialingCode)
                                        .fontWeight(.medium)

                                    Image(systemName: "chevron.down")
                                        .font(.system(size: 10, weight: .semibold))
                                        .foregroundStyle(.secondary)
                                }
                                .foregroundStyle(.primary)
                                .fixedSize()
                            }

                            Divider()
                                .frame(height: 24)

                            // Phone number input

                            TextField("Phone number", text: $phoneNumber)
                                .keyboardType(.phonePad)
                                .textContentType(.telephoneNumber)
                                .frame(maxWidth: .infinity)
                        }
                        .padding()
                        .background(.ultraThinMaterial)
                        .cornerRadius(14)
                        .disabled(
                            manager.codeSent ||
                            manager.isSendingCode ||
                            manager.isVerifying
                        )
                    }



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

                        // MARK: - Resend Verification Code

                        VStack(spacing: 8) {

                            Text("Didn't receive a code?")
                                .font(.footnote)
                                .foregroundStyle(.secondary)

                            TimelineView(.periodic(from: .now, by: 1)) { context in

                                let remaining = max(
                                    0,
                                    Int(ceil(
                                        resendAvailableAt.timeIntervalSince(context.date)
                                    ))
                                )

                                Button {

                                    Task {
                                        await sendCode()
                                    }

                                } label: {

                                    if manager.isSendingCode {

                                        ProgressView()

                                    } else if remaining > 0 {

                                        Text(
                                            String(
                                                format: "Resend code in %02d:%02d",
                                                remaining / 60,
                                                remaining % 60
                                            )
                                        )

                                    } else {

                                        Text("Resend Verification Code")
                                    }
                                }
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(
                                    remaining > 0 ? Color.gray : Color.blue
                                )
                                .disabled(
                                    remaining > 0 ||
                                    manager.isSendingCode ||
                                    manager.isVerifying
                                )
                            }
                        }
                        .padding(.top, 8)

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

    
    private func countryFlag(for region: String) -> String {

        region.uppercased().unicodeScalars.compactMap {

            UnicodeScalar(127397 + $0.value)

        }.map {

            String($0)

        }.joined()
    }

    
    
    private func sendCode() async {

        guard !manager.isSendingCode,
              !manager.isVerifying,
              Date() >= resendAvailableAt
        else {
            return
        }

        let input = phoneNumber.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        guard !input.hasPrefix("+"),

              let number = PhoneNumberService.shared
                .normalizedNumber(
                    from: input,
                    region: selectedRegion
                ),

              number.hasPrefix(selectedDialingCode),

              PhoneNumberService.shared.countryCode(
                  from: number
              ) == selectedRegion

        else {

            errorMessage = """
            Please enter a valid phone number for \
            the selected country without the country code.
            """

            showError = true
            return
        }

        do {

            try await manager.sendVerificationCode(
                phoneNumber: number
            )

            verificationCode = ""

            resendAvailableAt = Date().addingTimeInterval(
                resendCooldown
            )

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
