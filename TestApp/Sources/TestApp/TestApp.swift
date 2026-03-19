import SwiftUI
import PaymentsSDK

public struct ContentView: View {
    @State private var showPayment = false
    @State private var showResult = false
    @State private var isSuccess = false
    
    public init() {}
    
    public var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.1, green: 0.2, blue: 0.4),
                    Color(red: 0.2, green: 0.3, blue: 0.5),
                    Color(red: 0.1, green: 0.15, blue: 0.25)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
            
            VStack(spacing: 40) {
                Spacer()
                
                VStack(spacing: 16) {
                    Image(systemName: "creditcard.circle.fill")
                        .font(.system(size: 80))
                        .foregroundStyle(.white.opacity(0.9))
                    
                    Text("Payment Gateway")
                        .font(.largeTitle.weight(.bold))
                        .foregroundStyle(.white)
                    
                    Text("Secure and fast payments")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.7))
                }
                
                Spacer()
                
                Button(action: { showPayment = true }) {
                    HStack(spacing: 12) {
                        Image(systemName: "arrow.right.circle.fill")
                            .font(.title3)
                        Text("Start Payment")
                            .font(.headline.weight(.semibold))
                    }
                    .foregroundStyle(Color(red: 0.1, green: 0.2, blue: 0.4))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                    .background(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .shadow(color: .black.opacity(0.2), radius: 10, y: 5)
                }
                .padding(.horizontal, 32)
                .padding(.bottom, 60)
            }
            
            VStack {
                Spacer()
                
                VStack(spacing: 12) {
                    Image(systemName: isSuccess ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .font(.system(size: 40))
                        .foregroundStyle(isSuccess ? .green : .red)
                    
                    Text(isSuccess ? "Payment Successful!" : "Payment Failed")
                        .font(.headline)
                        .foregroundStyle(.white)
                }
                .padding(24)
                .background(.ultraThinMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .padding(.horizontal, 32)
                .padding(.bottom, 100)
            }
            .opacity(showResult ? 1 : 0)
            .animation(.easeInOut(duration: 0.3), value: showResult)
        }
        .fullScreenCover(isPresented: $showPayment) {
            PaymentFormView(
                config: PaymentConfig(
                    publicApiKey: "pk_sbox_gnrjo6pl5azfmgdnrfrbbejo7ev",
                    secretApiKey: "sk_sbox_bvzfhwhivsgi33smfjjeb6t64i4",
                    baseURL: "https://khiiqvnx.api.sandbox.checkout.com",
                    deepLinkScheme: "paymentgateway"
                ),
                onPaymentComplete: { result in
                    showPayment = false
                    switch result {
                    case .success:
                        withAnimation {
                            isSuccess = true
                            showResult = true
                        }
                    case .failure:
                        withAnimation {
                            isSuccess = false
                            showResult = true
                        }
                    case .cancelled:
                        return
                    }

                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 3_000_000_000)
                        withAnimation {
                            showResult = false
                        }
                    }
                })
        }
    }
}
