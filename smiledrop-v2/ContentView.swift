import SwiftUI

struct ContentView: View {
    
    @State private var miraMessageUnread = false
    @State private var miraMessageSaved = false
    @State private var appreciationSent = false
    

    var body: some View {
        TabView {
            HomeView(
                miraMessageSaved: $miraMessageSaved,
                miraMessageUnread: $miraMessageUnread,
                appreciationSent: $appreciationSent
            )
                .tabItem {
                    Image(systemName: "house.fill")
                    Text("Home")
                }

            Text("Send Kindness")
                .tabItem {
                    Image(systemName: "paperplane")
                    Text("Send Kindness")
                }

            InboxView(
                miraMessageSaved: $miraMessageSaved,
                miraMessageUnread: $miraMessageUnread,
                appreciationSent: $appreciationSent
            )
            .tabItem {
                Image(systemName: "envelope")
                Text("Inbox")
            }
            .badge(miraMessageUnread ? 1 : 0)
            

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
        .tint(.blue)
    }
}


// MARK: - Home

struct HomeView: View {
    @Binding var miraMessageSaved: Bool
    @Binding var miraMessageUnread: Bool
    @Binding var appreciationSent: Bool

    @State private var selectedFeeling: String?
    @State private var showSmileMatchPrompt = false
    @State private var isFindingMatch = false
    @State private var matchFound = false
    @State private var showMessage = false
    @State private var matchSearchTask: Task<Void, Never>?
    
    @State private var showHappyPopup = false
    @State private var showUnsurePopup = false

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

                    Text("""
                    Every day is a new chance
                    to be kind, to grow, and
                    to make a difference.
                    """)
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
                            miraMessageUnread = false      // Remove red badge
                            matchFound = false             // Remove "We found your Smile Match" card
                            selectedFeeling = nil          // Reset Home screen
                            showMessage = true             // Open Mira's message
                        },
                        laterAction: {
                            matchFound = false
                            selectedFeeling = nil
                        }
                    )
                } else if isFindingMatch {
                    FindingStatusCard {
                        cancelMatchSearch()
                    }
                } else {
                    FeelingSelectionCard(
                        selectedFeeling: $selectedFeeling,
                        showSmileMatchPrompt: $showSmileMatchPrompt,
                        showHappyPopup: $showHappyPopup,
                        showUnsurePopup: $showUnsurePopup
                    )
                }

                Text("""
                Your feelings and privacy are always important to us. \
                This is a safe space. 💙
                """)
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
        .alert(
            "Would you like us to find your Smile Match? 💙",
            isPresented: $showSmileMatchPrompt
        ) {
            Button("Yes, find my Smile Match") {
                beginMatchSearch()
            }

            Button("Maybe later", role: .cancel) {
                selectedFeeling = nil
            }
        } message: {
            Text("""
            We'll reach out to someone who might send you a few \
            words of encouragement.
            """)
        }
        .sheet(isPresented: $showMessage) {
            MiraMessageView(
                appreciationSent: $appreciationSent,
                messageUnread: $miraMessageUnread
            )
                .presentationDetents([.medium])
        }
        
        
        .sheet(isPresented: $showHappyPopup) {
            HappyView()
                .presentationDetents([.medium])
        }
        .sheet(isPresented: $showUnsurePopup) {
            UnsureView(showSmileMatchPrompt: $showSmileMatchPrompt)
                .presentationDetents([.medium])
        }
        
        .onDisappear {
            matchSearchTask?.cancel()
        }
    }

    private func beginMatchSearch() {
        matchSearchTask?.cancel()

        isFindingMatch = true
        matchFound = false

        matchSearchTask = Task {
            try? await Task.sleep(for: .seconds(8))

            guard !Task.isCancelled else {
                return
            }

            await MainActor.run {
                isFindingMatch = false
                matchFound = true
                miraMessageSaved = true
                miraMessageUnread = true
                matchSearchTask = nil
            }
        }
    }

    private func cancelMatchSearch() {
        matchSearchTask?.cancel()
        matchSearchTask = nil

        isFindingMatch = false
        matchFound = false
        selectedFeeling = nil
    }
}


// MARK: - Feeling selection

struct FeelingSelectionCard: View {
    @Binding var selectedFeeling: String?
    @Binding var showSmileMatchPrompt: Bool
    @Binding var showHappyPopup: Bool
    @Binding var showUnsurePopup: Bool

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
                    showHappyPopup = true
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
                    showUnsurePopup = true
                }
            } // close HStack
        } //close VStack
        
        .padding()
        .background(Color.white)
        .cornerRadius(24)
        .shadow(
            color: .blue.opacity(0.12),
            radius: 16,
            x: 0,
            y: 8
        )
        .padding(.horizontal)
    } //Close body
}//close FeelingSelectionCard



// MARK HAPPYCARD

struct HappyView: View {

    @Environment(\.dismiss) var dismiss

    var body: some View {

        VStack(spacing: 24) {

            Text("😊")
                .font(.system(size: 70))

            Text("That's wonderful!")
                .font(.title.bold())
                .foregroundColor(.navy)

            Text("""
Your happiness might be exactly what someone else needs today.
""")
            .multilineTextAlignment(.center)

            Button("Send a Smile Drop") {

            }
            .frame(maxWidth: .infinity)
            .padding()
            .background(Color.blue)
            .foregroundColor(.white)
            .cornerRadius(14)

            Button("Maybe Later") {
                dismiss()
            }
        } //<- close VStack
        .padding()
    } //<- close body
} //<- close HappyView


// MARK UNSURECARD
struct UnsureView: View {

    @Environment(\.dismiss) var dismiss

    @Binding var showSmileMatchPrompt: Bool

