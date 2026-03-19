import Foundation

final class VisaCardBrandValidator: CardBrandValidator {
    var cardBrand: CardBrand {
        .visa
    }

    func matches(cardNumber: String) -> Bool {
        cardNumber.hasPrefix("4")
    }

    func isValid(cardNumber: String) -> Bool {
        cardNumber.count == 16 && isValidLuhn(cardNumber)
    }

    func isValidCVV(_ cvv: String) -> Bool {
        return cvv.count == 3 && cvv.allSatisfy { $0.isNumber }
    }
}
