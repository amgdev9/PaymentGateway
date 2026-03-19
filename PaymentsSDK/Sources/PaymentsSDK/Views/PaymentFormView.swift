import SwiftUI
import SafariServices

public struct PaymentConfig {
    public let publicApiKey: String
    public let secretApiKey: String
    public let baseURL: String
    public let deepLinkScheme: String
    
    public init(
        publicApiKey: String,
        secretApiKey: String,
        baseURL: String,
        deepLinkScheme: String
    ) {
        self.publicApiKey = publicApiKey
        self.secretApiKey = secretApiKey
        self.baseURL = baseURL
        self.deepLinkScheme = deepLinkScheme
    }
}

public enum CardBrand {
    case visa
    case mastercard
    case unknown
    
    var imageName: String? {
        switch self {
        case .visa: return "visa"
        case .mastercard: return "mastercard"
        case .unknown: return nil
        }
    }
}

struct CardBrandImage: View {
    let brand: CardBrand
    
    var body: some View {
        if let imageName = brand.imageName {
            Image(resource: imageName, ofType: "png")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 48, height: 32)
        }
    }
}

public enum PaymentResult {
    case success
    case failure
    case cancelled
}

public struct PaymentFormView: View {
    @StateObject var viewModel: PaymentFormViewModel
    
    private let config: PaymentConfig
    private let paymentClient: PaymentClient
    
    public let onPaymentComplete: (PaymentResult) -> Void
    
    public init(
        config: PaymentConfig,
        onPaymentComplete: @escaping (PaymentResult) -> Void
    ) {
        self.config = config
        self.paymentClient = PaymentClient(baseURL: config.baseURL, publicApiKey: config.publicApiKey, secretApiKey: config.secretApiKey)
        self.onPaymentComplete = onPaymentComplete
        self._viewModel = StateObject(wrappedValue: PaymentFormViewModel(config: config, paymentClient: PaymentClient(baseURL: config.baseURL, publicApiKey: config.publicApiKey, secretApiKey: config.secretApiKey), onPaymentComplete: onPaymentComplete))
    }
    
    public func handleCustomURL(_ url: URL) {
        viewModel.safariURL = nil
        if url.absoluteString.starts(with: "paymentgateway:///payments/success") {
            viewModel.showSuccess = true
        } else {
            viewModel.showError = true
        }
    }
    
    private var cardBrand: CardBrand {
        let cleaned = viewModel.cardNumber.replacingOccurrences(of: " ", with: "")
        guard !cleaned.isEmpty else { return .unknown }
        
        if cleaned.hasPrefix("4") {
            return .visa
        } else if cleaned.hasPrefix("51") || cleaned.hasPrefix("52") || cleaned.hasPrefix("53") || cleaned.hasPrefix("54") || cleaned.hasPrefix("55") {
            return .mastercard
        } else if cleaned.count >= 4 {
            let prefix4 = Int(String(cleaned.prefix(4))) ?? 0
            if prefix4 >= 2221 && prefix4 <= 2720 {
                return .mastercard
            }
        }
        return .unknown
    }
    
    private func isValidLuhn(_ number: String) -> Bool {
        let cleaned = number.replacingOccurrences(of: " ", with: "")
        guard cleaned.count >= 13 && cleaned.count <= 19 else { return false }
        guard cleaned.allSatisfy({ $0.isNumber }) else { return false }
        
        var sum = 0
        let digits = cleaned.reversed().map { Int(String($0)) ?? 0 }
        
        for (index, digit) in digits.enumerated() {
            if index % 2 == 1 {
                let doubled = digit * 2
                sum += doubled > 9 ? doubled - 9 : doubled
            } else {
                sum += digit
            }
        }
        
        return sum % 10 == 0
    }
    
    private var isValidCardNumber: Bool {
        let cleaned = viewModel.cardNumber.replacingOccurrences(of: " ", with: "")
        
        switch cardBrand {
        case .visa, .mastercard:
            return cleaned.count == 16 && isValidLuhn(cleaned)
        case .unknown:
            return cleaned.count >= 13 && cleaned.count <= 19 && cleaned.allSatisfy { $0.isNumber }
        }
    }
    
    private var isValidExpiryDate: Bool {
        let cleaned = viewModel.expiryDate.replacingOccurrences(of: "/", with: "")
        guard cleaned.count == 4, cleaned.allSatisfy({ $0.isNumber }) else { return false }
        
        let month = Int(String(cleaned.prefix(2))) ?? 0
        let year = Int(String(cleaned.suffix(2))) ?? 0
        let currentYear = Calendar.current.component(.year, from: Date()) % 100
        
        return month >= 1 && month <= 12 && (year > currentYear || (year == currentYear && month >= Calendar.current.component(.month, from: Date())))
    }
    
