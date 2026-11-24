import SwiftUI

struct SmileDropCelebrationView: View {
    let openAction: () -> Void
    let laterAction: () -> Void

    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion

    @State private var animate = false

    private let symbols = [
        "heart.fill", "sparkle", "star.fill",
        "heart.fill", "sparkle", "star.fill",
        "heart.fill", "sparkle", "star.fill",
        "heart.fill", "sparkle", "star.fill"
    ]

    var body: some View {
        ZStack {
            Color.black.opacity(0.55)
                .ignoresSafeArea()

            GeometryReader { geometry in
                ForEach(symbols.indices, id: \.self) { index in
                    Image(systemName: symbols[index])
                        .font(.system(size: CGFloat(15 + index % 4 * 5)))
                        .foregroundStyle(
                            index.isMultiple(of: 3)
                            ? Color.yellow
                            : Color.cyan
                        )
                        .position(
                            x: geometry.size.width *
                                CGFloat(index % 4 + 1) / 5,
                            y: animate
                                ? -40
                                : geometry.size.height + 40
                        )
                        .opacity(animate ? 0 : 1)
                        .animation(
                            reduceMotion
                            ? nil
                            : .easeOut(
                                duration: Double(2.2 + Double(index % 4) * 0.35)
                            )
                            .delay(Double(index) * 0.12)
                            .repeatForever(autoreverses: false),
                            value: animate
                        )
                }
            }
            .allowsHitTesting(false)

            VStack(spacing: 22) {
                Image(systemName: "heart.circle.fill")
                    .font(.system(size: 86))
                    .foregroundStyle(.blue)
                    .symbolRenderingMode(.hierarchical)
                    .scaleEffect(animate && !reduceMotion ? 1.1 : 1)
                    .animation(
                        .easeInOut(duration: 0.8)
                            .repeatForever(autoreverses: true),
                        value: animate
                    )

                Text("You received a\nSmile Drop! 💙")
                    .font(.system(
                        size: 29,
                        weight: .bold,
                        design: .rounded
                    ))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.primary)

                Text("Someone just sent a little kindness your way.")
                    .font(.body)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)

                Button(action: openAction) {
                    Text("Open My Smile Drop")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding()
                }
                .buttonStyle(.borderedProminent)

                Button("Maybe Later", action: laterAction)
                    .foregroundStyle(.secondary)
            }
            .padding(28)
            .frame(maxWidth: 340)
            .background(.regularMaterial)
            .clipShape(
                RoundedRectangle(cornerRadius: 28)
            )
            .shadow(
                color: .blue.opacity(0.25),
                radius: 25
            )
            .padding(.horizontal, 20)
        }
        .onAppear {
            animate = true
        }
    }
}
