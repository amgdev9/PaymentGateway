import Foundation
import SwiftUI

@MainActor
public final class PaymentFormViewModel: ObservableObject {
    #if USE_ERROR_TEST_DATA
    @Published public var cardNumber: String = "4243 7542 7170 0719"
    @Published public var expiryDate: String = "06/30"
    @Published public var cvv: String = "100"
    #else
    @Published public var cardNumber: String = "4242 4242 4242 4242"
    @Published public var expiryDate: String = "06/30"
    @Published public var cvv: String = "100"
    #endif
    @Published public var isProcessing: Bool = false
    @Published public var showSuccess: Bool = false
    @Published public var showAlert: Bool = false
    @Published public var showError: Bool = false
    @Published public var safariURL: URL?
    
    private let config: PaymentConfig
    private let paymentClient: PaymentClient
    
    init(
        config: PaymentConfig,
        paymentClient: PaymentClient
    ) {
        self.config = config
        self.paymentClient = paymentClient
    }
    
    var cardBrand: CardBrand {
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
    
    var isValidCardNumber: Bool {
        let cleaned = cardNumber.replacingOccurrences(of: " ", with: "")
        
        switch cardBrand {
        case .visa, .mastercard:
            return cleaned.count == 16 && isValidLuhn(cleaned)
        case .unknown:
            return cleaned.count >= 13 && cleaned.count <= 19 && cleaned.allSatisfy { $0.isNumber }
        }
    }
    
    var isValidExpiryDate: Bool {
        let cleaned = expiryDate.replacingOccurrences(of: "/", with: "")
        guard cleaned.count == 4, cleaned.allSatisfy({ $0.isNumber }) else { return false }
        
        let month = Int(String(cleaned.prefix(2))) ?? 0
        let year = Int(String(cleaned.suffix(2))) ?? 0
        let currentYear = Calendar.current.component(.year, from: Date()) % 100
        
        return month >= 1 && month <= 12 && (year > currentYear || (year == currentYear && month >= Calendar.current.component(.month, from: Date())))
    }
    
    var isValidCVV: Bool {
        if cardBrand == .unknown {
            return (cvv.count == 3 || cvv.count == 4) && cvv.allSatisfy { $0.isNumber }
        } else {
            return cvv.count == 3 && cvv.allSatisfy { $0.isNumber }
        }
    }
    
    var isFormValid: Bool {
        isValidCardNumber && isValidExpiryDate && isValidCVV
    }
    
    func formatCardNumber(_ number: String) -> String {
        var result = ""
        for (index, char) in number.enumerated() {
            if index > 0 && index % 4 == 0 {
                result += " "
            }
            result += String(char)
        }
        return result
    }
    
    func performPayment() {
        isProcessing = true
        let successURL = "\(config.deepLinkScheme):///payments/success"
        let failureURL = "\(config.deepLinkScheme):///payments/fail"
        let cardNumberCleaned = cardNumber.replacingOccurrences(of: " ", with: "")
        let expiryParts = expiryDate.split(separator: "/")
        let expiryMonth = Int(expiryParts[0]) ?? 1
        let expiryYear = 2000 + (Int(expiryParts[1]) ?? 25)
        let cvvValue = cvv
        let client = paymentClient
        
        Task { @MainActor in
            defer {
                isProcessing = false
            }
            do {
                let tokenRequest = CardTokenRequest(
                    type: "card",
                    number: cardNumberCleaned,
                    expiryMonth: expiryMonth,
                    expiryYear: expiryYear,
                    cvv: cvvValue
                )
                
                let tokenResponse = try await client.createCardToken(request: tokenRequest)
                
                let paymentResponse = try await client.createPayment(
                    token: tokenResponse.token,
                    successURL: successURL,
                    failureURL: failureURL,
                    price: 60,
                    currency: "GBP"
                )
                
                if paymentResponse.status == .authorized {
                    showSuccess = true
                    return
                }
                
                guard paymentResponse.status == .pending, let redirectURL = paymentResponse.links?.redirect?.href, let url = URL(string: redirectURL) else {
                    showAlert = true
                    return
                }
                
                safariURL = url
            } catch {
                showAlert = true
            }
        }
    }
}
