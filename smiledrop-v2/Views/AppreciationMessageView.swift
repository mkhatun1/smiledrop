import SwiftUI

struct AppreciationMessageView: View {
    let appreciation: AppreciationMessage

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Text("💙")
                    .font(.system(size: 60))

                Text(
                    "Appreciation from \(appreciation.senderSmileName)"
                )
                .font(.title2)
                .bold()
                .multilineTextAlignment(.center)

                if !appreciation.senderCountry.isEmpty {
                    Text(appreciation.senderCountry)
                        .foregroundStyle(.secondary)
                }

                Text(appreciation.message)
                    .font(.title3)
                    .multilineTextAlignment(.center)
                    .padding()
                    .frame(maxWidth: .infinity)
                    .background(.ultraThinMaterial)
                    .clipShape(
                        RoundedRectangle(cornerRadius: 18)
                    )

                Spacer()
            }
            .padding()
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
}
