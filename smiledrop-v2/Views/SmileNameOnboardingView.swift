import SwiftUI

struct SmileNameOnboardingView: View {
    @EnvironmentObject private var authManager: AuthManager

    @State private var smileName = ""
    @State private var country = ""
    @State private var isSaving = false
    @State private var alertMessage = ""
    @State private var showAlert = false

    private let countries = [
        "United States",
        "Canada",
        "United Kingdom",
        "India",
        "Bangladesh",
        "Japan",
        "Australia",
        "Germany",
        "France",
        "Other"
    ]

    private var cleanedSmileName: String {
        smileName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isSmileNameValid: Bool {
        let pattern = "^[A-Za-z0-9_]{3,20}$"
        return cleanedSmileName.range(
            of: pattern,
            options: .regularExpression
        ) != nil
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    Text("💙")
                        .font(.system(size: 72))

                    Text("Choose your Smile Name")
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .foregroundColor(.navy)
                        .multilineTextAlignment(.center)

                    Text("""
                    This is how other Smile Matches will know you.
                    Your email and real name will remain private.
                    """)
                    .multilineTextAlignment(.center)
                    .foregroundColor(.gray)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Smile Name")
                            .font(.headline)
                            .foregroundColor(.navy)

                        TextField("Example: KindSoul", text: $smileName)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .padding()
//                            .background(Color.white)
                            .background(.ultraThinMaterial) //update all placeholder from white to thinMaterial
                            .cornerRadius(14)

                        Text("Use 3–20 letters, numbers, or underscores. No spaces.")
                            .font(.footnote)
                            .foregroundColor(
                                smileName.isEmpty || isSmileNameValid
                                ? .gray
                                : .red
                            )
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Country")
                            .font(.headline)
                            .foregroundColor(.navy)

                        Picker("Select your country", selection: $country) {
                            Text("Select your country")
                                .tag("")

                            ForEach(countries, id: \.self) { countryName in
                                Text(countryName)
                                    .tag(countryName)
                            }
                        }
                        .pickerStyle(.menu)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
//                        .background(Color.white)
                        .background(.ultraThinMaterial) //update all placeholder from white to thinMaterial
                        .cornerRadius(14)
                    }

                    Button {
                        saveProfile()
                    } label: {
                        Group {
                            if isSaving {
                                ProgressView()
                                    .tint(.white)
                            } else {
                                Text("Continue")
                                    .font(.headline)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding()
                    }
                    .background(
                        isSmileNameValid && !country.isEmpty
                        ? Color.blue
                        : Color.gray.opacity(0.4)
                    )
                    .foregroundColor(.white)
                    .cornerRadius(14)
                    .disabled(
                        !isSmileNameValid ||
                        country.isEmpty ||
                        isSaving
                    )

                    Button("Sign Out") {
                        try? authManager.signOut()
                    }
                    .foregroundColor(.gray)
                }
                .padding(28)
            }
            .background(Color.blue.opacity(0.06))
            .alert("Smile Drop", isPresented: $showAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(alertMessage)
            }
        }
    }

    private func saveProfile() {
        guard isSmileNameValid else {
            showError("Choose a Smile Name with 3–20 letters, numbers, or underscores.")
            return
        }

        guard !country.isEmpty else {
            showError("Please select your country.")
            return
        }

        isSaving = true

        Task {
            do {
                try await authManager.saveProfile(
                    smileName: cleanedSmileName,
                    country: country
                )
            } catch {
                showError(error.localizedDescription)
            }

            isSaving = false
        }
    }

    private func showError(_ message: String) {
        alertMessage = message
        showAlert = true
    }
}
