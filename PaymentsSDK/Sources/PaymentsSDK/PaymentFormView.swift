import SwiftUI

public struct PaymentFormView: View {
    @State private var cardNumber: String = ""
    @State private var expiryDate: String = ""
    @State private var cvv: String = ""
    @State private var isProcessing: Bool = false
    @State private var showSuccess = false
    @State private var showError = false
    
    public var onPaymentComplete: ((Result<Void, Error>) -> Void)?
    public var onDismiss: (() -> Void)?
    
    public init(onPaymentComplete: ((Result<Void, Error>) -> Void)? = nil, onDismiss: (() -> Void)? = nil) {
        self.onPaymentComplete = onPaymentComplete
        self.onDismiss = onDismiss
    }
    
    private var isValidCardNumber: Bool {
        let cleaned = cardNumber.replacingOccurrences(of: " ", with: "")
        return cleaned.count >= 13 && cleaned.count <= 19 && cleaned.allSatisfy { $0.isNumber }
    }
    
    private var isValidExpiryDate: Bool {
        let cleaned = expiryDate.replacingOccurrences(of: "/", with: "")
        guard cleaned.count == 4, cleaned.allSatisfy({ $0.isNumber }) else { return false }
        
        let month = Int(String(cleaned.prefix(2))) ?? 0
        let year = Int(String(cleaned.suffix(2))) ?? 0
        let currentYear = Calendar.current.component(.year, from: Date()) % 100
        
        return month >= 1 && month <= 12 && (year > currentYear || (year == currentYear && month >= Calendar.current.component(.month, from: Date())))
    }
    
    private var isValidCVV: Bool {
        cvv.count >= 3 && cvv.count <= 4 && cvv.allSatisfy { $0.isNumber }
    }
    
    private var isFormValid: Bool {
        isValidCardNumber && isValidExpiryDate && isValidCVV
    }
    
    public var body: some View {
        VStack(spacing: 24) {
            HStack {
                Button(action: { onDismiss?() }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 32, height: 32)
                        .background(Color(.systemGray6))
                        .clipShape(Circle())
                }
                Spacer()
            }
            .padding(.horizontal, 24)
            
            headerSection
            
            VStack(spacing: 16) {
                cardNumberField
                expiryAndCVVFields
            }
            .padding(.horizontal, 24)
            
            Spacer()
            
            payButton
        }
        .padding(.top, 40)
        .background(Color(red: 0.98, green: 0.98, blue: 0.99))
        .fullScreenCover(isPresented: $showSuccess) {
            PaymentSuccessView(onDone: {
                onPaymentComplete?(.success(()))
            })
        }
        .fullScreenCover(isPresented: $showError) {
            PaymentErrorView(onRetry: {
                onPaymentComplete?(.failure(NSError(domain: "PaymentError", code: -1, userInfo: [NSLocalizedDescriptionKey: "Payment failed"])))
            })
        }
    }
    
    private var headerSection: some View {
        VStack(spacing: 8) {
            Image(systemName: "creditcard.fill")
                .font(.system(size: 48))
                .foregroundStyle(.linearGradient(colors: [Color(red: 0.13, green: 0.44, blue: 0.87), Color(red: 0.32, green: 0.67, blue: 0.95)], startPoint: .topLeading, endPoint: .bottomTrailing))
            
            Text("Enter Payment Details")
                .font(.title2.bold())
                .foregroundStyle(.primary)
        }
    }
    
    private var cardNumberField: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Card Number")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
            
            TextField("1234 5678 9012 3456", text: $cardNumber)
                .keyboardType(.numberPad)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .padding(16)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(isValidCardNumber && !cardNumber.isEmpty ? Color.green.opacity(0.5) : Color.gray.opacity(0.2), lineWidth: 1)
                )
                .onChange(of: cardNumber) { newValue in
                    let filtered = newValue.filter { $0.isNumber }
                    if filtered.count > 16 {
                        cardNumber = String(filtered.prefix(16))
                    } else {
                        cardNumber = filtered
                    }
                    cardNumber = formatCardNumber(cardNumber)
                }
            
            Text("Enter a valid card number")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
    
    private var expiryAndCVVFields: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Expiry Date")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                
                TextField("MM/YY", text: $expiryDate)
                    .keyboardType(.numberPad)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .padding(16)
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(isValidExpiryDate && !expiryDate.isEmpty ? Color.green.opacity(0.5) : Color.gray.opacity(0.2), lineWidth: 1)
                    )
                    .onChange(of: expiryDate) { newValue in
                        let filtered = newValue.filter { $0.isNumber }
                        if filtered.count > 4 {
                            expiryDate = String(filtered.prefix(4))
                        } else {
                            expiryDate = filtered
                        }
                        if expiryDate.count >= 2 && !expiryDate.contains("/") {
                            let month = String(expiryDate.prefix(2))
                            let year = String(expiryDate.dropFirst(2))
                            expiryDate = "\(month)/\(year)"
                        }
                    }
                
                Text("MM/YY format")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            
            VStack(alignment: .leading, spacing: 8) {
                Text("CVV")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                
                SecureField("***", text: $cvv)
                    .keyboardType(.numberPad)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .padding(16)
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(isValidCVV && !cvv.isEmpty ? Color.green.opacity(0.5) : Color.gray.opacity(0.2), lineWidth: 1)
                    )
                    .onChange(of: cvv) { newValue in
                        let filtered = newValue.filter { $0.isNumber }
                        cvv = String(filtered.prefix(4))
                    }
                
                Text("3-4 digits")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
    
    private var payButton: some View {
        Button(action: performPayment) {
            HStack(spacing: 8) {
                if isProcessing {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .white))
                } else {
                    Image(systemName: "lock.fill")
                    Text("Pay Securely")
                        .font(.headline.weight(.semibold))
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
            .background(isFormValid ? Color(red: 0.13, green: 0.44, blue: 0.87) : Color.gray.opacity(0.3))
            .foregroundStyle(.white)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .shadow(color: isFormValid ? Color(red: 0.13, green: 0.44, blue: 0.87).opacity(0.3) : .clear, radius: 8, y: 4)
        }
        .disabled(!isFormValid || isProcessing)
        .padding(.horizontal, 24)
        .padding(.bottom, 32)
    }
    
    private func formatCardNumber(_ number: String) -> String {
        var result = ""
        for (index, char) in number.enumerated() {
            if index > 0 && index % 4 == 0 {
                result += " "
            }
            result += String(char)
        }
        return result
    }
    
    private func performPayment() {
        isProcessing = true
        
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            isProcessing = false
            let cardNumber = cardNumber.replacingOccurrences(of: " ", with: "")
            if cardNumber.hasSuffix("0000") {
                showError = true
            } else {
                showSuccess = true
            }
        }
    }
}

#Preview {
    PaymentFormView()
}
