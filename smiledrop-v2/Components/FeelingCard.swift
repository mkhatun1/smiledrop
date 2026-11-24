import SwiftUI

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
