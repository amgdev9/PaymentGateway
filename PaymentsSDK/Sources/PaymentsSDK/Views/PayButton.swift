import SwiftUI

struct PayButton: View {
    let isEnabled: Bool
    let onPress: () async -> Void

    @State private var isLoading = false
    @State private var currentTask: Task<Void, Never>?

    var body: some View {
        Button {
            currentTask = Task {
                isLoading = true
                await onPress()
                isLoading = false
                currentTask = nil
            }
        } label: {
            HStack(spacing: 8) {
                if isLoading {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .white))
                } else {
                    Image(systemName: "lock.fill")
                    Text("payment_form.pay_button".localized)
                        .font(.headline.weight(.semibold))
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
            .background(
                isEnabled ?
                    Color(red: 0.13, green: 0.44, blue: 0.87) :
                    Color.gray.opacity(0.3)
            )
            .foregroundStyle(.white)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .shadow(
                color: isEnabled ?
                    Color(red: 0.13, green: 0.44, blue: 0.87).opacity(0.3) :
                    .clear,
                radius: 8,
                y: 4
            )
        }
        .disabled(!isEnabled || isLoading)
        .onDisappear {
            currentTask?.cancel()
        }
    }
}