    private var isValidCVV: Bool {
        viewModel.cvv.count == 3 && viewModel.cvv.allSatisfy { $0.isNumber }
    }
    
    private var isFormValid: Bool {
        isValidCardNumber && isValidExpiryDate && isValidCVV
    }
    
    public var body: some View {
        VStack(spacing: 24) {
            HStack {
                Button(action: { onPaymentComplete(.cancelled) }) {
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
        .fullScreenCover(isPresented: Binding(
            get: { viewModel.showSuccess },
            set: { viewModel.showSuccess = $0 }
        )) {
            PaymentSuccessView(onDone: {
                onPaymentComplete(.success)
            })
        }
        .alert("Error", isPresented: Binding(
            get: { viewModel.showAlert },
            set: { viewModel.showAlert = $0 }
        )) {
            Button("OK") {
                onPaymentComplete(.cancelled)
            }
        } message: {
            Text("Something went wrong. Please try again.")
        }
        .fullScreenCover(isPresented: Binding(
            get: { viewModel.showError },
            set: { viewModel.showError = $0 }
        )) {
            PaymentErrorView(onRetry: {
                onPaymentComplete(.failure)
            })
        }
        .fullScreenCover(isPresented: Binding(
            get: { viewModel.safariURL != nil },
            set: { if !$0 { viewModel.safariURL = nil } }
        )) {
            if let url = viewModel.safariURL {
                SafariView(url: url) {
                    viewModel.safariURL = nil
                }
                .ignoresSafeArea()
            }
        }
        .onOpenURL { url in
            handleCustomURL(url)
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
            
            HStack(spacing: 12) {
                TextField("1234 5678 9012 3456", text: $viewModel.cardNumber)
                    .keyboardType(.numberPad)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .padding(16)
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(isValidCardNumber && !viewModel.cardNumber.isEmpty ? Color.green.opacity(0.5) : Color.gray.opacity(0.2), lineWidth: 1)
                    )
                    .onChange(of: viewModel.cardNumber) { newValue in
                        let filtered = newValue.filter { $0.isNumber }
                        if filtered.count > 16 {
                            viewModel.cardNumber = String(filtered.prefix(16))
                        } else {
                            viewModel.cardNumber = filtered
                        }
                        viewModel.cardNumber = formatCardNumber(viewModel.cardNumber)
                    }
                
                CardBrandImage(brand: cardBrand)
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
                
                TextField("MM/YY", text: $viewModel.expiryDate)
                    .keyboardType(.numberPad)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .padding(16)
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(isValidExpiryDate && !viewModel.expiryDate.isEmpty ? Color.green.opacity(0.5) : Color.gray.opacity(0.2), lineWidth: 1)
                    )
                    .onChange(of: viewModel.expiryDate) { newValue in
                        let filtered = newValue.filter { $0.isNumber }
                        if filtered.count > 4 {
                            viewModel.expiryDate = String(filtered.prefix(4))
                        } else {
                            viewModel.expiryDate = filtered
                        }
                        if viewModel.expiryDate.count >= 2 && !viewModel.expiryDate.contains("/") {
                            let month = String(viewModel.expiryDate.prefix(2))
                            let year = String(viewModel.expiryDate.dropFirst(2))
                            viewModel.expiryDate = "\(month)/\(year)"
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
                
                SecureField("***", text: $viewModel.cvv)
                    .keyboardType(.numberPad)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .padding(16)
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(isValidCVV && !viewModel.cvv.isEmpty ? Color.green.opacity(0.5) : Color.gray.opacity(0.2), lineWidth: 1)
                    )
                    .onChange(of: viewModel.cvv) { newValue in
                        let filtered = newValue.filter { $0.isNumber }
                        viewModel.cvv = String(filtered.prefix(4))
                    }
                
                Text("3-4 digits")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
    
    private var payButton: some View {
        Button(action: { viewModel.performPayment() }) {
            HStack(spacing: 8) {
                if viewModel.isProcessing {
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
        .disabled(!isFormValid || viewModel.isProcessing)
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
}

#Preview {
    PaymentFormView(config: PaymentConfig(
        publicApiKey: "pk_sbox_gnrjo6pl5azfmgdnrfrbbejo7ev",
        secretApiKey: "sk_sbox_bvzfhwhivsgi33smfjjeb6t64i4",
        baseURL: "https://khiiqvnx.api.sandbox.checkout.com",
        deepLinkScheme: "paymentgateway"
    ), onPaymentComplete: { _ in })
}
