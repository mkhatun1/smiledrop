import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            HomeView()
                .tabItem {
                    Image(systemName: "house.fill")
                    Text("Home")
                }

            Text("Send Kindness")
                .tabItem {
                    Image(systemName: "paperplane")
                    Text("Send Kindness")
                }

            Text("Inbox")
                .tabItem {
                    Image(systemName: "envelope")
                    Text("Inbox")
                }

            Text("My Smiles")
                .tabItem {
                    Image(systemName: "heart")
                    Text("My Smiles")
                }

            Text("Profile")
                .tabItem {
                    Image(systemName: "person")
                    Text("Profile")
                }
        }
        .accentColor(.blue)
    }
}

struct HomeView: View {
    @State private var selectedFeeling: String? = nil
    @State private var showSmileMatchPrompt = false
    @State private var showFindingPopup = false
    @State private var isFindingMatch = false //close popup and put it in the background
    @State private var matchFound = false //Add to show Smile MAtch Found
    @State private var showMessage = false //Add to make cancel findMatch search
    @State private var matchSearchTask: Task<Void, Never>? //Add to cancel findMatch search

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {

                Text("Smile Drop")
                    .font(.system(size: 38, weight: .bold, design: .rounded))
                    .foregroundColor(.blue)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.top, 20)

                VStack(alignment: .leading, spacing: 14) {
                    Text("Good morning,\nAlex! 💙")
                        .font(.system(size: 38, weight: .bold, design: .rounded))
                        .foregroundColor(.navy)

                    Text("Every day is a new chance\nto be kind, to grow, and\nto make a difference.")
                        .font(.title3)
                        .foregroundColor(.gray)

                    Text("You’ve got this! ✨")
                        .font(.title3.bold())
                        .foregroundColor(.blue)
                }
                .padding(.horizontal, 28)

                if matchFound {
                    MatchFoundCard(
                        openAction: {
                            showMessage = true
                        },
                        laterAction: {
                            matchFound = false
                        }
                    )
                } else if isFindingMatch {
                    FindingStatusCard {
                        matchSearchTask?.cancel()
                        matchSearchTask = nil
                        isFindingMatch = false
                        matchFound = false
                        selectedFeeling = nil
                    }
                } else {
                    FeelingSelectionCard(
                        selectedFeeling: $selectedFeeling,
                        showSmileMatchPrompt: $showSmileMatchPrompt
                    )
                }

                Text("Your feelings and privacy are always important to us. This is a safe space. 💙")
                    .font(.subheadline)
                    .foregroundColor(.navy)
                    .padding()
                    .frame(maxWidth: .infinity)
                    .background(Color.blue.opacity(0.08))
                    .cornerRadius(18)
                    .padding(.horizontal)

