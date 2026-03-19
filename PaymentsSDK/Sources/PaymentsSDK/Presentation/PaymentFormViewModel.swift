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
    let onPaymentComplete: (PaymentResult) -> Void
    
    init(
        config: PaymentConfig,
        paymentClient: PaymentClient,
        onPaymentComplete: @escaping (PaymentResult) -> Void
    ) {
        self.config = config
        self.paymentClient = paymentClient
        self.onPaymentComplete = onPaymentComplete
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
                    price: 60
                )
                
                if paymentResponse.status == "Authorized" {
                    showSuccess = true
                    return
                }
                
                guard paymentResponse.status == "Pending", let redirectURL = paymentResponse.links?.redirect?.href, let url = URL(string: redirectURL) else {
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
