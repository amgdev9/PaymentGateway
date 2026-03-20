import SwiftUI

struct PaymentSuccessView: View {
    let onDone: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            VStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(Color.green.opacity(0.1))
                        .frame(width: 100, height: 100)

                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 60))
                        .foregroundStyle(.green)
                        .accessibilityLabel("payment_success.accessibility.success".localized)
                        .accessibilityRemoveTraits(.isSelected)
                }

                Text("payment_success.title".localized)
                    .font(.title2.bold())
                    .foregroundStyle(.primary)

                Text("payment_success.message".localized)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }

            Spacer()

            Button(action: onDone) {
                Text("payment_success.done_button".localized)
                    .font(.headline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                    .background(Color.green)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 32)
        }
        .background(Color(red: 0.98, green: 0.98, blue: 0.99))
    }
}

#Preview {
    PaymentSuccessView(onDone: {})
}