                Spacer()
            }
            .padding(.bottom, 30)
        }
        .background(Color.blue.opacity(0.06))
        .alert("Would you like us to find your Smile Match? 💙", isPresented: $showSmileMatchPrompt) {
//            Button("Yes, find my Smile Match") {
//                isFindingMatch = true //add finding match card popup
//                showFindingPopup = true
//                matchFound = false
            
//                DispatchQueue.main.asyncAfter(deadline: .now() + 8) {
//                        isFindingMatch = false
//                        matchFound = true
//                    } //Adding to generate smile match found
//            }
            
            
            Button("Yes, find my Smile Match") {
                isFindingMatch = true //add finding match card popup
                matchFound = false
                showFindingPopup = true

                matchSearchTask?.cancel()

                matchSearchTask = Task {
                    try? await Task.sleep(for: .seconds(8))

                    guard !Task.isCancelled else { return }

                    await MainActor.run {
                        isFindingMatch = false
                        matchFound = true
                    }
                }
            }
            
            
            Button("Maybe later", role: .cancel) { }
        } message: {
            Text("We'll reach out to someone who might send you a few words of encouragement.")
        }
        .sheet(isPresented: $showFindingPopup) {
            FindingSmileMatchView()
                .presentationDetents([.medium])
        }
        .sheet(isPresented: $showMessage) {
            MiraMessageView()
                .presentationDetents([.medium])
        }
    }
    
    
    
    
    //Mira MessageCard View
    
    struct MiraMessageView: View {
        @Environment(\.dismiss) private var dismiss

        var body: some View {
            VStack(spacing: 24) {
                HStack {
                    Spacer()

                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title2)
                            .foregroundColor(.gray)
                    }
                }

                Text("A Smile Drop from Mira 💙")
                    .font(.title.bold())
                    .foregroundColor(.navy)

                Text("""
                Take a deep breath. You are doing better than you think.

                Be patient with yourself today, and remember that even small steps still move you forward.
                """)
                .font(.title3)
                .multilineTextAlignment(.center)
                .foregroundColor(.navy)
                .padding()

                Spacer()
            }
            .padding()
        }
    }
    
    
    
    
    //Add MatchFoundCard View
    
    struct MatchFoundCard: View {
        let openAction: () -> Void
        let laterAction: () -> Void

        var body: some View {
            VStack(spacing: 18) {
                Text("💙")
                    .font(.system(size: 64))

                Text("We found your Smile Match!")
                    .font(.title.bold())
                    .foregroundColor(.navy)
                    .multilineTextAlignment(.center)

                Text("Mira from Japan 🇯🇵 has sent you a Smile Drop.")
                    .font(.headline)
                    .multilineTextAlignment(.center)
                    .foregroundColor(.gray)

                Text("Would you like to open it?")
                    .foregroundColor(.navy)

                Button("Open Smile Drop") {
                    openAction()
                }
                .font(.headline)
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.blue)
                .cornerRadius(14)

                Button("Maybe Later") {
                    laterAction()
                }
                .foregroundColor(.gray)
            }
            .padding(24)
            .frame(maxWidth: .infinity)
            .background(Color.white)
            .cornerRadius(24)
            .shadow(color: .blue.opacity(0.12), radius: 16, x: 0, y: 8)
            .padding(.horizontal)
        }
    }
    
    
    //Add FindingStatus Card Vew
    
    
    struct FindingStatusCard: View {
        let cancelAction: () -> Void

        var body: some View {
            VStack(spacing: 18) {
                Text("🌎")
                    .font(.system(size: 70))

                Text("Finding your Smile Match...")
                    .font(.title.bold())
                    .foregroundColor(.navy)

                Text("We’re reaching out to someone who may send you a few words of encouragement.")
                    .multilineTextAlignment(.center)
                    .foregroundColor(.gray)

                Text("We’ll let you know when we find your match. 💙")
                    .font(.headline)
                    .multilineTextAlignment(.center)
                    .foregroundColor(.blue)

                Button("Cancel Request") {
                    cancelAction()
                }
                .font(.headline)
                .foregroundColor(.red)
                .padding(.top, 6)
            }
            .padding()
            .frame(maxWidth: .infinity)
            .background(Color.white)
            .cornerRadius(24)
            .shadow(color: .blue.opacity(0.12), radius: 16, x: 0, y: 8)
            .padding(.horizontal)
        }
    }

    struct FeelingSelectionCard: View {
        @Binding var selectedFeeling: String?
        @Binding var showSmileMatchPrompt: Bool

        var body: some View {
            VStack(spacing: 18) {
                Text("How are you feeling today?")
                    .font(.title.bold())
                    .foregroundColor(.navy)

                Text("Your feeling helps us find the right kindness for you. 💙")
                    .multilineTextAlignment(.center)
                    .foregroundColor(.gray)

                Text("Please choose one to continue")
                    .font(.headline)
                    .foregroundColor(.blue)

                HStack(spacing: 12) {
                    FeelingCard(
                        title: "I’m feeling\nvery happy",
                        emoji: "😊",
                        color: .green,
                        selected: selectedFeeling == "happy"
                    ) {
                        selectedFeeling = "happy"
                    }

                    FeelingCard(
                        title: "I’m feeling\na little low",
                        emoji: "😐",
                        color: .orange,
                        selected: selectedFeeling == "low"
                    ) {
                        selectedFeeling = "low"
                        showSmileMatchPrompt = true
                    }

                    FeelingCard(
                        title: "I’m feeling\nunsure",
                        emoji: "😕",
                        color: .blue,
                        selected: selectedFeeling == "unsure"
                    ) {
                        selectedFeeling = "unsure"
                    }
                }
            }
            .padding()
            .background(Color.white)
            .cornerRadius(24)
            .shadow(color: .blue.opacity(0.12), radius: 16, x: 0, y: 8)
            .padding(.horizontal)
        }
    }
    
    struct FindingSmileMatchView: View {
        var body: some View {
            VStack(spacing: 22) {
                Text("🌎")
                    .font(.system(size: 80))

                Text("Finding your Smile Match...")
                    .font(.title.bold())
                    .foregroundColor(.navy)

                Text("We’re reaching out to someone who may send you a few words of encouragement.")
                    .multilineTextAlignment(.center)
                    .foregroundColor(.gray)
                    .padding(.horizontal)

                Text("We’ll let you know when we find your match. 💙")
                    .font(.headline)
                    .multilineTextAlignment(.center)
                    .foregroundColor(.blue)

                Spacer()
            }
            .padding(.top, 40)
        }
    }
    

}

struct FeelingCard: View {
    let title: String
    let emoji: String
    let color: Color
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 14) {
                Text(emoji)
                    .font(.system(size: 42))

                Text(title)
                    .font(.system(size: 15, weight: .bold))
                    .multilineTextAlignment(.center)
                    .foregroundColor(color)

                Circle()
                    .stroke(selected ? color : Color.gray.opacity(0.5), lineWidth: 2)
                    .frame(width: 24, height: 24)
                    .overlay(
                        Circle()
                            .fill(selected ? color : Color.clear)
                            .frame(width: 12, height: 12)
                    )
            }
            .padding()
            .frame(maxWidth: .infinity, minHeight: 170)
            .background(color.opacity(0.08))
            .cornerRadius(18)
            .overlay(
                RoundedRectangle(cornerRadius: 18)
                    .stroke(selected ? color : color.opacity(0.25), lineWidth: 1.5)
            )
        }
        .buttonStyle(.plain)
    }
}

extension Color {
    static let navy = Color(red: 0.03, green: 0.11, blue: 0.32)
}

#Preview {
    ContentView()
}
