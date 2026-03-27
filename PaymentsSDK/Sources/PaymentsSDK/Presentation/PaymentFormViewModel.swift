import Foundation
import SwiftUI

@MainActor
final class PaymentFormViewModel: ObservableObject {
    @Published var cardNumber: String = ""
    @Published var expiryDate: String = ""
    @Published var cvv: String = ""
    @Published var showSuccessSheet: Bool = false
    @Published var showErrorAlert: Bool = false
    @Published var showErrorSheet: Bool = false
    @Published var browserUrl: URL?

    private let config: PaymentConfig
    private let paymentClient: PaymentClient
    private let cardBrandValidators: [CardBrandValidator] = [
        VisaCardBrandValidator(),
        MasterCardBrandValidator()
    ]
    private let fallbackCardBrandValidator = FallbackCardBrandValidator()
    private var cachedPaymentToken: PaymentToken?

    private var successURL: String {
        "\(config.deepLinkScheme):///payments/success"
    }

    private var failureURL: String {
        "\(config.deepLinkScheme):///payments/fail"
    }

    init(
        config: PaymentConfig,
        paymentClient: PaymentClient
    ) {
        self.config = config
        self.paymentClient = paymentClient
    }

    private var cleanedCardNumber: String {
        cardNumber.replacingOccurrences(of: " ", with: "")
    }

    private var selectedValidator: CardBrandValidator {
        cardBrandValidators.first { $0.matches(cardNumber: cleanedCardNumber) } ?? fallbackCardBrandValidator
    }

    var cardBrand: CardBrand {
        selectedValidator.cardBrand
    }

    var isValidCardNumber: Bool {
        guard !cleanedCardNumber.isEmpty else { return false }
        return selectedValidator.isValid(cardNumber: cleanedCardNumber)
    }

    var isValidExpiryDate: Bool {
        if expiryDate.isEmpty { return false }
        let cleaned = expiryDate.replacingOccurrences(of: "/", with: "")
        guard cleaned.count == 4, cleaned.allSatisfy({ $0.isNumber }) else { return false }

        let month = Int(String(cleaned.prefix(2))) ?? 0
        let year = Int(String(cleaned.suffix(2))) ?? 0
        let currentYear = Calendar.current.component(.year, from: Date()) % 100

        let currentMonth = Calendar.current.component(.month, from: Date())
        return month >= 1 && month <= 12 &&
            (year > currentYear || (year == currentYear && month >= currentMonth))
    }

    var isValidCVV: Bool {
        selectedValidator.isValidCVV(cvv)
    }

    var isFormValid: Bool {
        isValidCardNumber && isValidExpiryDate && isValidCVV
    }

    func formatCardNumber() {
        let filtered = cardNumber.filter { $0.isNumber }
        if filtered.count > 16 {
            cardNumber = String(filtered.prefix(16))
        } else {
            cardNumber = filtered
        }
        var result = ""
        for (index, char) in cardNumber.enumerated() {
            if index > 0, index % 4 == 0 {
                result += " "
            }
            result += String(char)
        }
        cardNumber = result
    }

    func formatExpiryDate() {
        let filtered = expiryDate.filter { $0.isNumber }
        if filtered.count > 4 {
            expiryDate = String(filtered.prefix(4))
        } else {
            expiryDate = filtered
        }
        if expiryDate.count >= 2, !expiryDate.contains("/") {
            let month = String(expiryDate.prefix(2))
            let year = String(expiryDate.dropFirst(2))
            expiryDate = "\(month)/\(year)"
        }
    }

    func formatCVV() {
        let filtered = cvv.filter { $0.isNumber }
        cvv = String(filtered.prefix(4))
    }

    func performPayment(idempotencyKey: String) async {
        guard isFormValid else {
            return
        }

        do {
            let paymentToken = try await getOrCreatePaymentToken()

            let paymentResponse = try await paymentClient.createPayment(
                params: .init(
                    paymentToken: paymentToken,
                    successURL: successURL,
                    failureURL: failureURL,
                    price: 60,
                    currency: "GBP",
                    idempotencyKey: idempotencyKey
                )
            )

            if paymentResponse.status == .authorized {
                showSuccessSheet = true
                return
            }

            let isPending = paymentResponse.status == .pending
            let hasRedirect = paymentResponse.links?.redirect?.href
            guard isPending, let redirectURL = hasRedirect, let url = URL(string: redirectURL) else {
                showErrorAlert = true
                return
            }

            browserUrl = url
        } catch {
            showErrorAlert = true
        }
    }

    private func getOrCreatePaymentToken() async throws -> PaymentToken {
        if let cached = cachedPaymentToken, !cached.isExpired {
            return cached
        }

        let expiryParts = expiryDate.split(separator: "/")
        let expiryMonth = Int(expiryParts[0]) ?? 1
        let expiryYear = 2000 + (Int(expiryParts[1]) ?? 25)

        let tokenRequest = CardTokenRequest(
            type: "card",
            number: cleanedCardNumber,
            expiryMonth: expiryMonth,
            expiryYear: expiryYear,
            cvv: cvv
        )

        let token = try await paymentClient.createCardToken(request: tokenRequest)
        cachedPaymentToken = token
        return token
    }

    func handleCustomURL(_ url: URL) {
        browserUrl = nil
        if url.absoluteString.starts(with: successURL) {
            showSuccessSheet = true
        } else {
            showErrorSheet = true
        }
    }
}