    var body: some View {

        VStack(spacing:24){

            Text("💙")
                .font(.system(size:70))

            Text("Hang in there.")
                .font(.title.bold())

            Text("""
You don't have to have everything figured out today.

You're doing better than you think.
""")
            .multilineTextAlignment(.center)

            Button("Find my Smile Match"){

                dismiss()

                DispatchQueue.main.asyncAfter(deadline: .now()+0.3){
                    showSmileMatchPrompt = true
                }

            }
            .frame(maxWidth:.infinity)
            .padding()
            .background(Color.blue)
            .foregroundColor(.white)
            .cornerRadius(14)

            Button("Maybe Later"){
                dismiss()
            }

        } //<- close VStack
        .padding()
    } //<- close body
} //<- close UnsureView




// MARK FEELINGCARD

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
                    .stroke(
                        selected ? color : Color.gray.opacity(0.5),
                        lineWidth: 2
                    )
                    .frame(width: 24, height: 24)
                    .overlay {
                        Circle()
                            .fill(selected ? color : Color.clear)
                            .frame(width: 12, height: 12)
                    }
                } //<- close VStack
                .padding()
                .frame(maxWidth: .infinity, minHeight: 170)
                .background(color.opacity(0.08))
                .cornerRadius(18)
                .overlay {
                    RoundedRectangle(cornerRadius: 18)
                        .stroke(
                            selected ? color : color.opacity(0.25),
                            lineWidth: 1.5
                        )
                }
        } //<- close Button action
        .buttonStyle(.plain)
    } //<- clsoe body
}//<- close FeelingCard


// MARK: - Finding status

struct FindingStatusCard: View {
    let cancelAction: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            Text("🌎")
                .font(.system(size: 70))

            Text("Finding your Smile Match...")
                .font(.title.bold())
                .foregroundColor(.navy)
                .multilineTextAlignment(.center)

            Text("""
            We’re reaching out to someone who may send you a few \
            words of encouragement.
            """)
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
        .shadow(
            color: .blue.opacity(0.12),
            radius: 16,
            x: 0,
            y: 8
        )
        .padding(.horizontal)
    }
}


// MARK: - Match found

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
        .shadow(
            color: .blue.opacity(0.12),
            radius: 16,
            x: 0,
            y: 8
        )
        .padding(.horizontal)
    }
}


// MARK: - Mira message updated to add Appreciation

struct MiraMessageView: View {
    @Environment(\.dismiss) private var dismiss
//    @State private var appreciationSent = false //coenting out to add the Appriciation Bool
    @Binding var appreciationSent: Bool
    @Binding var messageUnread: Bool

    let appreciationOptions = [
        "I appreciate your kind words!",
        "Thank you!",
        "You just made my day!"
    ]

    var body: some View {
        ScrollView {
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
                    .multilineTextAlignment(.center)

                Text("""
                Take a deep breath. You are doing better than you think.

                Be patient with yourself today, and remember that even small steps still move you forward.
                """)
                .font(.title3)
                .multilineTextAlignment(.center)
                .foregroundColor(.navy)
                .padding()

                if appreciationSent {
                    Text("Your appreciation was sent to Mira. 💙")
                        .font(.headline)
                        .foregroundColor(.blue)
                        .padding()
                        .frame(maxWidth: .infinity)
                        .background(Color.blue.opacity(0.08))
                        .cornerRadius(16)
                } else {
                    Text("Would you like to thank Mira?")
                        .font(.headline)
                        .foregroundColor(.navy)

                    ForEach(appreciationOptions, id: \.self) { reply in
                        Button(reply) {
                            appreciationSent = true
                        }
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.blue.opacity(0.1))
                        .foregroundColor(.blue)
                        .cornerRadius(14)
                    }
                }
            }
            .padding()
            
        }
        .onAppear {
            messageUnread = false
        }
    }
}


// MARK: - Inbox

struct InboxView: View {
    @Binding var miraMessageSaved: Bool
    @Binding var miraMessageUnread: Bool
    @Binding var appreciationSent: Bool
    
    @State private var showMessage = false

    var body: some View {
        NavigationStack {
            VStack {
                if miraMessageSaved {
                    Button {
                        miraMessageUnread = false
                        showMessage = true
                    } label: {
                        HStack(spacing: 14) {
                            Text("💙")
                                .font(.largeTitle)

                            VStack(alignment: .leading, spacing: 5) {
                                Text("Smile Drop from Mira")
                                    .font(.headline)
                                    .foregroundColor(.navy)

                                Text("Mira from Japan sent you a message.")
                                    .font(.subheadline)
                                    .foregroundColor(.gray)
                            }

                            Spacer()

                            Image(systemName: "chevron.right")
                                .foregroundColor(.gray)
                        }
                        .padding()
                        .background(Color.white)
                        .cornerRadius(18)
                        .shadow(
                            color: .blue.opacity(0.1),
                            radius: 10
                        )
                    }
                    .buttonStyle(.plain)
                    .padding()
                } else {
                    Text("Your Inbox is empty.")
                        .foregroundColor(.gray)
                        .padding(.top, 40)
                }

                Spacer()
            }
            .frame(maxWidth: .infinity)
            .background(Color.blue.opacity(0.06))
            .navigationTitle("Inbox")
            .sheet(isPresented: $showMessage) {
                MiraMessageView(
                    appreciationSent: $appreciationSent,
                    messageUnread: $miraMessageUnread
                )
                    .presentationDetents([.medium])
            }
        }
    }
}


// MARK: - Colors

extension Color {
    static let navy = Color(
        red: 0.03,
        green: 0.11,
        blue: 0.32
    )
}


#Preview {
    ContentView()
}
