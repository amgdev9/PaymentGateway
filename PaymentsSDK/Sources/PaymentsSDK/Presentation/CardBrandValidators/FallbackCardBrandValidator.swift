import Foundation

final class FallbackCardBrandValidator: CardBrandValidator {
    var cardBrand: CardBrand {
        .unknown
    }

    func matches(cardNumber _: String) -> Bool {
        true
    }

    func isValid(cardNumber: String) -> Bool {
        cardNumber.count >= 13 && cardNumber.count <= 19 && cardNumber.allSatisfy { $0.isNumber }
    }

    func isValidCVV(_ cvv: String) -> Bool {
        return (cvv.count == 3 || cvv.count == 4) && cvv.allSatisfy { $0.isNumber }
    }
}
