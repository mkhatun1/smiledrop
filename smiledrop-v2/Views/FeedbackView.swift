//
//  FeedbackView.swift
//  smiledrop-v2
//
//  Created by Mahfuza Khatun on 11/23/26.
//


import SwiftUI

struct FeedbackView: View {
    @EnvironmentObject private var authManager: AuthManager
    @Environment(\.openURL) private var openURL

    @State private var selectedCategory = "Bug"
    @State private var description = ""

    private let categories = [
        "Bug",
        "Feature Request",
        "Account",
        "Privacy",
        "Content",
        "Other"
    ]

    private let columns = [
        GridItem(.adaptive(minimum: 110), spacing: 10)
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {

                Text("Your Email")
                    .foregroundStyle(.secondary)

                Text(authManager.user?.email ?? "")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .background(.ultraThinMaterial)
                    .clipShape(
                        RoundedRectangle(cornerRadius: 14)
                    )

                Text("Issue Category")
                    .foregroundStyle(.secondary)

                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(categories, id: \.self) { category in
                        Button {
                            selectedCategory = category
                        } label: {
                            Text(category)
                                .font(.subheadline)
                                .foregroundStyle(
                                    selectedCategory == category
                                    ? Color.white : Color.primary
                                )
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(
                                    selectedCategory == category
                                    ? Color.blue
                                    : Color.gray.opacity(0.15)
                                )
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }

                Text("Description")
                    .foregroundStyle(.secondary)

                TextEditor(text: $description)
                    .frame(minHeight: 180)
                    .scrollContentBackground(.hidden)
                    .padding(10)
                    .background(.ultraThinMaterial)
                    .clipShape(
                        RoundedRectangle(cornerRadius: 14)
                    )

                Button {
                    sendFeedback()
                } label: {
                    Text("Continue to Email")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding()
                }
                .buttonStyle(.borderedProminent)
                .disabled(
                    description.trimmingCharacters(
                        in: .whitespacesAndNewlines
                    ).isEmpty
                )

                Text("Your email app will open so you can review and send your feedback.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding()
        }
        .background(Color.blue.opacity(0.06))
        .navigationTitle("Send Feedback")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func sendFeedback() {
        let subject = "SmileDrop Feedback - \(selectedCategory)"

        let body = """
        Category: \(selectedCategory)
        Account Email: \(authManager.user?.email ?? "")

        Feedback:
        \(description)
        """

        var components = URLComponents()
        components.scheme = "mailto"
        components.path = "intellectllc.lv@gmail.com"
        components.queryItems = [
            URLQueryItem(name: "subject", value: subject),
            URLQueryItem(name: "body", value: body)
        ]

        if let url = components.url {
            openURL(url)
        }
    }
}
