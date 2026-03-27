import Foundation

struct PaymentToken {
    let token: String
    let expiresOn: Date

    var isExpired: Bool {
        let marginSeconds: TimeInterval = 5 * 60
        return Date().addingTimeInterval(marginSeconds) >= expiresOn
    }
}
