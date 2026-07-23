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
        } // close TabView
        .tint(.blue)
    } //Close body
}// close ContentView

// MARK: - REPLACE ALL SHEETS WITH A SINGLE ACTIVE SHEET

enum ActiveSheet: Identifiable {
    case miraMessage
    case happy
    case unsure
    case sendSmileDrop
    
    var id: String {
        switch self {
        case .miraMessage:
            return "miraMessage"
        case .happy:
            return "happy"
        case .unsure:
            return "unsure"
        case .sendSmileDrop: return "sendSmileDrop"
        }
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
    @State private var matchSearchTask: Task<Void, Never>?
    
//    @State private var showMessage = false
//    @State private var showHappyPopup = false
//    @State private var showUnsurePopup = false
    @State private var activeSheet: ActiveSheet?// replacing above 3 sheets with this single sheet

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
//                            showMessage = true             // Open Mira's message
                            activeSheet = .miraMessage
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
                        openHappySheet: {
                            activeSheet = .happy
                        },
                        openUnsureSheet: {
                            activeSheet = .unsure
                        }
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
        .sheet(item: $activeSheet) { sheet in
            switch sheet {

            case .miraMessage:
                MiraMessageView(
                    appreciationSent: $appreciationSent,
                    messageUnread: $miraMessageUnread
                )
                .presentationDetents([.medium])

            case .happy:
                HappyView {
                    // Open the sending flow after HappyView closes.
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        activeSheet = .sendSmileDrop
                    }
                }
                .presentationDetents([.medium])

            case .unsure:
                UnsureView(
                    showSmileMatchPrompt: $showSmileMatchPrompt
                )
                .presentationDetents([.medium])

            case .sendSmileDrop:
                SendSmileDropView {
                    activeSheet = nil
                    selectedFeeling = nil
                }
                .presentationDetents([.large])
            }
        }//close sheet

            .onDisappear {
                matchSearchTask?.cancel()
            }
    }//close body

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
}//close HomeView


// MARK: - Feeling selection

struct FeelingSelectionCard: View {
    @Binding var selectedFeeling: String?
    @Binding var showSmileMatchPrompt: Bool
//    @Binding var showHappyPopup: Bool
//    @Binding var showUnsurePopup: Bool
    let openHappySheet: () -> Void
    let openUnsureSheet: () -> Void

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
                    openHappySheet()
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
                    openUnsureSheet()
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



// MARK: HAPPYCARD

struct HappyView: View {
    @Environment(\.dismiss) private var dismiss

    let onSendSmileDrop: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            Text("😊")
                .font(.system(size: 70))

            Text("That's wonderful!")
                .font(.title.bold())
                .foregroundColor(.navy)

            Text("Your happiness might be exactly what someone else needs today.")
                .multilineTextAlignment(.center)
                .foregroundColor(.gray)

            Button("Send a Smile Drop") {
                dismiss()
                onSendSmileDrop()
            }
            .font(.headline)
            .frame(maxWidth: .infinity)
            .padding()
            .background(Color.blue)
            .foregroundColor(.white)
            .cornerRadius(14)

            Button("Maybe Later") {
                dismiss()
            }
            .foregroundColor(.gray)
        }//<-close Vstack
        .padding()
    }//<-close body
}// <- close HappyView


// MARK: SMILEDROP VIEW
struct SendSmileDropView: View {
    @Environment(\.dismiss) private var dismiss

    let onFinished: () -> Void

    @State private var isFindingRecipient = false
    @State private var recipientFound = false
    @State private var smileDropSent = false
    @State private var selectedMessage: String?

