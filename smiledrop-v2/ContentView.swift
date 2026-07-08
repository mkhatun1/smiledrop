//
//  ContentView.swift
//  smiledrop-v2
//
//  Created by Mahfuza Khatun on 6/25/26.
//

import SwiftUI

struct UserProfile {
    let id: String
    var name: String
    var interests: [String]
}

struct FeelingPost: Identifiable {
    let id = UUID()
    let userId: String
    let text: String
    let interests: [String]
}

struct LoveToken: Identifiable {
    let id = UUID()
    let message: String
}

struct ContentView: View {
    
    @State private var currentUser = UserProfile(
        id: "user_1",
        name: "Me",
        interests: []
    )
    
    @State private var feelingPosts: [FeelingPost] = [
        FeelingPost(
            userId: "user_2",
            text: "I feel nervous about my exam.",
            interests: ["career", "study"]
        ),
        FeelingPost(
            userId: "user_3",
            text: "I feel lonely today.",
            interests: ["travel", "photography"]
        )
    ]
    
    @State private var inboxTokens: [LoveToken] = []

    var body: some View {
        TabView {
            FeelingsView(
                currentUser: currentUser,
                feelingPosts: $feelingPosts
            )
            .tabItem {
                Label("Feel", systemImage: "heart.text.square")
            }

            InboxView(inboxTokens: inboxTokens)
                .tabItem {
                    Label("Inbox", systemImage: "tray")
                }

            NotificationsView(
                currentUser: currentUser,
                feelingPosts: feelingPosts,
                inboxTokens: $inboxTokens
            )
            .tabItem {
                Label("Bell", systemImage: "bell")
            }

            ProfileView(currentUser: $currentUser)
                .tabItem {
                    Label("Profile", systemImage: "person")
                }
        }
    }
}

struct FeelingsView: View {
    let currentUser: UserProfile
    @Binding var feelingPosts: [FeelingPost]
    @State private var feelingText = ""

    var body: some View {
        VStack(spacing: 20) {
            Text("How are you feeling?")
                .font(.largeTitle)
                .bold()

            TextEditor(text: $feelingText)
                .frame(height: 220)
                .padding()
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(Color.gray)
                )

            Button("Share My Feeling") {
                let newPost = FeelingPost(
                    userId: currentUser.id,
                    text: feelingText,
                    interests: currentUser.interests
                )
                
                feelingPosts.append(newPost)
                feelingText = ""
            }
            .buttonStyle(.borderedProminent)
            .disabled(
                feelingText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                currentUser.interests.isEmpty
            )

            if currentUser.interests.isEmpty {
                Text("Add your interests in Profile before sharing.")
                    .font(.caption)
                    .foregroundStyle(.gray)
            }

            Spacer()
        }
        .padding()
    }
}

struct InboxView: View {
    let inboxTokens: [LoveToken]

    var body: some View {
        NavigationStack {
            List {
                if inboxTokens.isEmpty {
                    Text("No tokens of love yet.")
                        .foregroundStyle(.gray)
                } else {
                    ForEach(inboxTokens) { token in
                        Text(token.message)
                    }
                }
            }
            .navigationTitle("Inbox")
        }
    }
}

struct NotificationsView: View {
    let currentUser: UserProfile
    let feelingPosts: [FeelingPost]
    @Binding var inboxTokens: [LoveToken]
    
    var matchedPosts: [FeelingPost] {
        feelingPosts.filter { post in
            let isNotMine = post.userId != currentUser.id
            let hasSharedInterest = !Set(post.interests).isDisjoint(with: Set(currentUser.interests))
            
            return isNotMine && hasSharedInterest
        }
    }

    var body: some View {
        NavigationStack {
            List {
                if currentUser.interests.isEmpty {
                    Text("Add interests in Profile to find matching requests.")
                        .foregroundStyle(.gray)
                } else if matchedPosts.isEmpty {
                    Text("No matched requests yet.")
                        .foregroundStyle(.gray)
                } else {
                    ForEach(matchedPosts) { post in
                        NavigationLink {
                            SendTokenView(post: post, inboxTokens: $inboxTokens)
                        } label: {
                            Text("Someone shared: \(post.text)")
                        }
                    }
                }
            }
            .navigationTitle("Requests")
        }
    }
}

struct SendTokenView: View {
    let post: FeelingPost
    @Binding var inboxTokens: [LoveToken]

    @State private var tokenMessage = ""

    var body: some View {
        VStack(spacing: 20) {
            Text("Someone is feeling:")
                .font(.headline)

            Text(post.text)
                .font(.title3)
                .padding()

            TextEditor(text: $tokenMessage)
                .frame(height: 180)
                .padding()
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(Color.gray)
                )

            Button("Send Token of Love") {
                let token = LoveToken(message: tokenMessage)
                inboxTokens.append(token)
                tokenMessage = ""
            }
            .buttonStyle(.borderedProminent)
            .disabled(tokenMessage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

            Spacer()
        }
        .padding()
        .navigationTitle("Send Love")
    }
}

struct ProfileView: View {
    @Binding var currentUser: UserProfile
    
    //@State private var interestsText = ""
    @AppStorage("savedInterestsText") private var interestsText = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Your Interests") {
                    TextField("Example: music, fitness, career", text: $interestsText)
                }

                Button("Save Profile") {
                    currentUser.interests = interestsText
                        .split(separator: ",")
                        .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
                        .filter { !$0.isEmpty }
                }

                Section("Saved Interests") {
                    if currentUser.interests.isEmpty {
                        Text("No interests saved yet.")
                            .foregroundStyle(.gray)
                    } else {
                        ForEach(currentUser.interests, id: \.self) { interest in
                            Text(interest)
                        }
                    }
                }
            }
            .navigationTitle("Profile")
            
            .onAppear {
                currentUser.interests = interestsText
                    .split(separator: ",")
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
                    .filter { !$0.isEmpty }
            }
        }
    }
}

#Preview {
    ContentView()
}
