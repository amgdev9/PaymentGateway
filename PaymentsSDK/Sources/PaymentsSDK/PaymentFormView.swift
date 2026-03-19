import SwiftUI
import SafariServices

public struct PaymentConfig {
    public let publicApiKey: String
    public let secretApiKey: String
    public let deepLinkScheme: String
    public let hostName: String
    
    public init(
        publicApiKey: String,
        secretApiKey: String,
        deepLinkScheme: String,
        hostName: String
    ) {
        self.publicApiKey = publicApiKey
        self.secretApiKey = secretApiKey
        self.deepLinkScheme = deepLinkScheme
        self.hostName = hostName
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

extension Image {
  init(resource name: String, ofType type: String) {
    guard let path = Bundle.module.path(forResource: name, ofType: type),
          let image = UIImage(contentsOfFile: path) else {
      self.init(name)
      return
    }
    self.init(uiImage: image)
  }
}

public enum PaymentResult {
    case success
    case failure(Error)
    case cancelled
}

public struct PaymentFormView: View {
    #if USE_ERROR_TEST_DATA
    @State private var cardNumber: String = "4243 7542 7170 0719"
    @State private var expiryDate: String = "06/30"
    @State private var cvv: String = "100"
    #else
    @State private var cardNumber: String = "4242 4242 4242 4242"
    @State private var expiryDate: String = "06/30"
    @State private var cvv: String = "100"
    #endif
    @State private var isProcessing: Bool = false
    @State private var showSuccess = false
    @State private var showError = false
    @State private var safariURL: URL?
    @State private var paymentError: Error?
    
    private let config: PaymentConfig
    private let paymentClient: PaymentClient
    
    public var onPaymentComplete: ((PaymentResult) -> Void)?
    public var onCustomURLReceived: ((URL) -> Void)?
    
    public init(
        config: PaymentConfig,
        onPaymentComplete: ((PaymentResult) -> Void)? = nil,
        onCustomURLReceived: ((URL) -> Void)? = nil
    ) {
        self.config = config
        self.paymentClient = PaymentClient(publicApiKey: config.publicApiKey, secretApiKey: config.secretApiKey)
        self.onPaymentComplete = onPaymentComplete
        self.onCustomURLReceived = onCustomURLReceived
    }
    
    public func handleCustomURL(_ url: URL) {
        safariURL = nil
        if url.absoluteString.starts(with: "paymentgateway:///payments/success") {
            showSuccess = true
        } else {
            paymentError = NSError(domain: "PaymentError", code: -1, userInfo: [NSLocalizedDescriptionKey: "Payment failed"])
            showError = true
        }
    }
    
    private var cardBrand: CardBrand {
        let cleaned = cardNumber.replacingOccurrences(of: " ", with: "")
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
        let cleaned = cardNumber.replacingOccurrences(of: " ", with: "")
        
        switch cardBrand {
        case .visa, .mastercard:
            return cleaned.count == 16 && isValidLuhn(cleaned)
        case .unknown:
            return cleaned.count >= 13 && cleaned.count <= 19 && cleaned.allSatisfy { $0.isNumber }
        }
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
        cvv.count == 3 && cvv.allSatisfy { $0.isNumber }
    }
    
    private var isFormValid: Bool {
        isValidCardNumber && isValidExpiryDate && isValidCVV
    }
    
    public var body: some View {
        VStack(spacing: 24) {
            HStack {
                Button(action: { onPaymentComplete?(.cancelled) }) {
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
                onPaymentComplete?(.success)
            })
        }
        .fullScreenCover(isPresented: $showError) {
            PaymentErrorView(onRetry: {
                onPaymentComplete?(.failure(paymentError ?? NSError(domain: "PaymentError", code: -1, userInfo: [NSLocalizedDescriptionKey: "Payment failed"])))
            })
        }
        .fullScreenCover(isPresented: Binding(
            get: { safariURL != nil },
            set: { if !$0 { safariURL = nil } }
        )) {
            if let url = safariURL {
                SafariView(url: url) {
                    safariURL = nil
                }
                .ignoresSafeArea()
            }
        }
        .onOpenURL { url in
            onCustomURLReceived?(url)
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
        let client = paymentClient
        let successURL = "\(config.hostName)/payments/success"
        let failureURL = "\(config.hostName)/payments/fail"
        
        Task { @MainActor in
            do {
                let cardNumberCleaned = cardNumber.replacingOccurrences(of: " ", with: "")
                let expiryParts = expiryDate.split(separator: "/")
                let expiryMonth = Int(expiryParts[0]) ?? 1
                let expiryYear = 2000 + (Int(expiryParts[1]) ?? 25)
                
                let tokenRequest = CardTokenRequest(
                    number: cardNumberCleaned,
                    expiryMonth: expiryMonth,
                    expiryYear: expiryYear,
                    cvv: cvv
                )
                
                let tokenResponse = try await client.createCardToken(request: tokenRequest)
                
                let paymentResponse = try await client.createPayment(
                    token: tokenResponse.token,
                    successURL: successURL,
                    failureURL: failureURL,
                    price: 60
                )
                
                isProcessing = false
                
                if paymentResponse.status == "Authorized" {
                    showSuccess = true
                } else if paymentResponse.status == "Pending", let redirectURL = paymentResponse.links?.redirect?.href, let url = URL(string: redirectURL) {
                    safariURL = url
                } else {
                    paymentError = NSError(domain: "PaymentError", code: -1, userInfo: [NSLocalizedDescriptionKey: "Payment status: \(paymentResponse.status)"])
                    showError = true
                }
            } catch {
                isProcessing = false
                paymentError = error
                showError = true
            }
        }
    }
}

struct SafariView: UIViewControllerRepresentable {
    let url: URL
    let onDismiss: () -> Void
    
    func makeUIViewController(context: Context) -> SFSafariViewController {
        let safari = SFSafariViewController(url: url)
        safari.delegate = context.coordinator
        return safari
    }
    
    func updateUIViewController(_ uiViewController: SFSafariViewController, context: Context) {}
    
    func makeCoordinator() -> Coordinator {
        Coordinator(onDismiss: onDismiss)
    }
    
    class Coordinator: NSObject, SFSafariViewControllerDelegate {
        let onDismiss: () -> Void
        
        init(onDismiss: @escaping () -> Void) {
            self.onDismiss = onDismiss
        }
        
        func safariViewControllerDidFinish(_ controller: SFSafariViewController) {
            onDismiss()
        }
    }
}

#Preview {
    PaymentFormView(config: PaymentConfig(
        publicApiKey: "pk_sbox_gnrjo6pl5azfmgdnrfrbbejo7ev",
        secretApiKey: "sk_sbox_bvzfhwhivsgi33smfjjeb6t64i4",
        deepLinkScheme: "paymentgateway",
        hostName: "paymentgateway://"
    ))
}