    private let messageOptions = [
        "You are stronger than you realize. Keep going! 💙",
        "I hope something wonderful finds you today. 😊",
        "Take things one step at a time. You’ve got this! ✨",
        "Someone out here believes in you. 🌎"
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {

                if smileDropSent {
                    sentConfirmation
                } else if recipientFound {
                    recipientAndMessageSelection
                } else if isFindingRecipient {
                    findingRecipient
                } else {
                    introduction
                }
            }
            .padding(24)
        }
    }

    private var introduction: some View {
        VStack(spacing: 22) {
            Text("💙")
                .font(.system(size: 70))

            Text("Share your happiness")
                .font(.title.bold())
                .foregroundColor(.navy)

            Text("""
            We'll find someone who recently asked for a little kindness.
            """)
            .multilineTextAlignment(.center)
            .foregroundColor(.gray)

            Button("Find Someone") {
                findRecipient()
            }
            .font(.headline)
            .frame(maxWidth: .infinity)
            .padding()
            .background(Color.blue)
            .foregroundColor(.white)
            .cornerRadius(14)

            Button("Maybe Later") {
                dismiss()
            }
            .foregroundColor(.gray)
        }
    }

    private var findingRecipient: some View {
        VStack(spacing: 22) {
            ProgressView()
                .scaleEffect(1.5)
                .padding()

            Text("Finding someone who could use a Smile Drop...")
                .font(.title2.bold())
                .foregroundColor(.navy)
                .multilineTextAlignment(.center)

            Text("We're looking for someone who requested encouragement.")
                .multilineTextAlignment(.center)
                .foregroundColor(.gray)

            Button("Cancel") {
                isFindingRecipient = false
            }
            .foregroundColor(.red)
        }
    }

    private var recipientAndMessageSelection: some View {
        VStack(spacing: 20) {
            Text("🌎")
                .font(.system(size: 60))

            Text("Someone is waiting for kindness")
                .font(.title2.bold())
                .foregroundColor(.navy)
                .multilineTextAlignment(.center)

            Text("Alex from Canada 🇨🇦 requested a Smile Drop.")
                .font(.headline)
                .foregroundColor(.gray)
                .multilineTextAlignment(.center)

            Text("Choose a message")
                .font(.headline)
                .foregroundColor(.navy)
                .frame(maxWidth: .infinity, alignment: .leading)

            ForEach(messageOptions, id: \.self) { message in
                Button {
                    selectedMessage = message
                } label: {
                    HStack {
                        Text(message)
                            .multilineTextAlignment(.leading)
                            .foregroundColor(.navy)

                        Spacer()

                        Image(
                            systemName: selectedMessage == message
                            ? "checkmark.circle.fill"
                            : "circle"
                        )
                        .foregroundColor(.blue)
                    }
                    .padding()
                    .background(Color.blue.opacity(0.08))
                    .cornerRadius(14)
                }
                .buttonStyle(.plain)
            }

            Button("Send Smile Drop") {
                smileDropSent = true
            }
            .font(.headline)
            .frame(maxWidth: .infinity)
            .padding()
            .background(
                selectedMessage == nil
                ? Color.gray.opacity(0.4)
                : Color.blue
            )
            .foregroundColor(.white)
            .cornerRadius(14)
            .disabled(selectedMessage == nil)
        }
    }

    private var sentConfirmation: some View {
        VStack(spacing: 24) {
            Text("💙")
                .font(.system(size: 72))

            Text("Your Smile Drop was sent!")
                .font(.title.bold())
                .foregroundColor(.navy)
                .multilineTextAlignment(.center)

            Text("Your kindness is now on its way to Alex.")
                .multilineTextAlignment(.center)
                .foregroundColor(.gray)

            Button("Done") {
                dismiss()
                onFinished()
            }
            .font(.headline)
            .frame(maxWidth: .infinity)
            .padding()
            .background(Color.blue)
            .foregroundColor(.white)
            .cornerRadius(14)
        }
    }

    private func findRecipient() {
        isFindingRecipient = true

        // Temporary simulated matching.
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            isFindingRecipient = false
            recipientFound = true
        }
    }
}





// MARK: UNSURECARD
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
//                        activeSheet = .miraMessage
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
