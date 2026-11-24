import SwiftUI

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
