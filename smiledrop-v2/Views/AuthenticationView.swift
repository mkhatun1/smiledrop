//
//  AuthenticationView.swift
//  smiledrop-v2
//
//  Created by Mahfuza Khatun on 11/22/26.
//

import SwiftUI
import FirebaseAuth
import FirebaseFunctions
// MARK: - Login and Registration
struct AuthenticationView: View {
    @EnvironmentObject private var authManager: AuthManager

    @State private var email = ""
    @State private var password = ""
    @State private var confirmPassword = ""
    @State private var dateOfBirth = Date()
    @State private var isCreatingAccount = false
    @State private var isWorking = false
    @State private var message = ""
    @State private var showMessage = false

    // Fixed accent color: does not change to white in Dark Mode.
    private let linkBlue = Color(red: 0.0, green: 0.6, blue: 1.0)

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                Spacer(minLength: 50)

                Text("💙")
                    .font(.system(size: 72))

                Text("Smile Drop")
                    .font(.system(size: 38, weight: .bold, design: .rounded))
                    .foregroundStyle(linkBlue)

                Text(isCreatingAccount ? "Create your safe space" : "Welcome back")
                    .font(.title2.bold())
                    .foregroundStyle(Color.primary)

                Text(isCreatingAccount
                     ? "Your private login information will never be shown to other users."
                     : "Sign in to continue spreading kindness.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal)

                VStack(spacing: 16) {

                    TextField("", text: $email,
                              prompt: Text(
                                  isCreatingAccount
                                  ? "Email address"
                                  : "Email or Smile Name"
                              ).foregroundColor(.secondary))
                        .textContentType(isCreatingAccount ? .emailAddress : .username)
                        .textInputAutocapitalization(.never)
                        .keyboardType(isCreatingAccount ? .emailAddress : .default)
                        .autocorrectionDisabled()
                        .foregroundStyle(Color.primary)
                        .padding()
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))


                    SecureField("", text: $password,
                                prompt: Text("Password").foregroundColor(.secondary))
                        .textContentType(isCreatingAccount ? .newPassword : .password)
                        .foregroundStyle(Color.primary)
                        .padding()
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))

                    if isCreatingAccount {

                        SecureField("", text: $confirmPassword,
                                    prompt: Text("Confirm password")
                                        .foregroundColor(.secondary))
                            .textContentType(.newPassword)
                            .foregroundStyle(Color.primary)
                            .padding()
                            .background(
                                .ultraThinMaterial,
                                in: RoundedRectangle(cornerRadius: 14)
                            )

                        DatePicker(
                            "Date of Birth",
                            selection: $dateOfBirth,
                            in: ...Date(),
                            displayedComponents: .date
                        )
                        .padding()
                        .background(
                            .ultraThinMaterial,
                            in: RoundedRectangle(cornerRadius: 14)
                        )

                        Text("Your date of birth is private and will not be shared with other users.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.leading)
                    }
                }

                Button {
                    authenticate()
                } label: {
                    Group {
                        if isWorking {
                            ProgressView().tint(.white)
                        } else {
                            Text(isCreatingAccount ? "Create Account" : "Sign In")
                                .font(.headline)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .foregroundStyle(Color.white)
                    .background(linkBlue, in: RoundedRectangle(cornerRadius: 14))
                }
                .buttonStyle(.plain)
                .disabled(isWorking)

                if !isCreatingAccount {
                    Button("Forgot Password?") {
                        resetPassword()
                    }
                    .foregroundStyle(linkBlue)
                    .buttonStyle(.plain)
                    .disabled(isWorking)
                }

                Button {
                    isCreatingAccount.toggle()
                    password = ""
                    confirmPassword = ""
                } label: {
                    HStack(spacing: 5) {
                        Text(isCreatingAccount
                             ? "Already have an account?"
                             : "New to Smile Drop?")
                            .foregroundStyle(Color.primary)

                        Text(isCreatingAccount ? "Sign In" : "Create Account")
                            .foregroundStyle(linkBlue)
                    }
                    .font(.headline)
                }
                .buttonStyle(.plain)
                .disabled(isWorking)

                Text("Your email remains private. Other users will see your Smile Name, not your email address.")
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                    .padding(.top)
            }
            .padding(28)
        }
        .background(Color.blue.opacity(0.06))
        .alert("Smile Drop", isPresented: $showMessage) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(message)
        }
    }

    private func authenticate() {
        let cleanEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanEmail.isEmpty, !password.isEmpty else {
            showAlert(
                isCreatingAccount
                ? "Please enter your email and password."
                : "Please enter your email or Smile Name and password."
            )
            return
        }

        if isCreatingAccount {

            guard AgeEligibility.isEligible(dateOfBirth) else {
                showAlert("You must be at least 13 years old to use SmileDrop.")
                return
            }

            guard password.count >= 6 else {
                showAlert("Your password must contain at least 6 characters.")
                return
            }
            guard password == confirmPassword else {
                showAlert("The passwords do not match.")
                return
            }
        }

        isWorking = true
        Task {
            do {
                if isCreatingAccount {
                    try await authManager.createAccount(email: cleanEmail, password: password)
                    try await authManager.confirmAge(
                        dateOfBirth: dateOfBirth
                    )
                } else {
                    try await authManager.signIn(email: cleanEmail, password: password)
                }
            } catch {
                showAlert(readableMessage(for: error))
            }
            isWorking = false
        }
    }

    private func resetPassword() {
        let cleanEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleanEmail.contains("@") else {
            showAlert("Enter your registered email address to reset your password.")
            return
        }

        isWorking = true
        Task {
            do {
                try await authManager.resetPassword(email: cleanEmail)
                showAlert("A password reset email was sent to \(cleanEmail).")
            } catch {
                showAlert(readableMessage(for: error))
            }
            isWorking = false
        }
    }

    private func showAlert(_ text: String) {
        message = text
        showMessage = true
    }


    private func readableMessage(for error: Error) -> String {

        let nsError = error as NSError

        if nsError.domain == FunctionsErrorDomain {

            switch FunctionsErrorCode(rawValue: nsError.code) {

            case .unauthenticated:
                return "The email, Smile Name, or password is incorrect."

            case .resourceExhausted:
                return "Too many attempts. Please wait and try again."

            case .unavailable, .deadlineExceeded:
                return "Sign-in is temporarily unavailable. Please try again."

            default:
                return "Unable to sign in. Please try again."
            }
        }

        guard nsError.domain == AuthErrorDomain,
              let code = AuthErrorCode(rawValue: nsError.code) else {
            return error.localizedDescription
        }

        switch code {

        case .invalidEmail:
            return "Please enter a valid email address."

        case .emailAlreadyInUse:
            return "An account already exists with this email."

        case .weakPassword:
            return "Please choose a stronger password."

        case .wrongPassword, .invalidCredential, .userNotFound:
            return "The email, Smile Name, or password is incorrect."

        case .networkError:
            return "Please check your internet connection."

        case .tooManyRequests:
            return "Too many attempts. Please wait and try again."

        default:
            return error.localizedDescription
        }
    }

}
