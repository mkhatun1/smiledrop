import SwiftUI

struct FeelingSelectionCard: View {
    @Binding var selectedFeeling: String?
    @Binding var showSmileMatchPrompt: Bool
//    @Binding var showHappyPopup: Bool
//    @Binding var showUnsurePopup: Bool
    let openHappySheet: () -> Void
    let openLowSheet: () -> Void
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
                    openLowSheet()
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
