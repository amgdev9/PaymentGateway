import SwiftUI

struct PaymentErrorView: View {
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            VStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(Color.red.opacity(0.1))
                        .frame(width: 100, height: 100)

                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 60))
                        .foregroundStyle(.red)
                }

                Text("payment_error.title".localized)
                    .font(.title2.bold())
                    .foregroundStyle(.primary)

                Text("payment_error.message".localized)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }

            Spacer()

            Button(action: onClose) {
                HStack(spacing: 8) {
                    Image(systemName: "xmark")
                    Text("payment_error.close_button".localized)
                        .font(.headline.weight(.semibold))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
                .background(Color(red: 0.13, green: 0.44, blue: 0.87))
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
    PaymentErrorView(onClose: {})
}
