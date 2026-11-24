import SwiftUI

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
