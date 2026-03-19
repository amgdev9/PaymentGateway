import Foundation

protocol CardBrandValidator {
    var cardBrand: CardBrand { get }
    func matches(cardNumber: String) -> Bool
    func isValid(cardNumber: String) -> Bool
    func isValidCVV(_ cvv: String) -> Bool
}

/// For the sake of the test only Visa and Mastercard are implemented, but more card types can be easily added
enum CardBrand {
    case visa
    case mastercard
    case unknown
}

extension CardBrandValidator {
    func isValidLuhn(_ number: String) -> Bool {
        guard number.count >= 13 && number.count <= 19 else { return false }
        guard number.allSatisfy({ $0.isNumber }) else { return false }

        var sum = 0
        let digits = number.reversed().map { Int(String($0)) ?? 0 }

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
}
