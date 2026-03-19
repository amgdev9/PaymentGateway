import Foundation

final class MasterCardBrandValidator: CardBrandValidator {
    var cardBrand: CardBrand {
        .mastercard
    }

    func matches(cardNumber: String) -> Bool {
        if cardNumber.hasPrefix("51") || cardNumber.hasPrefix("52") || cardNumber.hasPrefix("53") ||
            cardNumber.hasPrefix("54") || cardNumber.hasPrefix("55")
        {
            return true
        }

        if cardNumber.count >= 4 {
            let prefix4 = Int(String(cardNumber.prefix(4))) ?? 0
            if prefix4 >= 2221 && prefix4 <= 2720 {
                return true
            }
        }

        return false
    }

    func isValid(cardNumber: String) -> Bool {
        cardNumber.count == 16 && isValidLuhn(cardNumber)
    }

    func isValidCVV(_ cvv: String) -> Bool {
        return cvv.count == 3 && cvv.allSatisfy { $0.isNumber }
    }
}
