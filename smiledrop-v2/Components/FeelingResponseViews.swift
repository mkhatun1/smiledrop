import SwiftUI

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

struct LowView: View {
    @Environment(\.dismiss) private var dismiss

    let onFindSmileMatch: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            Text("💙")
                .font(.system(size: 70))

            Text("It's okay to feel low.")
                .font(.title.bold())
                .foregroundColor(.navy)

            Text("You don't have to face every difficult moment alone. A little kindness can make a difference.")
                .multilineTextAlignment(.center)
                .foregroundColor(.gray)

            Button("Find my Smile Match") {
                dismiss()
                onFindSmileMatch()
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
        .padding()
    }
}

struct UnsureView: View {

    @Environment(\.dismiss) var dismiss

    let onFindSmileMatch: () -> Void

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

            Button("Find my Smile Match") {
                dismiss()
                onFindSmileMatch()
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
